#include "candidate_window.h"

#include <windowsx.h>
#include <algorithm>

#include "globals.h"

namespace zime {

namespace {

constexpr wchar_t kWindowClass[] = L"ZimeCandidateWindowV3";

int Scale(int value, int dpi) {
  return MulDiv(value, dpi, 96);
}

bool ShouldShowComment(const UiConfig& cfg, const std::wstring& comment) {
  if (comment.empty()) return false;
  return cfg.commentMode != 2;  // 2 = hide/never
}

void FillHorizontalGradient(HDC hdc, const RECT& rc, COLORREF leftColor, COLORREF rightColor) {
  TRIVERTEX v[2] = {};
  v[0].x = rc.left;
  v[0].y = rc.top;
  v[0].Red = static_cast<COLOR16>(GetRValue(leftColor) << 8);
  v[0].Green = static_cast<COLOR16>(GetGValue(leftColor) << 8);
  v[0].Blue = static_cast<COLOR16>(GetBValue(leftColor) << 8);
  v[0].Alpha = 0xFF00;

  v[1].x = rc.right;
  v[1].y = rc.bottom;
  v[1].Red = static_cast<COLOR16>(GetRValue(rightColor) << 8);
  v[1].Green = static_cast<COLOR16>(GetGValue(rightColor) << 8);
  v[1].Blue = static_cast<COLOR16>(GetBValue(rightColor) << 8);
  v[1].Alpha = 0xFF00;

  GRADIENT_RECT gr = {0, 1};
  GradientFill(hdc, v, 2, &gr, 1, GRADIENT_FILL_RECT_H);
}

void FillChamferOrRoundRect(HDC hdc, const RECT& rc, int cut, bool pixelMode, COLORREF fill, COLORREF border,
                            int borderWidth = 1) {
  if (pixelMode || cut <= 0) {
    HBRUSH brush = CreateSolidBrush(fill);
    HPEN pen = borderWidth > 0 ? CreatePen(PS_SOLID, borderWidth, border)
                               : static_cast<HPEN>(GetStockObject(NULL_PEN));
    HGDIOBJ ob = SelectObject(hdc, brush);
    HGDIOBJ op = SelectObject(hdc, pen);
    Rectangle(hdc, rc.left, rc.top, rc.right, rc.bottom);
    SelectObject(hdc, ob);
    SelectObject(hdc, op);
    DeleteObject(brush);
    if (borderWidth > 0) DeleteObject(pen);
    return;
  }

  int c = std::min<int>({cut, static_cast<int>(rc.right - rc.left) / 2, static_cast<int>(rc.bottom - rc.top) / 2});
  POINT pts[8] = {
      {rc.left + c, rc.top},
      {rc.right - c, rc.top},
      {rc.right, rc.top + c},
      {rc.right, rc.bottom - c},
      {rc.right - c, rc.bottom},
      {rc.left + c, rc.bottom},
      {rc.left, rc.bottom - c},
      {rc.left, rc.top + c},
  };
  HBRUSH brush = CreateSolidBrush(fill);
  HPEN pen = borderWidth > 0 ? CreatePen(PS_SOLID, borderWidth, border)
                             : static_cast<HPEN>(GetStockObject(NULL_PEN));
  HGDIOBJ ob = SelectObject(hdc, brush);
  HGDIOBJ op = SelectObject(hdc, pen);
  Polygon(hdc, pts, 8);
  SelectObject(hdc, ob);
  SelectObject(hdc, op);
  DeleteObject(brush);
  if (borderWidth > 0) DeleteObject(pen);
}

void DrawGothicOrnament(HDC hdc, int width, int height, int dpi, COLORREF gold, COLORREF accent) {
  int d = std::max(3, Scale(3, dpi));
  int cx = width / 2;
  int lineHalf = std::min(width / 4, Scale(28, dpi));
  HPEN goldPen = CreatePen(PS_SOLID, 1, gold);
  HBRUSH accentBrush = CreateSolidBrush(accent);
  HGDIOBJ op = SelectObject(hdc, goldPen);
  HGDIOBJ ob = SelectObject(hdc, accentBrush);

  const int ys[2] = {Scale(4, dpi), height - Scale(5, dpi)};
  for (int y : ys) {
    MoveToEx(hdc, cx - lineHalf, y, nullptr);
    LineTo(hdc, cx - d - 2, y);
    MoveToEx(hdc, cx + d + 2, y, nullptr);
    LineTo(hdc, cx + lineHalf, y);
    POINT diamond[4] = {{cx, y - d}, {cx + d, y}, {cx, y + d}, {cx - d, y}};
    Polygon(hdc, diamond, 4);
  }

  SelectObject(hdc, ob);
  SelectObject(hdc, op);
  DeleteObject(goldPen);
  DeleteObject(accentBrush);
}

}  // namespace

CandidateWindow::~CandidateWindow() {
  if (hwnd_) {
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
}

void CandidateWindow::SetCallbacks(SelectCallback onSelect, PageCallback onPage, DeleteCallback onDelete) {
  onSelect_ = std::move(onSelect);
  onPage_ = std::move(onPage);
  onDelete_ = std::move(onDelete);
}

void CandidateWindow::SetUiConfig(const UiConfig& config) {
  uiConfig_ = config;
}

bool CandidateWindow::IsVisible() const {
  return hwnd_ != nullptr && IsWindowVisible(hwnd_) != FALSE;
}

int CandidateWindow::DpiForCaret(const RECT& caretRect) const {
  HMONITOR mon = MonitorFromRect(&caretRect, MONITOR_DEFAULTTONEAREST);
  if (mon) {
    using GetDpiForMonitorFn = HRESULT(WINAPI*)(HMONITOR, int, UINT*, UINT*);
    static auto fn = reinterpret_cast<GetDpiForMonitorFn>(
        GetProcAddress(LoadLibraryW(L"shcore.dll"), "GetDpiForMonitor"));
    if (fn) {
      UINT dx = 96, dy = 96;
      if (SUCCEEDED(fn(mon, 0, &dx, &dy)) && dx > 0) {
        return static_cast<int>(dx);
      }
    }
  }
  HWND fg = GetForegroundWindow();
  UINT dpi = fg ? GetDpiForWindow(fg) : 0;
  if (!dpi) dpi = GetDpiForSystem();
  return dpi ? static_cast<int>(dpi) : 96;
}

int CandidateWindow::CurrentDpi() const {
  if (hwnd_) {
    UINT d = GetDpiForWindow(hwnd_);
    if (d > 0) return static_cast<int>(d);
  }
  return dpi_ > 0 ? dpi_ : 96;
}

void CandidateWindow::EnsureWindow() {
  if (hwnd_) return;
  static bool registered = false;
  if (!registered) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.style = CS_DROPSHADOW | CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = WndProc;
    wc.hInstance = g_hInstance;
    wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
    wc.lpszClassName = kWindowClass;
    RegisterClassExW(&wc);
    registered = true;
  }
  hwnd_ = CreateWindowExW(WS_EX_TOPMOST | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW | WS_EX_LAYERED, kWindowClass,
                          L"ZIME", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, g_hInstance, nullptr);
  if (hwnd_) {
    SetWindowLongPtrW(hwnd_, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
    BYTE alpha = static_cast<BYTE>(std::clamp(uiConfig_.palette.opacity, 50, 100) * 255 / 100);
    SetLayeredWindowAttributes(hwnd_, 0, alpha, LWA_ALPHA);
  }
}

void CandidateWindow::Hide() {
  hoverCandidate_ = -1;
  hoverButton_ = 0;
  candidateRects_.clear();
  if (hwnd_ && IsWindowVisible(hwnd_)) {
    ShowWindow(hwnd_, SW_HIDE);
  }
}

std::vector<POINT> CandidateWindow::BuildShellPolygon(int width, int height, int dpi) const {
  const auto& pal = uiConfig_.palette;
  if (pal.shellForm == 4 && pal.shellPoints.size() >= 6 && (pal.shellPoints.size() % 2) == 0) {
    std::vector<POINT> pts;
    pts.reserve(pal.shellPoints.size() / 2);
    for (size_t i = 0; i < pal.shellPoints.size(); i += 2) {
      pts.push_back({pal.shellPoints[i] * width / 100, pal.shellPoints[i + 1] * height / 100});
    }
    return pts;
  }
  if (pal.shellForm == 2) {
    // Hexagon shell
    int beak = std::min(width / 8, Scale(14, dpi));
    return {
        {beak, 0},
        {width - beak, 0},
        {width, height / 2},
        {width - beak, height},
        {beak, height},
        {0, height / 2},
    };
  }
  if (pal.shellForm == 3) {
    // Inferno horned chamfered shell
    int horn = std::min(width / 10, Scale(12, dpi));
    int cut = Scale(std::clamp(pal.cut, 4, 10), dpi);
    return {
        {0, 0},
        {horn, cut / 2},
        {width - horn, cut / 2},
        {width, 0},
        {width - cut / 2, height / 2},
        {width, height - cut},
        {width - cut, height},
        {cut, height},
        {0, height - cut},
        {cut / 2, height / 2},
    };
  }
  if (pal.ornament == 2 || pal.cut <= 0) {
    return {{0, 0}, {width, 0}, {width, height}, {0, height}};
  }
  int c = std::min({Scale(std::clamp(pal.cut, 0, 12), dpi), width / 3, height / 3});
  return {
      {c, 0},
      {width - c, 0},
      {width, c},
      {width, height - c},
      {width - c, height},
      {c, height},
      {0, height - c},
      {0, c},
  };
}

void CandidateWindow::RecalcLayout(int dpi, int* outWidth, int* outHeight) {
  candidateRects_.clear();
  prevBtnRect_ = {0, 0, 0, 0};
  nextBtnRect_ = {0, 0, 0, 0};
  preeditRect_ = {0, 0, 0, 0};

  const auto& pal = uiConfig_.palette;
  const int extraSide = (pal.shellForm == 2 || pal.shellForm == 3) ? Scale(8, dpi) : 0;
  const int outerPad = Scale(std::clamp(pal.padding, 6, 16), dpi);
  const int sidePad = outerPad + extraSide;
  const int itemSpacing = Scale(std::clamp(pal.spacing, 2, 14), dpi);
  const int itemPadX = Scale(8, dpi);
  const int labelGap = Scale(5, dpi);
  const int commentGap = Scale(6, dpi);
  const int fontPx = Scale(std::clamp(uiConfig_.fontSizePt, 11, 28), dpi);
  const int labelPx = std::max(Scale(11, dpi), fontPx * 3 / 4);
  const int rowHeight = std::max(Scale(28, dpi), fontPx + Scale(12, dpi));
  const int headerHeight = std::max(Scale(24, dpi), fontPx + Scale(8, dpi));

  showHeader_ = uiConfig_.showPreedit && !snapshot_.preedit.empty();
  showPager_ = (snapshot_.pageNo > 0) || !snapshot_.isLastPage;
  const int pagerBtnW = Scale(22, dpi);
  const int pagerGap = Scale(4, dpi);
  const int pagerTotalW = showPager_ ? (pagerBtnW * 2 + pagerGap + Scale(6, dpi)) : 0;

  HDC screen = GetDC(nullptr);
  const wchar_t* face = pal.fontName.empty() ? L"Microsoft YaHei UI" : pal.fontName.c_str();
  HFONT textFont = CreateFontW(-fontPx, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                               CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, face);
  HFONT labelFont = CreateFontW(-labelPx, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                                OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, face);
  HGDIOBJ oldFont = SelectObject(screen, textFont);

  int headerWidth = 0;
  if (showHeader_) {
    SIZE sz = {};
    if (GetTextExtentPoint32W(screen, snapshot_.preedit.c_str(), static_cast<int>(snapshot_.preedit.size()), &sz)) {
      headerWidth = sz.cx + Scale(24, dpi);
    }
  }

  int totalW = 0;
  int totalH = 0;
  int contentTop = outerPad + (pal.ornament == 1 ? Scale(4, dpi) : 0);
  if (showHeader_) {
    preeditRect_ = {sidePad, contentTop, sidePad + headerWidth, contentTop + headerHeight};
    contentTop = contentTop + headerHeight + Scale(6, dpi);
  }

  if (uiConfig_.horizontal) {
    int x = sidePad;
    int y = contentTop;
    for (const auto& item : snapshot_.candidates) {
      SIZE lsz = {}, tsz = {}, csz = {};
      SelectObject(screen, labelFont);
      GetTextExtentPoint32W(screen, item.label.c_str(), static_cast<int>(item.label.size()), &lsz);
      SelectObject(screen, textFont);
      GetTextExtentPoint32W(screen, item.text.c_str(), static_cast<int>(item.text.size()), &tsz);
      int itemW = itemPadX * 2 + lsz.cx + labelGap + tsz.cx;
      if (ShouldShowComment(uiConfig_, item.comment)) {
        SelectObject(screen, labelFont);
        GetTextExtentPoint32W(screen, item.comment.c_str(), static_cast<int>(item.comment.size()), &csz);
        itemW += commentGap + csz.cx;
      }
      RECT rc = {x, y, x + itemW, y + rowHeight};
      candidateRects_.push_back(rc);
      x += itemW + itemSpacing;
    }
    int rowW = candidateRects_.empty() ? 0 : (x - itemSpacing - sidePad);
    int minW = Scale(160, dpi);
    totalW = std::max({minW, sidePad * 2 + rowW + pagerTotalW, sidePad * 2 + headerWidth + pagerTotalW});
    totalH = contentTop + rowHeight + outerPad + (pal.ornament == 1 ? Scale(4, dpi) : 0);

    if (showHeader_) {
      preeditRect_.right = totalW - sidePad;
    }
    if (showPager_) {
      int btnTop = contentTop + (rowHeight - pagerBtnW) / 2;
      int nextRight = totalW - sidePad;
      nextBtnRect_ = {nextRight - pagerBtnW, btnTop, nextRight, btnTop + pagerBtnW};
      prevBtnRect_ = {nextBtnRect_.left - pagerGap - pagerBtnW, btnTop, nextBtnRect_.left - pagerGap,
                      btnTop + pagerBtnW};
    }
  } else {
    int maxLabelW = 0;
    int maxContentW = 0;
    for (const auto& item : snapshot_.candidates) {
      SIZE lsz = {}, tsz = {}, csz = {};
      SelectObject(screen, labelFont);
      GetTextExtentPoint32W(screen, item.label.c_str(), static_cast<int>(item.label.size()), &lsz);
      if (lsz.cx > maxLabelW) maxLabelW = lsz.cx;
      SelectObject(screen, textFont);
      GetTextExtentPoint32W(screen, item.text.c_str(), static_cast<int>(item.text.size()), &tsz);
      int w = tsz.cx;
      if (ShouldShowComment(uiConfig_, item.comment)) {
        SelectObject(screen, labelFont);
        GetTextExtentPoint32W(screen, item.comment.c_str(), static_cast<int>(item.comment.size()), &csz);
        w += commentGap + csz.cx;
      }
      if (w > maxContentW) maxContentW = w;
    }
    int bodyW = itemPadX * 2 + maxLabelW + labelGap + maxContentW;
    int minW = Scale(170, dpi);
    totalW = std::max({minW, sidePad * 2 + bodyW, sidePad * 2 + headerWidth + pagerTotalW});

    int y = contentTop;
    for (size_t i = 0; i < snapshot_.candidates.size(); ++i) {
      RECT rc = {sidePad, y, totalW - sidePad, y + rowHeight};
      candidateRects_.push_back(rc);
      y += rowHeight + Scale(2, dpi);
    }
    if (!candidateRects_.empty()) y -= Scale(2, dpi);
    totalH = y + outerPad + (pal.ornament == 1 ? Scale(4, dpi) : 0);

    if (showHeader_) {
      preeditRect_.right = totalW - sidePad - (showPager_ ? pagerTotalW : 0);
      if (showPager_) {
        int btnTop = preeditRect_.top + (headerHeight - pagerBtnW) / 2;
        int nextRight = totalW - sidePad;
        nextBtnRect_ = {nextRight - pagerBtnW, btnTop, nextRight, btnTop + pagerBtnW};
        prevBtnRect_ = {nextBtnRect_.left - pagerGap - pagerBtnW, btnTop, nextBtnRect_.left - pagerGap,
                        btnTop + pagerBtnW};
      }
    } else if (showPager_) {
      int btnTop = y + Scale(4, dpi);
      int nextRight = totalW - sidePad;
      nextBtnRect_ = {nextRight - pagerBtnW, btnTop, nextRight, btnTop + pagerBtnW};
      prevBtnRect_ = {nextBtnRect_.left - pagerGap - pagerBtnW, btnTop, nextBtnRect_.left - pagerGap,
                      btnTop + pagerBtnW};
      totalH = btnTop + pagerBtnW + outerPad;
    }
  }

  SelectObject(screen, oldFont);
  DeleteObject(textFont);
  DeleteObject(labelFont);
  ReleaseDC(nullptr, screen);

  *outWidth = totalW;
  *outHeight = totalH;
}

void CandidateWindow::Update(const RimeSnapshot& snapshot, const RECT& caretRect) {
  const bool hasPreedit = uiConfig_.showPreedit && !snapshot.preedit.empty();
  if (snapshot.candidates.empty() && !hasPreedit) {
    Hide();
    return;
  }
  EnsureWindow();
  if (!hwnd_) return;

  snapshot_ = snapshot;
  lastCaretRect_ = caretRect;
  hoverCandidate_ = -1;
  hoverButton_ = 0;
  dpi_ = DpiForCaret(caretRect);

  BYTE alpha = static_cast<BYTE>(std::clamp(uiConfig_.palette.opacity, 50, 100) * 255 / 100);
  SetLayeredWindowAttributes(hwnd_, 0, alpha, LWA_ALPHA);

  int width = 0, height = 0;
  RecalcLayout(dpi_, &width, &height);

  int gap = Scale(8, dpi_);
  int x = caretRect.left;
  int y = caretRect.bottom + gap;
  if (caretRect.left == 0 && caretRect.top == 0 && caretRect.right == 0 && caretRect.bottom == 0) {
    POINT pt = {};
    GetCursorPos(&pt);
    x = pt.x + Scale(12, dpi_);
    y = pt.y + Scale(20, dpi_);
  }

  HMONITOR monitor = MonitorFromRect(&caretRect, MONITOR_DEFAULTTONEAREST);
  MONITORINFO info = {};
  info.cbSize = sizeof(info);
  if (monitor && GetMonitorInfoW(monitor, &info)) {
    if (x + width > info.rcWork.right) x = info.rcWork.right - width;
    if (x < info.rcWork.left) x = info.rcWork.left;
    if (y + height > info.rcWork.bottom) y = caretRect.top - gap - height;
    if (y < info.rcWork.top) y = info.rcWork.top;
  }

  // Apply V2 chamfer / V3 shell window region
  const auto& pal = uiConfig_.palette;
  if (pal.shellForm == 1) {
    int r = Scale(std::clamp(pal.cut > 0 ? pal.cut : 8, 2, 12), dpi_);
    HRGN rgn = CreateRoundRectRgn(0, 0, width + 1, height + 1, r * 2, r * 2);
    SetWindowRgn(hwnd_, rgn, TRUE);
  } else {
    auto pts = BuildShellPolygon(width, height, dpi_);
    HRGN rgn = CreatePolygonRgn(pts.data(), static_cast<int>(pts.size()), WINDING);
    SetWindowRgn(hwnd_, rgn, TRUE);
  }

  SetWindowPos(hwnd_, HWND_TOPMOST, x, y, width, height, SWP_NOACTIVATE | SWP_SHOWWINDOW);
  InvalidateRect(hwnd_, nullptr, FALSE);
  UpdateWindow(hwnd_);
}

int CandidateWindow::HitTestCandidate(POINT pt) const {
  for (size_t i = 0; i < candidateRects_.size(); ++i) {
    if (PtInRect(&candidateRects_[i], pt)) {
      return static_cast<int>(i);
    }
  }
  return -1;
}

void CandidateWindow::Paint(HDC target, const RECT& client) {
  int width = client.right - client.left;
  int height = client.bottom - client.top;
  if (width <= 0 || height <= 0) return;

  HDC memory = CreateCompatibleDC(target);
  HBITMAP bitmap = CreateCompatibleBitmap(target, width, height);
  HGDIOBJ oldBitmap = SelectObject(memory, bitmap);

  const auto& pal = uiConfig_.palette;
  const int dpi = dpi_ > 0 ? dpi_ : CurrentDpi();
  const bool pixelMode = (pal.ornament == 2);
  const int itemCut = pixelMode ? 0 : std::max(Scale(2, dpi), Scale(std::clamp(pal.cut, 0, 10), dpi) - Scale(2, dpi));
  const int itemPadX = Scale(8, dpi);
  const int labelGap = Scale(5, dpi);
  const int commentGap = Scale(6, dpi);
  const int fontPx = Scale(std::clamp(uiConfig_.fontSizePt, 11, 28), dpi);
  const int labelPx = std::max(Scale(11, dpi), fontPx * 3 / 4);

  // Fill shell background & border
  HBRUSH canvasBrush = CreateSolidBrush(pal.canvas);
  FillRect(memory, &client, canvasBrush);
  DeleteObject(canvasBrush);

  if (pal.shellForm == 1) {
    int r = Scale(std::clamp(pal.cut > 0 ? pal.cut : 8, 2, 12), dpi);
    HBRUSH pb = CreateSolidBrush(pal.panel);
    HPEN pp = CreatePen(PS_SOLID, 1, pal.hasCustomSkin ? pal.edge : pal.border);
    HGDIOBJ ob = SelectObject(memory, pb);
    HGDIOBJ op = SelectObject(memory, pp);
    RoundRect(memory, 0, 0, width - 1, height - 1, r * 2, r * 2);
    SelectObject(memory, ob);
    SelectObject(memory, op);
    DeleteObject(pb);
    DeleteObject(pp);
  } else {
    auto pts = BuildShellPolygon(width - 1, height - 1, dpi);
    HBRUSH pb = CreateSolidBrush(pal.panel);
    HPEN pp = CreatePen(PS_SOLID, 1, pal.hasCustomSkin ? pal.edge : pal.border);
    HGDIOBJ ob = SelectObject(memory, pb);
    HGDIOBJ op = SelectObject(memory, pp);
    Polygon(memory, pts.data(), static_cast<int>(pts.size()));
    SelectObject(memory, ob);
    SelectObject(memory, op);
    DeleteObject(pb);
    DeleteObject(pp);
  }

  // Ornament accent layer (matches macOS SkinFrame)
  if (pal.ornament == 1) {
    DrawGothicOrnament(memory, width, height, dpi, pal.gold, pal.accent);
  } else if (pal.ornament == 0) {
    RECT accentBar = {Scale(12, dpi), 1, width - Scale(12, dpi), std::max(2, Scale(2, dpi))};
    HBRUSH accentBrush = CreateSolidBrush(pal.gold);
    FillRect(memory, &accentBar, accentBrush);
    DeleteObject(accentBrush);
  } else if (pal.ornament == 2) {
    // Pixel double step accent line
    RECT topBar = {Scale(4, dpi), 1, width - Scale(4, dpi), std::max(2, Scale(2, dpi))};
    HBRUSH accentBrush = CreateSolidBrush(pal.accent);
    FillRect(memory, &topBar, accentBrush);
    DeleteObject(accentBrush);
  }

  const wchar_t* face = pal.fontName.empty() ? L"Microsoft YaHei UI" : pal.fontName.c_str();
  HFONT textFont = CreateFontW(-fontPx, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                               CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, face);
  HFONT boldFont = CreateFontW(-fontPx, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                               CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, face);
  HFONT labelFont = CreateFontW(-labelPx, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
                                OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY, DEFAULT_PITCH, face);
  SetBkMode(memory, TRANSPARENT);

  // 1. Preedit header bar + separator
  if (showHeader_ && !snapshot_.preedit.empty()) {
    SelectObject(memory, boldFont);
    SetTextColor(memory, pal.gold);
    RECT pr = preeditRect_;
    pr.left += Scale(4, dpi);
    DrawTextW(memory, snapshot_.preedit.c_str(), static_cast<int>(snapshot_.preedit.size()), &pr,
              DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);

    HPEN divPen = CreatePen(PS_SOLID, 1, pal.border);
    HGDIOBJ oldPen = SelectObject(memory, divPen);
    int sepY = preeditRect_.bottom + Scale(3, dpi);
    MoveToEx(memory, preeditRect_.left, sepY, nullptr);
    LineTo(memory, width - preeditRect_.left, sepY);
    SelectObject(memory, oldPen);
    DeleteObject(divPen);
  }

  // 2. Candidates
  for (size_t i = 0; i < snapshot_.candidates.size() && i < candidateRects_.size(); ++i) {
    const auto& item = snapshot_.candidates[i];
    const RECT& rc = candidateRects_[i];
    const bool isSelected = (static_cast<int>(i) == snapshot_.highlighted);
    const bool isHovered = (static_cast<int>(i) == hoverCandidate_);

    if (isSelected) {
      // Clip to chamfered/square rect and paint smooth selection -> selectionEnd gradient
      int saved = SaveDC(memory);
      if (itemCut > 0) {
        int c = std::min<int>(
            {itemCut, static_cast<int>(rc.right - rc.left) / 2, static_cast<int>(rc.bottom - rc.top) / 2});
        POINT pts[8] = {
            {rc.left + c, rc.top},       {rc.right - c, rc.top},    {rc.right, rc.top + c},
            {rc.right, rc.bottom - c},   {rc.right - c, rc.bottom}, {rc.left + c, rc.bottom},
            {rc.left, rc.bottom - c},    {rc.left, rc.top + c},
        };
        HRGN clip = CreatePolygonRgn(pts, 8, WINDING);
        SelectClipRgn(memory, clip);
        FillHorizontalGradient(memory, rc, pal.selection, pal.selectionEnd);
        DeleteObject(clip);
        RestoreDC(memory, saved);
        HPEN pen = CreatePen(PS_SOLID, 1, pal.edge);
        HGDIOBJ op = SelectObject(memory, pen);
        HGDIOBJ ob = SelectObject(memory, GetStockObject(NULL_BRUSH));
        Polygon(memory, pts, 8);
        SelectObject(memory, ob);
        SelectObject(memory, op);
        DeleteObject(pen);
      } else {
        FillHorizontalGradient(memory, rc, pal.selection, pal.selectionEnd);
        RestoreDC(memory, saved);
        HPEN pen = CreatePen(PS_SOLID, 1, pal.edge);
        HGDIOBJ op = SelectObject(memory, pen);
        HGDIOBJ ob = SelectObject(memory, GetStockObject(NULL_BRUSH));
        Rectangle(memory, rc.left, rc.top, rc.right, rc.bottom);
        SelectObject(memory, ob);
        SelectObject(memory, op);
        DeleteObject(pen);
      }
      RECT pill = {rc.left + 1, rc.top + Scale(5, dpi), rc.left + Scale(4, dpi), rc.bottom - Scale(5, dpi)};
      HBRUSH pillBrush = CreateSolidBrush(pal.gold);
      FillRect(memory, &pill, pillBrush);
      DeleteObject(pillBrush);
    } else if (isHovered) {
      FillChamferOrRoundRect(memory, rc, itemCut, pixelMode, pal.well, pal.border, 1);
    }

    int x = rc.left + itemPadX;
    SIZE lsz = {};
    SelectObject(memory, labelFont);
    SetTextColor(memory, isSelected ? pal.gold : pal.muted);
    GetTextExtentPoint32W(memory, item.label.c_str(), static_cast<int>(item.label.size()), &lsz);
    RECT lrc = {x, rc.top, x + lsz.cx + Scale(2, dpi), rc.bottom};
    DrawTextW(memory, item.label.c_str(), static_cast<int>(item.label.size()), &lrc,
              DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
    x += lsz.cx + labelGap;

    SIZE tsz = {};
    SelectObject(memory, isSelected ? boldFont : textFont);
    SetTextColor(memory, isSelected ? pal.selectedInk : pal.ink);
    GetTextExtentPoint32W(memory, item.text.c_str(), static_cast<int>(item.text.size()), &tsz);
    RECT trc = {x, rc.top, rc.right - itemPadX, rc.bottom};
    DrawTextW(memory, item.text.c_str(), static_cast<int>(item.text.size()), &trc,
              DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
    x += tsz.cx;

    if (ShouldShowComment(uiConfig_, item.comment)) {
      x += commentGap;
      SelectObject(memory, labelFont);
      SetTextColor(memory, pal.muted);
      RECT crc = {x, rc.top, rc.right - itemPadX, rc.bottom};
      DrawTextW(memory, item.comment.c_str(), static_cast<int>(item.comment.size()), &crc,
                DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX);
    }
  }

  // 3. Pagination buttons (< / >)
  if (showPager_) {
    auto drawBtn = [&](const RECT& rc, const wchar_t* sym, bool enabled, bool hovered) {
      FillChamferOrRoundRect(memory, rc, pixelMode ? 0 : Scale(3, dpi), pixelMode,
                             (hovered && enabled) ? pal.selection : pal.well,
                             (hovered && enabled) ? pal.edge : pal.border, 1);
      SelectObject(memory, labelFont);
      SetTextColor(memory, enabled ? (hovered ? pal.gold : pal.ink) : pal.border);
      RECT tr = rc;
      DrawTextW(memory, sym, 1, &tr, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
    };
    drawBtn(prevBtnRect_, L"\u2039", snapshot_.pageNo > 0, hoverButton_ == 1);
    drawBtn(nextBtnRect_, L"\u203A", !snapshot_.isLastPage, hoverButton_ == 2);
  }

  DeleteObject(textFont);
  DeleteObject(boldFont);
  DeleteObject(labelFont);

  BitBlt(target, 0, 0, width, height, memory, 0, 0, SRCCOPY);
  SelectObject(memory, oldBitmap);
  DeleteObject(bitmap);
  DeleteDC(memory);
}

LRESULT CALLBACK CandidateWindow::WndProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam) {
  auto* self = reinterpret_cast<CandidateWindow*>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  switch (message) {
    case WM_ERASEBKGND:
      return 1;
    case WM_MOUSEACTIVATE:
      return MA_NOACTIVATE;
    case WM_NCHITTEST:
      return HTCLIENT;
    case WM_SETCURSOR:
      if (self && (self->hoverCandidate_ >= 0 || self->hoverButton_ != 0)) {
        SetCursor(LoadCursorW(nullptr, IDC_HAND));
        return TRUE;
      }
      SetCursor(LoadCursorW(nullptr, IDC_ARROW));
      return TRUE;
    case WM_MOUSEMOVE:
      if (self) {
        if (!self->trackingMouse_) {
          TRACKMOUSEEVENT tme = {};
          tme.cbSize = sizeof(tme);
          tme.dwFlags = TME_LEAVE;
          tme.hwndTrack = hwnd;
          TrackMouseEvent(&tme);
          self->trackingMouse_ = true;
        }
        POINT pt = {GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam)};
        int nextCand = self->HitTestCandidate(pt);
        int nextBtn = 0;
        if (self->showPager_) {
          if (PtInRect(&self->prevBtnRect_, pt)) nextBtn = 1;
          else if (PtInRect(&self->nextBtnRect_, pt)) nextBtn = 2;
        }
        if (nextCand != self->hoverCandidate_ || nextBtn != self->hoverButton_) {
          self->hoverCandidate_ = nextCand;
          self->hoverButton_ = nextBtn;
          InvalidateRect(hwnd, nullptr, FALSE);
        }
      }
      return 0;
    case WM_MOUSELEAVE:
      if (self) {
        self->trackingMouse_ = false;
        if (self->hoverCandidate_ != -1 || self->hoverButton_ != 0) {
          self->hoverCandidate_ = -1;
          self->hoverButton_ = 0;
          InvalidateRect(hwnd, nullptr, FALSE);
        }
      }
      return 0;
    case WM_LBUTTONUP:
      if (self) {
        POINT pt = {GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam)};
        int idx = self->HitTestCandidate(pt);
        if (idx >= 0 && self->onSelect_) {
          self->onSelect_(idx);
          return 0;
        }
        if (self->showPager_ && self->onPage_) {
          if (PtInRect(&self->prevBtnRect_, pt) && self->snapshot_.pageNo > 0) {
            self->onPage_(true);
            return 0;
          }
          if (PtInRect(&self->nextBtnRect_, pt) && !self->snapshot_.isLastPage) {
            self->onPage_(false);
            return 0;
          }
        }
      }
      return 0;
    case WM_RBUTTONUP:
      if (self && self->onDelete_) {
        POINT pt = {GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam)};
        int idx = self->HitTestCandidate(pt);
        if (idx >= 0) {
          self->onDelete_(idx);
          return 0;
        }
      }
      return 0;
    case WM_MOUSEWHEEL:
      if (self && self->onPage_) {
        short delta = GET_WHEEL_DELTA_WPARAM(wParam);
        if (delta > 0 && self->snapshot_.pageNo > 0) {
          self->onPage_(true);
        } else if (delta < 0 && !self->snapshot_.isLastPage) {
          self->onPage_(false);
        }
      }
      return 0;
    case WM_DPICHANGED:
      if (self) {
        self->dpi_ = HIWORD(wParam);
        if (self->IsVisible()) {
          self->Update(self->snapshot_, self->lastCaretRect_);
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
      return DefWindowProcW(hwnd, message, wParam, lParam);
  }
}

}  // namespace zime
