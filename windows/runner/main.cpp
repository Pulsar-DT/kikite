#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <roapi.h>
#include <windows.h>

#include <string>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kSingleInstanceMutexName[] =
    L"Local\\KikiteSingleInstanceMutex";
constexpr wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";
constexpr wchar_t kWindowTitle[] = L"Kikite";

void ForwardDeepLinkToExistingInstance(
    const std::vector<std::string>& arguments) {
  HWND existing = ::FindWindowW(kWindowClassName, kWindowTitle);
  if (existing == nullptr) {
    return;
  }
  if (::IsIconic(existing)) {
    ::ShowWindow(existing, SW_RESTORE);
  }
  if (!::IsWindowVisible(existing)) {
    ::ShowWindow(existing, SW_SHOW);
  }
  ::SetForegroundWindow(existing);

  for (const std::string& arg : arguments) {
    if (arg.find("://") != std::string::npos) {
      COPYDATASTRUCT cds{};
      cds.dwData = kDeepLinkCopyDataId;
      cds.cbData = static_cast<DWORD>(arg.size());
      cds.lpData = const_cast<char*>(arg.data());
      ::SendMessageW(existing, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&cds));
      break;
    }
  }
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  std::vector<std::string> command_line_arguments = GetCommandLineArguments();

  HANDLE single_instance_mutex =
      ::CreateMutexW(nullptr, TRUE, kSingleInstanceMutexName);
  if (single_instance_mutex != nullptr &&
      ::GetLastError() == ERROR_ALREADY_EXISTS) {
    ForwardDeepLinkToExistingInstance(command_line_arguments);
    ::CloseHandle(single_instance_mutex);
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Register with Windows Restart Manager so silent updates can cleanly
  // relaunch the app after closing it.
  ::RegisterApplicationRestart(nullptr, 0);

  // Initialize COM and WinRT (STA) so WinRT SMTC and Flutter plugins are
  // available on the UI thread.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  const HRESULT ro_init_hr = ::RoInitialize(RO_INIT_SINGLETHREADED);

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(kWindowTitle, origin, size)) {
    if (single_instance_mutex != nullptr) {
      ::ReleaseMutex(single_instance_mutex);
      ::CloseHandle(single_instance_mutex);
    }
    if (SUCCEEDED(ro_init_hr)) {
      ::RoUninitialize();
    }
    ::CoUninitialize();
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (SUCCEEDED(ro_init_hr)) {
    ::RoUninitialize();
  }
  ::CoUninitialize();
  if (single_instance_mutex != nullptr) {
    ::ReleaseMutex(single_instance_mutex);
    ::CloseHandle(single_instance_mutex);
  }
  return EXIT_SUCCESS;
}
