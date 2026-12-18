#include "win32_window.h"

#include <dwmapi.h>
#include <flutter_windows.h>

#include "resource.h"

namespace {

/// Window attribute that enables dark mode window decorations.
///
/// Redefined in case the developer's machine has a Windows SDK older than
/// version 10.0.22000.0.
/// See: https://docs.microsoft.com/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute
#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif

#ifndef DWMWA_SYSTEMBACKDROP_TYPE
#define DWMWA_SYSTEMBACKDROP_TYPE 38
#endif

#ifndef DWMSBT_AUTO
#define DWMSBT_AUTO 0
#endif

#ifndef DWMSBT_TRANSIENTWINDOW
#define DWMSBT_TRANSIENTWINDOW 3
#endif

constexpr const wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";

/// Registry key for app theme preference.
///
/// A value of 0 indicates apps should use dark mode. A non-zero or missing
/// value indicates apps should use light mode.
constexpr const wchar_t kGetPreferredBrightnessRegKey[] =
  L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";
constexpr const wchar_t kGetPreferredBrightnessRegValue[] = L"AppsUseLightTheme";

// The number of Win32Window objects that currently exist.
static int g_active_window_count = 0;

using EnableNonClientDpiScaling = BOOL __stdcall(HWND hwnd);

// Scale helper to convert logical scaler values to physical using passed in
// scale factor
int Scale(int source, double scale_factor) {
  return static_cast<int>(source * scale_factor);
}

// Dynamically loads the |EnableNonClientDpiScaling| from the User32 module.
// This API is only needed for PerMonitor V1 awareness mode.
void EnableFullDpiSupportIfAvailable(HWND hwnd) {
  HMODULE user32_module = LoadLibraryA("User32.dll");
  if (!user32_module) {
    return;
  }
  auto enable_non_client_dpi_scaling =
      reinterpret_cast<EnableNonClientDpiScaling*>(
          GetProcAddress(user32_module, "EnableNonClientDpiScaling"));
  if (enable_non_client_dpi_scaling != nullptr) {
    enable_non_client_dpi_scaling(hwnd);
  }
  FreeLibrary(user32_module);
}

}  // namespace

// Manages the Win32Window's window class registration.
class WindowClassRegistrar {
 public:
  ~WindowClassRegistrar() = default;

  // Returns the singleton registrar instance.
  static WindowClassRegistrar* GetInstance() {
    if (!instance_) {
      instance_ = new WindowClassRegistrar();
    }
    return instance_;
  }

  // Returns the name of the window class, registering the class if it hasn't
  // previously been registered.
  const wchar_t* GetWindowClass();

  // Unregisters the window class. Should only be called if there are no
  // instances of the window.
  void UnregisterWindowClass();

 private:
  WindowClassRegistrar() = default;

  static WindowClassRegistrar* instance_;

  bool class_registered_ = false;
};

WindowClassRegistrar* WindowClassRegistrar::instance_ = nullptr;

const wchar_t* WindowClassRegistrar::GetWindowClass() {
  if (!class_registered_) {
    WNDCLASS window_class{};
    window_class.hCursor = LoadCursor(nullptr, IDC_ARROW);
    window_class.lpszClassName = kWindowClassName;
    window_class.style = CS_HREDRAW | CS_VREDRAW;
    window_class.cbClsExtra = 0;
    window_class.cbWndExtra = 0;
    window_class.hInstance = GetModuleHandle(nullptr);
    window_class.hIcon =
        LoadIcon(window_class.hInstance, MAKEINTRESOURCE(IDI_APP_ICON));
    window_class.hbrBackground = 0;
    window_class.lpszMenuName = nullptr;
    window_class.lpfnWndProc = Win32Window::WndProc;
    RegisterClass(&window_class);
    class_registered_ = true;
  }
  return kWindowClassName;
}

void WindowClassRegistrar::UnregisterWindowClass() {
  UnregisterClass(kWindowClassName, nullptr);
  class_registered_ = false;
}

Win32Window::Win32Window() {
  ++g_active_window_count;
}

Win32Window::~Win32Window() {
  --g_active_window_count;
  Destroy();
}

bool Win32Window::Create(const std::wstring& title,
                         const Point& origin,
                         const Size& size) {
  Destroy();

  const wchar_t* window_class =
      WindowClassRegistrar::GetInstance()->GetWindowClass();

  const POINT target_point = {static_cast<LONG>(origin.x),
                              static_cast<LONG>(origin.y)};
  HMONITOR monitor = MonitorFromPoint(target_point, MONITOR_DEFAULTTONEAREST);
  UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  double scale_factor = dpi / 96.0;

  HWND window = CreateWindow(
      window_class, title.c_str(), WS_OVERLAPPEDWINDOW,
      Scale(origin.x, scale_factor), Scale(origin.y, scale_factor),
      Scale(size.width, scale_factor), Scale(size.height, scale_factor),
      nullptr, nullptr, GetModuleHandle(nullptr), this);

  if (!window) {
    return false;
  }

  UpdateTheme(window);

  return OnCreate();
}

bool Win32Window::Show() {
  return ShowWindow(window_handle_, SW_SHOWNORMAL);
}

// static
LRESULT CALLBACK Win32Window::WndProc(HWND const window,
                                      UINT const message,
                                      WPARAM const wparam,
                                      LPARAM const lparam) noexcept {
  if (message == WM_NCCREATE) {
    auto window_struct = reinterpret_cast<CREATESTRUCT*>(lparam);
    SetWindowLongPtr(window, GWLP_USERDATA,
                     reinterpret_cast<LONG_PTR>(window_struct->lpCreateParams));

    auto that = static_cast<Win32Window*>(window_struct->lpCreateParams);
    EnableFullDpiSupportIfAvailable(window);
    that->window_handle_ = window;
  } else if (Win32Window* that = GetThisFromHandle(window)) {
    return that->MessageHandler(window, message, wparam, lparam);
  }

  return DefWindowProc(window, message, wparam, lparam);
}

LRESULT
Win32Window::MessageHandler(HWND hwnd,
                            UINT const message,
                            WPARAM const wparam,
                            LPARAM const lparam) noexcept {
  switch (message) {
    case WM_NCACTIVATE: {
      if (frameless_ && !fullscreen_) {
        // Prevent Windows from repainting the native non-client title bar /
        // border when the frameless window gains or loses focus.
        return TRUE;
      }
      break;
    }

    case WM_NCCALCSIZE: {
      if (wparam == TRUE && frameless_ && !fullscreen_) {
        if (IsZoomed(hwnd)) {
          auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
          const UINT dpi = GetDpiForWindow(hwnd);
          const UINT effective_dpi = dpi != 0 ? dpi : 96;
          const int padded =
              GetSystemMetricsForDpi(SM_CXPADDEDBORDER, effective_dpi);
          const int frame_x =
              GetSystemMetricsForDpi(SM_CXSIZEFRAME, effective_dpi) + padded;
          const int frame_y =
              GetSystemMetricsForDpi(SM_CYSIZEFRAME, effective_dpi) + padded;
          params->rgrc[0].left += frame_x;
          params->rgrc[0].top += frame_y;
          params->rgrc[0].right -= frame_x;
          params->rgrc[0].bottom -= frame_y;
        }
        return 0;
      }
      break;
    }

    case WM_NCHITTEST: {
      if (frameless_ && !fullscreen_ && !IsZoomed(hwnd)) {
        RECT rect;
        GetWindowRect(hwnd, &rect);
        const int x = static_cast<short>(LOWORD(lparam));
        const int y = static_cast<short>(HIWORD(lparam));
        const UINT dpi = GetDpiForWindow(hwnd);
        const int border =
            MulDiv(6, dpi != 0 ? static_cast<int>(dpi) : 96, 96);
        const bool left = x >= rect.left && x < rect.left + border;
        const bool right = x <= rect.right && x > rect.right - border;
        const bool top = y >= rect.top && y < rect.top + border;
        const bool bottom = y <= rect.bottom && y > rect.bottom - border;
        if (top && left) return HTTOPLEFT;
        if (top && right) return HTTOPRIGHT;
        if (bottom && left) return HTBOTTOMLEFT;
        if (bottom && right) return HTBOTTOMRIGHT;
        if (left) return HTLEFT;
        if (right) return HTRIGHT;
        if (top) return HTTOP;
        if (bottom) return HTBOTTOM;
      }
      break;
    }

    case WM_DESTROY:
      window_handle_ = nullptr;
      Destroy();
      if (quit_on_close_) {
        PostQuitMessage(0);
      }
      return 0;

    case WM_DPICHANGED: {
      auto newRectSize = reinterpret_cast<RECT*>(lparam);
      LONG newWidth = newRectSize->right - newRectSize->left;
      LONG newHeight = newRectSize->bottom - newRectSize->top;

      SetWindowPos(hwnd, nullptr, newRectSize->left, newRectSize->top, newWidth,
                   newHeight, SWP_NOZORDER | SWP_NOACTIVATE);

      return 0;
    }
    case WM_SIZE: {
      RECT rect = GetClientArea();
      if (child_content_ != nullptr) {
        // Size and position the child window.
        MoveWindow(child_content_, rect.left, rect.top, rect.right - rect.left,
                   rect.bottom - rect.top, TRUE);
      }
      return 0;
    }

    case WM_ACTIVATE:
      if (child_content_ != nullptr) {
        SetFocus(child_content_);
      }
      return 0;

    case WM_DWMCOLORIZATIONCOLORCHANGED:
      UpdateTheme(hwnd);
      return 0;
  }

  return DefWindowProc(window_handle_, message, wparam, lparam);
}

void Win32Window::Destroy() {
  if (child_content_ != nullptr && child_orig_wndproc_ != nullptr) {
    SetWindowLongPtr(child_content_, GWLP_WNDPROC,
                     reinterpret_cast<LONG_PTR>(child_orig_wndproc_));
    child_orig_wndproc_ = nullptr;
  }
  OnDestroy();

  if (window_handle_) {
    DestroyWindow(window_handle_);
    window_handle_ = nullptr;
  }
  if (g_active_window_count == 0) {
    WindowClassRegistrar::GetInstance()->UnregisterWindowClass();
  }
}

Win32Window* Win32Window::GetThisFromHandle(HWND const window) noexcept {
  return reinterpret_cast<Win32Window*>(
      GetWindowLongPtr(window, GWLP_USERDATA));
}

// static
LRESULT CALLBACK Win32Window::ChildWndProc(HWND const window,
                                           UINT const message,
                                           WPARAM const wparam,
                                           LPARAM const lparam) noexcept {
  HWND parent = GetParent(window);
  Win32Window* that = parent != nullptr ? GetThisFromHandle(parent) : nullptr;
  if (message == WM_NCHITTEST && that != nullptr && that->frameless_ &&
      !that->fullscreen_ && !IsZoomed(parent)) {
    RECT rect;
    GetWindowRect(parent, &rect);
    const int x = static_cast<short>(LOWORD(lparam));
    const int y = static_cast<short>(HIWORD(lparam));
    const UINT dpi = GetDpiForWindow(parent);
    const int border =
        MulDiv(6, dpi != 0 ? static_cast<int>(dpi) : 96, 96);
    if (x < rect.left + border || x > rect.right - border ||
        y < rect.top + border || y > rect.bottom - border) {
      return HTTRANSPARENT;
    }
  }
  if (that != nullptr && that->child_orig_wndproc_ != nullptr) {
    return CallWindowProc(that->child_orig_wndproc_, window, message, wparam,
                          lparam);
  }
  return DefWindowProc(window, message, wparam, lparam);
}

void Win32Window::SetChildContent(HWND content) {
  if (child_content_ != nullptr && child_orig_wndproc_ != nullptr) {
    SetWindowLongPtr(child_content_, GWLP_WNDPROC,
                     reinterpret_cast<LONG_PTR>(child_orig_wndproc_));
    child_orig_wndproc_ = nullptr;
  }
  child_content_ = content;
  SetParent(content, window_handle_);
  if (content != nullptr) {
    child_orig_wndproc_ = reinterpret_cast<WNDPROC>(SetWindowLongPtr(
        content, GWLP_WNDPROC,
        reinterpret_cast<LONG_PTR>(Win32Window::ChildWndProc)));
  }
  RECT frame = GetClientArea();

  MoveWindow(content, frame.left, frame.top, frame.right - frame.left,
             frame.bottom - frame.top, true);

  SetFocus(child_content_);
}

RECT Win32Window::GetClientArea() {
  RECT frame;
  GetClientRect(window_handle_, &frame);
  return frame;
}

HWND Win32Window::GetHandle() {
  return window_handle_;
}

void Win32Window::SetQuitOnClose(bool quit_on_close) {
  quit_on_close_ = quit_on_close;
}

void Win32Window::SetFrameless(bool frameless) {
  if (frameless_ == frameless) {
    return;
  }
  frameless_ = frameless;
  if (window_handle_ != nullptr && !fullscreen_) {
    // Keep a 1px bottom DWM frame margin when frameless so Windows 11 keeps
    // drop shadow without rendering the OS title bar, and preserve rounded
    // corners explicitly via DWMWA_WINDOW_CORNER_PREFERENCE (33).
    // When transparent, keep full-client glass (-1) so DWM compositing stays active.
    MARGINS margins = transparent_
                          ? MARGINS{-1, -1, -1, -1}
                          : (frameless ? MARGINS{0, 0, 0, 1}
                                       : MARGINS{0, 0, 0, 0});
    DwmExtendFrameIntoClientArea(window_handle_, &margins);
    const DWORD corner_pref = 2;  // DWMWCP_ROUND
    DwmSetWindowAttribute(window_handle_, 33, &corner_pref,
                          sizeof(corner_pref));
    SetWindowPos(window_handle_, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_FRAMECHANGED |
                     SWP_DRAWFRAME);
    RECT rect = GetClientArea();
    if (child_content_ != nullptr) {
      MoveWindow(child_content_, rect.left, rect.top, rect.right - rect.left,
                 rect.bottom - rect.top, TRUE);
    }
    RedrawWindow(window_handle_, nullptr, nullptr,
                 RDW_FRAME | RDW_INVALIDATE | RDW_UPDATENOW | RDW_ALLCHILDREN);
  }
}

bool Win32Window::IsFrameless() const {
  return frameless_;
}

void Win32Window::SetTransparent(bool transparent) {
  if (transparent_ == transparent) {
    return;
  }
  transparent_ = transparent;
  if (window_handle_ != nullptr && !fullscreen_) {
    MARGINS margins = transparent_
                          ? MARGINS{-1, -1, -1, -1}
                          : (frameless_ ? MARGINS{0, 0, 0, 1}
                                        : MARGINS{0, 0, 0, 0});
    DwmExtendFrameIntoClientArea(window_handle_, &margins);
    const DWORD backdrop =
        transparent_ ? DWMSBT_TRANSIENTWINDOW : DWMSBT_AUTO;
    DwmSetWindowAttribute(window_handle_, DWMWA_SYSTEMBACKDROP_TYPE, &backdrop,
                          sizeof(backdrop));
    RedrawWindow(window_handle_, nullptr, nullptr,
                 RDW_FRAME | RDW_INVALIDATE | RDW_UPDATENOW | RDW_ALLCHILDREN);
  }
}

bool Win32Window::IsTransparent() const {
  return transparent_;
}

void Win32Window::SetFullscreen(bool fullscreen) {
  if (window_handle_ == nullptr || fullscreen_ == fullscreen) {
    return;
  }
  if (fullscreen) {
    saved_placement_.length = sizeof(WINDOWPLACEMENT);
    GetWindowPlacement(window_handle_, &saved_placement_);
    saved_style_ = GetWindowLong(window_handle_, GWL_STYLE);
    saved_ex_style_ = GetWindowLong(window_handle_, GWL_EXSTYLE);

    MONITORINFO mi{sizeof(MONITORINFO)};
    if (GetMonitorInfo(
            MonitorFromWindow(window_handle_, MONITOR_DEFAULTTONEAREST), &mi)) {
      fullscreen_ = true;
      MARGINS zero_margins{0, 0, 0, 0};
      DwmExtendFrameIntoClientArea(window_handle_, &zero_margins);
      SetWindowLong(window_handle_, GWL_STYLE,
                    saved_style_ & ~(WS_CAPTION | WS_THICKFRAME));
      SetWindowLong(
          window_handle_, GWL_EXSTYLE,
          saved_ex_style_ &
              ~(WS_EX_DLGMODALFRAME | WS_EX_WINDOWEDGE | WS_EX_CLIENTEDGE |
                WS_EX_STATICEDGE));
      SetWindowPos(window_handle_, HWND_TOP, mi.rcMonitor.left,
                   mi.rcMonitor.top, mi.rcMonitor.right - mi.rcMonitor.left,
                   mi.rcMonitor.bottom - mi.rcMonitor.top,
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
    }
  } else {
    fullscreen_ = false;
    SetWindowLong(window_handle_, GWL_STYLE, saved_style_);
    SetWindowLong(window_handle_, GWL_EXSTYLE, saved_ex_style_);
    MARGINS margins = transparent_
                          ? MARGINS{-1, -1, -1, -1}
                          : (frameless_ ? MARGINS{0, 0, 0, 1}
                                        : MARGINS{0, 0, 0, 0});
    DwmExtendFrameIntoClientArea(window_handle_, &margins);
    SetWindowPlacement(window_handle_, &saved_placement_);
    SetWindowPos(window_handle_, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOOWNERZORDER |
                     SWP_FRAMECHANGED);
  }
}

bool Win32Window::IsFullscreen() const {
  return fullscreen_;
}

bool Win32Window::OnCreate() {
  // No-op; provided for subclasses.
  return true;
}

void Win32Window::OnDestroy() {
  // No-op; provided for subclasses.
}

void Win32Window::UpdateTheme(HWND const window) {
  DWORD light_mode;
  DWORD light_mode_size = sizeof(light_mode);
  LSTATUS result = RegGetValue(HKEY_CURRENT_USER, kGetPreferredBrightnessRegKey,
                               kGetPreferredBrightnessRegValue,
                               RRF_RT_REG_DWORD, nullptr, &light_mode,
                               &light_mode_size);

  if (result == ERROR_SUCCESS) {
    BOOL enable_dark_mode = light_mode == 0;
    DwmSetWindowAttribute(window, DWMWA_USE_IMMERSIVE_DARK_MODE,
                          &enable_dark_mode, sizeof(enable_dark_mode));
  }
}
