#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <cstdint>
#include <mutex>
#include <string>

#include "../common/ipc_protocol.h"

namespace zime {

// Non-blocking Named Pipe client inside the thin zime_tsf.dll shim.
// NEVER sleeps or blocks host UI threads when zime_server.exe is offline or restarting.
class IpcClient {
 public:
  IpcClient();
  ~IpcClient();

  void Disconnect();

  bool CreateSession(const std::wstring& clientExe, uint64_t* sessionId, RimeSnapshot* snapshot, UiConfig* uiConfig);
  void DestroySession(uint64_t sessionId);
  bool FocusIn(uint64_t* sessionId, const std::wstring& clientExe, RimeSnapshot* snapshot, UiConfig* uiConfig,
               bool* uiUpdated);
  bool ProcessKey(uint64_t* sessionId, int keycode, int mask, int vk, const std::wstring& clientExe, bool* handled,
                  RimeSnapshot* snapshot, uint32_t* configRevision);
  bool SelectCandidate(uint64_t sessionId, int indexOnPage, RimeSnapshot* snapshot);
  bool DeleteCandidate(uint64_t sessionId, int indexOnPage, RimeSnapshot* snapshot);
  bool ToggleOption(uint64_t* sessionId, const std::wstring& optionName, RimeSnapshot* snapshot, UiConfig* uiConfig);
  bool SetAsciiMode(uint64_t* sessionId, bool asciiMode, RimeSnapshot* snapshot);
  bool Deploy();
  bool ChangePage(uint64_t sessionId, bool backward, RimeSnapshot* snapshot);
  bool ClearComposition(uint64_t sessionId);
  bool GetSnapshot(uint64_t sessionId, RimeSnapshot* snapshot);
  bool GetUiConfig(UiConfig* uiConfig);

  // Server-rendered UI commands (WeaselServer-style: CandidateWindow & ModeToast live in zime_server.exe)
  bool UpdateUi(uint64_t sessionId, HWND clientMsgHwnd, const RECT& caretRect);
  bool HideUi(uint64_t sessionId);
  bool ShowToast(uint64_t sessionId, const RECT& caretRect, const std::wstring& badge);
  bool OpenHub();
  bool ShowContextMenu(int x, int y);

  static void OpenOrActivateZimeHub(const std::wstring& moduleDir);

 private:
  bool SendAndReceiveLocked(const IpcRequest& req, IpcResponse* resp);
  bool TryOpenPipeNonBlockingLocked();
  void TryLaunchServerAsyncLocked();
  std::wstring ModuleDir() const;
  std::wstring ResolveServerExePath() const;

  std::mutex mutex_;
  HANDLE pipe_ = INVALID_HANDLE_VALUE;
  std::wstring pipeName_;
  uint64_t lastLaunchAttemptTick_ = 0;
  uint64_t nextConnectRetryTick_ = 0;
};

}  // namespace zime
