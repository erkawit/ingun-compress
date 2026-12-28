#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <shobjidl.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Where the installer registered the app, or null for a portable copy.
const wchar_t* SettingsPage() {
  const wchar_t* key = L"Software\\RegisteredApplications";
  const wchar_t* name = L"IngUn Compress";
  if (RegGetValueW(HKEY_CURRENT_USER, key, name, RRF_RT_REG_SZ, nullptr,
                   nullptr, nullptr) == ERROR_SUCCESS) {
    return L"ms-settings:defaultapps?registeredAppUser=IngUn%20Compress";
  }
  if (RegGetValueW(HKEY_LOCAL_MACHINE, key, name, RRF_RT_REG_SZ, nullptr,
                   nullptr, nullptr) == ERROR_SUCCESS) {
    return L"ms-settings:defaultapps?registeredAppMachine=IngUn%20Compress";
  }
  return nullptr;
}

// Where IngUn Explorer, the file manager beside this app, was installed. Its
// installer leaves the folder here, for one person or for the whole computer.
std::wstring ExplorerPath() {
  const wchar_t* key =
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\"
      L"{6E1E2B57-3C0C-4E0B-9C53-1A6E0F2D7A41}_is1";
  for (HKEY root : {HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE}) {
    wchar_t folder[1024];
    DWORD size = sizeof(folder);
    if (RegGetValueW(root, key, L"InstallLocation", RRF_RT_REG_SZ, nullptr,
                     folder, &size) != ERROR_SUCCESS) {
      continue;
    }
    std::wstring exe = folder;
    if (!exe.empty() && exe.back() != L'\\') exe += L'\\';
    exe += L"IngUnExplorer.exe";
    if (GetFileAttributesW(exe.c_str()) != INVALID_FILE_ATTRIBUTES) return exe;
  }
  return L"";
}

bool ShowInExplorer(HWND window, const std::string& folder) {
  const std::wstring exe = ExplorerPath();
  const int length = MultiByteToWideChar(CP_UTF8, 0, folder.c_str(), -1,
                                         nullptr, 0);
  if (exe.empty() || length == 0) return false;
  std::wstring path(length, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, folder.c_str(), -1, path.data(), length);
  path.resize(length - 1);
  // A last backslash would swallow the quote after it.
  if (!path.empty() && path.back() == L'\\') path += L'\\';
  const std::wstring quoted = L"\"" + path + L"\"";
  const auto code = reinterpret_cast<INT_PTR>(ShellExecuteW(
      window, L"open", exe.c_str(), quoted.c_str(), nullptr, SW_SHOWNORMAL));
  return code > 32;
}

// Whether this app, another one, or none opens files with this ending.
std::string Opener(const std::string& type) {
  std::string answer = "none";
  IApplicationAssociationRegistration* all = nullptr;
  if (FAILED(CoCreateInstance(CLSID_ApplicationAssociationRegistration, nullptr,
                              CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&all)))) {
    return answer;
  }
  const std::wstring ending = L"." + std::wstring(type.begin(), type.end());
  wchar_t* id = nullptr;
  if (SUCCEEDED(all->QueryCurrentDefault(ending.c_str(), AT_FILEEXTENSION,
                                         AL_EFFECTIVE, &id)) &&
      id) {
    answer = wcscmp(id, L"IngUnCompress.File") == 0 ? "us" : "other";
    CoTaskMemFree(id);
  }
  all->Release();
  return answer;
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
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "ingun/system",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "defaults" ||
        call.method_name() == "setDefaults") {
      const wchar_t* page = SettingsPage();
      const auto* types =
          std::get_if<flutter::EncodableList>(call.arguments());
      if (!page || !types) {
        return result->NotImplemented();
      }
      if (call.method_name() == "setDefaults") {
        // Windows lets only the person change this, on its own page.
        const auto code = reinterpret_cast<INT_PTR>(ShellExecuteW(
            GetHandle(), L"open", page, nullptr, nullptr, SW_SHOWNORMAL));
        return code > 32 ? result->Success() : result->Error("io");
      }
      flutter::EncodableMap answer;
      for (const auto& type : *types) {
        const auto& name = std::get<std::string>(type);
        answer[flutter::EncodableValue(name)] =
            flutter::EncodableValue(Opener(name));
      }
      return result->Success(flutter::EncodableValue(answer));
    }
    if (call.method_name() == "hasExplorer") {
      return result->Success(flutter::EncodableValue(!ExplorerPath().empty()));
    }
    const auto* folder = std::get_if<std::string>(call.arguments());
    if (call.method_name() == "showInExplorer" && folder) {
      return ShowInExplorer(GetHandle(), *folder) ? result->Success()
                                                  : result->Error("io");
    }
    const auto* theme = std::get_if<std::string>(call.arguments());
    if (call.method_name() != "theme" || !theme) {
      return result->NotImplemented();
    }
    dark_ = *theme == "system" ? std::nullopt : std::optional(*theme == "dark");
    UpdateTheme(GetHandle());
    // Windows 10 repaints the title bar only when the frame changes.
    SetWindowPos(GetHandle(), nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                     SWP_FRAMECHANGED);
    result->Success();
  });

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
  channel_ = nullptr;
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
    case WM_GETMINMAXINFO: {
      const double scale = GetDpiForWindow(hwnd) / 96.0;
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      info->ptMinTrackSize = {static_cast<LONG>(460 * scale),
                              static_cast<LONG>(520 * scale)};
      return 0;
    }
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
