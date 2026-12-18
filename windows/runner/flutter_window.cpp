#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <string>
#include <unordered_map>
#include <variant>

#include "flutter/generated_plugin_registrant.h"

namespace {
std::unordered_map<HWND, bool> g_last_maximized_state;
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "kikite/window",
          &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        HWND hwnd = GetHandle();
        if (hwnd == nullptr) {
          result->Success(flutter::EncodableValue(false));
          return;
        }
        const std::string& method = call.method_name();
        if (method == "setFrameless") {
          bool frameless = false;
          if (call.arguments() != nullptr) {
            if (const auto* val = std::get_if<bool>(call.arguments())) {
              frameless = *val;
            }
          }
          SetFrameless(frameless);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setTransparent") {
          bool transparent = false;
          if (call.arguments() != nullptr) {
            if (const auto* val = std::get_if<bool>(call.arguments())) {
              transparent = *val;
            }
          }
          SetTransparent(transparent);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "startDrag") {
          result->Success(flutter::EncodableValue(true));
          ReleaseCapture();
          POINT cursor_pos{};
          GetCursorPos(&cursor_pos);
          PostMessage(hwnd, WM_NCLBUTTONDOWN, HTCAPTION,
                      MAKELPARAM(cursor_pos.x, cursor_pos.y));
        } else if (method == "raise") {
          if (IsIconic(hwnd) || !IsWindowVisible(hwnd)) {
            ShowWindow(hwnd, SW_RESTORE);
          }
          SetForegroundWindow(hwnd);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "minimize") {
          ShowWindow(hwnd, SW_MINIMIZE);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "toggleMaximize") {
          bool maximized = IsZoomed(hwnd) != FALSE;
          ShowWindow(hwnd, maximized ? SW_RESTORE : SW_MAXIMIZE);
          result->Success(flutter::EncodableValue(!maximized));
        } else if (method == "isMaximized") {
          bool maximized = IsZoomed(hwnd) != FALSE;
          result->Success(flutter::EncodableValue(maximized));
        } else if (method == "close") {
          PostMessage(hwnd, WM_CLOSE, 0, 0);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setFullscreen") {
          bool fullscreen = false;
          if (call.arguments() != nullptr) {
            if (const auto* val = std::get_if<bool>(call.arguments())) {
              fullscreen = *val;
            }
          }
          SetFullscreen(fullscreen);
          result->Success(flutter::EncodableValue(fullscreen));
        } else if (method == "isFullscreen") {
          result->Success(flutter::EncodableValue(IsFullscreen()));
        } else {
          result->NotImplemented();
        }
      });

  if (HWND hwnd = GetHandle(); hwnd != nullptr) {
    g_last_maximized_state[hwnd] = IsZoomed(hwnd) != FALSE;
    ::ChangeWindowMessageFilterEx(hwnd, WM_COPYDATA, MSGFLT_ALLOW, nullptr);
  }

  deeplink_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "kikite/deeplink",
          &flutter::StandardMethodCodec::GetInstance());
  deeplink_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "getInitialLink") {
          dart_ready_ = true;
          if (!pending_deep_links_.empty()) {
            std::string first = std::move(pending_deep_links_.front());
            pending_deep_links_.erase(pending_deep_links_.begin());
            result->Success(flutter::EncodableValue(first));
            for (const auto& extra : pending_deep_links_) {
              deeplink_channel_->InvokeMethod(
                  "onLink", std::make_unique<flutter::EncodableValue>(extra));
            }
            pending_deep_links_.clear();
          } else {
            result->Success();
          }
        } else {
          result->NotImplemented();
        }
      });

  media_controls_ = std::make_unique<WindowsMediaControls>(
      GetHandle(), flutter_controller_->engine()->messenger());

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (HWND hwnd = GetHandle(); hwnd != nullptr) {
    g_last_maximized_state.erase(hwnd);
  }
  if (media_controls_) {
    media_controls_->Dispose();
    media_controls_ = nullptr;
  }
  if (deeplink_channel_) {
    deeplink_channel_->SetMethodCallHandler(nullptr);
    deeplink_channel_ = nullptr;
  }
  dart_ready_ = false;
  pending_deep_links_.clear();
  if (window_channel_) {
    window_channel_->SetMethodCallHandler(nullptr);
    window_channel_ = nullptr;
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_SIZE: {
      if (window_channel_ && wparam != SIZE_MINIMIZED) {
        const bool maximized =
            (wparam == SIZE_MAXIMIZED) || (IsZoomed(hwnd) != FALSE);
        auto it = g_last_maximized_state.find(hwnd);
        if (it == g_last_maximized_state.end() || it->second != maximized) {
          g_last_maximized_state[hwnd] = maximized;
          window_channel_->InvokeMethod(
              "onMaximizedChanged",
              std::make_unique<flutter::EncodableValue>(maximized));
        }
      }
      break;
    }
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case kMediaControlCommandMessage:
      if (media_controls_) {
        media_controls_->HandlePostedCommand(wparam);
      }
      return 0;
    case WM_COPYDATA: {
      const auto* cds = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
      if (cds != nullptr && cds->dwData == kDeepLinkCopyDataId &&
          cds->lpData != nullptr && cds->cbData > 0 && cds->cbData <= 4096) {
        std::string link(reinterpret_cast<const char*>(cds->lpData),
                         cds->cbData);
        if (dart_ready_ && deeplink_channel_) {
          deeplink_channel_->InvokeMethod(
              "onLink", std::make_unique<flutter::EncodableValue>(link));
        } else {
          pending_deep_links_.push_back(std::move(link));
        }
        return TRUE;
      }
      break;
    }
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
