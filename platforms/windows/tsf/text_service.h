#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <msctf.h>
#include <cstdint>
#include <string>

#include "../common/ipc_protocol.h"
#include "globals.h"
#include "ipc_client.h"
#include "lang_bar_button.h"

// Ultra-thin TSF forwarding shim (Weasel-style):
// Owns zero GDI candidate/toast UI; delegates all rendering & engine work to zime_server.exe
// and receives mouse click/paging/delete callbacks via a tiny HWND_MESSAGE relay window.
class CTextService : public ITfTextInputProcessorEx,
                     public ITfThreadMgrEventSink,
                     public ITfKeyEventSink,
                     public ITfCompositionSink {
 public:
  CTextService();

  // IUnknown
  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override;
  STDMETHODIMP_(ULONG) AddRef() override;
  STDMETHODIMP_(ULONG) Release() override;

  // ITfTextInputProcessor
  STDMETHODIMP Activate(ITfThreadMgr* ptim, TfClientId tid) override;
  STDMETHODIMP Deactivate() override;

  // ITfTextInputProcessorEx
  STDMETHODIMP ActivateEx(ITfThreadMgr* ptim, TfClientId tid, DWORD dwFlags) override;

  // ITfThreadMgrEventSink
  STDMETHODIMP OnInitDocumentMgr(ITfDocumentMgr* pdim) override { return S_OK; }
  STDMETHODIMP OnUninitDocumentMgr(ITfDocumentMgr* pdim) override { return S_OK; }
  STDMETHODIMP OnSetFocus(ITfDocumentMgr* pdimFocus, ITfDocumentMgr* pdimPrevFocus) override;
  STDMETHODIMP OnPushContext(ITfContext* pic) override { return S_OK; }
  STDMETHODIMP OnPopContext(ITfContext* pic) override { return S_OK; }

  // ITfKeyEventSink
  STDMETHODIMP OnSetFocus(BOOL fForeground) override { return S_OK; }
  STDMETHODIMP OnTestKeyDown(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) override;
  STDMETHODIMP OnKeyDown(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) override;
  STDMETHODIMP OnTestKeyUp(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) override;
  STDMETHODIMP OnKeyUp(ITfContext* pic, WPARAM wParam, LPARAM lParam, BOOL* pfEaten) override;
  STDMETHODIMP OnPreservedKey(ITfContext* pic, REFGUID rguid, BOOL* pfEaten) override {
    if (pfEaten) *pfEaten = FALSE;
    return S_OK;
  }

  // ITfCompositionSink
  STDMETHODIMP OnCompositionTerminated(TfEditCookie ecWrite, ITfComposition* pComposition) override;

 private:
  ~CTextService() = default;

  static LRESULT CALLBACK MsgWndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam);
  void EnsureMessageWindow();
  void DestroyMessageWindow();

  uint64_t EnsureSession();
  bool IsActiveProfile();
  void SyncUiConfigIfNeeded(uint32_t serverRevision);
  void ApplySnapshot(ITfContext* context, const zime::RimeSnapshot& snapshot);
  HRESULT ApplyInEditSession(ITfContext* context, TfEditCookie ec, const zime::RimeSnapshot& snapshot,
                             RECT* caretRect);
  void CancelComposition();
  void UpdateCompartmentState(bool asciiMode);
  void ShowModeBadge(ITfContext* context, const std::wstring& badge);
  bool TryHandlePairedSymbolKey(ITfContext* context, wchar_t ch);
  bool TryHandlePairedBackspace(ITfContext* context);
  void HandleCandidateSelected(int indexOnPage);
  void HandleCandidateDeleted(int indexOnPage);
  void HandleCandidatePageChanged(bool backward);
  void HandleLangBarAction(zime::LangBarButton::Action action, POINT pt);
  void InitLangBar();
  void UninitLangBar();
  static std::wstring DetectClientExeName();

  LONG _refCount = 1;
  ITfThreadMgr* _threadMgr = nullptr;
  DWORD _threadMgrEventSinkCookie = TF_INVALID_COOKIE;
  ITfKeystrokeMgr* _keystrokeMgr = nullptr;
  ITfInputProcessorProfileMgr* _profileMgr = nullptr;
  TfClientId _clientId = 0;

  zime::IpcClient _ipc;
  zime::UiConfig _uiConfig;
  uint64_t _session = 0;
  uint32_t _configRevision = 0;
  bool _lastAsciiMode = false;
  bool _lastComposing = false;
  int32_t _lastHighlighted = 0;
  bool _shiftDownSolo = false;
  std::wstring _clientExe;
  RECT _lastCaretRect = {0, 0, 0, 0};

  HWND _msgHwnd = nullptr;
  UINT _clientActionMsg = 0;

  ITfComposition* _composition = nullptr;
  ITfContext* _lastContext = nullptr;
  ITfLangBarItemMgr* _langBarMgr = nullptr;
  zime::LangBarButton* _langBarBtn = nullptr;
  bool _focusLost = false;
};
