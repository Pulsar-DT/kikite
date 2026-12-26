#include "kikite_desktop_handler.h"

#include <flutter/standard_method_codec.h>

#include <poll.h>
#include <sys/eventfd.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

#include <csignal>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <sstream>

#include "backend/backend.h"
#include "logging/logging.h"
#include "shutdown_flag.h"
#include "task_runner.h"
#include "view/flutter_view.h"
#if BUILD_BACKEND_WAYLAND_EGL || BUILD_BACKEND_WAYLAND_VULKAN
#include "wayland/display.h"
#include "wayland/window.h"
#include "wayland/wayland_data_device.h"
#endif

namespace kikite {

namespace {

namespace fs = std::filesystem;

std::string ConfigDir() {
  if (const char* xdg = std::getenv("XDG_CONFIG_HOME");
      xdg != nullptr && xdg[0] != '\0') {
    return std::string(xdg) + "/kikite";
  }
  if (const char* home = std::getenv("HOME");
      home != nullptr && home[0] != '\0') {
    return std::string(home) + "/.config/kikite";
  }
  return {};
}

bool ReadBoolPref(const char* name) {
  const std::string dir = ConfigDir();
  if (dir.empty()) return false;
  std::ifstream in(dir + "/" + name);
  char ch = '\0';
  return in.good() && in.get(ch) && ch == '1';
}

void WriteBoolPref(const char* name, bool value) {
  const std::string dir = ConfigDir();
  if (dir.empty()) return;
  std::error_code ec;
  fs::create_directories(dir, ec);
  std::ofstream out(dir + "/" + name, std::ios::trunc);
  if (out.good()) {
    out << (value ? '1' : '0');
  }
}

std::string SingleInstanceSocketPath() {
  if (const char* runtime = std::getenv("XDG_RUNTIME_DIR");
      runtime != nullptr && runtime[0] != '\0') {
    return std::string(runtime) + "/kikite.instance.sock";
  }
  return "/tmp/kikite-" + std::to_string(getuid()) + ".instance.sock";
}

bool TryForwardToExistingInstance(const std::vector<std::string>& links) {
  const std::string sock_path = SingleInstanceSocketPath();
  if (sock_path.size() >= sizeof(sockaddr_un::sun_path)) {
    return false;
  }
  const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (fd < 0) return false;

  sockaddr_un addr{};
  addr.sun_family = AF_UNIX;
  std::strncpy(addr.sun_path, sock_path.c_str(), sizeof(addr.sun_path) - 1);

  if (connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0) {
    close(fd);
    return false;
  }

  std::ostringstream payload;
  payload << "RAISE\n";
  for (const auto& link : links) {
    payload << "LINK " << link << "\n";
  }
  const std::string data = payload.str();
  size_t sent = 0;
  while (sent < data.size()) {
    const ssize_t n = send(fd, data.data() + sent, data.size() - sent,
                           MSG_NOSIGNAL);
    if (n <= 0) break;
    sent += static_cast<size_t>(n);
  }
  close(fd);
  return true;
}

std::string ExecutableDir() {
  char buf[4096];
  const ssize_t len = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
  if (len <= 0) return ".";
  buf[len] = '\0';
  return fs::path(buf).parent_path().string();
}

bool HasFlag(const std::vector<std::string>& args,
             const char* short_flag,
             const char* long_flag) {
  for (const auto& a : args) {
    if ((short_flag && a == short_flag) || (long_flag && a == long_flag)) {
      return true;
    }
    if (long_flag) {
      const std::string prefix = std::string(long_flag) + "=";
      if (a.rfind(prefix, 0) == 0) return true;
    }
  }
  return false;
}

}  // namespace

bool ReadFramelessPref() {
  return ReadBoolPref("frameless");
}

bool ReadTransparentPref() {
  return ReadBoolPref("transparent");
}

bool PrepareKikiteLauncherArgs(int& argc,
                               char**& argv,
                               std::vector<std::string>& storage,
                               std::vector<char*>& ptrs) {
  std::signal(SIGPIPE, SIG_IGN);
  // Let Dart activate zero-GTK XDG Desktop Portal plugins.
  setenv("KIKITE_RUNNER", "wayland-vulkan", 1);

  std::vector<std::string> raw;
  raw.reserve(static_cast<size_t>(argc));
  for (int i = 0; i < argc; ++i) {
    raw.emplace_back(argv[i] ? argv[i] : "");
  }

  // Pass through --help / -h immediately without touching single-instance.
  if (HasFlag(raw, "-h", "--help")) {
    return false;
  }

  const bool explicit_bundle =
      HasFlag(raw, "-b", "--bundle") || HasFlag(raw, nullptr, "--config");
  const bool allow_multi =
      HasFlag(raw, nullptr, "--allow-multiple-instances") ||
      std::getenv("KIKITE_ALLOW_MULTIPLE_INSTANCES") != nullptr;

  // Separate known launcher options vs positional deep links/files.
  std::vector<std::string> forwarded_flags;
  std::vector<std::string> positional_links;
  for (size_t i = 1; i < raw.size(); ++i) {
    const auto& a = raw[i];
    if (a == "--allow-multiple-instances") {
      continue;
    }
    if (!explicit_bundle && !a.empty() && a[0] != '-') {
      positional_links.push_back(a);
      continue;
    }
    forwarded_flags.push_back(a);
    // Keep option value paired with flags that take an argument.
    if (!a.empty() && a[0] == '-' && a.find('=') == std::string::npos &&
        (a == "-b" || a == "--bundle" || a == "--config" || a == "--app-id" ||
         a == "--backend" || a == "--shell" || a == "-w" || a == "--width" ||
         a == "--height" || a == "-o" || a == "--output-index" ||
         a == "-p" || a == "--pixel-ratio" || a == "-t" ||
         a == "--cursor-theme" || a == "--engine-arg" || a == "--dart-arg") &&
        i + 1 < raw.size()) {
      forwarded_flags.push_back(raw[++i]);
    }
  }

  if (!allow_multi && !explicit_bundle &&
      TryForwardToExistingInstance(positional_links)) {
    return true;
  }

  if (explicit_bundle) {
    // User explicitly passed ivi-homescreen flags (-b / --config); keep them.
    return false;
  }

  const std::string exe_dir = ExecutableDir();
  storage.clear();
  storage.push_back(raw.empty() ? "kikite" : raw[0]);
  storage.emplace_back("-b");
  storage.push_back(exe_dir);
  if (!HasFlag(forwarded_flags, nullptr, "--backend")) {
    storage.emplace_back("--backend");
    storage.emplace_back("wayland-vulkan");
  }
  if (!HasFlag(forwarded_flags, nullptr, "--shell")) {
    storage.emplace_back("--shell");
    storage.emplace_back("xdg");
  }
  if (!HasFlag(forwarded_flags, nullptr, "--app-id")) {
    storage.emplace_back("--app-id");
    storage.emplace_back("com.pulsar.kikite");
  }
  if (!HasFlag(forwarded_flags, "-w", "--width")) {
    storage.emplace_back("-w");
    storage.emplace_back("1280");
  }
  if (!HasFlag(forwarded_flags, nullptr, "--height")) {
    storage.emplace_back("--height");
    storage.emplace_back("800");
  }

  const char* disable_impeller = std::getenv("KIKITE_DISABLE_IMPELLER");
  if (disable_impeller == nullptr || disable_impeller[0] != '1') {
    storage.emplace_back("--engine-arg=--enable-impeller");
  }

  for (auto& f : forwarded_flags) {
    storage.push_back(std::move(f));
  }
  for (const auto& link : positional_links) {
    storage.push_back("--dart-arg=" + link);
  }

  ptrs.clear();
  ptrs.reserve(storage.size() + 1);
  for (auto& s : storage) {
    ptrs.push_back(s.data());
  }
  ptrs.push_back(nullptr);
  argc = static_cast<int>(storage.size());
  argv = ptrs.data();
  return false;
}

KikiteDesktopHandler::KikiteDesktopHandler(flutter::BinaryMessenger* messenger,
                                           FlutterView* view)
    : view_(view),
      window_channel_(
          std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
              messenger,
              "kikite/window",
              &flutter::StandardMethodCodec::GetInstance())),
      deeplink_channel_(
          std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
              messenger,
              "kikite/deeplink",
              &flutter::StandardMethodCodec::GetInstance())),
      drop_channel_(
          std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
              messenger,
              "desktop_drop",
              &flutter::StandardMethodCodec::GetInstance())),
      is_frameless_(ReadBoolPref("frameless")),
      is_transparent_(ReadBoolPref("transparent")),
      channel_guard_(std::make_shared<ChannelGuard>()) {
  std::signal(SIGPIPE, SIG_IGN);
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleWindowMethodCall(call, std::move(result)); });

#if BUILD_BACKEND_WAYLAND_EGL || BUILD_BACKEND_WAYLAND_VULKAN
  if (view_) {
    if (auto win = view_->GetWindow()) {
      win->SetTitle("Kikite");
      win->SetFrameless(is_frameless_);
      win->SetMaximizedCallback(
          [this](bool maximized) { EmitMaximizedChanged(maximized); });
      win->SetSystemBottomInsetCallback([this](uint32_t bottom) {
        EmitSystemBottomInsetChanged(static_cast<double>(bottom));
      });
      if (const uint32_t initial_bottom = win->SystemBottomInset();
          initial_bottom > 0) {
        EmitSystemBottomInsetChanged(static_cast<double>(initial_bottom));
      }
      win->SetCloseInterceptor([this]() -> bool {
        if (minimize_to_tray_) {
          if (view_) {
            if (auto w = view_->GetWindow()) {
              w->SetMinimized();
            }
          }
          window_visible_.store(false);
          EmitVisibilityChanged(false);
          return true;  // Intercept close -> minimize to tray.
        }
        return false;
      });
    }
    if (auto* disp = dynamic_cast<Display*>(view_->GetIDisplay())) {
      WaylandDataDevice::RegisterReactorRunner(
          disp->GetDisplay(),
          [disp](std::function<void()> fn) { disp->OnReactor(std::move(fn)); });
      disp->SetDndCallback([this](const DndEvent& ev) {
        PostToPlatform([this, ev]() {
          if (!drop_channel_) return;
          switch (ev.kind) {
            case DndEventKind::kEnter: {
              flutter::EncodableList pos{flutter::EncodableValue(ev.x),
                                         flutter::EncodableValue(ev.y)};
              drop_channel_->InvokeMethod(
                  "entered",
                  std::make_unique<flutter::EncodableValue>(std::move(pos)));
              break;
            }
            case DndEventKind::kMotion: {
              flutter::EncodableList pos{flutter::EncodableValue(ev.x),
                                         flutter::EncodableValue(ev.y)};
              drop_channel_->InvokeMethod(
                  "updated",
                  std::make_unique<flutter::EncodableValue>(std::move(pos)));
              break;
            }
            case DndEventKind::kLeave: {
              drop_channel_->InvokeMethod("exited", nullptr);
              break;
            }
            case DndEventKind::kDrop: {
              flutter::EncodableList pos{flutter::EncodableValue(ev.x),
                                         flutter::EncodableValue(ev.y)};
              flutter::EncodableList payload{
                  flutter::EncodableValue(ev.uri_list),
                  flutter::EncodableValue(std::move(pos))};
              drop_channel_->InvokeMethod(
                  "performOperation_linux",
                  std::make_unique<flutter::EncodableValue>(
                      std::move(payload)));
              break;
            }
          }
        });
      });
    }
  }
#endif

  StartSingleInstanceServer();
}

KikiteDesktopHandler::~KikiteDesktopHandler() {
  StopSingleInstanceServer();
#if BUILD_BACKEND_WAYLAND_EGL || BUILD_BACKEND_WAYLAND_VULKAN
  if (view_) {
    if (auto win = view_->GetWindow()) {
      win->SetMaximizedCallback(nullptr);
      win->SetSystemBottomInsetCallback(nullptr);
      win->SetCloseInterceptor(nullptr);
    }
    if (auto* disp = dynamic_cast<Display*>(view_->GetIDisplay())) {
      disp->SetDndCallback(nullptr);
      WaylandDataDevice::UnregisterReactorRunner(disp->GetDisplay());
    }
  }
#endif
  if (channel_guard_) {
    std::lock_guard<std::mutex> lock(channel_guard_->mutex);
    channel_guard_->alive = false;
  }
}

void KikiteDesktopHandler::PostToPlatform(std::function<void()> fn) {
  auto guard = channel_guard_;
  auto run = [guard = std::move(guard), fn = std::move(fn)]() {
    if (!guard) return;
    std::lock_guard<std::mutex> lock(guard->mutex);
    if (!guard->alive) return;
    fn();
  };
  if (view_) {
    if (auto* runner = view_->GetPlatformTaskRunner()) {
      runner->Post(std::move(run));
      return;
    }
  }
  run();
}

void KikiteDesktopHandler::EmitMaximizedChanged(bool maximized) {
  PostToPlatform([this, maximized]() {
    if (!window_channel_) return;
    window_channel_->InvokeMethod(
        "onMaximizedChanged",
        std::make_unique<flutter::EncodableValue>(maximized));
  });
}

void KikiteDesktopHandler::EmitVisibilityChanged(bool visible) {
  PostToPlatform([this, visible]() {
    if (!window_channel_) return;
    window_channel_->InvokeMethod(
        "onVisibilityChanged",
        std::make_unique<flutter::EncodableValue>(visible));
  });
}

void KikiteDesktopHandler::EmitSystemBottomInsetChanged(double bottom) {
  PostToPlatform([this, bottom]() {
    if (!window_channel_) return;
    window_channel_->InvokeMethod(
        "onSystemInsetsChanged",
        std::make_unique<flutter::EncodableValue>(bottom));
  });
}

void KikiteDesktopHandler::EmitDeepLink(const std::string& link) {
  if (link.empty()) return;
  PostToPlatform([this, link]() {
    if (!deeplink_channel_) return;
    deeplink_channel_->InvokeMethod(
        "onLink", std::make_unique<flutter::EncodableValue>(link));
  });
}

void KikiteDesktopHandler::StartSingleInstanceServer() {
  socket_path_ = SingleInstanceSocketPath();
  if (socket_path_.size() >= sizeof(sockaddr_un::sun_path)) {
    return;
  }
  const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (fd < 0) return;

  // Probe if a live instance owns the socket; only unlink stale sockets.
  sockaddr_un addr{};
  addr.sun_family = AF_UNIX;
  std::strncpy(addr.sun_path, socket_path_.c_str(), sizeof(addr.sun_path) - 1);
  if (connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == 0) {
    close(fd);
    return;
  }
  unlink(socket_path_.c_str());

  if (bind(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0 ||
      listen(fd, 8) != 0) {
    close(fd);
    return;
  }
  chmod(socket_path_.c_str(), 0600);
  const int wake_fd = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
  if (wake_fd < 0) {
    close(fd);
    unlink(socket_path_.c_str());
    socket_path_.clear();
    return;
  }
  server_fd_ = fd;
  wake_fd_ = wake_fd;
  stop_server_.store(false);

  server_thread_ = std::thread([this]() {
    while (!stop_server_.load()) {
      struct pollfd pfds[2]{};
      pfds[0].fd = server_fd_;
      pfds[0].events = POLLIN;
      pfds[1].fd = wake_fd_;
      pfds[1].events = POLLIN;
      const int rc = poll(pfds, 2, -1);
      if (rc <= 0) continue;
      if (pfds[1].revents & POLLIN) {
        uint64_t val = 0;
        (void)read(wake_fd_, &val, sizeof(val));
        if (stop_server_.load()) break;
      }
      if (!(pfds[0].revents & POLLIN) || stop_server_.load()) continue;
      const int client = accept4(server_fd_, nullptr, nullptr, SOCK_CLOEXEC);
      if (client < 0) continue;

      std::string msg;
      char buf[1024];
      ssize_t n = 0;
      while ((n = read(client, buf, sizeof(buf))) > 0) {
        msg.append(buf, static_cast<size_t>(n));
        if (msg.size() > 65536) break;
      }
      close(client);

      std::istringstream lines(msg);
      std::string line;
      while (std::getline(lines, line)) {
        if (line == "RAISE") {
          window_visible_.store(true);
          EmitVisibilityChanged(true);
        } else if (line.rfind("LINK ", 0) == 0) {
          EmitDeepLink(line.substr(5));
        }
      }
    }
  });
}

void KikiteDesktopHandler::StopSingleInstanceServer() {
  stop_server_.store(true);
  if (wake_fd_ >= 0) {
    const uint64_t one = 1;
    (void)write(wake_fd_, &one, sizeof(one));
  }
  if (server_thread_.joinable()) {
    server_thread_.join();
  }
  if (server_fd_ >= 0) {
    shutdown(server_fd_, SHUT_RDWR);
    close(server_fd_);
    server_fd_ = -1;
  }
  if (wake_fd_ >= 0) {
    close(wake_fd_);
    wake_fd_ = -1;
  }
  if (!socket_path_.empty()) {
    unlink(socket_path_.c_str());
    socket_path_.clear();
  }
}

void KikiteDesktopHandler::HandleWindowMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();

#if BUILD_BACKEND_WAYLAND_EGL || BUILD_BACKEND_WAYLAND_VULKAN
  auto win = view_ ? view_->GetWindow() : nullptr;
  auto* disp = view_ ? dynamic_cast<Display*>(view_->GetIDisplay()) : nullptr;
  if (!win || !disp) {
    result->Success(flutter::EncodableValue(false));
    return;
  }

  auto bool_arg = [&call]() -> bool {
    if (const auto* b = std::get_if<bool>(call.arguments())) {
      return *b;
    }
    return false;
  };

  if (method == "setFullscreen") {
    const bool fs = bool_arg();
    disp->OnReactor([win, fs]() { win->SetFullscreen(fs); });
    result->Success(flutter::EncodableValue(fs));
    return;
  }
  if (method == "isFullscreen") {
    result->Success(flutter::EncodableValue(win->IsFullscreen()));
    return;
  }
  if (method == "setFrameless") {
    const bool frameless = bool_arg();
    WriteBoolPref("frameless", frameless);
    is_frameless_ = frameless;
    disp->OnReactor([win, frameless]() { win->SetFrameless(frameless); });
    // zxdg_toplevel_decoration_v1 switches live without requiring a restart.
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "setTransparent") {
    const bool transparent = bool_arg();
    WriteBoolPref("transparent", transparent);
    is_transparent_ = transparent;
    if (auto* backend = view_->GetBackend()) {
      backend->SetTransparent(transparent);
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "startDrag") {
    disp->OnReactor([win, disp]() {
      if (auto* seat = disp->LastInputSeat()) {
        win->StartMove(seat, disp->LastInputSerial());
      }
    });
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "raise") {
    window_visible_.store(true);
    EmitVisibilityChanged(true);
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "minimize") {
    disp->OnReactor([win]() { win->SetMinimized(); });
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "toggleMaximize") {
    const bool next = !win->IsMaximized();
    disp->OnReactor([win, next]() { win->SetMaximized(next); });
    result->Success(flutter::EncodableValue(next));
    return;
  }
  if (method == "isMaximized") {
    result->Success(flutter::EncodableValue(win->IsMaximized()));
    return;
  }
  if (method == "getSystemBottomInset") {
    result->Success(flutter::EncodableValue(
        static_cast<double>(win->SystemBottomInset())));
    return;
  }
  if (method == "close") {
    if (minimize_to_tray_) {
      disp->OnReactor([win]() { win->SetMinimized(); });
      window_visible_.store(false);
      EmitVisibilityChanged(false);
    } else {
      RequestShutdown();
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "quit") {
    RequestShutdown();
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "setAlwaysOnTop") {
    is_always_on_top_ = bool_arg();
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "setMiniPlayerMode") {
    const bool enabled = bool_arg();
    if (enabled && !is_mini_player_) {
      saved_mini_maximized_ = win->IsMaximized();
      const auto [cur_w, cur_h] = win->GetSize();
      saved_mini_width_ = cur_w > 0 ? cur_w : 1280;
      saved_mini_height_ = cur_h > 0 ? cur_h : 800;
      has_saved_mini_bounds_ = true;
      saved_mini_always_on_top_ = is_always_on_top_;
      is_always_on_top_ = true;
      is_mini_player_ = true;
      disp->OnReactor([win, was_max = saved_mini_maximized_]() {
        if (was_max) {
          win->SetMaximized(false);
        }
        win->RequestSize(std::make_pair(340, 480));
      });
    } else if (!enabled && is_mini_player_) {
      is_mini_player_ = false;
      is_always_on_top_ = saved_mini_always_on_top_;
      if (has_saved_mini_bounds_) {
        const int32_t w = saved_mini_width_;
        const int32_t h = saved_mini_height_;
        const bool restore_max = saved_mini_maximized_;
        has_saved_mini_bounds_ = false;
        disp->OnReactor([win, w, h, restore_max]() {
          win->RequestSize(std::make_pair(w, h));
          if (restore_max) {
            win->SetMaximized(true);
          }
        });
      }
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "setMinimizeToTray") {
    minimize_to_tray_ = bool_arg();
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "setNativeTrayIconSuppressed") {
    // Pure-Dart D-Bus StatusNotifierItem owns the Linux tray icon.
    result->Success(flutter::EncodableValue(true));
    return;
  }
  if (method == "toggleVisibility") {
    const bool next_visible = !window_visible_.load();
    window_visible_.store(next_visible);
    if (!next_visible) {
      disp->OnReactor([win]() { win->SetMinimized(); });
    }
    EmitVisibilityChanged(next_visible);
    result->Success(flutter::EncodableValue(next_visible));
    return;
  }
  if (method == "isVisible") {
    result->Success(flutter::EncodableValue(window_visible_.load()));
    return;
  }
  if (method == "updateTrayState") {
    // Handled natively in Dart by LinuxSniTrayService.
    result->Success(flutter::EncodableValue(true));
    return;
  }
#endif

  result->NotImplemented();
}

}  // namespace kikite
