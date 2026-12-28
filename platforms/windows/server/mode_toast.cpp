#include "mode_toast.h"

#include <algorithm>

#include "../tsf/globals.h"

namespace zime {

namespace {

constexpr wchar_t kToastClass[] = L"ZimeModeToastWindow";
constexpr UINT_PTR kTimerFade = 1;

int Scale(int v, int dpi) {
  return MulDiv(v, dpi, 96);
}

}  // namespace

ModeToast::~ModeToast() {
  if (hwnd_) {
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
}

void ModeToast::EnsureWindow() {
  if (hwnd_) return;
  static bool registered = false;
  if (!registered) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.style = CS_DROPSHADOW;
    wc.lpfnWndProc = WndProc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = kToastClass;
    RegisterClassExW(&wc);
    registered = true;
  }
  hwnd_ = CreateWindowExW(WS_EX_TOPMOST | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW | WS_EX_LAYERED | WS_EX_TRANSPARENT,
                          kToastClass, L"ZIMEMode", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr,
                          GetModuleHandleW(nullptr), nullptr);
  if (hwnd_) {
    SetWindowLongPtrW(hwnd_, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
  }
}

void ModeToast::Hide() {
  if (hwnd_) {
    KillTimer(hwnd_, kTimerFade);
    ShowWindow(hwnd_, SW_HIDE);
  }
}

void ModeToast::Show(const std::wstring& badge, const RECT& anchorRect, const SkinPalette& palette) {
  if (badge.empty()) return;
  EnsureWindow();
  if (!hwnd_) return;

  badge_ = badge;
  palette_ = palette;
  alpha_ = 238;
  holdTicks_ = 18;  // ~540ms hold before smooth fade out

  HWND fg = GetForegroundWindow();
  UINT dpi = fg ? GetDpiForWindow(fg) : GetDpiForSystem();
  dpi_ = dpi ? static_cast<int>(dpi) : 96;

  int w = Scale(badge.size() > 1 ? 48 : 34, dpi_);
  int h = Scale(30, dpi_);
  int gap = Scale(8, dpi_);

  int x = anchorRect.left;
  int y = anchorRect.bottom + gap;
  if (anchorRect.left == 0 && anchorRect.top == 0 && anchorRect.right == 0 && anchorRect.bottom == 0) {
    POINT pt = {};
    GetCursorPos(&pt);
    x = pt.x + Scale(14, dpi_);
    y = pt.y + Scale(18, dpi_);
  }

  HMONITOR mon = MonitorFromRect(&anchorRect, MONITOR_DEFAULTTONEAREST);
  MONITORINFO mi = {sizeof(mi)};
  if (mon && GetMonitorInfoW(mon, &mi)) {
    if (x + w > mi.rcWork.right) x = mi.rcWork.right - w;
    if (x < mi.rcWork.left) x = mi.rcWork.left;
    if (y + h > mi.rcWork.bottom) y = anchorRect.top - gap - h;
    if (y < mi.rcWork.top) y = mi.rcWork.top;
  }

  int r = Scale(std::clamp(palette_.cut, 2, 8), dpi_);
  HRGN rgn = CreateRoundRectRgn(0, 0, w + 1, h + 1, r * 2, r * 2);
  SetWindowRgn(hwnd_, rgn, TRUE);
  SetLayeredWindowAttributes(hwnd_, 0, static_cast<BYTE>(alpha_), LWA_ALPHA);
  SetWindowPos(hwnd_, HWND_TOPMOST, x, y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
  InvalidateRect(hwnd_, nullptr, FALSE);
  UpdateWindow(hwnd_);
  SetTimer(hwnd_, kTimerFade, 30, nullptr);
}

void ModeToast::Paint(HDC target, const RECT& client) {
  int w = client.right - client.left;
  int h = client.bottom - client.top;
  if (w <= 0 || h <= 0) return;

  HDC mem = CreateCompatibleDC(target);
  HBITMAP bmp = CreateCompatibleBitmap(target, w, h);
  HGDIOBJ oldBmp = SelectObject(mem, bmp);

  HBRUSH bg = CreateSolidBrush(palette_.panel);
  HPEN pen = CreatePen(PS_SOLID, 1, palette_.gold);
  HGDIOBJ oldBrush = SelectObject(mem, bg);
  HGDIOBJ oldPen = SelectObject(mem, pen);
  int r = Scale(std::clamp(palette_.cut, 2, 8), dpi_);
  RoundRect(mem, 0, 0, w, h, r * 2, r * 2);
  SelectObject(mem, oldBrush);
  SelectObject(mem, oldPen);
  DeleteObject(bg);
  DeleteObject(pen);

  HFONT font = CreateFontW(-Scale(15, dpi_), 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                           OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH,
                           palette_.fontName.empty() ? L"Microsoft YaHei UI" : palette_.fontName.c_str());
  HGDIOBJ oldFont = SelectObject(mem, font);
  SetBkMode(mem, TRANSPARENT);
  SetTextColor(mem, palette_.gold);
  RECT rc = client;
  DrawTextW(mem, badge_.c_str(), static_cast<int>(badge_.size()), &rc,
            DT_CENTER | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
  SelectObject(mem, oldFont);
  DeleteObject(font);

  BitBlt(target, 0, 0, w, h, mem, 0, 0, SRCCOPY);
  SelectObject(mem, oldBmp);
  DeleteObject(bmp);
  DeleteDC(mem);
}

LRESULT CALLBACK ModeToast::WndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam) {
  auto* self = reinterpret_cast<ModeToast*>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  switch (msg) {
    case WM_ERASEBKGND:
      return 1;
    case WM_MOUSEACTIVATE:
      return MA_NOACTIVATE;
    case WM_NCHITTEST:
      return HTTRANSPARENT;
    case WM_TIMER:
      if (self && wParam == kTimerFade) {
        if (self->holdTicks_ > 0) {
          --self->holdTicks_;
        } else {
          self->alpha_ -= 24;
          if (self->alpha_ <= 0) {
            self->Hide();
          } else {
            SetLayeredWindowAttributes(hwnd, 0, static_cast<BYTE>(self->alpha_), LWA_ALPHA);
          }
        }
      }
      return 0;
    case WM_PAINT: {
      PAINTSTRUCT ps;
      HDC hdc = BeginPaint(hwnd, &ps);
      RECT client;
      GetClientRect(hwnd, &client);
      if (self) self->Paint(hdc, client);
      EndPaint(hwnd, &ps);
      return 0;
    }
    default:
      return DefWindowProcW(hwnd, msg, wParam, lParam);
  }
}

}  // namespace zime
