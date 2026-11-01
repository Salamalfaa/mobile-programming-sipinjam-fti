#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <string>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kAuthCallbackScheme[] =
    L"com.jamilalfaris.sipinjamfti";
constexpr char kAuthCallbackSchemeUtf8[] =
    "com.jamilalfaris.sipinjamfti:";
constexpr wchar_t kWindowTitle[] = L"SiPinjamFTI";
constexpr ULONG_PTR kAppLinksMessageId = WM_USER + 2;

bool SetRegistryString(HKEY root, const std::wstring& subkey,
                       const wchar_t* value_name,
                       const std::wstring& value) {
  HKEY key = nullptr;
  if (RegCreateKeyExW(root, subkey.c_str(), 0, nullptr, 0, KEY_SET_VALUE,
                      nullptr, &key, nullptr) != ERROR_SUCCESS) {
    return false;
  }
  const DWORD size =
      static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t));
  const LONG result = RegSetValueExW(
      key, value_name, 0, REG_SZ,
      reinterpret_cast<const BYTE*>(value.c_str()), size);
  RegCloseKey(key);
  return result == ERROR_SUCCESS;
}

bool RegisterAuthCallbackScheme() {
  std::vector<wchar_t> executable(32768);
  const DWORD length = GetModuleFileNameW(
      nullptr, executable.data(), static_cast<DWORD>(executable.size()));
  if (length == 0 || length >= executable.size()) return false;

  const std::wstring root =
      L"Software\\Classes\\" + std::wstring(kAuthCallbackScheme);
  const std::wstring command_key = root + L"\\shell\\open\\command";
  const std::wstring command =
      L"\"" + std::wstring(executable.data(), length) + L"\" \"%1\"";
  return SetRegistryString(HKEY_CURRENT_USER, root, nullptr,
                           L"URL:SiPinjamFTI") &&
         SetRegistryString(HKEY_CURRENT_USER, root, L"URL Protocol", L"") &&
         SetRegistryString(HKEY_CURRENT_USER, command_key, nullptr, command);
}

bool ForwardAuthCallbackToRunningApp(
    const std::vector<std::string>& arguments) {
  if (arguments.size() != 1 ||
      arguments[0].rfind(kAuthCallbackSchemeUtf8, 0) != 0) {
    return false;
  }

  HWND existing_window = FindWindowW(nullptr, kWindowTitle);
  if (existing_window == nullptr) return false;

  COPYDATASTRUCT data = {};
  data.dwData = kAppLinksMessageId;
  data.cbData = static_cast<DWORD>(arguments[0].size());
  data.lpData = const_cast<char*>(arguments[0].data());
  DWORD_PTR result = 0;
  const bool forwarded =
      SendMessageTimeoutW(existing_window, WM_COPYDATA, 0,
                          reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG,
                          5000, &result) != 0 &&
      result != 0;
  if (forwarded) {
    ShowWindow(existing_window, SW_RESTORE);
    SetForegroundWindow(existing_window);
  }
  return forwarded;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  if (!RegisterAuthCallbackScheme()) {
    ::MessageBoxW(
        nullptr,
        L"Callback login SiPinjam FTI tidak dapat didaftarkan. Login Google "
        L"dan tautan reset kata sandi mungkin tidak dapat membuka aplikasi.",
        kWindowTitle, MB_OK | MB_ICONWARNING);
  }

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
  if (ForwardAuthCallbackToRunningApp(command_line_arguments)) {
    ::CoUninitialize();
    return EXIT_SUCCESS;
  }

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
