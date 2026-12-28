#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <bcrypt.h>
#include <tlhelp32.h>

#include <algorithm>
#include <cstdio>
#include <set>
#include <vector>

#include "control_server.h"
#include "../tsf/globals.h"

namespace zime {

namespace {

std::string ExtractJsonFieldString(const std::string& json, const std::string& key) {
  std::string needle = "\"" + key + "\"";
  size_t pos = json.find(needle);
  if (pos == std::string::npos) return {};
  pos += needle.size();
  while (pos < json.size() && (json[pos] == ' ' || json[pos] == '\t' || json[pos] == ':')) ++pos;
  if (pos >= json.size() || json[pos] != '"') return {};
  ++pos;
  std::string out;
  while (pos < json.size()) {
    char c = json[pos++];
    if (c == '"') return out;
    if (c == '\\' && pos < json.size()) {
      out.push_back(json[pos++]);
    } else {
      out.push_back(c);
    }
  }
  return {};
}

}  // namespace

ControlServer::ControlServer(EngineHost* host, ShutdownCallback onShutdown)
    : host_(host), onShutdown_(std::move(onShutdown)) {}

ControlServer::~ControlServer() {
  Stop();
}

std::string ControlServer::GenerateTokenHex() {
  uint8_t bytes[16] = {};
  if (BCryptGenRandom(nullptr, bytes, sizeof(bytes), BCRYPT_USE_SYSTEM_PREFERRED_RNG) != 0) {
    uint64_t a = GetTickCount64() ^ (static_cast<uint64_t>(GetCurrentProcessId()) << 32);
    uint64_t b = reinterpret_cast<uintptr_t>(bytes) ^ 0x9E3779B97F4A7C15ULL;
    std::memcpy(bytes, &a, 8);
    std::memcpy(bytes + 8, &b, 8);
  }
  char hex[33] = {};
  for (int i = 0; i < 16; ++i) {
    std::snprintf(hex + i * 2, 3, "%02x", bytes[i]);
  }
  return std::string(hex);
}

std::string ControlServer::EscapeJson(const std::string& s) {
  std::string out;
  out.reserve(s.size() + 8);
  for (unsigned char c : s) {
    switch (c) {
      case '"': out += "\\\""; break;
      case '\\': out += "\\\\"; break;
      case '\b': out += "\\b"; break;
      case '\f': out += "\\f"; break;
      case '\n': out += "\\n"; break;
      case '\r': out += "\\r"; break;
      case '\t': out += "\\t"; break;
      default:
        if (c < 0x20) {
          char buf[8];
          std::snprintf(buf, sizeof(buf), "\\u%04x", c);
          out += buf;
        } else {
          out.push_back(static_cast<char>(c));
        }
    }
  }
  return out;
}

bool ControlServer::Start() {
  if (running_.load()) return true;

  WSADATA wsa = {};
  if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) {
    ZimeLog(L"[control] WSAStartup failed");
    return false;
  }

  SOCKET sock = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if (sock == INVALID_SOCKET) {
    WSACleanup();
    return false;
  }

  sockaddr_in addr = {};
  addr.sin_family = AF_INET;
  addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  addr.sin_port = 0;  // ephemeral port

  if (bind(sock, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == SOCKET_ERROR ||
      listen(sock, SOMAXCONN) == SOCKET_ERROR) {
    closesocket(sock);
    WSACleanup();
    return false;
  }

  int addrLen = sizeof(addr);
  if (getsockname(sock, reinterpret_cast<sockaddr*>(&addr), &addrLen) == SOCKET_ERROR) {
    closesocket(sock);
    WSACleanup();
    return false;
  }

  port_ = ntohs(addr.sin_port);
  token_ = GenerateTokenHex();
  listenSocket_ = static_cast<uintptr_t>(sock);
  endpointPath_ = host_->UserDir() + L"\\control_endpoint.json";

  // Write control_endpoint.json atomically
  std::string json = "{\"port\":" + std::to_string(port_) + ",\"token\":\"" + token_ +
                     "\",\"pid\":" + std::to_string(GetCurrentProcessId()) +
                     ",\"platform\":\"windows\"}\n";
  std::wstring tmpPath = endpointPath_ + L".tmp";
  HANDLE f = CreateFileW(tmpPath.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f != INVALID_HANDLE_VALUE) {
    DWORD written = 0;
    WriteFile(f, json.data(), static_cast<DWORD>(json.size()), &written, nullptr);
    CloseHandle(f);
    MoveFileExW(tmpPath.c_str(), endpointPath_.c_str(), MOVEFILE_REPLACE_EXISTING);
  }

  running_.store(true);
  acceptThread_ = std::thread(&ControlServer::AcceptLoop, this);
  ZimeLog(L"[control] listening on 127.0.0.1:%d (%s)", port_, endpointPath_.c_str());
  return true;
}

void ControlServer::Stop() {
  if (!running_.exchange(false)) return;
  SOCKET sock = static_cast<SOCKET>(listenSocket_);
  if (sock != INVALID_SOCKET) {
    closesocket(sock);
    listenSocket_ = static_cast<uintptr_t>(INVALID_SOCKET);
  }
  if (acceptThread_.joinable()) {
    acceptThread_.join();
  }
  if (!endpointPath_.empty()) {
    DeleteFileW(endpointPath_.c_str());
  }
  WSACleanup();
}

void ControlServer::AcceptLoop() {
  SOCKET listenSock = static_cast<SOCKET>(listenSocket_);
  while (running_.load()) {
    SOCKET client = accept(listenSock, nullptr, nullptr);
    if (client == INVALID_SOCKET) {
      if (!running_.load()) break;
      continue;
    }
    DWORD timeoutMs = 5000;
    setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&timeoutMs), sizeof(timeoutMs));
    setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, reinterpret_cast<const char*>(&timeoutMs), sizeof(timeoutMs));

    std::string line;
    char buf[1024];
    while (line.size() < 65536) {
      int n = recv(client, buf, sizeof(buf), 0);
      if (n <= 0) break;
      line.append(buf, n);
      size_t nl = line.find('\n');
      if (nl != std::string::npos) {
        line.resize(nl);
        break;
      }
    }

    if (!line.empty()) {
      std::string reply = HandleLine(line) + "\n";
      send(client, reply.data(), static_cast<int>(reply.size()), 0);
    }
    closesocket(client);
  }
}

std::string ControlServer::BuildAppsJson() {
  std::set<std::string> seen;
  std::vector<std::string> names;
  HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snap != INVALID_HANDLE_VALUE) {
    PROCESSENTRY32W pe = {};
    pe.dwSize = sizeof(pe);
    if (Process32FirstW(snap, &pe)) {
      do {
        std::string exe = WideToUtf8(pe.szExeFile);
        std::string lower = exe;
        for (char& c : lower) {
          if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
        }
        if (lower.empty() || lower == "system" || lower == "registry" || lower == "svchost.exe" ||
            lower == "zime_server.exe") {
          continue;
        }
        if (seen.insert(lower).second) {
          names.push_back(exe);
        }
      } while (Process32NextW(snap, &pe));
    }
    CloseHandle(snap);
  }
  std::sort(names.begin(), names.end());
  std::string out = "{\"ok\":true,\"apps\":[";
  for (size_t i = 0; i < names.size(); ++i) {
    if (i > 0) out.push_back(',');
    std::string display = names[i];
    if (display.size() > 4 && (display.substr(display.size() - 4) == ".exe" ||
                               display.substr(display.size() - 4) == ".EXE")) {
      display = display.substr(0, display.size() - 4);
    }
    out += "{\"bundleId\":\"" + EscapeJson(names[i]) + "\",\"name\":\"" + EscapeJson(display) +
           "\",\"running\":true}";
  }
  out += "]}";
  return out;
}

std::string ControlServer::HandleLine(const std::string& line) {
  std::string token = ExtractJsonFieldString(line, "token");
  if (token != token_) {
    return "{\"ok\":false,\"error\":\"unauthorized\"}";
  }
  std::string op = ExtractJsonFieldString(line, "op");
  if (op == "ping" || op == "server.status") {
    auto s = host_->GetStatusSnapshot();
    return "{\"ok\":true,\"platform\":\"windows\",\"pid\":" + std::to_string(GetCurrentProcessId()) +
           ",\"ready\":" + (s.ready ? "true" : "false") +
           ",\"asciiMode\":" + (s.asciiMode ? "true" : "false") +
           ",\"schemaId\":\"" + EscapeJson(s.schemaId) +
           "\",\"schemaName\":\"" + EscapeJson(s.schemaName) +
           "\",\"librime\":\"" + EscapeJson(s.librimeVersion) +
           "\",\"configRevision\":" + std::to_string(s.configRevision) +
           ",\"sessions\":" + std::to_string(s.activeSessions) +
           ",\"statsFile\":\"" + EscapeJson(WideToUtf8(s.statsPath)) + "\"}";
  }
  if (op == "rime.redeploy" || op == "redeploy") {
    bool ok = host_->Deploy();
    return ok ? "{\"ok\":true}" : "{\"ok\":false,\"error\":\"deploy failed\"}";
  }
  if (op == "rime.sync" || op == "syncUserData") {
    bool ok = host_->SyncUserData();
    return ok ? "{\"ok\":true}" : "{\"ok\":false,\"error\":\"sync failed\"}";
  }
  if (op == "prefs.reload" || op == "sync.reload") {
    host_->ReloadConfig(true);
    auto s = host_->GetStatusSnapshot();
    return "{\"ok\":true,\"configRevision\":" + std::to_string(s.configRevision) + "}";
  }
  if (op == "rime.schemas") {
    auto list = host_->ListSchemas();
    auto s = host_->GetStatusSnapshot();
    std::string out = "{\"ok\":true,\"current\":\"" + EscapeJson(s.schemaId) + "\",\"schemas\":[";
    for (size_t i = 0; i < list.size(); ++i) {
      if (i > 0) out.push_back(',');
      out += "{\"id\":\"" + EscapeJson(list[i].id) + "\",\"name\":\"" + EscapeJson(list[i].name) + "\"}";
    }
    out += "]}";
    return out;
  }
  if (op == "rime.selectSchema") {
    std::string sid = ExtractJsonFieldString(line, "schemaId");
    bool ok = host_->SelectSchemaGlobal(sid);
    return ok ? "{\"ok\":true}" : "{\"ok\":false,\"error\":\"selectSchema failed\"}";
  }
  if (op == "rime.toggleAscii") {
    host_->ToggleAsciiModeGlobal();
    auto s = host_->GetStatusSnapshot();
    return std::string("{\"ok\":true,\"asciiMode\":") + (s.asciiMode ? "true}" : "false}");
  }
  if (op == "appswitch.list_apps") {
    return BuildAppsJson();
  }
  if (op == "server.shutdown") {
    if (onShutdown_) onShutdown_();
    return "{\"ok\":true}";
  }
  return "{\"ok\":false,\"error\":\"unsupported op: " + EscapeJson(op) + "\"}";
}

}  // namespace zime
