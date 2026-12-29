#include "ipc_client.h"

#include <shellapi.h>
#include <shlobj.h>

#include "globals.h"

namespace zime {

IpcClient::IpcClient() : pipeName_(GetServerPipeName()) {}

IpcClient::~IpcClient() {
  Disconnect();
}

std::wstring IpcClient::ModuleDir() const {
  wchar_t path[MAX_PATH] = {};
  if (!GetModuleFileNameW(g_hInstance, path, MAX_PATH)) return L".";
  std::wstring s = path;
  size_t slash = s.find_last_of(L"\\/");
  return slash == std::wstring::npos ? L"." : s.substr(0, slash);
}

std::wstring IpcClient::ResolveServerExePath() const {
  // Always prefer the canonical installed server path so even an older in-memory zime_tsf.dll
  // (e.g. archived during an upgrade) launches the latest zime_server.exe.
  wchar_t progFiles[MAX_PATH] = {};
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_PROGRAM_FILES, nullptr, 0, progFiles))) {
    std::wstring canonical = std::wstring(progFiles) + L"\\ZIME\\WinIME\\zime_server.exe";
    if (GetFileAttributesW(canonical.c_str()) != INVALID_FILE_ATTRIBUTES) {
      return canonical;
    }
  }
  return ModuleDir() + L"\\zime_server.exe";
}

void IpcClient::OpenOrActivateZimeHub(const std::wstring& moduleDir) {
  // 1. If ZIME Hub is already running (even hidden in the system tray), restore & focus it reliably.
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

  // 2. Otherwise locate the installed ZIME Hub executable.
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
  if (!moduleDir.empty()) {
    candidates.push_back(moduleDir + L"\\zime_control_center.exe");
    candidates.push_back(moduleDir + L"\\ZIMEHub.exe");
  }

  for (const auto& exe : candidates) {
    if (GetFileAttributesW(exe.c_str()) != INVALID_FILE_ATTRIBUTES) {
      ShellExecuteW(nullptr, L"open", exe.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
      return;
    }
  }

  // Fallback: open %APPDATA%\ZIME
  wchar_t appData[MAX_PATH] = {};
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_APPDATA, nullptr, 0, appData))) {
    std::wstring dir = std::wstring(appData) + L"\\ZIME";
    ShellExecuteW(nullptr, L"open", dir.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
  }
}

void IpcClient::Disconnect() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (pipe_ != INVALID_HANDLE_VALUE) {
    CloseHandle(pipe_);
    pipe_ = INVALID_HANDLE_VALUE;
  }
}

bool IpcClient::TryOpenPipeNonBlockingLocked() {
  if (pipe_ != INVALID_HANDLE_VALUE) return true;

  uint64_t now = GetTickCount64();
  if (now < nextConnectRetryTick_) return false;

  HANDLE h = CreateFileW(pipeName_.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
  if (h != INVALID_HANDLE_VALUE) {
    pipe_ = h;
    return true;
  }
  DWORD err = GetLastError();
  if (err == ERROR_PIPE_BUSY) {
    // Wait at most 30ms once for a busy pipe instance; never stall the UI thread.
    if (WaitNamedPipeW(pipeName_.c_str(), 30)) {
      h = CreateFileW(pipeName_.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
      if (h != INVALID_HANDLE_VALUE) {
        pipe_ = h;
        return true;
      }
    }
    return false;
  }

  // Server is not running yet (or mid-restart): launch it asynchronously and retry quickly (250ms).
  TryLaunchServerAsyncLocked();
  nextConnectRetryTick_ = now + 250;
  return false;
}

void IpcClient::TryLaunchServerAsyncLocked() {
  uint64_t now = GetTickCount64();
  if (now - lastLaunchAttemptTick_ < 3000) return;
  lastLaunchAttemptTick_ = now;

  std::wstring exePath = ResolveServerExePath();
  if (GetFileAttributesW(exePath.c_str()) == INVALID_FILE_ATTRIBUTES) {
    ZimeLog(L"[ipc] zime_server.exe not found at %s", exePath.c_str());
    return;
  }

  std::wstring workDir = exePath;
  size_t slash = workDir.find_last_of(L"\\/");
  if (slash != std::wstring::npos) workDir = workDir.substr(0, slash);

  STARTUPINFOW si = {};
  si.cb = sizeof(si);
  PROCESS_INFORMATION pi = {};
  std::wstring cmdLine = L"\"" + exePath + L"\"";
  BOOL ok = CreateProcessW(exePath.c_str(), cmdLine.data(), nullptr, nullptr, FALSE,
                           DETACHED_PROCESS | CREATE_NO_WINDOW, nullptr, workDir.c_str(), &si, &pi);
  if (ok) {
    ZimeLog(L"[ipc] launched zime_server.exe pid=%lu", pi.dwProcessId);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
  } else {
    ZimeLog(L"[ipc] launch zime_server.exe failed: %lu", GetLastError());
  }
}

bool IpcClient::SendAndReceiveLocked(const IpcRequest& req, IpcResponse* resp) {
  auto frame = SerializeRequest(req);
  for (int attempt = 0; attempt < 2; ++attempt) {
    if (pipe_ == INVALID_HANDLE_VALUE) {
      if (!TryOpenPipeNonBlockingLocked()) {
        return false;
      }
    }

    if (WritePipeFrame(pipe_, frame)) {
      std::vector<uint8_t> reply;
      if (ReadPipeFrame(pipe_, &reply) && DeserializeResponse(reply.data(), reply.size(), resp)) {
        return resp->ok;
      }
    }

    // Broken pipe -> close and allow one immediate reconnect attempt.
    if (pipe_ != INVALID_HANDLE_VALUE) {
      CloseHandle(pipe_);
      pipe_ = INVALID_HANDLE_VALUE;
    }
    nextConnectRetryTick_ = 0;
  }
  nextConnectRetryTick_ = GetTickCount64() + 250;
  return false;
}

bool IpcClient::CreateSession(const std::wstring& clientExe, uint64_t* sessionId, RimeSnapshot* snapshot,
                              UiConfig* uiConfig) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kCreateSession;
  req.text = clientExe;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (sessionId) *sessionId = resp.sessionId;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  if (uiConfig && resp.hasUiConfig) *uiConfig = std::move(resp.uiConfig);
  return resp.sessionId != 0;
}

void IpcClient::DestroySession(uint64_t sessionId) {
  if (!sessionId) return;
  std::lock_guard<std::mutex> lock(mutex_);
  if (pipe_ == INVALID_HANDLE_VALUE) return;
  IpcRequest req;
  req.op = IpcOp::kDestroySession;
  req.sessionId = sessionId;
  IpcResponse resp;
  SendAndReceiveLocked(req, &resp);
}

bool IpcClient::FocusIn(uint64_t* sessionId, const std::wstring& clientExe, RimeSnapshot* snapshot, UiConfig* uiConfig,
                        bool* uiUpdated) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kFocusIn;
  req.sessionId = sessionId ? *sessionId : 0;
  req.text = clientExe;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (sessionId && resp.sessionId) *sessionId = resp.sessionId;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  if (uiUpdated) *uiUpdated = resp.hasUiConfig;
  if (uiConfig && resp.hasUiConfig) *uiConfig = std::move(resp.uiConfig);
  return true;
}

bool IpcClient::ProcessKey(uint64_t* sessionId, int keycode, int mask, int vk, const std::wstring& clientExe,
                           bool* handled, RimeSnapshot* snapshot, uint32_t* configRevision) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kProcessKey;
  req.sessionId = sessionId ? *sessionId : 0;
  req.arg1 = keycode;
  req.arg2 = mask;
  req.arg3 = vk;
  req.text = clientExe;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (sessionId && resp.sessionId) *sessionId = resp.sessionId;
  if (handled) *handled = resp.handled;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  if (configRevision) *configRevision = resp.configRevision;
  return true;
}

bool IpcClient::SelectCandidate(uint64_t sessionId, int indexOnPage, RimeSnapshot* snapshot) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kSelectCandidate;
  req.sessionId = sessionId;
  req.arg1 = indexOnPage;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  return true;
}

bool IpcClient::DeleteCandidate(uint64_t sessionId, int indexOnPage, RimeSnapshot* snapshot) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kDeleteCandidate;
  req.sessionId = sessionId;
  req.arg1 = indexOnPage;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  return true;
}

bool IpcClient::ToggleOption(uint64_t* sessionId, const std::wstring& optionName, RimeSnapshot* snapshot,
                             UiConfig* uiConfig) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kToggleOption;
  req.sessionId = sessionId ? *sessionId : 0;
  req.text = optionName;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (sessionId && resp.sessionId) *sessionId = resp.sessionId;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  if (uiConfig && resp.hasUiConfig) *uiConfig = std::move(resp.uiConfig);
  return true;
}

bool IpcClient::SetAsciiMode(uint64_t* sessionId, bool asciiMode, RimeSnapshot* snapshot) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kSetAsciiMode;
  req.sessionId = sessionId ? *sessionId : 0;
  req.arg1 = asciiMode ? 1 : 0;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (sessionId && resp.sessionId) *sessionId = resp.sessionId;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  return true;
}

bool IpcClient::Deploy() {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kDeploy;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

bool IpcClient::ChangePage(uint64_t sessionId, bool backward, RimeSnapshot* snapshot) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kChangePage;
  req.sessionId = sessionId;
  req.arg1 = backward ? 1 : 0;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  return true;
}

bool IpcClient::ClearComposition(uint64_t sessionId) {
  if (!sessionId) return true;
  std::lock_guard<std::mutex> lock(mutex_);
  if (pipe_ == INVALID_HANDLE_VALUE) return true;
  IpcRequest req;
  req.op = IpcOp::kClearComposition;
  req.sessionId = sessionId;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

bool IpcClient::GetSnapshot(uint64_t sessionId, RimeSnapshot* snapshot) {
  if (!sessionId) return false;
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kGetSnapshot;
  req.sessionId = sessionId;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (snapshot) *snapshot = std::move(resp.snapshot);
  return true;
}

bool IpcClient::GetUiConfig(UiConfig* uiConfig) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kGetUiConfig;
  IpcResponse resp;
  if (!SendAndReceiveLocked(req, &resp)) return false;
  if (uiConfig && resp.hasUiConfig) *uiConfig = std::move(resp.uiConfig);
  return resp.hasUiConfig;
}

bool IpcClient::UpdateUi(uint64_t sessionId, HWND clientMsgHwnd, const RECT& caretRect) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (pipe_ == INVALID_HANDLE_VALUE) return false;
  IpcRequest req;
  req.op = IpcOp::kUpdateUi;
  req.sessionId = sessionId;
  req.clientHwnd = static_cast<uint64_t>(reinterpret_cast<uintptr_t>(clientMsgHwnd));
  req.rectLeft = caretRect.left;
  req.rectTop = caretRect.top;
  req.rectRight = caretRect.right;
  req.rectBottom = caretRect.bottom;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

bool IpcClient::HideUi(uint64_t sessionId) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (pipe_ == INVALID_HANDLE_VALUE) return true;
  IpcRequest req;
  req.op = IpcOp::kHideUi;
  req.sessionId = sessionId;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

bool IpcClient::ShowToast(uint64_t sessionId, const RECT& caretRect, const std::wstring& badge) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kShowToast;
  req.sessionId = sessionId;
  req.text = badge;
  req.rectLeft = caretRect.left;
  req.rectTop = caretRect.top;
  req.rectRight = caretRect.right;
  req.rectBottom = caretRect.bottom;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

bool IpcClient::OpenHub() {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kOpenHub;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

bool IpcClient::ShowContextMenu(int x, int y) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcRequest req;
  req.op = IpcOp::kShowContextMenu;
  req.arg1 = x;
  req.arg2 = y;
  IpcResponse resp;
  return SendAndReceiveLocked(req, &resp);
}

}  // namespace zime
