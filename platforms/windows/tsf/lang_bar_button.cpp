#include "lang_bar_button.h"

#include <oleauto.h>
#include <olectl.h>
#include <cstdint>
#include <cstring>

namespace zime {

namespace {

// Standard Windows 8/10/11 taskbar IME indicator item GUID (GUID_LBI_INPUTMODE).
constexpr GUID kGuidLbiInputMode = {
    0x2c77a81e, 0x41cc, 0x4178, {0xa3, 0xa7, 0x5f, 0x8a, 0x98, 0x75, 0x68, 0xe6}};

constexpr DWORD kSinkCookie = 0x5A494D45;

constexpr UINT kMenuOpenHub = 1;
constexpr UINT kMenuToggleAscii = 2;
constexpr UINT kMenuToggleTrad = 3;
constexpr UINT kMenuTogglePunct = 4;
constexpr UINT kMenuRedeploy = 5;

}  // namespace

LangBarButton::LangBarButton(ActionCallback callback) : callback_(std::move(callback)) {
  InterlockedIncrement(&g_dllRefCount);
}

LangBarButton::~LangBarButton() {
  if (sink_) {
    sink_->Release();
    sink_ = nullptr;
  }
  InterlockedDecrement(&g_dllRefCount);
}

void LangBarButton::Cleanup() {
  if (sink_) {
    sink_->Release();
    sink_ = nullptr;
  }
}

STDMETHODIMP LangBarButton::QueryInterface(REFIID riid, void** ppv) {
  if (!ppv) return E_INVALIDARG;
  *ppv = nullptr;
  if (riid == IID_IUnknown || riid == IID_ITfLangBarItem || riid == IID_ITfLangBarItemButton) {
    *ppv = static_cast<ITfLangBarItemButton*>(this);
  } else if (riid == IID_ITfSource) {
    *ppv = static_cast<ITfSource*>(this);
  }
  if (*ppv) {
    AddRef();
    return S_OK;
  }
  return E_NOINTERFACE;
}

STDMETHODIMP_(ULONG) LangBarButton::AddRef() {
  return InterlockedIncrement(&refCount_);
}

STDMETHODIMP_(ULONG) LangBarButton::Release() {
  LONG count = InterlockedDecrement(&refCount_);
  if (count == 0) delete this;
  return count;
}

STDMETHODIMP LangBarButton::GetInfo(TF_LANGBARITEMINFO* pInfo) {
  if (!pInfo) return E_INVALIDARG;
  pInfo->clsidService = kClsidZimeTextService;
  pInfo->guidItem = kGuidLbiInputMode;
  // Exact Weasel CLangBarItemButton::GetInfo flags for Windows 10/11 taskbar indicator.
  pInfo->dwStyle = TF_LBI_STYLE_BTN_BUTTON | TF_LBI_STYLE_BTN_MENU | TF_LBI_STYLE_SHOWNINTRAY;
  pInfo->ulSort = 1;
  wcsncpy_s(pInfo->szDescription, L"ZIME \u8f93\u5165\u6cd5", _TRUNCATE);
  return S_OK;
}

STDMETHODIMP LangBarButton::GetStatus(DWORD* pdwStatus) {
  if (!pdwStatus) return E_INVALIDARG;
  *pdwStatus = status_;
  return S_OK;
}

STDMETHODIMP LangBarButton::Show(BOOL fShow) {
  SetLangbarStatus(TF_LBI_STATUS_HIDDEN, fShow ? FALSE : TRUE);
  return S_OK;
}

void LangBarButton::SetLangbarStatus(DWORD dwStatus, BOOL fSet) {
  bool changed = false;
  if (fSet) {
    if (!(status_ & dwStatus)) {
      status_ |= dwStatus;
      changed = true;
    }
  } else {
    if (status_ & dwStatus) {
      status_ &= ~dwStatus;
      changed = true;
    }
  }
  if (changed && sink_) {
    sink_->OnUpdate(TF_LBI_STATUS | TF_LBI_ICON);
  }
}

STDMETHODIMP LangBarButton::GetTooltipString(BSTR* pbstrToolTip) {
  if (!pbstrToolTip) return E_INVALIDARG;
  const wchar_t* tip = asciiMode_ ? L"ZIME (\u82f1\u6587) \u00b7 \u5de6\u952e\u5207\u6362\uff0c\u53f3\u952e\u6253\u5f00\u83dc\u5355"
                                  : L"ZIME (\u4e2d\u6587) \u00b7 \u5de6\u952e\u5207\u6362\uff0c\u53f3\u952e\u6253\u5f00\u83dc\u5355";
  *pbstrToolTip = SysAllocString(tip);
  return *pbstrToolTip ? S_OK : E_OUTOFMEMORY;
}

STDMETHODIMP LangBarButton::OnClick(TfLBIClick click, POINT pt, const RECT*) {
  ZimeLog(L"[langbar] OnClick click=%d pt=(%ld,%ld)", static_cast<int>(click), pt.x, pt.y);
  if (!callback_) return S_OK;
  if (click == TF_LBI_CLK_LEFT) {
    callback_(Action::kToggleAscii, pt);
  } else if (click == TF_LBI_CLK_RIGHT) {
    callback_(Action::kShowContextMenu, pt);
  }
  return S_OK;
}

STDMETHODIMP LangBarButton::InitMenu(ITfMenu* pMenu) {
  ZimeLog(L"[langbar] InitMenu called");
  if (!pMenu) return E_INVALIDARG;
  auto addItem = [&](UINT id, DWORD flags, const wchar_t* text) {
    ULONG len = text ? static_cast<ULONG>(wcslen(text)) : 0;
    HRESULT hr = pMenu->AddMenuItem(id, flags, nullptr, nullptr, text, len, nullptr);
    if (FAILED(hr)) {
      ZimeLog(L"[langbar] AddMenuItem id=%u failed hr=0x%08X", id, hr);
    }
  };
  addItem(kMenuOpenHub, 0, L"\u6253\u5f00 ZIME Hub");
  pMenu->AddMenuItem(0, TF_LBMENUF_SEPARATOR, nullptr, nullptr, nullptr, 0, nullptr);
  addItem(kMenuToggleAscii, 0,
          asciiMode_ ? L"\u5207\u6362\u4e3a\u4e2d\u6587 (Shift)" : L"\u5207\u6362\u4e3a\u82f1\u6587 (Shift)");
  addItem(kMenuToggleTrad, traditional_ ? TF_LBMENUF_CHECKED : 0, L"\u7e41\u4f53\u8f93\u51fa OpenCC (Ctrl+Shift+F)");
  addItem(kMenuTogglePunct, chinesePunct_ ? TF_LBMENUF_CHECKED : 0, L"\u4e2d\u6587\u6807\u70b9 (Ctrl+.)");
  pMenu->AddMenuItem(0, TF_LBMENUF_SEPARATOR, nullptr, nullptr, nullptr, 0, nullptr);
  addItem(kMenuRedeploy, 0, L"\u91cd\u65b0\u90e8\u7f72 (Redeploy)");
  return S_OK;
}

STDMETHODIMP LangBarButton::OnMenuSelect(UINT wID) {
  ZimeLog(L"[langbar] OnMenuSelect id=%u", wID);
  if (!callback_) return S_OK;
  POINT pt = {};
  GetCursorPos(&pt);
  switch (wID) {
    case kMenuOpenHub: callback_(Action::kOpenHub, pt); break;
    case kMenuToggleAscii: callback_(Action::kToggleAscii, pt); break;
    case kMenuToggleTrad: callback_(Action::kToggleTraditional, pt); break;
    case kMenuTogglePunct: callback_(Action::kTogglePunct, pt); break;
    case kMenuRedeploy: callback_(Action::kRedeploy, pt); break;
    default: break;
  }
  return S_OK;
}

HICON LangBarButton::CreateIndicatorIcon(bool asciiMode) const {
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

STDMETHODIMP LangBarButton::GetIcon(HICON* phIcon) {
  if (!phIcon) return E_INVALIDARG;
  *phIcon = CreateIndicatorIcon(asciiMode_);
  return *phIcon ? S_OK : E_FAIL;
}

STDMETHODIMP LangBarButton::GetText(BSTR* pbstrText) {
  if (!pbstrText) return E_INVALIDARG;
  *pbstrText = SysAllocString(asciiMode_ ? L"\u82F1" : L"\u4E2D");
  return *pbstrText ? S_OK : E_OUTOFMEMORY;
}

STDMETHODIMP LangBarButton::AdviseSink(REFIID riid, IUnknown* punk, DWORD* pdwCookie) {
  if (!punk || !pdwCookie) return E_INVALIDARG;
  if (riid != IID_ITfLangBarItemSink) return CONNECT_E_CANNOTCONNECT;
  if (sink_) return CONNECT_E_ADVISELIMIT;
  HRESULT hr = punk->QueryInterface(IID_ITfLangBarItemSink, reinterpret_cast<void**>(&sink_));
  if (FAILED(hr)) return hr;
  *pdwCookie = kSinkCookie;
  ZimeLog(L"[langbar] AdviseSink connected");
  return S_OK;
}

STDMETHODIMP LangBarButton::UnadviseSink(DWORD dwCookie) {
  if (dwCookie != kSinkCookie || !sink_) return CONNECT_E_NOCONNECTION;
  sink_->Release();
  sink_ = nullptr;
  return S_OK;
}

void LangBarButton::UpdateMode(bool asciiMode, bool traditional, bool chinesePunct) {
  bool changed = (asciiMode != asciiMode_) || (traditional != traditional_) || (chinesePunct != chinesePunct_);
  asciiMode_ = asciiMode;
  traditional_ = traditional;
  chinesePunct_ = chinesePunct;
  if (changed && sink_) {
    sink_->OnUpdate(TF_LBI_STATUS | TF_LBI_ICON | TF_LBI_TEXT | TF_LBI_TOOLTIP);
  }
}

}  // namespace zime
