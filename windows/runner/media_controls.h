#ifndef RUNNER_MEDIA_CONTROLS_H_
#define RUNNER_MEDIA_CONTROLS_H_

#include <windows.h>

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

// Custom window message used to marshal WinRT SMTC button callbacks back onto
// the Win32 UI thread before invoking Flutter's MethodChannel.
inline constexpr UINT kMediaControlCommandMessage = WM_APP + 0x41;

// Bridges Windows SystemMediaTransportControls (SMTC) to Flutter over the
// `kikite/media_controls` MethodChannel. Falls back safely to a no-op if the
// Windows SDK WinRT headers are unavailable at build time or SMTC cannot be
// initialized at runtime.
class WindowsMediaControls {
 public:
  WindowsMediaControls(HWND hwnd, flutter::BinaryMessenger* messenger);
  ~WindowsMediaControls();

  WindowsMediaControls(const WindowsMediaControls&) = delete;
  WindowsMediaControls& operator=(const WindowsMediaControls&) = delete;

  // Dispatches a posted SMTC button command on the UI thread.
  void HandlePostedCommand(WPARAM wparam);

  void Dispose();

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

#endif  // RUNNER_MEDIA_CONTROLS_H_
