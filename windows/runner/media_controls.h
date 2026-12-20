#ifndef RUNNER_MEDIA_CONTROLS_H_
#define RUNNER_MEDIA_CONTROLS_H_

#include <windows.h>

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

// Custom window messages used to marshal WinRT SMTC callbacks back onto
// the Win32 UI thread before invoking Flutter's MethodChannel.
inline constexpr UINT kMediaControlCommandMessage = WM_APP + 0x41;
inline constexpr UINT kMediaControlSeekMessage = WM_APP + 0x42;
inline constexpr UINT kMediaControlArtworkMessage = WM_APP + 0x43;
inline constexpr UINT kMediaControlShuffleMessage = WM_APP + 0x45;
inline constexpr UINT kMediaControlRepeatMessage = WM_APP + 0x46;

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

  // Dispatches a posted SMTC timeline seek request on the UI thread.
  void HandlePostedSeek();

  // Applies an asynchronously loaded album artwork thumbnail on the UI thread.
  void HandlePostedArtwork(WPARAM wparam);

  // Dispatches a posted SMTC shuffle state change on the UI thread.
  void HandlePostedShuffle();

  // Dispatches a posted SMTC auto-repeat mode change on the UI thread.
  void HandlePostedRepeat();

  void Dispose();

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

#endif  // RUNNER_MEDIA_CONTROLS_H_
