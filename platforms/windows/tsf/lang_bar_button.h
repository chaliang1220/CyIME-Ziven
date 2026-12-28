#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <msctf.h>
#include <ctfutb.h>
#include <functional>

#include "globals.h"

namespace zime {

// Windows 10/11 Taskbar Input Indicator (GUID_LBI_INPUTMODE) for ZIME.
// Mirrors Weasel's CLangBarItemButton (ITfLangBarItemButton + ITfSource only):
// - Left-click toggles Chinese/English mode
// - Right-click opens ZIME context menu (via InitMenu or server-relayed OnClick)
class LangBarButton : public ITfLangBarItemButton, public ITfSource {
 public:
  enum class Action {
    kToggleAscii,
    kOpenHub,
    kToggleTraditional,
    kTogglePunct,
    kRedeploy,
    kShowContextMenu,
  };

  using ActionCallback = std::function<void(Action, POINT)>;

  explicit LangBarButton(ActionCallback callback);

  // IUnknown
  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override;
  STDMETHODIMP_(ULONG) AddRef() override;
  STDMETHODIMP_(ULONG) Release() override;

  // ITfLangBarItem
  STDMETHODIMP GetInfo(TF_LANGBARITEMINFO* pInfo) override;
  STDMETHODIMP GetStatus(DWORD* pdwStatus) override;
  STDMETHODIMP Show(BOOL fShow) override;
  STDMETHODIMP GetTooltipString(BSTR* pbstrToolTip) override;

  // ITfLangBarItemButton
  STDMETHODIMP OnClick(TfLBIClick click, POINT pt, const RECT* prcArea) override;
  STDMETHODIMP InitMenu(ITfMenu* pMenu) override;
  STDMETHODIMP OnMenuSelect(UINT wID) override;
  STDMETHODIMP GetIcon(HICON* phIcon) override;
  STDMETHODIMP GetText(BSTR* pbstrText) override;

  // ITfSource
  STDMETHODIMP AdviseSink(REFIID riid, IUnknown* punk, DWORD* pdwCookie) override;
  STDMETHODIMP UnadviseSink(DWORD dwCookie) override;

  void UpdateMode(bool asciiMode, bool traditional, bool chinesePunct);
  void SetLangbarStatus(DWORD dwStatus, BOOL fSet);
  void Cleanup();

 private:
  ~LangBarButton();
  HICON CreateIndicatorIcon(bool asciiMode) const;

  LONG refCount_ = 1;
  DWORD status_ = 0;
  ITfLangBarItemSink* sink_ = nullptr;
  ActionCallback callback_;
  bool asciiMode_ = false;
  bool traditional_ = false;
  bool chinesePunct_ = true;
};

}  // namespace zime
