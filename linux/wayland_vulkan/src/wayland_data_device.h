// Native Wayland wl_data_device_manager implementation for Kikite:
// - Clipboard (text/plain;charset=utf-8 and text/plain)
// - Drag-and-Drop (text/uri-list -> desktop_drop MethodChannel)
// Zero GTK, zero GLib, zero external binaries.

#pragma once

#include <wayland-client.h>

#include <atomic>
#include <cstdint>
#include <functional>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>

namespace kikite {

enum class DndEventKind {
  kEnter,
  kMotion,
  kLeave,
  kDrop,
};

struct DndEvent {
  DndEventKind kind;
  double x{};
  double y{};
  std::string uri_list;
};

using DndCallback = std::function<void(const DndEvent&)>;
using ReactorRunner = std::function<void(std::function<void()>)>;

class WaylandDataDevice {
 public:
  explicit WaylandDataDevice(wl_display* display);
  ~WaylandDataDevice();

  WaylandDataDevice(const WaylandDataDevice&) = delete;
  WaylandDataDevice& operator=(const WaylandDataDevice&) = delete;

  // Registers a callback that dispatches work onto the Wayland reactor thread
  // for `display`, so cross-thread GetClipboardText() calls never touch
  // wl_data_offer* or wl_display* off-reactor.
  static void RegisterReactorRunner(wl_display* display, ReactorRunner runner);
  static void UnregisterReactorRunner(wl_display* display);

  // Called from Display::HandleGlobal when wl_data_device_manager appears.
  bool TryBindGlobal(wl_registry* registry,
                     uint32_t name,
                     const char* interface,
                     uint32_t version);

  // Called when a wl_seat is bound (or retroactively once manager binds).
  void AddSeat(wl_seat* seat);
  void RemoveSeat(wl_seat* seat);

  // Clipboard API (thread-safe; may be called from Flutter platform thread).
  [[nodiscard]] bool HasClipboardText() const;
  [[nodiscard]] std::string GetClipboardText() const;
  // Must be called on the Wayland reactor thread.
  void SetClipboardTextOnReactor(std::string text,
                                 wl_seat* seat,
                                 uint32_t serial);

  // Register Drag-and-Drop listener (invoked on the Wayland reactor thread).
  void SetDndCallback(DndCallback cb);

 private:
  struct ControlBlock {
    std::mutex mutex;
    bool alive{true};
  };

  struct OfferState {
    WaylandDataDevice* owner{};
    wl_data_offer* offer{};
    std::vector<std::string> mime_types;
    bool has_text_utf8{false};
    bool has_utf8_string{false};
    bool has_text_plain{false};
    bool has_uri_list{false};
  };

  struct SeatDevice {
    WaylandDataDevice* owner{};
    wl_seat* seat{};
    wl_data_device* device{};
  };

  struct SelectionSource {
    WaylandDataDevice* owner{};
    wl_data_source* source{};
    std::string text;
  };

  void CreateDeviceForSeat(wl_seat* seat);
  void DestroyOffer(wl_data_offer* offer);
  void NoteReactorThread() const;
  void NoteReactorThreadLocked() const;
  bool IsOnReactorThread() const;
  int CreateOfferPipeOnReactor(wl_data_offer* offer, const char* mime) const;
  int CreateSelectionPipeOnReactorLocked() const;
  static const char* SelectClipboardMime(const OfferState& state);
  static std::string ReadFromPipeFd(int read_fd);

  // wl_data_offer callbacks
  static void OnOfferMimeType(void* data,
                              wl_data_offer* offer,
                              const char* mime_type);
  static void OnOfferSourceActions(void* data,
                                   wl_data_offer* offer,
                                   uint32_t source_actions);
  static void OnOfferAction(void* data,
                            wl_data_offer* offer,
                            uint32_t dnd_action);

  // wl_data_device callbacks
  static void OnDataOffer(void* data,
                          wl_data_device* device,
                          wl_data_offer* offer);
  static void OnDndEnter(void* data,
                         wl_data_device* device,
                         uint32_t serial,
                         wl_surface* surface,
                         wl_fixed_t x,
                         wl_fixed_t y,
                         wl_data_offer* offer);
  static void OnDndLeave(void* data, wl_data_device* device);
  static void OnDndMotion(void* data,
                          wl_data_device* device,
                          uint32_t time,
                          wl_fixed_t x,
                          wl_fixed_t y);
  static void OnDndDrop(void* data, wl_data_device* device);
  static void OnSelection(void* data,
                          wl_data_device* device,
                          wl_data_offer* offer);

  // wl_data_source callbacks
  static void OnSourceTarget(void* data,
                             wl_data_source* source,
                             const char* mime_type);
  static void OnSourceSend(void* data,
                           wl_data_source* source,
                           const char* mime_type,
                           int32_t fd);
  static void OnSourceCancelled(void* data, wl_data_source* source);

  static const wl_data_offer_listener kOfferListener;
  static const wl_data_device_listener kDeviceListener;
  static const wl_data_source_listener kSourceListener;

  wl_display* display_{};
  wl_data_device_manager* manager_{};
  uint32_t manager_version_{0};

  std::vector<wl_seat*> pending_seats_;
  std::vector<std::unique_ptr<SeatDevice>> devices_;

  std::shared_ptr<ControlBlock> control_;
  mutable std::atomic<bool> has_reactor_thread_{false};
  mutable std::thread::id reactor_thread_id_{};
  std::unordered_map<wl_data_offer*, std::unique_ptr<OfferState>> offers_;
  wl_data_offer* selection_offer_{};
  std::unique_ptr<SelectionSource> owned_selection_;

  // Active DnD state (reactor thread).
  wl_data_offer* dnd_offer_{};
  bool dnd_active_{false};
  double dnd_x_{0.0};
  double dnd_y_{0.0};
  DndCallback dnd_callback_;
};

}  // namespace kikite
