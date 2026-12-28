#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <atomic>
#include <functional>
#include <string>
#include <thread>

#include "engine_host.h"

namespace zime {

// Multi-client Windows Named Pipe server accessible from both standard Win32 apps
// and UWP/AppContainer apps (Notepad, Edge, Terminal).
class PipeServer {
 public:
  using ShutdownCallback = std::function<void()>;

  PipeServer(EngineHost* host, ShutdownCallback onShutdown);
  ~PipeServer();

  bool Start();
  void Stop();

 private:
  void AcceptLoop();
  void HandleClient(HANDLE pipe);
  HANDLE CreatePipeInstance();

  EngineHost* host_ = nullptr;
  ShutdownCallback onShutdown_;
  std::wstring pipeName_;
  std::atomic<bool> running_{false};
  std::thread acceptThread_;
};

}  // namespace zime
