#include "pipe_server.h"

#include <sddl.h>
#include <vector>

#include "../tsf/globals.h"

namespace zime {

PipeServer::PipeServer(EngineHost* host, ShutdownCallback onShutdown)
    : host_(host), onShutdown_(std::move(onShutdown)), pipeName_(GetServerPipeName()) {}

PipeServer::~PipeServer() {
  Stop();
}

HANDLE PipeServer::CreatePipeInstance() {
  // Allow SYSTEM, Administrators, Authenticated Users, AND AppContainer (UWP/Notepad/Edge)
  // at Low Mandatory Integrity Level to connect to our local IME pipe.
  SECURITY_ATTRIBUTES sa = {};
  sa.nLength = sizeof(sa);
  sa.bInheritHandle = FALSE;
  PSECURITY_DESCRIPTOR sd = nullptr;
  const wchar_t* sddl = L"D:(A;;GA;;;SY)(A;;GA;;;BA)(A;;GRGW;;;AU)(A;;GRGW;;;AC)S:(ML;;NW;;;LW)";
  if (ConvertStringSecurityDescriptorToSecurityDescriptorW(sddl, SDDL_REVISION_1, &sd, nullptr)) {
    sa.lpSecurityDescriptor = sd;
  }

  HANDLE pipe = CreateNamedPipeW(
      pipeName_.c_str(),
      PIPE_ACCESS_DUPLEX,
      PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT,
      PIPE_UNLIMITED_INSTANCES,
      65536,
      65536,
      5000,
      sd ? &sa : nullptr);

  if (sd) LocalFree(sd);
  return pipe;
}

bool PipeServer::Start() {
  if (running_.exchange(true)) return true;
  acceptThread_ = std::thread(&PipeServer::AcceptLoop, this);
  ZimeLog(L"[pipe] listening on %s", pipeName_.c_str());
  return true;
}

void PipeServer::Stop() {
  if (!running_.exchange(false)) return;
  // Wake up ConnectNamedPipe by making a dummy client connection.
  HANDLE wake = CreateFileW(pipeName_.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
  if (wake != INVALID_HANDLE_VALUE) {
    CloseHandle(wake);
  }
  if (acceptThread_.joinable()) {
    acceptThread_.join();
  }
}

void PipeServer::AcceptLoop() {
  while (running_.load()) {
    HANDLE pipe = CreatePipeInstance();
    if (pipe == INVALID_HANDLE_VALUE) {
      ZimeLog(L"[pipe] CreateNamedPipe failed: %lu", GetLastError());
      Sleep(200);
      continue;
    }

    BOOL connected = ConnectNamedPipe(pipe, nullptr) ? TRUE : (GetLastError() == ERROR_PIPE_CONNECTED);
    if (!connected || !running_.load()) {
      CloseHandle(pipe);
      if (!running_.load()) break;
      continue;
    }

    std::thread(&PipeServer::HandleClient, this, pipe).detach();
  }
}

void PipeServer::HandleClient(HANDLE pipe) {
  std::vector<uint8_t> frame;
  while (running_.load()) {
    frame.clear();
    if (!ReadPipeFrame(pipe, &frame)) {
      break;
    }
    IpcRequest req;
    if (!DeserializeRequest(frame.data(), frame.size(), &req)) {
      IpcResponse err;
      err.ok = false;
      err.error = L"malformed request";
      WritePipeFrame(pipe, SerializeResponse(err));
      continue;
    }

    bool shutdownRequested = (req.op == IpcOp::kShutdown);
    IpcResponse resp = host_->HandleRequest(req);
    if (!WritePipeFrame(pipe, SerializeResponse(resp))) {
      break;
    }
    if (shutdownRequested && onShutdown_) {
      onShutdown_();
      break;
    }
  }
  FlushFileBuffers(pipe);
  DisconnectNamedPipe(pipe);
  CloseHandle(pipe);
}

}  // namespace zime
