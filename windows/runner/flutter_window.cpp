#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <optional>
#include <string>
#include <unordered_map>
#include <variant>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {
std::unordered_map<HWND, bool> g_last_maximized_state;

inline constexpr UINT kTrayCallbackMessage = WM_APP + 0x44;
constexpr UINT kTrayIconId = 1001;
constexpr UINT kTrayCmdNowPlaying = 2000;
constexpr UINT kTrayCmdShowHide = 2001;
constexpr UINT kTrayCmdPlayPause = 2002;
constexpr UINT kTrayCmdNext = 2003;
constexpr UINT kTrayCmdQuit = 2004;
constexpr UINT kTrayCmdPrevious = 2005;
constexpr UINT kTrayCmdToggleFavorite = 2006;

std::wstring Utf8ToWideTray(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  const int required = MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (required <= 0) return std::wstring();
  std::wstring wide(static_cast<size_t>(required), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      wide.data(), required);
  return wide;
}

bool GetBoolCallArg(const flutter::MethodCall<flutter::EncodableValue>& call) {
  if (call.arguments() != nullptr) {
    if (const auto* val = std::get_if<bool>(call.arguments())) {
      return *val;
    }
  }
  return false;
}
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
          SetFrameless(GetBoolCallArg(call));
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setTransparent") {
          SetTransparent(GetBoolCallArg(call));
          result->Success(flutter::EncodableValue(true));
        } else if (method == "startDrag") {
          result->Success(flutter::EncodableValue(true));
          ReleaseCapture();
          POINT cursor_pos{};
          GetCursorPos(&cursor_pos);
          PostMessage(hwnd, WM_NCLBUTTONDOWN, HTCAPTION,
                      MAKELPARAM(cursor_pos.x, cursor_pos.y));
        } else if (method == "raise") {
          if (!IsWindowVisible(hwnd)) {
            ShowWindow(hwnd, SW_SHOW);
          }
          if (IsIconic(hwnd)) {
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
          bool fullscreen = GetBoolCallArg(call);
          SetFullscreen(fullscreen);
          result->Success(flutter::EncodableValue(fullscreen));
        } else if (method == "isFullscreen") {
          result->Success(flutter::EncodableValue(IsFullscreen()));
        } else if (method == "setAlwaysOnTop") {
          bool enabled = GetBoolCallArg(call);
          always_on_top_ = enabled;
          SetWindowPos(hwnd, enabled ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0,
                       0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setMiniPlayerMode") {
          bool enabled = GetBoolCallArg(call);
          if (enabled && !mini_player_mode_) {
            saved_mini_placement_.length = sizeof(WINDOWPLACEMENT);
            has_saved_mini_bounds_ =
                GetWindowPlacement(hwnd, &saved_mini_placement_) != FALSE;
            saved_always_on_top_ = always_on_top_;
            if (IsZoomed(hwnd)) {
              ShowWindow(hwnd, SW_RESTORE);
            }
            const UINT dpi = GetDpiForWindow(hwnd);
            const int eff_dpi = dpi != 0 ? static_cast<int>(dpi) : 96;
            const int width = MulDiv(340, eff_dpi, 96);
            const int height = MulDiv(480, eff_dpi, 96);
            always_on_top_ = true;
            mini_player_mode_ = true;
            SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, width, height,
                         SWP_NOMOVE | SWP_NOACTIVATE);
          } else if (!enabled && mini_player_mode_) {
            mini_player_mode_ = false;
            always_on_top_ = saved_always_on_top_;
            if (has_saved_mini_bounds_) {
              SetWindowPlacement(hwnd, &saved_mini_placement_);
              has_saved_mini_bounds_ = false;
            }
            SetWindowPos(hwnd,
                         always_on_top_ ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0,
                         0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
          }
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setMinimizeToTray") {
          bool enabled = GetBoolCallArg(call);
          minimize_to_tray_ = enabled;
          if (enabled) {
            CreateTrayIcon();
          } else {
            DestroyTrayIcon();
            if (!IsWindowVisible(hwnd)) {
              ShowWindow(hwnd, SW_SHOW);
              SetForegroundWindow(hwnd);
            }
          }
          result->Success(flutter::EncodableValue(true));
        } else if (method == "setNativeTrayIconSuppressed") {
          result->Success(flutter::EncodableValue(true));
        } else if (method == "toggleVisibility") {
          const bool visible = ToggleWindowVisibility();
          result->Success(flutter::EncodableValue(visible));
        } else if (method == "isVisible") {
          const bool visible = IsWindowVisible(hwnd) && !IsIconic(hwnd);
          result->Success(flutter::EncodableValue(visible));
        } else if (method == "updateTrayState") {
          if (call.arguments() != nullptr) {
            if (const auto* map =
                    std::get_if<flutter::EncodableMap>(call.arguments())) {
              auto np_it = map->find(flutter::EncodableValue("nowPlaying"));
              if (np_it != map->end()) {
                if (const auto* s = std::get_if<std::string>(&np_it->second)) {
                  std::wstring wide = Utf8ToWideTray(*s);
                  tray_now_playing_ =
                      wide.empty() ? L"Not Playing" : std::move(wide);
                }
              }
              auto has_it = map->find(flutter::EncodableValue("hasTrack"));
              if (has_it != map->end()) {
                if (const auto* b = std::get_if<bool>(&has_it->second)) {
                  tray_has_track_ = *b;
                }
              }
              auto play_it = map->find(flutter::EncodableValue("playing"));
              if (play_it != map->end()) {
                if (const auto* b = std::get_if<bool>(&play_it->second)) {
                  tray_playing_ = *b;
                }
              }
              auto star_it = map->find(flutter::EncodableValue("isStarred"));
              if (star_it != map->end()) {
                if (const auto* b = std::get_if<bool>(&star_it->second)) {
                  tray_is_starred_ = *b;
                }
              }
              UpdateTrayTooltip();
            }
          }
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });

  if (HWND hwnd = GetHandle(); hwnd != nullptr) {
    g_last_maximized_state[hwnd] = IsZoomed(hwnd) != FALSE;
    ::ChangeWindowMessageFilterEx(hwnd, WM_COPYDATA, MSGFLT_ALLOW, nullptr);
  }
  taskbar_created_msg_ = RegisterWindowMessageW(L"TaskbarCreated");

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
  DestroyTrayIcon();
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
    case kMediaControlSeekMessage:
      if (media_controls_) {
        media_controls_->HandlePostedSeek();
      }
      return 0;
    case kMediaControlArtworkMessage:
      if (media_controls_) {
        media_controls_->HandlePostedArtwork(wparam);
      }
      return 0;
    case kMediaControlShuffleMessage:
      if (media_controls_) {
        media_controls_->HandlePostedShuffle();
      }
      return 0;
    case kMediaControlRepeatMessage:
      if (media_controls_) {
        media_controls_->HandlePostedRepeat();
      }
      return 0;
    case WM_CLOSE:
      if (minimize_to_tray_ && !quitting_) {
        ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;
    case kTrayCallbackMessage: {
      const UINT tray_event = LOWORD(lparam);
      if (tray_event == WM_LBUTTONUP || tray_event == WM_LBUTTONDBLCLK) {
        ToggleWindowVisibility();
      } else if (tray_event == WM_RBUTTONUP || tray_event == WM_CONTEXTMENU) {
        POINT pt{};
        GetCursorPos(&pt);
        HMENU menu = CreatePopupMenu();
        if (menu != nullptr) {
          const bool visible = IsWindowVisible(hwnd) && !IsIconic(hwnd);
          const UINT track_flags =
              tray_has_track_ ? MF_STRING : (MF_STRING | MF_GRAYED);
          const wchar_t* play_label =
              tray_has_track_ ? (tray_playing_ ? L"Pause" : L"Play")
                              : L"Play / Pause";
          const wchar_t* fav_label = tray_is_starred_
                                         ? L"Remove from Favorites"
                                         : L"Add to Favorites";

          AppendMenuW(menu, MF_STRING | MF_GRAYED, kTrayCmdNowPlaying,
                      tray_now_playing_.c_str());
          AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
          AppendMenuW(menu, track_flags, kTrayCmdPlayPause, play_label);
          AppendMenuW(menu, track_flags, kTrayCmdPrevious, L"Previous Track");
          AppendMenuW(menu, track_flags, kTrayCmdNext, L"Next Track");
          AppendMenuW(menu, track_flags, kTrayCmdToggleFavorite, fav_label);
          AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
          AppendMenuW(menu, MF_STRING, kTrayCmdShowHide,
                      visible ? L"Hide Kikite" : L"Show Kikite");
          AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
          AppendMenuW(menu, MF_STRING, kTrayCmdQuit, L"Quit");

          SetForegroundWindow(hwnd);
          const UINT cmd = TrackPopupMenu(
              menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY, pt.x, pt.y,
              0, hwnd, nullptr);
          PostMessage(hwnd, WM_NULL, 0, 0);
          DestroyMenu(menu);

          switch (cmd) {
            case kTrayCmdShowHide:
              ToggleWindowVisibility();
              break;
            case kTrayCmdPlayPause:
              if (window_channel_) {
                window_channel_->InvokeMethod(
                    "onTrayCommand",
                    std::make_unique<flutter::EncodableValue>("playPause"));
              }
              break;
            case kTrayCmdPrevious:
              if (window_channel_) {
                window_channel_->InvokeMethod(
                    "onTrayCommand",
                    std::make_unique<flutter::EncodableValue>("previous"));
              }
              break;
            case kTrayCmdNext:
              if (window_channel_) {
                window_channel_->InvokeMethod(
                    "onTrayCommand",
                    std::make_unique<flutter::EncodableValue>("next"));
              }
              break;
            case kTrayCmdToggleFavorite:
              if (window_channel_) {
                window_channel_->InvokeMethod(
                    "onTrayCommand",
                    std::make_unique<flutter::EncodableValue>(
                        "toggleFavorite"));
              }
              break;
            case kTrayCmdQuit:
              quitting_ = true;
              DestroyTrayIcon();
              if (window_channel_) {
                window_channel_->InvokeMethod(
                    "onTrayCommand",
                    std::make_unique<flutter::EncodableValue>("quit"));
              } else {
                DestroyWindow(hwnd);
              }
              break;
            default:
              break;
          }
        }
      }
      return 0;
    }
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

  if (taskbar_created_msg_ != 0 && message == taskbar_created_msg_ &&
      minimize_to_tray_) {
    tray_icon_created_ = false;
    CreateTrayIcon();
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

void FlutterWindow::CreateTrayIcon() {
  if (tray_icon_created_) return;
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) return;

  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  nid.uCallbackMessage = kTrayCallbackMessage;
  nid.hIcon = LoadIcon(GetModuleHandle(nullptr), MAKEINTRESOURCE(IDI_APP_ICON));
  const wchar_t* tip =
      tray_has_track_ ? tray_now_playing_.c_str() : L"Kikite";
  wcsncpy_s(nid.szTip, tip, _TRUNCATE);
  if (Shell_NotifyIconW(NIM_ADD, &nid)) {
    tray_icon_created_ = true;
  }
}

void FlutterWindow::UpdateTrayTooltip() {
  if (!tray_icon_created_) return;
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) return;
  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_TIP;
  const wchar_t* tip =
      tray_has_track_ ? tray_now_playing_.c_str() : L"Kikite";
  wcsncpy_s(nid.szTip, tip, _TRUNCATE);
  Shell_NotifyIconW(NIM_MODIFY, &nid);
}

void FlutterWindow::DestroyTrayIcon() {
  if (!tray_icon_created_) return;
  HWND hwnd = GetHandle();
  if (hwnd != nullptr) {
    NOTIFYICONDATAW nid{};
    nid.cbSize = sizeof(NOTIFYICONDATAW);
    nid.hWnd = hwnd;
    nid.uID = kTrayIconId;
    Shell_NotifyIconW(NIM_DELETE, &nid);
  }
  tray_icon_created_ = false;
}

bool FlutterWindow::ToggleWindowVisibility() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) return false;
  if (IsWindowVisible(hwnd) && !IsIconic(hwnd)) {
    ShowWindow(hwnd, SW_HIDE);
    return false;
  } else {
    ShowWindow(hwnd, IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
    SetForegroundWindow(hwnd);
    return true;
  }
}
