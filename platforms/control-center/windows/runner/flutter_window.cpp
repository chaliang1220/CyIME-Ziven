#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <optional>
#include "dictation.h"
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {
Dictation voice;
constexpr int kVoiceKey = 0x4712;
constexpr wchar_t kTrayTooltip[] = L"ZIME Hub";
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  RemoveTrayIcon();
  if (hotkey_registered_) {
    UnregisterHotKey(GetHandle(), kHotkeyId);
    hotkey_registered_ = false;
  }
}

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
  SetQuitOnClose(false);
  SetupDesktopShell();
  SetupMethodChannel();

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
  voice.Close();
  UnregisterHotKey(GetHandle(), kVoiceKey);
  RemoveTrayIcon();
  if (hotkey_registered_) {
    UnregisterHotKey(GetHandle(), kHotkeyId);
    hotkey_registered_ = false;
  }
  desktop_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::SetupDesktopShell() {
  AddTrayIcon();
  hotkey_registered_ =
      RegisterHotKey(GetHandle(), kHotkeyId,
                     MOD_CONTROL | MOD_ALT | MOD_SHIFT, 'Z') != 0;
}

void FlutterWindow::SetupMethodChannel() {
  desktop_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.ziven.zime/desktop_shell",
          &flutter::StandardMethodCodec::GetInstance());
  desktop_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const std::string& method = call.method_name();
        if (method == "voiceShortcut") {
          UnregisterHotKey(GetHandle(), kVoiceKey);
          const auto enabled = std::get_if<bool>(call.arguments());
          const bool ok = enabled && *enabled &&
              RegisterHotKey(GetHandle(), kVoiceKey,
                             MOD_CONTROL | MOD_ALT | MOD_SHIFT | MOD_NOREPEAT, 'V');
          result->Success(flutter::EncodableValue(ok));
        } else if (method == "voiceFinished") {
          voice.target = nullptr;
          result->Success();
        } else if (method == "micStart") {
          result->Success(flutter::EncodableValue(IsWindowVisible(GetHandle()) && !IsIconic(GetHandle()) && voice.Start()));
        } else if (method == "micRead" || method == "micStop") {
          std::vector<uint8_t> pcm;
          if (voice.Read(method == "micStop", pcm))
            result->Success(flutter::EncodableValue(pcm));
          else
            result->Error("mic", "Recording stopped");
        } else if (method == "insertVoice") {
          auto text = std::get_if<std::string>(call.arguments());
          result->Success(flutter::EncodableValue(text && voice.Insert(*text)));
        } else if (method == "showWindow") {
          ShowFromTray();
          result->Success();
        } else if (method == "hideWindow") {
          HideToTray();
          result->Success();
        } else if (method == "quit") {
          Quit();
          result->Success();
        } else if (method == "getCapabilities") {
          flutter::EncodableMap capabilities = {
              {flutter::EncodableValue("tray"),
               flutter::EncodableValue(tray_added_)},
              {flutter::EncodableValue("hotkey"),
               flutter::EncodableValue(hotkey_registered_)},
          };
          result->Success(flutter::EncodableValue(capabilities));
        } else {
          result->NotImplemented();
        }
      });
}

void FlutterWindow::AddTrayIcon() {
  if (tray_added_) return;
  NOTIFYICONDATAW data{};
  data.cbSize = sizeof(data);
  data.hWnd = GetHandle();
  data.uID = kTrayIconId;
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  data.uCallbackMessage = kTrayCallbackMessage;
  data.hIcon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(101));
  lstrcpynW(data.szTip, kTrayTooltip, 128);
  tray_added_ = Shell_NotifyIconW(NIM_ADD, &data) != FALSE;
}

void FlutterWindow::RemoveTrayIcon() {
  if (!tray_added_) return;
  NOTIFYICONDATAW data{};
  data.cbSize = sizeof(data);
  data.hWnd = GetHandle();
  data.uID = kTrayIconId;
  Shell_NotifyIconW(NIM_DELETE, &data);
  tray_added_ = false;
}

void FlutterWindow::ShowTrayMenu() {
  HMENU menu = CreatePopupMenu();
  if (!menu) return;
  AppendMenuW(menu, MF_STRING, 1, L"打开 ZIME Hub");
  AppendMenuW(menu, MF_STRING, 2, L"隐藏窗口");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, 3, L"退出 ZIME Hub");
  POINT cursor{};
  GetCursorPos(&cursor);
  SetForegroundWindow(GetHandle());
  UINT command = TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON, cursor.x,
      cursor.y, 0, GetHandle(), nullptr);
  DestroyMenu(menu);
  PostMessage(GetHandle(), WM_NULL, 0, 0);
  if (command == 1) {
    ShowFromTray();
  } else if (command == 2) {
    HideToTray();
  } else if (command == 3) {
    Quit();
  }
}

void FlutterWindow::ShowFromTray() {
  if (!GetHandle()) return;
  ShowWindow(GetHandle(), SW_SHOWNORMAL);
  ShowWindow(GetHandle(), SW_RESTORE);
  SetForegroundWindow(GetHandle());
}

void FlutterWindow::HideToTray() {
  if (!GetHandle()) return;
  voice.Close();
  ShowWindow(GetHandle(), SW_HIDE);
}

void FlutterWindow::Quit() {
  quitting_ = true;
  RemoveTrayIcon();
  SetQuitOnClose(true);
  if (GetHandle()) {
    DestroyWindow(GetHandle());
  }
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_SIZE && wparam == SIZE_MINIMIZED) voice.Close();
  if (message == WM_CLOSE && !quitting_ && tray_added_) {
    HideToTray();
    return 0;
  }
  if (message == kTrayCallbackMessage) {
    const UINT event = LOWORD(lparam);
    if (event == WM_LBUTTONUP || event == WM_LBUTTONDBLCLK) {
      ShowFromTray();
    } else if (event == WM_RBUTTONUP || event == WM_CONTEXTMENU) {
      ShowTrayMenu();
    }
    return 0;
  }
  if (message == WM_HOTKEY && static_cast<int>(wparam) == kVoiceKey && desktop_channel_) {
    HWND previous = GetForegroundWindow();
    if (!voice.target && previous != hwnd) voice.target = previous;
    ShowFromTray();
    desktop_channel_->InvokeMethod("voice", std::make_unique<flutter::EncodableValue>(previous != hwnd));
    return 0;
  }
  if (message == WM_HOTKEY && static_cast<int>(wparam) == kHotkeyId) {
    ShowFromTray();
    return 0;
  }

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
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
