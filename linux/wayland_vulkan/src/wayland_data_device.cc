#include "wayland_data_device.h"

#include <fcntl.h>
#include <poll.h>
#include <unistd.h>

#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cstring>
#include <future>
#include <utility>

namespace kikite {

namespace {

constexpr char kMimeUtf8[] = "text/plain;charset=utf-8";
constexpr char kMimeUtf8String[] = "UTF8_STRING";
constexpr char kMimePlain[] = "text/plain";
constexpr char kMimeUriList[] = "text/uri-list";
constexpr int kClipboardReadTimeoutMs = 500;
constexpr size_t kMaxClipboardBytes = 4 * 1024 * 1024;  // 4 MiB safety cap

std::mutex& ReactorRegistryMutex() {
  static std::mutex mu;
  return mu;
}

std::unordered_map<wl_display*, ReactorRunner>& ReactorRegistry() {
  static std::unordered_map<wl_display*, ReactorRunner> map;
  return map;
}

ReactorRunner LookupReactorRunner(wl_display* display) {
  if (!display) return {};
  std::lock_guard<std::mutex> lock(ReactorRegistryMutex());
  const auto it = ReactorRegistry().find(display);
  return it != ReactorRegistry().end() ? it->second : ReactorRunner{};
}

void WriteAllNonBlocking(int fd, const std::string& data) {
  const char* ptr = data.data();
  size_t remaining = data.size();
  while (remaining > 0) {
    const ssize_t n = write(fd, ptr, remaining);
    if (n > 0) {
      ptr += n;
      remaining -= static_cast<size_t>(n);
      continue;
    }
    if (n < 0 && errno == EINTR) {
      continue;
    }
    if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
      struct pollfd pfd {};
      pfd.fd = fd;
      pfd.events = POLLOUT;
      if (poll(&pfd, 1, 200) <= 0) {
        break;
      }
      continue;
    }
    break;
  }
}

}  // namespace

const wl_data_offer_listener WaylandDataDevice::kOfferListener = {
    .offer = OnOfferMimeType,
    .source_actions = OnOfferSourceActions,
    .action = OnOfferAction,
};

const wl_data_device_listener WaylandDataDevice::kDeviceListener = {
    .data_offer = OnDataOffer,
    .enter = OnDndEnter,
    .leave = OnDndLeave,
    .motion = OnDndMotion,
    .drop = OnDndDrop,
    .selection = OnSelection,
};

const wl_data_source_listener WaylandDataDevice::kSourceListener = {
    .target = OnSourceTarget,
    .send = OnSourceSend,
    .cancelled = OnSourceCancelled,
#if defined(WL_DATA_SOURCE_DND_DROP_PERFORMED_SINCE_VERSION)
    .dnd_drop_performed = nullptr,
    .dnd_finished = nullptr,
    .action = nullptr,
#endif
};

WaylandDataDevice::WaylandDataDevice(wl_display* display)
    : display_(display), control_(std::make_shared<ControlBlock>()) {}

WaylandDataDevice::~WaylandDataDevice() {
  UnregisterReactorRunner(display_);
  {
    std::lock_guard<std::mutex> lock(control_->mutex);
    control_->alive = false;
    if (owned_selection_ && owned_selection_->source) {
      wl_data_source_destroy(owned_selection_->source);
      owned_selection_.reset();
    }
    for (auto& [offer, state] : offers_) {
      if (offer) {
        wl_data_offer_destroy(offer);
      }
    }
    offers_.clear();
    selection_offer_ = nullptr;
    dnd_offer_ = nullptr;
  }
  for (auto& dev : devices_) {
    if (dev && dev->device) {
      if (manager_version_ >= 2) {
        wl_data_device_release(dev->device);
      } else {
        wl_data_device_destroy(dev->device);
      }
    }
  }
  devices_.clear();
  if (manager_) {
    wl_data_device_manager_destroy(manager_);
    manager_ = nullptr;
  }
}

void WaylandDataDevice::RegisterReactorRunner(wl_display* display,
                                              ReactorRunner runner) {
  if (!display || !runner) return;
  std::lock_guard<std::mutex> lock(ReactorRegistryMutex());
  ReactorRegistry()[display] = std::move(runner);
}

void WaylandDataDevice::UnregisterReactorRunner(wl_display* display) {
  if (!display) return;
  std::lock_guard<std::mutex> lock(ReactorRegistryMutex());
  ReactorRegistry().erase(display);
}

void WaylandDataDevice::NoteReactorThreadLocked() const {
  if (!has_reactor_thread_.load(std::memory_order_relaxed)) {
    reactor_thread_id_ = std::this_thread::get_id();
    has_reactor_thread_.store(true, std::memory_order_release);
  }
}

void WaylandDataDevice::NoteReactorThread() const {
  if (!has_reactor_thread_.load(std::memory_order_acquire)) {
    std::lock_guard<std::mutex> lock(control_->mutex);
    NoteReactorThreadLocked();
  }
}

bool WaylandDataDevice::IsOnReactorThread() const {
  if (!has_reactor_thread_.load(std::memory_order_acquire)) {
    return false;
  }
  std::lock_guard<std::mutex> lock(control_->mutex);
  return reactor_thread_id_ == std::this_thread::get_id();
}

const char* WaylandDataDevice::SelectClipboardMime(const OfferState& state) {
  if (state.has_text_utf8) return kMimeUtf8;
  if (state.has_utf8_string) return kMimeUtf8String;
  if (state.has_text_plain) return kMimePlain;
  return nullptr;
}

bool WaylandDataDevice::TryBindGlobal(wl_registry* registry,
                                      uint32_t name,
                                      const char* interface,
                                      uint32_t version) {
  NoteReactorThread();
  if (std::strcmp(interface, wl_data_device_manager_interface.name) != 0) {
    return false;
  }
  manager_version_ = std::min<uint32_t>(3, version);
  manager_ = static_cast<wl_data_device_manager*>(wl_registry_bind(
      registry, name, &wl_data_device_manager_interface, manager_version_));
  if (!manager_) {
    return false;
  }
  for (wl_seat* seat : pending_seats_) {
    CreateDeviceForSeat(seat);
  }
  pending_seats_.clear();
  return true;
}

void WaylandDataDevice::AddSeat(wl_seat* seat) {
  if (!seat) return;
  if (!manager_) {
    pending_seats_.push_back(seat);
    return;
  }
  CreateDeviceForSeat(seat);
}

void WaylandDataDevice::RemoveSeat(wl_seat* seat) {
  pending_seats_.erase(
      std::remove(pending_seats_.begin(), pending_seats_.end(), seat),
      pending_seats_.end());
  devices_.erase(
      std::remove_if(devices_.begin(), devices_.end(),
                     [this, seat](const std::unique_ptr<SeatDevice>& d) {
                       if (d && d->seat == seat) {
                         if (d->device) {
                           if (manager_version_ >= 2) {
                             wl_data_device_release(d->device);
                           } else {
                             wl_data_device_destroy(d->device);
                           }
                         }
                         return true;
                       }
                       return false;
                     }),
      devices_.end());
}

void WaylandDataDevice::CreateDeviceForSeat(wl_seat* seat) {
  if (!manager_ || !seat) return;
  for (const auto& existing : devices_) {
    if (existing && existing->seat == seat) return;
  }
  wl_data_device* dev = wl_data_device_manager_get_data_device(manager_, seat);
  if (!dev) return;
  auto entry = std::make_unique<SeatDevice>();
  entry->owner = this;
  entry->seat = seat;
  entry->device = dev;
  wl_data_device_add_listener(dev, &kDeviceListener, entry.get());
  devices_.push_back(std::move(entry));
}

void WaylandDataDevice::SetDndCallback(DndCallback cb) {
  std::lock_guard<std::mutex> lock(control_->mutex);
  dnd_callback_ = std::move(cb);
}

bool WaylandDataDevice::HasClipboardText() const {
  std::lock_guard<std::mutex> lock(control_->mutex);
  if (owned_selection_ && !owned_selection_->text.empty()) {
    return true;
  }
  if (!selection_offer_) return false;
  const auto it = offers_.find(selection_offer_);
  if (it == offers_.end()) return false;
  return SelectClipboardMime(*it->second) != nullptr;
}

std::string WaylandDataDevice::GetClipboardText() const {
  {
    std::lock_guard<std::mutex> lock(control_->mutex);
    if (owned_selection_) {
      return owned_selection_->text;
    }
    if (!selection_offer_) {
      return {};
    }
    const auto it = offers_.find(selection_offer_);
    if (it == offers_.end() || SelectClipboardMime(*it->second) == nullptr) {
      return {};
    }
  }

  const ReactorRunner runner = LookupReactorRunner(display_);
  if (IsOnReactorThread() || !runner) {
    int read_fd = -1;
    {
      std::lock_guard<std::mutex> lock(control_->mutex);
      read_fd = CreateSelectionPipeOnReactorLocked();
    }
    return ReadFromPipeFd(read_fd);
  }

  struct PipeTransfer {
    std::mutex mu;
    bool cancelled{false};
    std::promise<int> promise;
  };
  auto transfer = std::make_shared<PipeTransfer>();
  auto future = transfer->promise.get_future();
  auto ctrl = control_;

  runner([this, ctrl, transfer]() {
    int read_fd = -1;
    {
      std::lock_guard<std::mutex> lock(ctrl->mutex);
      if (ctrl->alive) {
        NoteReactorThreadLocked();
        read_fd = CreateSelectionPipeOnReactorLocked();
      }
    }
    std::lock_guard<std::mutex> tlock(transfer->mu);
    if (transfer->cancelled) {
      if (read_fd >= 0) {
        close(read_fd);
      }
      transfer->promise.set_value(-1);
    } else {
      transfer->promise.set_value(read_fd);
    }
  });

  if (future.wait_for(std::chrono::milliseconds(kClipboardReadTimeoutMs)) !=
      std::future_status::ready) {
    {
      std::lock_guard<std::mutex> tlock(transfer->mu);
      transfer->cancelled = true;
    }
    if (future.wait_for(std::chrono::milliseconds(0)) ==
        std::future_status::ready) {
      const int late_fd = future.get();
      if (late_fd >= 0) {
        close(late_fd);
      }
    }
    return {};
  }

  return ReadFromPipeFd(future.get());
}

void WaylandDataDevice::SetClipboardTextOnReactor(std::string text,
                                                  wl_seat* seat,
                                                  uint32_t serial) {
  NoteReactorThread();
  if (!manager_ || devices_.empty()) return;
  wl_data_device* target_dev = devices_.front()->device;
  if (seat) {
    for (const auto& d : devices_) {
      if (d && d->seat == seat && d->device) {
        target_dev = d->device;
        break;
      }
    }
  }
  if (!target_dev) return;

  wl_data_source* src = wl_data_device_manager_create_data_source(manager_);
  if (!src) return;
  wl_data_source_offer(src, kMimeUtf8);
  wl_data_source_offer(src, kMimePlain);

  auto next = std::make_unique<SelectionSource>();
  next->owner = this;
  next->source = src;
  next->text = std::move(text);

  wl_data_source_add_listener(src, &kSourceListener, next.get());

  {
    std::lock_guard<std::mutex> lock(control_->mutex);
    if (owned_selection_ && owned_selection_->source) {
      wl_data_source_destroy(owned_selection_->source);
    }
    owned_selection_ = std::move(next);
  }

  wl_data_device_set_selection(target_dev, src, serial);
  if (display_) {
    wl_display_flush(display_);
  }
}

int WaylandDataDevice::CreateOfferPipeOnReactor(wl_data_offer* offer,
                                                const char* mime) const {
  if (!offer || !mime || !display_) return -1;
  int fds[2]{-1, -1};
  if (pipe2(fds, O_CLOEXEC) != 0) {
    return -1;
  }
  wl_data_offer_receive(offer, mime, fds[1]);
  close(fds[1]);
  wl_display_flush(display_);
  return fds[0];
}

int WaylandDataDevice::CreateSelectionPipeOnReactorLocked() const {
  if (!selection_offer_ || !display_) return -1;
  const auto it = offers_.find(selection_offer_);
  if (it == offers_.end()) return -1;
  const char* mime = SelectClipboardMime(*it->second);
  if (!mime) return -1;
  return CreateOfferPipeOnReactor(selection_offer_, mime);
}

std::string WaylandDataDevice::ReadFromPipeFd(int read_fd) {
  if (read_fd < 0) return {};

  const int flags = fcntl(read_fd, F_GETFL, 0);
  if (flags >= 0) {
    fcntl(read_fd, F_SETFL, flags | O_NONBLOCK);
  }

  std::string out;
  char buf[4096];
  while (out.size() < kMaxClipboardBytes) {
    struct pollfd pfd {};
    pfd.fd = read_fd;
    pfd.events = POLLIN;
    const int rc = poll(&pfd, 1, kClipboardReadTimeoutMs);
    if (rc <= 0) {
      break;
    }
    const ssize_t n = read(read_fd, buf, sizeof(buf));
    if (n > 0) {
      out.append(buf, static_cast<size_t>(n));
    } else if (n == 0) {
      break;
    } else if (errno != EINTR && errno != EAGAIN && errno != EWOULDBLOCK) {
      break;
    }
  }
  close(read_fd);
  return out;
}

void WaylandDataDevice::DestroyOffer(wl_data_offer* offer) {
  if (!offer) return;
  std::lock_guard<std::mutex> lock(control_->mutex);
  if (selection_offer_ == offer) selection_offer_ = nullptr;
  if (dnd_offer_ == offer) dnd_offer_ = nullptr;
  offers_.erase(offer);
  wl_data_offer_destroy(offer);
}

void WaylandDataDevice::OnOfferMimeType(void* data,
                                        wl_data_offer* /*offer*/,
                                        const char* mime_type) {
  auto* state = static_cast<OfferState*>(data);
  if (!state || !mime_type) return;
  state->owner->NoteReactorThread();
  std::lock_guard<std::mutex> lock(state->owner->control_->mutex);
  state->mime_types.emplace_back(mime_type);
  if (std::strcmp(mime_type, kMimeUtf8) == 0) {
    state->has_text_utf8 = true;
  } else if (std::strcmp(mime_type, kMimeUtf8String) == 0) {
    state->has_utf8_string = true;
  } else if (std::strcmp(mime_type, kMimePlain) == 0) {
    state->has_text_plain = true;
  } else if (std::strcmp(mime_type, kMimeUriList) == 0) {
    state->has_uri_list = true;
  }
}

void WaylandDataDevice::OnOfferSourceActions(void* /*data*/,
                                             wl_data_offer* /*offer*/,
                                             uint32_t /*source_actions*/) {}

void WaylandDataDevice::OnOfferAction(void* /*data*/,
                                      wl_data_offer* /*offer*/,
                                      uint32_t /*dnd_action*/) {}

void WaylandDataDevice::OnDataOffer(void* data,
                                    wl_data_device* /*device*/,
                                    wl_data_offer* offer) {
  auto* dev = static_cast<SeatDevice*>(data);
  if (!dev || !dev->owner || !offer) return;
  dev->owner->NoteReactorThread();
  auto state = std::make_unique<OfferState>();
  state->owner = dev->owner;
  state->offer = offer;
  OfferState* raw = state.get();
  {
    std::lock_guard<std::mutex> lock(dev->owner->control_->mutex);
    dev->owner->offers_[offer] = std::move(state);
  }
  wl_data_offer_add_listener(offer, &kOfferListener, raw);
}

void WaylandDataDevice::OnDndEnter(void* data,
                                   wl_data_device* /*device*/,
                                   uint32_t serial,
                                   wl_surface* /*surface*/,
                                   wl_fixed_t x,
                                   wl_fixed_t y,
                                   wl_data_offer* offer) {
  auto* dev = static_cast<SeatDevice*>(data);
  if (!dev || !dev->owner) return;
  auto* self = dev->owner;
  self->dnd_offer_ = offer;
  self->dnd_x_ = wl_fixed_to_double(x);
  self->dnd_y_ = wl_fixed_to_double(y);

  bool accepts = false;
  DndCallback cb;
  {
    std::lock_guard<std::mutex> lock(self->control_->mutex);
    const auto it = self->offers_.find(offer);
    if (it != self->offers_.end() && it->second->has_uri_list) {
      accepts = true;
    }
    cb = self->dnd_callback_;
  }

  if (offer && accepts) {
    wl_data_offer_accept(offer, serial, kMimeUriList);
    if (self->manager_version_ >= 3) {
      wl_data_offer_set_actions(offer, WL_DATA_DEVICE_MANAGER_DND_ACTION_COPY,
                                WL_DATA_DEVICE_MANAGER_DND_ACTION_COPY);
    }
    self->dnd_active_ = true;
    if (cb) {
      cb(DndEvent{DndEventKind::kEnter, self->dnd_x_, self->dnd_y_, {}});
    }
  } else {
    if (offer) {
      wl_data_offer_accept(offer, serial, nullptr);
    }
    self->dnd_active_ = false;
  }
}

void WaylandDataDevice::OnDndMotion(void* data,
                                    wl_data_device* /*device*/,
                                    uint32_t /*time*/,
                                    wl_fixed_t x,
                                    wl_fixed_t y) {
  auto* dev = static_cast<SeatDevice*>(data);
  if (!dev || !dev->owner) return;
  auto* self = dev->owner;
  self->dnd_x_ = wl_fixed_to_double(x);
  self->dnd_y_ = wl_fixed_to_double(y);
  if (!self->dnd_active_) return;
  DndCallback cb;
  {
    std::lock_guard<std::mutex> lock(self->control_->mutex);
    cb = self->dnd_callback_;
  }
  if (cb) {
    cb(DndEvent{DndEventKind::kMotion, self->dnd_x_, self->dnd_y_, {}});
  }
}

void WaylandDataDevice::OnDndLeave(void* data, wl_data_device* /*device*/) {
  auto* dev = static_cast<SeatDevice*>(data);
  if (!dev || !dev->owner) return;
  auto* self = dev->owner;
  const bool was_active = self->dnd_active_;
  self->dnd_active_ = false;
  wl_data_offer* old_offer = self->dnd_offer_;
  self->dnd_offer_ = nullptr;
  if (old_offer) {
    self->DestroyOffer(old_offer);
  }
  if (!was_active) return;
  DndCallback cb;
  {
    std::lock_guard<std::mutex> lock(self->control_->mutex);
    cb = self->dnd_callback_;
  }
  if (cb) {
    cb(DndEvent{DndEventKind::kLeave, self->dnd_x_, self->dnd_y_, {}});
  }
}

void WaylandDataDevice::OnDndDrop(void* data, wl_data_device* /*device*/) {
  auto* dev = static_cast<SeatDevice*>(data);
  if (!dev || !dev->owner) return;
  auto* self = dev->owner;
  wl_data_offer* offer = self->dnd_offer_;
  self->dnd_offer_ = nullptr;
  const bool active = self->dnd_active_;
  self->dnd_active_ = false;

  if (!offer || !active) {
    if (offer) self->DestroyOffer(offer);
    return;
  }

  const int read_fd = self->CreateOfferPipeOnReactor(offer, kMimeUriList);
  std::string uri_list = ReadFromPipeFd(read_fd);
  if (self->manager_version_ >= 3) {
    wl_data_offer_finish(offer);
  }
  if (self->display_) {
    wl_display_flush(self->display_);
  }
  self->DestroyOffer(offer);

  DndCallback cb;
  {
    std::lock_guard<std::mutex> lock(self->control_->mutex);
    cb = self->dnd_callback_;
  }
  if (cb && !uri_list.empty()) {
    cb(DndEvent{DndEventKind::kDrop, self->dnd_x_, self->dnd_y_,
                std::move(uri_list)});
  }
}

void WaylandDataDevice::OnSelection(void* data,
                                    wl_data_device* /*device*/,
                                    wl_data_offer* offer) {
  auto* dev = static_cast<SeatDevice*>(data);
  if (!dev || !dev->owner) return;
  auto* self = dev->owner;
  self->NoteReactorThread();
  wl_data_offer* previous = nullptr;
  {
    std::lock_guard<std::mutex> lock(self->control_->mutex);
    previous = self->selection_offer_;
    self->selection_offer_ = offer;
  }
  if (previous && previous != offer) {
    self->DestroyOffer(previous);
  }
}

void WaylandDataDevice::OnSourceTarget(void* /*data*/,
                                       wl_data_source* /*source*/,
                                       const char* /*mime_type*/) {}

void WaylandDataDevice::OnSourceSend(void* data,
                                     wl_data_source* /*source*/,
                                     const char* /*mime_type*/,
                                     int32_t fd) {
  auto* src = static_cast<SelectionSource*>(data);
  if (src) {
    const int flags = fcntl(fd, F_GETFL, 0);
    if (flags >= 0) {
      fcntl(fd, F_SETFL, flags | O_NONBLOCK);
    }
    WriteAllNonBlocking(fd, src->text);
  }
  close(fd);
}

void WaylandDataDevice::OnSourceCancelled(void* data,
                                          wl_data_source* source) {
  auto* src = static_cast<SelectionSource*>(data);
  if (!src || !src->owner) {
    if (source) wl_data_source_destroy(source);
    return;
  }
  auto* owner = src->owner;
  std::lock_guard<std::mutex> lock(owner->control_->mutex);
  if (owner->owned_selection_ && owner->owned_selection_->source == source) {
    wl_data_source_destroy(source);
    owner->owned_selection_.reset();
  } else if (source) {
    wl_data_source_destroy(source);
  }
}

}  // namespace kikite
