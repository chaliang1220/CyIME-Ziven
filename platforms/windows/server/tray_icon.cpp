#include "tray_icon.h"

#include <shlobj.h>
#include <cstring>

#include "../common/ipc_protocol.h"
#include "../tsf/globals.h"

namespace zime {

namespace {

constexpr wchar_t kTrayClassName[] = L"ZimeServerTrayWindow";
constexpr UINT kTrayIconId = 1;
constexpr UINT kMsgTrayIcon = WM_APP + 1;
constexpr UINT kMsgUpdateStatus = WM_APP + 2;
constexpr UINT kMsgRequestExit = WM_APP + 3;
constexpr UINT kMsgUpdateCandidate = WM_APP + 4;
constexpr UINT kMsgHideCandidate = WM_APP + 5;
constexpr UINT kMsgShowToast = WM_APP + 6;
constexpr UINT kMsgOpenHub = WM_APP + 7;
constexpr UINT kMsgShowContextMenu = WM_APP + 8;

constexpr UINT_PTR kTimerConfigWatch = 101;
constexpr UINT_PTR kTimerStatsFlush = 102;

constexpr UINT kCmdToggleAscii = 2001;
constexpr UINT kCmdToggleTrad = 2002;
constexpr UINT kCmdTogglePunct = 2003;
constexpr UINT kCmdRedeploy = 2004;
constexpr UINT kCmdSync = 2005;
constexpr UINT kCmdOpenHub = 2006;
constexpr UINT kCmdOpenUserDir = 2007;
constexpr UINT kCmdOpenLog = 2008;
constexpr UINT kCmdExit = 2009;
constexpr UINT kCmdSchemaBase = 3000;

struct CandidateUpdatePayload {
  uint64_t clientHwnd = 0;
  RimeSnapshot snapshot;
  RECT caretRect = {};
  UiConfig ui;
};

struct ToastPayload {
  std::wstring badge;
  RECT caretRect = {};
  SkinPalette palette;
};

}  // namespace

TrayHost::TrayHost(HINSTANCE hInstance, EngineHost* host, bool headless)
    : hInstance_(hInstance), host_(host), headless_(headless) {}

TrayHost::~TrayHost() {
  candidateWindow_.Hide();
  modeToast_.Hide();
  RemoveTrayIcon();
  if (currentIcon_) {
    DestroyIcon(currentIcon_);
    currentIcon_ = nullptr;
  }
  if (hwnd_) {
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
}

bool TrayHost::Create() {
  clientActionMsg_ = RegisterWindowMessageW(kClientActionMessageName);

  WNDCLASSEXW wc = {};
  wc.cbSize = sizeof(wc);
  wc.lpfnWndProc = WndProc;
  wc.hInstance = hInstance_;
  wc.lpszClassName = kTrayClassName;
  RegisterClassExW(&wc);

  hwnd_ = CreateWindowExW(0, kTrayClassName, L"ZIME Server", WS_OVERLAPPED, 0, 0, 0, 0, nullptr, nullptr, hInstance_,
                          this);
  if (!hwnd_) return false;

  candidateWindow_.SetUserDir(host_->UserDir());
  candidateWindow_.SetCallbacks(
      [this](int idx) { SendClientAction(kClientActionSelectCandidate, static_cast<LPARAM>(idx)); },
      [this](bool backward) { SendClientAction(kClientActionChangePage, backward ? 1 : 0); },
      [this](int idx) { SendClientAction(kClientActionDeleteCandidate, static_cast<LPARAM>(idx)); });

  auto s = host_->GetStatusSnapshot();
  asciiMode_ = s.asciiMode;
  schemaName_ = s.schemaName.empty() ? L"ZIME" : Utf8ToWide(s.schemaName);

  if (!headless_) {
    InstallTrayIcon();
  }
  SetTimer(hwnd_, kTimerConfigWatch, 2000, nullptr);
  SetTimer(hwnd_, kTimerStatsFlush, 15000, nullptr);
  return true;
}

void TrayHost::SendClientAction(WPARAM action, LPARAM arg) {
  if (!clientActionMsg_ || !activeClientHwnd_) return;
  HWND target = reinterpret_cast<HWND>(static_cast<uintptr_t>(activeClientHwnd_));
  if (IsWindow(target)) {
    PostMessageW(target, clientActionMsg_, action, arg);
  }
}

void TrayHost::RunMessageLoop() {
  MSG msg;
  while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
    TranslateMessage(&msg);
    DispatchMessageW(&msg);
  }
}

void TrayHost::RequestExit() {
  if (hwnd_) {
    PostMessageW(hwnd_, kMsgRequestExit, 0, 0);
  }
}

void TrayHost::PostStatusUpdate(bool asciiMode, const std::wstring& schemaName) {
  if (!hwnd_ || headless_) return;
  auto* copy = new std::wstring(schemaName);
  if (!PostMessageW(hwnd_, kMsgUpdateStatus, asciiMode ? 1 : 0, reinterpret_cast<LPARAM>(copy))) {
    delete copy;
  }
}

void TrayHost::PostUpdateCandidate(uint64_t clientHwnd, const RimeSnapshot& snap, const RECT& caretRect,
                                   const UiConfig& ui) {
  if (!hwnd_ || headless_) return;
  auto* p = new CandidateUpdatePayload{clientHwnd, snap, caretRect, ui};
  if (!PostMessageW(hwnd_, kMsgUpdateCandidate, 0, reinterpret_cast<LPARAM>(p))) {
    delete p;
  }
}

void TrayHost::PostHideCandidate() {
  if (!hwnd_ || headless_) return;
  PostMessageW(hwnd_, kMsgHideCandidate, 0, 0);
}

void TrayHost::PostShowToast(const std::wstring& badge, const RECT& caretRect, const SkinPalette& pal) {
  if (!hwnd_ || headless_) return;
  auto* p = new ToastPayload{badge, caretRect, pal};
  if (!PostMessageW(hwnd_, kMsgShowToast, 0, reinterpret_cast<LPARAM>(p))) {
    delete p;
  }
}

void TrayHost::PostOpenHub() {
  if (!hwnd_ || headless_) return;
  PostMessageW(hwnd_, kMsgOpenHub, 0, 0);
}

void TrayHost::PostShowContextMenu(int x, int y) {
  if (!hwnd_ || headless_) return;
  PostMessageW(hwnd_, kMsgShowContextMenu, static_cast<WPARAM>(x), static_cast<LPARAM>(y));
}

HICON TrayHost::CreateModeIcon(bool asciiMode) {
  if (!asciiMode && hInstance_) {
    HICON resIcon = static_cast<HICON>(LoadImageW(hInstance_, MAKEINTRESOURCEW(101), IMAGE_ICON,
                                                  GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), 0));
    if (resIcon) return resIcon;
  }
  const int size = 32;
  BITMAPV5HEADER bi = {};
  bi.bV5Size = sizeof(bi);
  bi.bV5Width = size;
  bi.bV5Height = -size;
  bi.bV5Planes = 1;
  bi.bV5BitCount = 32;
  bi.bV5Compression = BI_BITFIELDS;
  bi.bV5RedMask = 0x00FF0000;
  bi.bV5GreenMask = 0x0000FF00;
  bi.bV5BlueMask = 0x000000FF;
  bi.bV5AlphaMask = 0xFF000000;

  HDC screen = GetDC(nullptr);
  void* bits = nullptr;
  HBITMAP colorBmp = CreateDIBSection(screen, reinterpret_cast<BITMAPINFO*>(&bi), DIB_RGB_COLORS, &bits, nullptr, 0);
  HBITMAP maskBmp = CreateBitmap(size, size, 1, 1, nullptr);
  HDC mem = CreateCompatibleDC(screen);
  HGDIOBJ oldBmp = SelectObject(mem, colorBmp);

  if (bits) std::memset(bits, 0, static_cast<size_t>(size) * size * 4);

  COLORREF bg = RGB(24, 28, 34);
  COLORREF border = asciiMode ? RGB(100, 116, 139) : RGB(229, 169, 60);
  COLORREF fg = asciiMode ? RGB(226, 232, 240) : RGB(245, 194, 86);

  HBRUSH bgBrush = CreateSolidBrush(bg);
  HPEN pen = CreatePen(PS_SOLID, 2, border);
  HGDIOBJ oldBrush = SelectObject(mem, bgBrush);
  HGDIOBJ oldPen = SelectObject(mem, pen);
  RoundRect(mem, 1, 1, size - 1, size - 1, 8, 8);
  SelectObject(mem, oldBrush);
  SelectObject(mem, oldPen);
  DeleteObject(bgBrush);
  DeleteObject(pen);

  HFONT font = CreateFontW(-20, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                           CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, L"Microsoft YaHei UI");
  HGDIOBJ oldFont = SelectObject(mem, font);
  SetBkMode(mem, TRANSPARENT);
  SetTextColor(mem, fg);
  RECT rc = {0, 0, size, size};
  const wchar_t* glyph = asciiMode ? L"A" : L"\u4E2D";
  DrawTextW(mem, glyph, 1, &rc, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
  SelectObject(mem, oldFont);
  DeleteObject(font);

  if (bits) {
    uint32_t* px = reinterpret_cast<uint32_t*>(bits);
    for (int i = 0; i < size * size; ++i) {
      if ((px[i] & 0x00FFFFFFu) != 0) px[i] |= 0xFF000000u;
    }
  }

  SelectObject(mem, oldBmp);
  DeleteDC(mem);
  ReleaseDC(nullptr, screen);

  ICONINFO ii = {};
  ii.fIcon = TRUE;
  ii.hbmColor = colorBmp;
  ii.hbmMask = maskBmp;
  HICON icon = CreateIconIndirect(&ii);
  DeleteObject(colorBmp);
  DeleteObject(maskBmp);
  return icon;
}

void TrayHost::InstallTrayIcon() {
  if (trayInstalled_ || !hwnd_) return;
  currentIcon_ = CreateModeIcon(asciiMode_);
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  nid.uCallbackMessage = kMsgTrayIcon;
  nid.hIcon = currentIcon_;
  std::wstring tip = std::wstring(L"ZIME \u8f93\u5165\u6cd5 (") + (asciiMode_ ? L"\u82f1\u6587" : L"\u4e2d\u6587") +
                     L" \u00b7 " + schemaName_ + L")";
  wcsncpy_s(nid.szTip, tip.c_str(), _TRUNCATE);
  trayInstalled_ = Shell_NotifyIconW(NIM_ADD, &nid) != FALSE;
}

void TrayHost::UpdateTrayVisual(bool asciiMode, const std::wstring& schemaName) {
  asciiMode_ = asciiMode;
  if (!schemaName.empty()) schemaName_ = schemaName;
  if (!trayInstalled_ || !hwnd_) return;

  HICON nextIcon = CreateModeIcon(asciiMode_);
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_ICON | NIF_TIP;
  nid.hIcon = nextIcon;
  std::wstring tip = std::wstring(L"ZIME \u8f93\u5165\u6cd5 (") + (asciiMode_ ? L"\u82f1\u6587" : L"\u4e2d\u6587") +
                     L" \u00b7 " + schemaName_ + L")";
  wcsncpy_s(nid.szTip, tip.c_str(), _TRUNCATE);
  Shell_NotifyIconW(NIM_MODIFY, &nid);
  if (currentIcon_) DestroyIcon(currentIcon_);
  currentIcon_ = nextIcon;
}

void TrayHost::RemoveTrayIcon() {
  if (!trayInstalled_ || !hwnd_) return;
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  Shell_NotifyIconW(NIM_DELETE, &nid);
  trayInstalled_ = false;
}

void TrayHost::ShowContextMenu(int x, int y) {
  HMENU menu = CreatePopupMenu();
  if (!menu) return;

  AppendMenuW(menu, MF_STRING, kCmdOpenHub, L"\u6253\u5f00 ZIME Hub");
  SetMenuDefaultItem(menu, kCmdOpenHub, FALSE);
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);

  auto status = host_->GetStatusSnapshot();
  std::wstring modeText = status.asciiMode ? L"\u5207\u6362\u4e3a\u4e2d\u6587\u6a21\u5f0f (Shift)"
                                           : L"\u5207\u6362\u4e3a\u82f1\u6587\u6a21\u5f0f (Shift)";
  AppendMenuW(menu, MF_STRING, kCmdToggleAscii, modeText.c_str());
  AppendMenuW(menu, MF_STRING | (status.traditional ? MF_CHECKED : 0), kCmdToggleTrad,
              L"\u7e41\u4f53\u8f93\u51fa OpenCC (Ctrl+Shift+F)");
  AppendMenuW(menu, MF_STRING | (status.chinesePunctuation ? MF_CHECKED : 0), kCmdTogglePunct,
              L"\u4e2d\u6587\u6807\u70b9 (Ctrl+.)");

  cachedSchemas_ = host_->ListSchemas();
  if (!cachedSchemas_.empty()) {
    HMENU sub = CreatePopupMenu();
    for (size_t i = 0; i < cachedSchemas_.size() && i < 64; ++i) {
      UINT flags = MF_STRING;
      if (cachedSchemas_[i].id == status.schemaId) flags |= MF_CHECKED;
      std::wstring label = cachedSchemas_[i].name.empty() ? Utf8ToWide(cachedSchemas_[i].id)
                                                          : Utf8ToWide(cachedSchemas_[i].name);
      AppendMenuW(sub, flags, kCmdSchemaBase + static_cast<UINT>(i), label.c_str());
    }
    AppendMenuW(menu, MF_POPUP, reinterpret_cast<UINT_PTR>(sub), L"\u8f93\u5165\u65b9\u6848");
  }

  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kCmdRedeploy, L"\u91cd\u65b0\u90e8\u7f72 (Redeploy)");
  AppendMenuW(menu, MF_STRING, kCmdSync, L"\u540c\u6b65\u7528\u6237\u8bcd\u5e93");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kCmdOpenUserDir, L"\u6253\u5f00\u7528\u6237\u6570\u636e\u76ee\u5f55");
  AppendMenuW(menu, MF_STRING, kCmdOpenLog, L"\u67e5\u770b\u8fd0\u884c\u65e5\u5fd7");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kCmdExit, L"\u9000\u51fa ZIME \u670d\u52a1");

  POINT pt = {};
  if (x > 0 || y > 0) {
    pt.x = x;
    pt.y = y;
  } else {
    GetCursorPos(&pt);
  }
  SetForegroundWindow(hwnd_);
  TrackPopupMenu(menu, TPM_RIGHTBUTTON | TPM_BOTTOMALIGN, pt.x, pt.y, 0, hwnd_, nullptr);
  PostMessageW(hwnd_, WM_NULL, 0, 0);
  DestroyMenu(menu);
}

void TrayHost::OpenZimeHub() {
  ZimeLog(L"[server] OpenZimeHub requested");
  HWND existing = FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"ZIME Hub");
  if (existing) {
    DWORD pid = 0;
    GetWindowThreadProcessId(existing, &pid);
    if (pid) AllowSetForegroundWindow(pid);
    ShowWindow(existing, SW_SHOWNORMAL);
    ShowWindow(existing, SW_RESTORE);
    SetWindowPos(existing, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
    SetWindowPos(existing, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE);
    SetForegroundWindow(existing);
    return;
  }

  std::vector<std::wstring> candidates;
  wchar_t localAppData[MAX_PATH] = {};
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, localAppData))) {
    candidates.push_back(std::wstring(localAppData) + L"\\Programs\\ZIME Hub\\zime_control_center.exe");
    candidates.push_back(std::wstring(localAppData) + L"\\Programs\\ZIME\\zime_control_center.exe");
  }
  wchar_t progFiles[MAX_PATH] = {};
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_PROGRAM_FILES, nullptr, 0, progFiles))) {
    candidates.push_back(std::wstring(progFiles) + L"\\ZIME Hub\\zime_control_center.exe");
    candidates.push_back(std::wstring(progFiles) + L"\\ZIME\\zime_control_center.exe");
  }
  candidates.push_back(host_->ExeDir() + L"\\zime_control_center.exe");
  candidates.push_back(host_->ExeDir() + L"\\ZIMEHub.exe");
  candidates.push_back(host_->ExeDir() +
                       L"\\..\\control-center\\build\\windows\\x64\\runner\\Release\\zime_control_center.exe");

  for (const auto& path : candidates) {
    if (GetFileAttributesW(path.c_str()) != INVALID_FILE_ATTRIBUTES) {
      ShellExecuteW(nullptr, L"open", path.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
      return;
    }
  }
  OpenUserDir();
}

void TrayHost::OpenUserDir() {
  ShellExecuteW(nullptr, L"open", host_->UserDir().c_str(), nullptr, nullptr, SW_SHOWNORMAL);
}

void TrayHost::OpenLogFile() {
  wchar_t tempDir[MAX_PATH] = {};
  if (GetTempPathW(MAX_PATH, tempDir) > 0) {
    std::wstring logPath = std::wstring(tempDir) + L"zime_winime.log";
    ShellExecuteW(nullptr, L"open", logPath.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
  }
}

LRESULT CALLBACK TrayHost::WndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam) {
  TrayHost* self = nullptr;
  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lParam);
    self = reinterpret_cast<TrayHost*>(cs->lpCreateParams);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(self));
  } else {
    self = reinterpret_cast<TrayHost*>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  }
  if (self) return self->HandleMessage(hwnd, msg, wParam, lParam);
  return DefWindowProcW(hwnd, msg, wParam, lParam);
}

LRESULT TrayHost::HandleMessage(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam) {
  static UINT sTaskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
  if (msg == sTaskbarCreated && !headless_) {
    trayInstalled_ = false;
    InstallTrayIcon();
    return 0;
  }

  switch (msg) {
    case kMsgTrayIcon:
      if (lParam == WM_LBUTTONDBLCLK) {
        ZimeLog(L"[tray] double-click -> OpenZimeHub");
        OpenZimeHub();
      } else if (lParam == WM_LBUTTONUP) {
        ZimeLog(L"[tray] left-click -> ToggleAsciiMode");
        host_->ToggleAsciiModeGlobal();
      } else if (lParam == WM_RBUTTONUP || lParam == WM_CONTEXTMENU) {
        ZimeLog(L"[tray] right-click -> ShowContextMenu");
        ShowContextMenu();
      }
      return 0;

    case kMsgUpdateStatus: {
      std::wstring* name = reinterpret_cast<std::wstring*>(lParam);
      UpdateTrayVisual(wParam != 0, name ? *name : L"");
      delete name;
      return 0;
    }

    case kMsgUpdateCandidate: {
      auto* p = reinterpret_cast<CandidateUpdatePayload*>(lParam);
      if (p) {
        activeClientHwnd_ = p->clientHwnd;
        candidateWindow_.SetUiConfig(p->ui);
        candidateWindow_.Update(p->snapshot, p->caretRect);
        delete p;
      }
      return 0;
    }

    case kMsgHideCandidate:
      candidateWindow_.Hide();
      return 0;

    case kMsgShowToast: {
      auto* p = reinterpret_cast<ToastPayload*>(lParam);
      if (p) {
        modeToast_.Show(p->badge, p->caretRect, p->palette);
        delete p;
      }
      return 0;
    }

    case kMsgOpenHub:
      OpenZimeHub();
      return 0;

    case kMsgShowContextMenu:
      ZimeLog(L"[tray] relayed context menu at (%d,%d)", static_cast<int>(wParam), static_cast<int>(lParam));
      ShowContextMenu(static_cast<int>(wParam), static_cast<int>(lParam));
      return 0;

    case kMsgRequestExit:
      DestroyWindow(hwnd);
      return 0;

    case WM_TIMER:
      if (wParam == kTimerConfigWatch) {
        host_->CheckConfigChanged();
      } else if (wParam == kTimerStatsFlush) {
        host_->FlushStats(false);
      }
      return 0;

    case WM_COMMAND: {
      UINT id = LOWORD(wParam);
      if (id == kCmdToggleAscii) {
        host_->ToggleAsciiModeGlobal();
      } else if (id == kCmdToggleTrad) {
        host_->ToggleTraditionalGlobal();
      } else if (id == kCmdTogglePunct) {
        host_->ToggleChinesePunctGlobal();
      } else if (id == kCmdRedeploy) {
        host_->Deploy();
      } else if (id == kCmdSync) {
        host_->SyncUserData();
      } else if (id == kCmdOpenHub) {
        OpenZimeHub();
      } else if (id == kCmdOpenUserDir) {
        OpenUserDir();
      } else if (id == kCmdOpenLog) {
        OpenLogFile();
      } else if (id == kCmdExit) {
        DestroyWindow(hwnd);
      } else if (id >= kCmdSchemaBase && id < kCmdSchemaBase + cachedSchemas_.size()) {
        host_->SelectSchemaGlobal(cachedSchemas_[id - kCmdSchemaBase].id);
      }
      return 0;
    }

    case WM_QUERYENDSESSION:
      host_->FlushStats(true);
      return TRUE;

    case WM_DESTROY:
      KillTimer(hwnd, kTimerConfigWatch);
      KillTimer(hwnd, kTimerStatsFlush);
      candidateWindow_.Hide();
      modeToast_.Hide();
      RemoveTrayIcon();
      PostQuitMessage(0);
      return 0;

    default:
      return DefWindowProcW(hwnd, msg, wParam, lParam);
  }
}

}  // namespace zime
