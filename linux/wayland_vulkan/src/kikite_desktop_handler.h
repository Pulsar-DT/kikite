// Kikite native Linux desktop integration for the Wayland + Vulkan runner.
// Provides:
// - `kikite/window` MethodChannel (CSD drag/resize, maximize/minimize/fullscreen,
//   frameless xdg-decoration toggle, mini-player bounds, close-to-tray)
// - `desktop_drop` MethodChannel (Wayland wl_data_device text/uri-list DnD)
// - `kikite/deeplink` MethodChannel + AF_UNIX single-instance forwarding
// - Zero-flag launcher argument preparation (`kikite` auto-resolves bundle &
//   Vulkan Impeller defaults)

#pragma once

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <atomic>
#include <cstdint>
#include <functional>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

class FlutterView;

namespace kikite {

// Reads persisted frameless preference (~/.config/kikite/frameless).
bool ReadFramelessPref();

// Reads persisted transparent preference (~/.config/kikite/transparent).
bool ReadTransparentPref();

// Prepares argv for ivi-homescreen when invoked directly as `kikite`.
// - Sets KIKITE_RUNNER=wayland-vulkan in environment.
// - If another Kikite instance is already listening on the single-instance
//   socket, forwards argv[1..] to it and returns true (caller should exit 0).
// - Otherwise rewrites argc/argv (backed by `storage` & `ptrs`) with defaults
//   for bundle path, wayland-vulkan backend, xdg shell, app-id, and Impeller.
bool PrepareKikiteLauncherArgs(int& argc,
                               char**& argv,
                               std::vector<std::string>& storage,
                               std::vector<char*>& ptrs);

class KikiteDesktopHandler {
 public:
  KikiteDesktopHandler(flutter::BinaryMessenger* messenger, FlutterView* view);
  ~KikiteDesktopHandler();

  KikiteDesktopHandler(const KikiteDesktopHandler&) = delete;
  KikiteDesktopHandler& operator=(const KikiteDesktopHandler&) = delete;

 private:
  struct ChannelGuard {
    std::mutex mutex;
    bool alive{true};
  };

  void PostToPlatform(std::function<void()> fn);

  void HandleWindowMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void EmitMaximizedChanged(bool maximized);
  void EmitVisibilityChanged(bool visible);
  void EmitSystemBottomInsetChanged(double bottom);
  void EmitDeepLink(const std::string& link);

  void StartSingleInstanceServer();
  void StopSingleInstanceServer();

  FlutterView* view_{};
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      window_channel_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      deeplink_channel_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      drop_channel_;

  bool is_frameless_{false};
  bool is_transparent_{false};
  bool is_always_on_top_{false};
  bool is_mini_player_{false};
  bool has_saved_mini_bounds_{false};
  bool saved_mini_maximized_{false};
  bool saved_mini_always_on_top_{false};
  int32_t saved_mini_width_{1280};
  int32_t saved_mini_height_{800};
  bool minimize_to_tray_{false};
  std::atomic<bool> window_visible_{true};

  std::shared_ptr<ChannelGuard> channel_guard_;
  int server_fd_{-1};
  int wake_fd_{-1};
  std::string socket_path_;
  std::atomic<bool> stop_server_{false};
  std::thread server_thread_;
};

}  // namespace kikite
