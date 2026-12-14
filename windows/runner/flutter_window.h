#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>
#include <vector>

#include "media_controls.h"
#include "win32_window.h"

// Identifier tag for WM_COPYDATA payloads carrying a forwarded deep-link URI.
inline constexpr ULONG_PTR kDeepLinkCopyDataId = 0x4B494B49;  // 'KIKI'

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native window control method channel ("kikite/window").
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      window_channel_;

  // Native deep-link forwarding method channel ("kikite/deeplink").
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      deeplink_channel_;

  // Set once Dart queries getInitialLink; buffers early WM_COPYDATA links.
  bool dart_ready_ = false;
  std::vector<std::string> pending_deep_links_;

  // Windows SMTC bridge ("kikite/media_controls").
  std::unique_ptr<WindowsMediaControls> media_controls_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
