#pragma once

#include <atomic>
#include <functional>
#include <string>
#include <thread>

#include "engine_host.h"

namespace zime {

// Loopback TCP JSON-lines control server compatible with ZIME Hub's ZimeControlClient.
// Writes %APPDATA%\ZIME\control_endpoint.json with {"port": N, "token": "...", "pid": P, "platform": "windows"}.
class ControlServer {
 public:
  using ShutdownCallback = std::function<void()>;

  ControlServer(EngineHost* host, ShutdownCallback onShutdown);
  ~ControlServer();

  bool Start();
  void Stop();

  int Port() const { return port_; }
  const std::wstring& EndpointPath() const { return endpointPath_; }

 private:
  void AcceptLoop();
  std::string HandleLine(const std::string& line);
  std::string BuildAppsJson();
  static std::string GenerateTokenHex();
  static std::string EscapeJson(const std::string& s);

  EngineHost* host_ = nullptr;
  ShutdownCallback onShutdown_;
  std::atomic<bool> running_{false};
  uintptr_t listenSocket_ = static_cast<uintptr_t>(~0ULL);
  int port_ = 0;
  std::string token_;
  std::wstring endpointPath_;
  std::thread acceptThread_;
};

}  // namespace zime
