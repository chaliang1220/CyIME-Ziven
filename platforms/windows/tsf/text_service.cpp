#include "text_service.h"

#include <functional>
#include <memory>
#include <string>

namespace {

constexpr wchar_t kClientMsgClass[] = L"ZimeTsfClientRelayWnd";

// X11 keysyms / Rime modifier masks (rime/key_table.h).
constexpr int kXK_BackSpace = 0xff08;
constexpr int kXK_Tab = 0xff09;
constexpr int kXK_Return = 0xff0d;
constexpr int kXK_Escape = 0xff1b;
constexpr int kXK_Home = 0xff50;
constexpr int kXK_Left = 0xff51;
constexpr int kXK_Up = 0xff52;
constexpr int kXK_Right = 0xff53;
constexpr int kXK_Down = 0xff54;
constexpr int kXK_PageUp = 0xff55;
constexpr int kXK_PageDown = 0xff56;
constexpr int kXK_End = 0xff57;
constexpr int kXK_F4 = 0xffc1;
constexpr int kXK_Shift_L = 0xffe1;
constexpr int kXK_Shift_R = 0xffe2;
constexpr int kXK_Delete = 0xffff;

constexpr int kShiftMask = 1 << 0;
constexpr int kLockMask = 1 << 1;
constexpr int kControlMask = 1 << 2;
constexpr int kMod1Mask = 1 << 3;
constexpr int kSuperMask = 1 << 26;
constexpr int kReleaseMask = 1 << 30;

bool IsShiftVk(WPARAM vk) {
  return vk == VK_SHIFT || vk == VK_LSHIFT || vk == VK_RSHIFT;
}

int ShiftKeysym(WPARAM vk, LPARAM lParam) {
  if (vk == VK_RSHIFT) return kXK_Shift_R;
  if (vk == VK_LSHIFT) return kXK_Shift_L;
  UINT scan = static_cast<UINT>((lParam >> 16) & 0xFF);
  UINT mapped = MapVirtualKeyW(scan, MAPVK_VSC_TO_VK_EX);
  return (mapped == VK_RSHIFT) ? kXK_Shift_R : kXK_Shift_L;
}

int CurrentModifierMask(bool isKeyUp) {
  int m = 0;
  if (GetKeyState(VK_SHIFT) & 0x8000) m |= kShiftMask;
  if (GetKeyState(VK_CONTROL) & 0x8000) m |= kControlMask;
  if (GetKeyState(VK_MENU) & 0x8000) m |= kMod1Mask;
  if ((GetKeyState(VK_LWIN) | GetKeyState(VK_RWIN)) & 0x8000) m |= kSuperMask;
  if (GetKeyState(VK_CAPITAL) & 1) m |= kLockMask;
  if (isKeyUp) m |= kReleaseMask;
  return m;
}

bool MapKeyToRime(WPARAM vk, LPARAM lParam, int* keycode, int* mask) {
  int m = CurrentModifierMask(false);

  int special = 0;
  switch (vk) {
    case VK_BACK: special = kXK_BackSpace; break;
    case VK_TAB: special = kXK_Tab; break;
    case VK_RETURN: special = kXK_Return; break;
    case VK_ESCAPE: special = kXK_Escape; break;
    case VK_DELETE: special = kXK_Delete; break;
    case VK_HOME: special = kXK_Home; break;
    case VK_LEFT: special = kXK_Left; break;
    case VK_UP: special = kXK_Up; break;
    case VK_RIGHT: special = kXK_Right; break;
    case VK_DOWN: special = kXK_Down; break;
    case VK_PRIOR: special = kXK_PageUp; break;
    case VK_NEXT: special = kXK_PageDown; break;
    case VK_END: special = kXK_End; break;
    case VK_F4: special = kXK_F4; break;
    default: break;
  }
  if (special) {
    *keycode = special;
    *mask = m;
    return true;
  }

  BYTE state[256];
  if (!GetKeyboardState(state)) return false;
  wchar_t buffer[4] = {0};
  UINT scan = static_cast<UINT>((lParam >> 16) & 0xFF);
  int count = ToUnicode(static_cast<UINT>(vk), scan, state, buffer, 4, 0);
  if (count > 0 && buffer[0] >= 0x20 && buffer[0] <= 0x7E) {
    *keycode = buffer[0];
    *mask = m;
    return true;
  }
  return false;
}

bool IsAsciiLetter(int keycode) {
  return (keycode >= 'a' && keycode <= 'z') || (keycode >= 'A' && keycode <= 'Z');
}

struct PairedMatch {
  wchar_t open = 0;
  wchar_t close = 0;
  bool isOpening = false;
};

bool LookupPairedBracket(wchar_t ch, bool chinesePunct, PairedMatch* out) {
  switch (ch) {
    case L'(': *out = {chinesePunct ? L'\uFF08' : L'(', chinesePunct ? L'\uFF09' : L')', true}; return true;
    case L')': *out = {chinesePunct ? L'\uFF08' : L'(', chinesePunct ? L'\uFF09' : L')', false}; return true;
    case L'[': *out = {chinesePunct ? L'\u3010' : L'[', chinesePunct ? L'\u3011' : L']', true}; return true;
    case L']': *out = {chinesePunct ? L'\u3010' : L'[', chinesePunct ? L'\u3011' : L']', false}; return true;
    case L'{': *out = {chinesePunct ? L'\u300C' : L'{', chinesePunct ? L'\u300D' : L'}', true}; return true;
    case L'}': *out = {chinesePunct ? L'\u300C' : L'{', chinesePunct ? L'\u300D' : L'}', false}; return true;
    default: return false;
  }
}

bool IsMatchingEmptyPair(wchar_t before, wchar_t after) {
  static const wchar_t kOpen[] = {L'(', L'[', L'{', L'\uFF08', L'\u3010', L'\u300C', L'\u300E',
                                  L'\u300A', L'\u3008', L'\u201C', L'\u2018', L'\u3014', L'\u3016'};
  static const wchar_t kClose[] = {L')', L']', L'}', L'\uFF09', L'\u3011', L'\u300D', L'\u300F',
                                   L'\u300B', L'\u3009', L'\u201D', L'\u2019', L'\u3015', L'\u3017'};
  for (size_t i = 0; i < _countof(kOpen); ++i) {
    if (before == kOpen[i] && after == kClose[i]) return true;
  }
  return false;
}

class EditSession : public ITfEditSession {
 public:
  explicit EditSession(std::function<HRESULT(TfEditCookie)> work) : _work(std::move(work)) {}

  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
    if (!ppv) return E_POINTER;
    if (riid == IID_IUnknown || riid == IID_ITfEditSession) {
      *ppv = static_cast<ITfEditSession*>(this);
      AddRef();
      return S_OK;
    }
    *ppv = nullptr;
    return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&_refCount); }
  STDMETHODIMP_(ULONG) Release() override {
    LONG count = InterlockedDecrement(&_refCount);
    if (count == 0) delete this;
    return count;
  }
  STDMETHODIMP DoEditSession(TfEditCookie ec) override { return _work(ec); }

 private:
  LONG _refCount = 1;
  std::function<HRESULT(TfEditCookie)> _work;
};

HRESULT RunEditSession(ITfContext* context, TfClientId clientId, std::function<HRESULT(TfEditCookie)> work,
                       bool syncOnly = false) {
  auto* session = new EditSession(std::move(work));
  HRESULT result = S_OK;
  DWORD flags = syncOnly ? (TF_ES_SYNC | TF_ES_READWRITE) : (TF_ES_ASYNCDONTCARE | TF_ES_READWRITE);
  HRESULT hr = context->RequestEditSession(clientId, session, flags, &result);
  session->Release();
  if (FAILED(hr)) return hr;
  return result;
}

HRESULT InsertTextAtSelection(ITfContext* context, TfEditCookie ec, const std::wstring& text) {
  ITfInsertAtSelection* insert = nullptr;
  HRESULT hr = context->QueryInterface(IID_ITfInsertAtSelection, reinterpret_cast<void**>(&insert));
  if (FAILED(hr) || !insert) return FAILED(hr) ? hr : E_FAIL;
  ITfRange* range = nullptr;
  hr = insert->InsertTextAtSelection(ec, 0, text.c_str(), static_cast<LONG>(text.size()), &range);
  if (range) range->Release();
  insert->Release();
  return hr;
}

}  // namespace

CTextService::CTextService() : _clientExe(DetectClientExeName()) {
  InterlockedIncrement(&g_dllRefCount);
  _clientActionMsg = RegisterWindowMessageW(zime::kClientActionMessageName);
}

std::wstring CTextService::DetectClientExeName() {
  wchar_t path[MAX_PATH] = {};
  if (!GetModuleFileNameW(nullptr, path, MAX_PATH)) return {};
  std::wstring s = path;
  size_t slash = s.find_last_of(L"\\/");
  return slash == std::wstring::npos ? s : s.substr(slash + 1);
}

LRESULT CALLBACK CTextService::MsgWndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam) {
  auto* self = reinterpret_cast<CTextService*>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  if (self && self->_clientActionMsg && msg == self->_clientActionMsg) {
    if (wParam == zime::kClientActionSelectCandidate) {
      self->HandleCandidateSelected(static_cast<int>(lParam));
    } else if (wParam == zime::kClientActionChangePage) {
      self->HandleCandidatePageChanged(lParam != 0);
    } else if (wParam == zime::kClientActionDeleteCandidate) {
      self->HandleCandidateDeleted(static_cast<int>(lParam));
    }
    return 0;
  }
  return DefWindowProcW(hwnd, msg, wParam, lParam);
}

void CTextService::EnsureMessageWindow() {
  if (_msgHwnd) return;
  static bool registered = false;
  if (!registered) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.lpfnWndProc = MsgWndProc;
    wc.hInstance = g_hInstance;
    wc.lpszClassName = kClientMsgClass;
    RegisterClassExW(&wc);
    registered = true;
  }
  _msgHwnd = CreateWindowExW(0, kClientMsgClass, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr, g_hInstance, nullptr);
  if (_msgHwnd) {
    SetWindowLongPtrW(_msgHwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
  }
}

void CTextService::DestroyMessageWindow() {
  if (_msgHwnd) {
    SetWindowLongPtrW(_msgHwnd, GWLP_USERDATA, 0);
    DestroyWindow(_msgHwnd);
    _msgHwnd = nullptr;
  }
}

STDMETHODIMP CTextService::QueryInterface(REFIID riid, void** ppv) {
  if (!ppv) return E_POINTER;
  if (riid == IID_IUnknown || riid == IID_ITfTextInputProcessor || riid == IID_ITfTextInputProcessorEx) {
    *ppv = static_cast<ITfTextInputProcessorEx*>(this);
  } else if (riid == IID_ITfThreadMgrEventSink) {
    *ppv = static_cast<ITfThreadMgrEventSink*>(this);
  } else if (riid == IID_ITfKeyEventSink) {
    *ppv = static_cast<ITfKeyEventSink*>(this);
  } else if (riid == IID_ITfCompositionSink) {
    *ppv = static_cast<ITfCompositionSink*>(this);
  } else {
    *ppv = nullptr;
    return E_NOINTERFACE;
  }
  AddRef();
  return S_OK;
}

STDMETHODIMP_(ULONG) CTextService::AddRef() {
  return InterlockedIncrement(&_refCount);
}

STDMETHODIMP_(ULONG) CTextService::Release() {
  LONG count = InterlockedDecrement(&_refCount);
  if (count == 0) {
    InterlockedDecrement(&g_dllRefCount);
    delete this;
  }
  return count;
}

STDMETHODIMP CTextService::Activate(ITfThreadMgr* ptim, TfClientId tid) {
  return ActivateEx(ptim, tid, 0);
}

STDMETHODIMP CTextService::ActivateEx(ITfThreadMgr* ptim, TfClientId tid, DWORD dwFlags) {
  if (!ptim) return E_INVALIDARG;
  _threadMgr = ptim;
  _threadMgr->AddRef();
  _clientId = tid;
  _focusLost = false;
  _shiftDownSolo = false;

  EnsureMessageWindow();

  ITfSource* source = nullptr;
  if (SUCCEEDED(_threadMgr->QueryInterface(IID_ITfSource, reinterpret_cast<void**>(&source))) && source) {
    source->AdviseSink(IID_ITfThreadMgrEventSink, static_cast<ITfThreadMgrEventSink*>(this),
                       &_threadMgrEventSinkCookie);
    source->Release();
  }
  HRESULT keyHr = E_NOINTERFACE;
  if (SUCCEEDED(_threadMgr->QueryInterface(IID_ITfKeystrokeMgr, reinterpret_cast<void**>(&_keystrokeMgr))) &&
      _keystrokeMgr) {
    keyHr = _keystrokeMgr->AdviseKeyEventSink(_clientId, static_cast<ITfKeyEventSink*>(this), TRUE);
  }
  CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfileMgr,
                   reinterpret_cast<void**>(&_profileMgr));
  InitLangBar();
  ZimeLog(L"[tsf] ActivateEx tid=%u exe=%s adviseKey=0x%08X", tid, _clientExe.c_str(), keyHr);
  return S_OK;
}

bool CTextService::IsActiveProfile() {
  if (!_profileMgr) return true;
  TF_INPUTPROCESSORPROFILE profile = {};
  HRESULT hr = _profileMgr->GetActiveProfile(GUID_TFCAT_TIP_KEYBOARD, &profile);
  if (FAILED(hr)) return true;
  return profile.clsid == kClsidZimeTextService && profile.guidProfile == kGuidZimeProfile;
}

STDMETHODIMP CTextService::Deactivate() {
  ZimeLog(L"[tsf] Deactivate exe=%s", _clientExe.c_str());
  UninitLangBar();
  CancelComposition();
  DestroyMessageWindow();
  if (_profileMgr) {
    _profileMgr->Release();
    _profileMgr = nullptr;
  }
  if (_keystrokeMgr) {
    _keystrokeMgr->UnadviseKeyEventSink(_clientId);
    _keystrokeMgr->Release();
    _keystrokeMgr = nullptr;
  }
  if (_threadMgr) {
    if (_threadMgrEventSinkCookie != TF_INVALID_COOKIE) {
      ITfSource* source = nullptr;
      if (SUCCEEDED(_threadMgr->QueryInterface(IID_ITfSource, reinterpret_cast<void**>(&source))) && source) {
        source->UnadviseSink(_threadMgrEventSinkCookie);
        source->Release();
      }
      _threadMgrEventSinkCookie = TF_INVALID_COOKIE;
    }
    _threadMgr->Release();
    _threadMgr = nullptr;
  }
  if (_session) {
    _ipc.HideUi(_session);
    _ipc.DestroySession(_session);
    _session = 0;
  }
  _ipc.Disconnect();
  if (_composition) {
    _composition->Release();
    _composition = nullptr;
  }
  if (_lastContext) {
    _lastContext->Release();
    _lastContext = nullptr;
  }
  return S_OK;
}

STDMETHODIMP CTextService::OnSetFocus(ITfDocumentMgr* pdimFocus, ITfDocumentMgr* pdimPrevFocus) {
  _focusLost = (pdimFocus == nullptr);
  _shiftDownSolo = false;
  if (!pdimFocus || _composition) {
    CancelComposition();
  }
  if (pdimFocus && (_session || IsActiveProfile())) {
    bool prevAscii = _lastAsciiMode;
    bool hadSession = (_session != 0);
    zime::RimeSnapshot snap;
    zime::UiConfig ui;
    bool uiUpdated = false;
    if (_ipc.FocusIn(&_session, _clientExe, &snap, &ui, &uiUpdated)) {
      _lastAsciiMode = snap.asciiMode;
      _lastComposing = snap.composing;
      if (uiUpdated) {
        _configRevision = ui.revision;
        _uiConfig = ui;
      }
      UpdateCompartmentState(snap.asciiMode);
      if (hadSession && snap.asciiMode != prevAscii) {
        _ipc.ShowToast(_session, _lastCaretRect, snap.asciiMode ? L"\u82F1" : L"\u4E2D");
      }
    }
  }
  return S_OK;
}

uint64_t CTextService::EnsureSession() {
  if (_session) return _session;
  zime::RimeSnapshot snap;
  zime::UiConfig ui;
  if (!_ipc.CreateSession(_clientExe, &_session, &snap, &ui)) {
    return 0;
  }
  _lastAsciiMode = snap.asciiMode;
  _lastComposing = snap.composing;
  _configRevision = ui.revision;
  _uiConfig = ui;
  UpdateCompartmentState(snap.asciiMode);
  ZimeLog(L"[tsf] connected ipc session=%llu exe=%s ascii=%d", static_cast<unsigned long long>(_session),
          _clientExe.c_str(), _lastAsciiMode ? 1 : 0);
  return _session;
}

void CTextService::SyncUiConfigIfNeeded(uint32_t serverRevision) {
  if (serverRevision == 0 || serverRevision == _configRevision) return;
  zime::UiConfig ui;
  if (_ipc.GetUiConfig(&ui)) {
    _configRevision = ui.revision;
    _uiConfig = ui;
  }
}

void CTextService::UpdateCompartmentState(bool asciiMode) {
  if (!_threadMgr) return;
  ITfCompartmentMgr* compMgr = nullptr;
  if (FAILED(_threadMgr->QueryInterface(IID_ITfCompartmentMgr, reinterpret_cast<void**>(&compMgr))) || !compMgr) {
    return;
  }
  auto setDword = [&](REFGUID guid, LONG val) {
    ITfCompartment* comp = nullptr;
    if (SUCCEEDED(compMgr->GetCompartment(guid, &comp)) && comp) {
      VARIANT v;
      VariantInit(&v);
      v.vt = VT_I4;
      v.lVal = val;
      comp->SetValue(_clientId, &v);
      comp->Release();
    }
  };
  setDword(GUID_COMPARTMENT_KEYBOARD_OPENCLOSE, asciiMode ? 0 : 1);
  setDword(GUID_COMPARTMENT_KEYBOARD_INPUTMODE_CONVERSION,
           asciiMode ? TF_CONVERSIONMODE_ALPHANUMERIC : (TF_CONVERSIONMODE_NATIVE | TF_CONVERSIONMODE_FULLSHAPE));
  compMgr->Release();
  if (_langBarBtn) {
    _langBarBtn->UpdateMode(asciiMode, _uiConfig.traditionalOutput, _uiConfig.chinesePunctuation);
  }
}

void CTextService::InitLangBar() {
  if (!_threadMgr || _langBarBtn) return;
  if (FAILED(_threadMgr->QueryInterface(IID_ITfLangBarItemMgr, reinterpret_cast<void**>(&_langBarMgr))) ||
      !_langBarMgr) {
    return;
  }
  _langBarBtn = new zime::LangBarButton(
      [this](zime::LangBarButton::Action action, POINT pt) { HandleLangBarAction(action, pt); });
  HRESULT hr = _langBarMgr->AddItem(_langBarBtn);
  ZimeLog(L"[langbar] AddItem exe=%s hr=0x%08X", _clientExe.c_str(), hr);
  if (FAILED(hr)) {
    _langBarBtn->Release();
    _langBarBtn = nullptr;
    _langBarMgr->Release();
    _langBarMgr = nullptr;
    return;
  }
  _langBarBtn->Show(TRUE);
}

void CTextService::UninitLangBar() {
  if (_langBarMgr && _langBarBtn) {
    _langBarMgr->RemoveItem(_langBarBtn);
  }
  if (_langBarBtn) {
    _langBarBtn->Cleanup();
    _langBarBtn->Release();
    _langBarBtn = nullptr;
  }
  if (_langBarMgr) {
    _langBarMgr->Release();
    _langBarMgr = nullptr;
  }
}

void CTextService::HandleLangBarAction(zime::LangBarButton::Action action, POINT pt) {
  switch (action) {
    case zime::LangBarButton::Action::kShowContextMenu: {
      if (!_ipc.ShowContextMenu(pt.x, pt.y)) {
        // Fallback if server is offline: show a lightweight popup owned by our thread's _msgHwnd.
        EnsureMessageWindow();
        if (_msgHwnd) {
          HMENU menu = CreatePopupMenu();
          if (menu) {
            AppendMenuW(menu, MF_STRING, 1, L"\u6253\u5f00 ZIME Hub");
            SetMenuDefaultItem(menu, 1, FALSE);
            SetForegroundWindow(_msgHwnd);
            UINT cmd = TrackPopupMenuEx(menu, TPM_NONOTIFY | TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_BOTTOMALIGN, pt.x,
                                        pt.y, _msgHwnd, nullptr);
            PostMessageW(_msgHwnd, WM_NULL, 0, 0);
            DestroyMenu(menu);
            if (cmd == 1) HandleLangBarAction(zime::LangBarButton::Action::kOpenHub, pt);
          }
        }
      }
      break;
    }
    case zime::LangBarButton::Action::kOpenHub: {
      // Ask zime_server.exe (non-sandboxed desktop process) to wake/launch ZIME Hub first!
      if (!_ipc.OpenHub()) {
        wchar_t path[MAX_PATH] = {};
        std::wstring dir;
        if (GetModuleFileNameW(g_hInstance, path, MAX_PATH)) {
          dir = path;
          size_t s = dir.find_last_of(L"\\/");
          if (s != std::wstring::npos) dir = dir.substr(0, s);
        }
        zime::IpcClient::OpenOrActivateZimeHub(dir);
      }
      break;
    }
    case zime::LangBarButton::Action::kToggleAscii: {
      uint64_t sid = EnsureSession();
      if (!sid) break;
      zime::RimeSnapshot snap;
      if (_ipc.SetAsciiMode(&_session, !_lastAsciiMode, &snap)) {
        _lastAsciiMode = snap.asciiMode;
        UpdateCompartmentState(snap.asciiMode);
        ShowModeBadge(_lastContext, snap.asciiMode ? L"\u82F1" : L"\u4E2D");
      }
      break;
    }
    case zime::LangBarButton::Action::kToggleTraditional: {
      uint64_t sid = EnsureSession();
      if (!sid) break;
      zime::RimeSnapshot snap;
      zime::UiConfig ui;
      if (_ipc.ToggleOption(&_session, L"traditionalize", &snap, &ui)) {
        _configRevision = ui.revision;
        _uiConfig = ui;
        UpdateCompartmentState(_lastAsciiMode);
        ShowModeBadge(_lastContext, ui.traditionalOutput ? L"\u7E41" : L"\u7B80");
      }
      break;
    }
    case zime::LangBarButton::Action::kTogglePunct: {
      uint64_t sid = EnsureSession();
      if (!sid) break;
      zime::RimeSnapshot snap;
      zime::UiConfig ui;
      if (_ipc.ToggleOption(&_session, L"ascii_punct", &snap, &ui)) {
        _configRevision = ui.revision;
        _uiConfig = ui;
        UpdateCompartmentState(_lastAsciiMode);
        ShowModeBadge(_lastContext, ui.chinesePunctuation ? L"\u3002" : L".,");
      }
      break;
    }
    case zime::LangBarButton::Action::kRedeploy:
      _ipc.Deploy();
      break;
  }
}

void CTextService::ShowModeBadge(ITfContext* context, const std::wstring& badge) {
  RECT caret = _lastCaretRect;
  if (context) {
    context->AddRef();
    std::shared_ptr<ITfContext> ctxRef(context, [](ITfContext* c) { if (c) c->Release(); });
    RunEditSession(
        ctxRef.get(), _clientId,
        [ctxRef, &caret](TfEditCookie ec) -> HRESULT {
          TF_SELECTION sel = {};
          ULONG fetched = 0;
          if (SUCCEEDED(ctxRef->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &fetched)) && fetched > 0 &&
              sel.range) {
            ITfContextView* view = nullptr;
            if (SUCCEEDED(ctxRef->GetActiveView(&view)) && view) {
              BOOL clipped = FALSE;
              RECT r = {};
              if (SUCCEEDED(view->GetTextExt(ec, sel.range, &r, &clipped))) {
                caret = r;
              }
              view->Release();
            }
            sel.range->Release();
          }
          return S_OK;
        },
        true);
  }
  _lastCaretRect = caret;
  _ipc.ShowToast(_session, caret, badge);
}

bool CTextService::TryHandlePairedSymbolKey(ITfContext* context, wchar_t ch) {
  if (!context || _composition || _lastComposing || _lastAsciiMode) return false;
  if (!_uiConfig.pairedSymbols) return false;

  PairedMatch pm;
  if (!LookupPairedBracket(ch, _uiConfig.chinesePunctuation, &pm)) return false;

  bool handled = false;
  context->AddRef();
  std::shared_ptr<ITfContext> ctxRef(context, [](ITfContext* c) { if (c) c->Release(); });
  RunEditSession(
      ctxRef.get(), _clientId,
      [ctxRef, pm, &handled](TfEditCookie ec) -> HRESULT {
        TF_SELECTION sel = {};
        ULONG fetched = 0;
        if (FAILED(ctxRef->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &fetched)) || fetched == 0 || !sel.range) {
          return S_OK;
        }
        BOOL empty = FALSE;
        sel.range->IsEmpty(ec, &empty);
        if (!empty) {
          sel.range->Release();
          return S_OK;
        }
        if (pm.isOpening) {
          wchar_t pair[2] = {pm.open, pm.close};
          if (SUCCEEDED(sel.range->SetText(ec, 0, pair, 2))) {
            sel.range->Collapse(ec, TF_ANCHOR_START);
            LONG shifted = 0;
            sel.range->ShiftStart(ec, 1, &shifted, nullptr);
            sel.range->ShiftEnd(ec, 1, &shifted, nullptr);
            sel.style.ase = TF_AE_NONE;
            sel.style.fInterimChar = FALSE;
            ctxRef->SetSelection(ec, 1, &sel);
            handled = true;
          }
        } else {
          ITfRange* peek = nullptr;
          if (SUCCEEDED(sel.range->Clone(&peek)) && peek) {
            LONG shifted = 0;
            peek->ShiftEnd(ec, 1, &shifted, nullptr);
            if (shifted == 1) {
              wchar_t nextCh[2] = {};
              ULONG cch = 0;
              if (SUCCEEDED(peek->GetText(ec, 0, nextCh, 1, &cch)) && cch == 1 && nextCh[0] == pm.close) {
                peek->Collapse(ec, TF_ANCHOR_END);
                TF_SELECTION nextSel = {};
                nextSel.range = peek;
                nextSel.style.ase = TF_AE_NONE;
                nextSel.style.fInterimChar = FALSE;
                ctxRef->SetSelection(ec, 1, &nextSel);
                handled = true;
              }
            }
            peek->Release();
          }
        }
        sel.range->Release();
        return S_OK;
      },
      true);
  return handled;
}

bool CTextService::TryHandlePairedBackspace(ITfContext* context) {
  if (!context || _composition || _lastComposing) return false;
  if (!_uiConfig.pairedSymbols) return false;

  bool handled = false;
  context->AddRef();
  std::shared_ptr<ITfContext> ctxRef(context, [](ITfContext* c) { if (c) c->Release(); });
  RunEditSession(
      ctxRef.get(), _clientId,
      [ctxRef, &handled](TfEditCookie ec) -> HRESULT {
        TF_SELECTION sel = {};
        ULONG fetched = 0;
        if (FAILED(ctxRef->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &fetched)) || fetched == 0 || !sel.range) {
          return S_OK;
        }
        BOOL empty = FALSE;
        sel.range->IsEmpty(ec, &empty);
        if (empty) {
          ITfRange* around = nullptr;
          if (SUCCEEDED(sel.range->Clone(&around)) && around) {
            LONG leftShift = 0, rightShift = 0;
            around->ShiftStart(ec, -1, &leftShift, nullptr);
            around->ShiftEnd(ec, 1, &rightShift, nullptr);
            if (leftShift == -1 && rightShift == 1) {
              wchar_t buf[3] = {};
              ULONG cch = 0;
              if (SUCCEEDED(around->GetText(ec, 0, buf, 2, &cch)) && cch == 2 &&
                  IsMatchingEmptyPair(buf[0], buf[1])) {
                if (SUCCEEDED(around->SetText(ec, 0, L"", 0))) {
                  around->Collapse(ec, TF_ANCHOR_START);
                  TF_SELECTION nextSel = {};
                  nextSel.range = around;
                  nextSel.style.ase = TF_AE_NONE;
                  nextSel.style.fInterimChar = FALSE;
                  ctxRef->SetSelection(ec, 1, &nextSel);
                  handled = true;
                }
              }
            }
            around->Release();
          }
        }
        sel.range->Release();
        return S_OK;
      },
      true);
  return handled;
}

void CTextService::CancelComposition() {
  if (_session) {
    _ipc.ClearComposition(_session);
    _ipc.HideUi(_session);
  }
  _lastComposing = false;
  if (_composition) {
    if (_lastContext) {
      _lastContext->AddRef();
      std::shared_ptr<ITfContext> ctxRef(_lastContext, [](ITfContext* c) { if (c) c->Release(); });
      AddRef();
      std::shared_ptr<CTextService> selfRef(this, [](CTextService* s) { if (s) s->Release(); });
      HRESULT hr = RunEditSession(ctxRef.get(), _clientId, [selfRef](TfEditCookie ec) -> HRESULT {
        if (selfRef->_composition) {
          ITfRange* range = nullptr;
          if (SUCCEEDED(selfRef->_composition->GetRange(&range)) && range) {
            range->SetText(ec, 0, L"", 0);
            range->Release();
          }
          selfRef->_composition->EndComposition(ec);
          selfRef->_composition->Release();
          selfRef->_composition = nullptr;
        }
        return S_OK;
      });
      if (FAILED(hr)) ZimeLog(L"[tsf] CancelComposition edit session failed 0x%08X", hr);
    } else {
      _composition->Release();
      _composition = nullptr;
    }
  }
}

STDMETHODIMP CTextService::OnTestKeyDown(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) {
  if (!pfEaten) return E_POINTER;
  *pfEaten = FALSE;
  if (!IsActiveProfile()) return S_OK;

  if (IsShiftVk(wParam)) {
    if ((lParam & (1 << 30)) == 0 && _uiConfig.shiftToggleAscii) {
      int m = CurrentModifierMask(false);
      _shiftDownSolo = ((m & (kControlMask | kMod1Mask | kSuperMask)) == 0);
    }
    return S_OK;
  }
  _shiftDownSolo = false;

  uint64_t session = EnsureSession();
  if (!session) return S_OK;

  int m = CurrentModifierMask(false);
  if ((m & kControlMask) && !(m & (kMod1Mask | kSuperMask))) {
    if (!(m & kShiftMask) && wParam == VK_OEM_PERIOD) { *pfEaten = TRUE; return S_OK; }
    if ((m & kShiftMask) && wParam == 'F') { *pfEaten = TRUE; return S_OK; }
    if ((m & kShiftMask) && wParam == VK_DELETE && (_composition || _lastComposing)) { *pfEaten = TRUE; return S_OK; }
    if (!(m & kShiftMask) && wParam == VK_OEM_3) { *pfEaten = TRUE; return S_OK; }
    return S_OK;
  }
  if (m & (kMod1Mask | kSuperMask)) return S_OK;

  int keycode = 0, mask = 0;
  if (!MapKeyToRime(wParam, lParam, &keycode, &mask)) return S_OK;

  if (_composition || _lastComposing) {
    *pfEaten = TRUE;
    return S_OK;
  }
  if (wParam == VK_BACK && _uiConfig.pairedSymbols) return S_OK;
  if (_lastAsciiMode) return S_OK;
  if (wParam == VK_F4) { *pfEaten = TRUE; return S_OK; }
  if (IsAsciiLetter(keycode)) { *pfEaten = TRUE; return S_OK; }
  if (keycode >= 0x21 && keycode <= 0x7E && !(keycode >= '0' && keycode <= '9')) {
    *pfEaten = TRUE;
    return S_OK;
  }
  return S_OK;
}

STDMETHODIMP CTextService::OnKeyDown(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) {
  if (!pfEaten) return E_POINTER;
  *pfEaten = FALSE;
  if (!IsActiveProfile()) return S_OK;
  if (IsShiftVk(wParam)) return S_OK;
  _shiftDownSolo = false;

  uint64_t session = EnsureSession();
  if (!session || !pic) return S_OK;

  int m = CurrentModifierMask(false);
  if ((m & kControlMask) && !(m & (kMod1Mask | kSuperMask))) {
    if (!(m & kShiftMask) && wParam == VK_OEM_PERIOD) {
      zime::RimeSnapshot snap;
      zime::UiConfig ui;
      if (_ipc.ToggleOption(&_session, L"ascii_punct", &snap, &ui)) {
        _configRevision = ui.revision;
        _uiConfig = ui;
        UpdateCompartmentState(_lastAsciiMode);
        ShowModeBadge(pic, ui.chinesePunctuation ? L"\u3002" : L".,");
      }
      *pfEaten = TRUE;
      return S_OK;
    }
    if ((m & kShiftMask) && wParam == 'F') {
      zime::RimeSnapshot snap;
      zime::UiConfig ui;
      if (_ipc.ToggleOption(&_session, L"traditionalize", &snap, &ui)) {
        _configRevision = ui.revision;
        _uiConfig = ui;
        UpdateCompartmentState(_lastAsciiMode);
        ShowModeBadge(pic, ui.traditionalOutput ? L"\u7E41" : L"\u7B80");
      }
      *pfEaten = TRUE;
      return S_OK;
    }
    if ((m & kShiftMask) && wParam == VK_DELETE && (_composition || _lastComposing)) {
      HandleCandidateDeleted(_lastHighlighted);
      *pfEaten = TRUE;
      return S_OK;
    }
    if (!(m & kShiftMask) && wParam == VK_OEM_3) {
      bool handled = false;
      zime::RimeSnapshot snap;
      uint32_t rev = 0;
      if (_ipc.ProcessKey(&_session, '`', kControlMask, static_cast<int>(wParam), _clientExe, &handled, &snap, &rev)) {
        SyncUiConfigIfNeeded(rev);
        _lastComposing = snap.composing;
        _lastHighlighted = snap.highlighted;
        if (_lastContext != pic) {
          if (_lastContext) _lastContext->Release();
          _lastContext = pic;
          if (_lastContext) _lastContext->AddRef();
        }
        ApplySnapshot(pic, snap);
        *pfEaten = TRUE;
      }
      return S_OK;
    }
    return S_OK;
  }
  if (m & (kMod1Mask | kSuperMask)) return S_OK;

  int keycode = 0, mask = 0;
  if (!MapKeyToRime(wParam, lParam, &keycode, &mask)) return S_OK;

  if (!_composition && !_lastComposing) {
    if (wParam == VK_BACK && TryHandlePairedBackspace(pic)) { *pfEaten = TRUE; return S_OK; }
    if (keycode >= 0x20 && keycode <= 0x7E && TryHandlePairedSymbolKey(pic, static_cast<wchar_t>(keycode))) {
      *pfEaten = TRUE;
      return S_OK;
    }
  }

  bool handled = false;
  zime::RimeSnapshot snapshot;
  uint32_t rev = 0;
  if (!_ipc.ProcessKey(&_session, keycode, mask, static_cast<int>(wParam), _clientExe, &handled, &snapshot, &rev)) {
    // Server momentarily restarting/unavailable: clear any dangling composition state so keys are never swallowed.
    _session = 0;
    if (_composition || _lastComposing) {
      CancelComposition();
    }
    return S_OK;
  }
  SyncUiConfigIfNeeded(rev);
  bool prevAscii = _lastAsciiMode;
  _lastAsciiMode = snapshot.asciiMode;
  _lastComposing = snapshot.composing;
  _lastHighlighted = snapshot.highlighted;
  UpdateCompartmentState(snapshot.asciiMode);
  if (snapshot.asciiMode != prevAscii) {
    ShowModeBadge(pic, snapshot.asciiMode ? L"\u82F1" : L"\u4E2D");
  }

  if (snapshot.hasCommit) ZimeLog(L"[tsf] commit [%ls]", snapshot.commit.c_str());

  bool eaten = handled || snapshot.composing || snapshot.hasCommit || !snapshot.candidates.empty() ||
               _composition != nullptr;
  if (!eaten) return S_OK;
  *pfEaten = TRUE;

  if (_lastContext != pic) {
    if (_lastContext) _lastContext->Release();
    _lastContext = pic;
    if (_lastContext) _lastContext->AddRef();
  }
  ApplySnapshot(pic, snapshot);
  return S_OK;
}

STDMETHODIMP CTextService::OnTestKeyUp(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) {
  if (pfEaten) *pfEaten = FALSE;
  if (!IsActiveProfile()) return S_OK;
  if (IsShiftVk(wParam) && _shiftDownSolo && _uiConfig.shiftToggleAscii) {
    if (pfEaten) *pfEaten = TRUE;
  }
  return S_OK;
}

STDMETHODIMP CTextService::OnKeyUp(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) {
  if (pfEaten) *pfEaten = FALSE;
  if (!IsActiveProfile()) return S_OK;
  if (!IsShiftVk(wParam) || !_shiftDownSolo || !_uiConfig.shiftToggleAscii) return S_OK;
  _shiftDownSolo = false;

  uint64_t session = EnsureSession();
  if (!session || !pic) return S_OK;

  bool prevAscii = _lastAsciiMode;
  int ks = ShiftKeysym(wParam, lParam);
  int mask = CurrentModifierMask(true);
  bool handled = false;
  zime::RimeSnapshot snapshot;
  uint32_t rev = 0;
  _ipc.ProcessKey(&_session, ks, mask & ~kReleaseMask, static_cast<int>(wParam), _clientExe, &handled, &snapshot, &rev);
  if (_ipc.ProcessKey(&_session, ks, mask | kReleaseMask, static_cast<int>(wParam), _clientExe, &handled, &snapshot,
                      &rev)) {
    SyncUiConfigIfNeeded(rev);
    _lastAsciiMode = snapshot.asciiMode;
    _lastComposing = snapshot.composing;
    _lastHighlighted = snapshot.highlighted;
    UpdateCompartmentState(snapshot.asciiMode);
    if (snapshot.asciiMode != prevAscii) {
      ShowModeBadge(pic, snapshot.asciiMode ? L"\u82F1" : L"\u4E2D");
    }
    if (snapshot.hasCommit || _composition != nullptr || snapshot.composing) {
      if (_lastContext != pic) {
        if (_lastContext) _lastContext->Release();
        _lastContext = pic;
        if (_lastContext) _lastContext->AddRef();
      }
      ApplySnapshot(pic, snapshot);
    } else {
      _ipc.HideUi(_session);
    }
  }
  return S_OK;
}

void CTextService::HandleCandidateSelected(int indexOnPage) {
  if (!_session || !_lastContext) return;
  zime::RimeSnapshot snapshot;
  if (!_ipc.SelectCandidate(_session, indexOnPage, &snapshot)) {
    _session = 0;
    CancelComposition();
    return;
  }
  _lastAsciiMode = snapshot.asciiMode;
  _lastComposing = snapshot.composing;
  _lastHighlighted = snapshot.highlighted;
  ApplySnapshot(_lastContext, snapshot);
}

void CTextService::HandleCandidateDeleted(int indexOnPage) {
  if (!_session || !_lastContext) return;
  zime::RimeSnapshot snapshot;
  if (!_ipc.DeleteCandidate(_session, indexOnPage, &snapshot)) {
    _session = 0;
    CancelComposition();
    return;
  }
  _lastAsciiMode = snapshot.asciiMode;
  _lastComposing = snapshot.composing;
  _lastHighlighted = snapshot.highlighted;
  ApplySnapshot(_lastContext, snapshot);
}

void CTextService::HandleCandidatePageChanged(bool backward) {
  if (!_session || !_lastContext) return;
  zime::RimeSnapshot snapshot;
  if (!_ipc.ChangePage(_session, backward, &snapshot)) {
    _session = 0;
    CancelComposition();
    return;
  }
  _lastAsciiMode = snapshot.asciiMode;
  _lastComposing = snapshot.composing;
  _lastHighlighted = snapshot.highlighted;
  ApplySnapshot(_lastContext, snapshot);
}

void CTextService::ApplySnapshot(ITfContext* context, const zime::RimeSnapshot& snapshot) {
  auto state = std::make_shared<zime::RimeSnapshot>(snapshot);
  auto caretRect = std::make_shared<RECT>(RECT{0, 0, 0, 0});
  context->AddRef();
  std::shared_ptr<ITfContext> ctxRef(context, [](ITfContext* c) { if (c) c->Release(); });
  AddRef();
  std::shared_ptr<CTextService> selfRef(this, [](CTextService* s) { if (s) s->Release(); });
  HRESULT hr = RunEditSession(ctxRef.get(), _clientId, [selfRef, ctxRef, state, caretRect](TfEditCookie ec) -> HRESULT {
    return selfRef->ApplyInEditSession(ctxRef.get(), ec, *state, caretRect.get());
  });
  if (FAILED(hr)) {
    ZimeLog(L"[tsf] ApplySnapshot edit session failed 0x%08X", hr);
  }
}

HRESULT CTextService::ApplyInEditSession(ITfContext* context, TfEditCookie ec, const zime::RimeSnapshot& snapshot,
                                         RECT* caretRect) {
  const bool wantPreedit = !snapshot.preedit.empty();
  const bool floatingOnly = _uiConfig.floatingPreedit;
  const bool hasCommit = snapshot.hasCommit && !snapshot.commit.empty();

  if (hasCommit) {
    if (_composition) {
      ITfRange* range = nullptr;
      HRESULT hr = _composition->GetRange(&range);
      if (SUCCEEDED(hr) && range) {
        hr = range->SetText(ec, 0, snapshot.commit.c_str(), static_cast<LONG>(snapshot.commit.size()));
        if (SUCCEEDED(hr)) {
          range->Collapse(ec, TF_ANCHOR_END);
          TF_SELECTION sel = {};
          sel.range = range;
          sel.style.ase = TF_AE_NONE;
          sel.style.fInterimChar = FALSE;
          context->SetSelection(ec, 1, &sel);
        }
        range->Release();
      }
      _composition->EndComposition(ec);
      _composition->Release();
      _composition = nullptr;
      if (FAILED(hr)) {
        ZimeLog(L"[tsf] commit via composition range failed 0x%08X", hr);
        return hr;
      }
    } else {
      HRESULT hr = InsertTextAtSelection(context, ec, snapshot.commit);
      if (FAILED(hr)) {
        ZimeLog(L"[tsf] commit insert failed 0x%08X", hr);
        return hr;
      }
    }
  } else if (!wantPreedit && _composition) {
    ITfRange* range = nullptr;
    if (SUCCEEDED(_composition->GetRange(&range)) && range) {
      range->SetText(ec, 0, L"", 0);
      range->Release();
    }
    _composition->EndComposition(ec);
    _composition->Release();
    _composition = nullptr;
  }

  if (wantPreedit) {
    ITfRange* range = nullptr;
    if (!_composition) {
      ITfInsertAtSelection* insert = nullptr;
      HRESULT hr = E_FAIL;
      if (SUCCEEDED(context->QueryInterface(IID_ITfInsertAtSelection, reinterpret_cast<void**>(&insert))) && insert) {
        hr = insert->InsertTextAtSelection(ec, TF_IAS_QUERYONLY, L"", 0, &range);
        insert->Release();
      }
      if (FAILED(hr) || !range) {
        TF_SELECTION sel = {};
        ULONG fetched = 0;
        hr = context->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &fetched);
        if (SUCCEEDED(hr) && fetched > 0 && sel.range) {
          range = sel.range;
        }
      }
      if (FAILED(hr) || !range) {
        ZimeLog(L"[tsf] acquire insertion range failed 0x%08X", hr);
        return FAILED(hr) ? hr : E_FAIL;
      }
      range->Collapse(ec, TF_ANCHOR_START);
      ITfContextComposition* contextComposition = nullptr;
      if (FAILED(context->QueryInterface(IID_ITfContextComposition, reinterpret_cast<void**>(&contextComposition))) ||
          !contextComposition) {
        range->Release();
        return E_FAIL;
      }
      hr = contextComposition->StartComposition(ec, range, static_cast<ITfCompositionSink*>(this), &_composition);
      contextComposition->Release();
      if (FAILED(hr) || !_composition) {
        range->Release();
        return FAILED(hr) ? hr : E_FAIL;
      }
    } else {
      HRESULT hr = _composition->GetRange(&range);
      if (FAILED(hr) || !range) return FAILED(hr) ? hr : E_FAIL;
    }

    const std::wstring inlineText = floatingOnly ? L"" : snapshot.preedit;
    HRESULT setHr = range->SetText(ec, 0, inlineText.c_str(), static_cast<LONG>(inlineText.size()));
    if (FAILED(setHr)) ZimeLog(L"[tsf] SetText preedit failed 0x%08X", setHr);
    if (SUCCEEDED(setHr)) {
      ITfRange* caretPos = nullptr;
      if (SUCCEEDED(range->Clone(&caretPos)) && caretPos) {
        caretPos->Collapse(ec, TF_ANCHOR_END);
        TF_SELECTION sel = {};
        sel.range = caretPos;
        sel.style.ase = TF_AE_NONE;
        sel.style.fInterimChar = FALSE;
        context->SetSelection(ec, 1, &sel);
        caretPos->Release();
      }
    }

    ITfContextView* view = nullptr;
    if (SUCCEEDED(context->GetActiveView(&view)) && view) {
      ITfRange* caretRange = nullptr;
      if (SUCCEEDED(range->Clone(&caretRange)) && caretRange) {
        caretRange->Collapse(ec, TF_ANCHOR_END);
        BOOL clipped = FALSE;
        RECT rect = {0, 0, 0, 0};
        if (SUCCEEDED(view->GetTextExt(ec, caretRange, &rect, &clipped))) {
          *caretRect = rect;
          _lastCaretRect = rect;
        }
        caretRange->Release();
      }
      view->Release();
    }
    range->Release();
  }

  if (wantPreedit && (!snapshot.candidates.empty() || _uiConfig.showPreedit)) {
    EnsureMessageWindow();
    _ipc.UpdateUi(_session, _msgHwnd, *caretRect);
  } else {
    _ipc.HideUi(_session);
  }
  return S_OK;
}

STDMETHODIMP CTextService::OnCompositionTerminated(TfEditCookie ecWrite, ITfComposition* pComposition) {
  ZimeLog(L"[tsf] OnCompositionTerminated");
  if (pComposition && pComposition == _composition) {
    pComposition->Release();
    _composition = nullptr;
  }
  if (_session) {
    _ipc.ClearComposition(_session);
    _ipc.HideUi(_session);
  }
  _lastComposing = false;
  return S_OK;
}
