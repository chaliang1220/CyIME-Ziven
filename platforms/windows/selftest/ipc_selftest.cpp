// Automated headless verification for ZIME Windows macOS-parity C/S IME:
//   1. Spawns zime_server.exe --headless --user <tempUserDir>
//   2. Verifies unified userDir (Rime user_data_dir == ZIME Hub userDir)
//   3. Verifies FuzzyPinyinPatcher (rime_ice.custom.yaml) & CellDictionaryManager (rime_ice.dict.yaml)
//   4. Verifies concurrent multi-client Named Pipe sessions + AppAutoSwitch (Code.exe vs WeChat.exe)
//   5. Verifies V3 active-skin.json (ornament=gothic, shell.form=inferno, selectionEnd) & behavior prefs
//   6. Verifies typing "nihao", paging, mouse SelectCandidate(0) -> "你好", inline calc "cC1+2*3" -> "7"
//   7. Verifies live toggles (traditionalize, ascii_punct) & kDeleteCandidate
//   8. Verifies Hub TCP control_endpoint.json & v=1 typing_stats_peers/win-*.txt heatmap output

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <shlobj.h>

#include <cstdio>
#include <string>
#include <vector>

#include "../common/ipc_protocol.h"

namespace {

std::wstring ExeDir() {
  wchar_t path[MAX_PATH] = {};
  GetModuleFileNameW(nullptr, path, MAX_PATH);
  std::wstring s = path;
  size_t slash = s.find_last_of(L"\\/");
  return slash == std::wstring::npos ? L"." : s.substr(0, slash);
}

bool WriteTextFile(const std::wstring& path, const std::string& content) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return false;
  DWORD w = 0;
  BOOL ok = WriteFile(f, content.data(), static_cast<DWORD>(content.size()), &w, nullptr);
  CloseHandle(f);
  return ok && w == content.size();
}

std::string ReadTextFile(const std::wstring& path) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return {};
  LARGE_INTEGER sz = {};
  if (!GetFileSizeEx(f, &sz) || sz.QuadPart <= 0) {
    CloseHandle(f);
    return {};
  }
  std::string out(static_cast<size_t>(sz.QuadPart), '\0');
  DWORD r = 0;
  ReadFile(f, out.data(), static_cast<DWORD>(out.size()), &r, nullptr);
  CloseHandle(f);
  out.resize(r);
  return out;
}

bool SendPipeReq(HANDLE pipe, const zime::IpcRequest& req, zime::IpcResponse* resp) {
  if (!zime::WritePipeFrame(pipe, zime::SerializeRequest(req))) return false;
  std::vector<uint8_t> reply;
  if (!zime::ReadPipeFrame(pipe, &reply)) return false;
  return zime::DeserializeResponse(reply.data(), reply.size(), resp);
}

std::string SendControlTcp(int port, const std::string& jsonLine) {
  SOCKET s = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if (s == INVALID_SOCKET) return {};
  sockaddr_in addr = {};
  addr.sin_family = AF_INET;
  addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  addr.sin_port = htons(static_cast<u_short>(port));
  if (connect(s, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0) {
    closesocket(s);
    return {};
  }
  std::string payload = jsonLine + "\n";
  send(s, payload.data(), static_cast<int>(payload.size()), 0);
  std::string out;
  char buf[1024];
  while (true) {
    int n = recv(s, buf, sizeof(buf), 0);
    if (n <= 0) break;
    out.append(buf, n);
    if (out.find('\n') != std::string::npos) break;
  }
  closesocket(s);
  return out;
}

}  // namespace

int wmain() {
  SetConsoleOutputCP(CP_UTF8);
  WSADATA wsa = {};
  WSAStartup(MAKEWORD(2, 2), &wsa);

  std::wstring dir = ExeDir();
  std::wstring testUser = dir + L"\\..\\test-ipc-user";
  SHCreateDirectoryExW(nullptr, testUser.c_str(), nullptr);

  std::wstring serverExe = dir + L"\\zime_server.exe";
  {
    STARTUPINFOW si = {sizeof(si)};
    PROCESS_INFORMATION pi = {};
    std::wstring cmd = L"\"" + serverExe + L"\" --stop";
    if (CreateProcessW(serverExe.c_str(), cmd.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, dir.c_str(),
                       &si, &pi)) {
      WaitForSingleObject(pi.hProcess, 3000);
      CloseHandle(pi.hThread);
      CloseHandle(pi.hProcess);
      Sleep(300);
    }
  }

  // Write full macOS-compatible native_preferences.json & V3 active-skin.json
  WriteTextFile(
      testUser + L"\\native_preferences.json",
      "{\"domains\":{\"com.ziven.zime\":{"
      "\"zime.candidate.orientation\":\"horizontal\","
      "\"zime.candidate.fontSize\":16,"
      "\"zime.candidate.showPreedit\":true,"
      "\"zime.candidate.preeditPosition\":\"candidate\","
      "\"zime.behavior.shiftToggleAscii\":true,"
      "\"zime.typing.pairedSymbols\":true,"
      "\"zime.typing.calculator\":true,"
      "\"zime.typing.cnEnAutoSpace\":true,"
      "\"zime.typing.fuzzyPinyin\":[\"z_zh\",\"n_l\"],"
      "\"zime.dictionaries.enabledIds\":[\"cell_builtin_programming\"],"
      "\"zime.appSwitch.enabled\":true,"
      "\"zime.appSwitch.rules\":\"[{\\\"bundleId\\\":\\\"Code.exe\\\",\\\"name\\\":\\\"Code\\\",\\\"mode\\\":\\\"english\\\"},"
      "{\\\"bundleId\\\":\\\"WeChat.exe\\\",\\\"name\\\":\\\"WeChat\\\",\\\"mode\\\":\\\"chinese\\\"}]\""
      "}}}\n");
  WriteTextFile(
      testUser + L"\\active-skin.json",
      "{\"version\":3,\"id\":\"zime.ember\",\"cut\":8,\"ornament\":\"gothic\","
      "\"shell\":{\"form\":\"inferno\",\"cap\":34,\"inset\":12},"
      "\"colors\":{\"canvas\":\"120B09\",\"panel\":\"1C1210\",\"gold\":\"FF9E3D\","
      "\"ink\":\"FFF5EC\",\"selection\":\"3A2218\",\"selectionEnd\":\"5A3222\"}}\n");

  STARTUPINFOW si = {sizeof(si)};
  PROCESS_INFORMATION pi = {};
  std::wstring cmd = L"\"" + serverExe + L"\" --headless --user \"" + testUser + L"\"";
  if (!CreateProcessW(serverExe.c_str(), cmd.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, dir.c_str(),
                      &si, &pi)) {
    fprintf(stderr, "FAIL: CreateProcess(zime_server.exe) error=%lu\n", GetLastError());
    return 1;
  }

  std::wstring pipeName = zime::GetServerPipeName();
  HANDLE pipe1 = INVALID_HANDLE_VALUE;
  HANDLE pipe2 = INVALID_HANDLE_VALUE;
  for (int i = 0; i < 450; ++i) {
    if (WaitNamedPipeW(pipeName.c_str(), 100)) {
      pipe1 = CreateFileW(pipeName.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
      if (pipe1 != INVALID_HANDLE_VALUE) break;
    }
    Sleep(100);
  }
  if (pipe1 == INVALID_HANDLE_VALUE) {
    fprintf(stderr, "FAIL: could not connect to pipe %ls\n", pipeName.c_str());
    TerminateProcess(pi.hProcess, 1);
    return 1;
  }
  for (int i = 0; i < 30; ++i) {
    pipe2 = CreateFileW(pipeName.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
    if (pipe2 != INVALID_HANDLE_VALUE) break;
    if (GetLastError() == ERROR_PIPE_BUSY) WaitNamedPipeW(pipeName.c_str(), 500);
    else Sleep(20);
  }
  if (pipe2 == INVALID_HANDLE_VALUE) {
    fprintf(stderr, "FAIL: could not open concurrent 2nd pipe client\n");
    CloseHandle(pipe1);
    TerminateProcess(pi.hProcess, 1);
    return 1;
  }
  printf("[PASS] 2 concurrent Named Pipe clients connected to zime_server.exe (pid=%lu)\n", pi.dwProcessId);

  bool allPass = true;
  auto check = [&](bool cond, const char* msg) {
    if (cond) {
      printf("[PASS] %s\n", msg);
    } else {
      fprintf(stderr, "[FAIL] %s\n", msg);
      allPass = false;
    }
  };

  // Verify FuzzyPinyinPatcher & CellDictionaryManager outputs in unified userDir
  std::string fuzzyYaml = ReadTextFile(testUser + L"\\rime_ice.custom.yaml");
  check(fuzzyYaml.find("# BEGIN ZIME SPELLING") != std::string::npos &&
            fuzzyYaml.find("fuzz/^zh/z/") != std::string::npos &&
            fuzzyYaml.find("fuzz/^n/l/") != std::string::npos,
        "FuzzyPinyinPatcher wrote rime_ice.custom.yaml with z_zh & n_l rules");

  std::string cellYaml = ReadTextFile(testUser + L"\\rime_ice.dict.yaml");
  check(cellYaml.find("  - cell_builtin_programming") != std::string::npos,
        "CellDictionaryManager wrote rime_ice.dict.yaml with cell_builtin_programming");

  // Client 1: Code.exe -> English + V3 skin check
  zime::IpcRequest req1;
  req1.op = zime::IpcOp::kCreateSession;
  req1.text = L"Code.exe";
  zime::IpcResponse resp1;
  check(SendPipeReq(pipe1, req1, &resp1) && resp1.ok && resp1.sessionId != 0, "CreateSession(Code.exe)");
  check(resp1.snapshot.asciiMode == true, "AppAutoSwitch: Code.exe -> asciiMode=true");
  check(resp1.hasUiConfig && resp1.uiConfig.horizontal && resp1.uiConfig.floatingPreedit &&
            resp1.uiConfig.pairedSymbols && resp1.uiConfig.palette.skinId == L"zime.ember" &&
            resp1.uiConfig.palette.ornament == 1 && resp1.uiConfig.palette.shellForm == 3,
        "UiConfig propagated V3 skin (ornament=gothic, shell=inferno) + floatingPreedit + pairedSymbols");

  // Client 2: WeChat.exe -> Chinese
  zime::IpcRequest req2;
  req2.op = zime::IpcOp::kCreateSession;
  req2.text = L"WeChat.exe";
  zime::IpcResponse resp2;
  check(SendPipeReq(pipe2, req2, &resp2) && resp2.ok && resp2.sessionId != 0, "CreateSession(WeChat.exe)");
  check(resp2.snapshot.asciiMode == false, "AppAutoSwitch: WeChat.exe -> asciiMode=false");

  // Type "nihao", page next/prev, select candidate 0 -> "你好"
  const char* keys = "nihao";
  zime::IpcResponse lastSnap;
  for (const char* p = keys; *p; ++p) {
    zime::IpcRequest kr;
    kr.op = zime::IpcOp::kProcessKey;
    kr.sessionId = resp2.sessionId;
    kr.arg1 = *p;
    kr.arg2 = 0;
    kr.arg3 = 'A' + (*p - 'a');
    kr.text = L"WeChat.exe";
    SendPipeReq(pipe2, kr, &lastSnap);
  }
  check(lastSnap.ok && lastSnap.snapshot.composing && !lastSnap.snapshot.candidates.empty(),
        "ProcessKey('nihao') produced composing preedit & candidates");

  zime::IpcRequest pageNext = {zime::IpcOp::kChangePage, resp2.sessionId, 0, 0, 0, L""};
  zime::IpcResponse pageResp;
  SendPipeReq(pipe2, pageNext, &pageResp);
  check(pageResp.ok && pageResp.snapshot.pageNo == 1, "ChangePage(next) -> page 1");

  zime::IpcRequest pagePrev = {zime::IpcOp::kChangePage, resp2.sessionId, 1, 0, 0, L""};
  SendPipeReq(pipe2, pagePrev, &pageResp);
  check(pageResp.ok && pageResp.snapshot.pageNo == 0, "ChangePage(prev) -> page 0");

  zime::IpcRequest sel = {zime::IpcOp::kSelectCandidate, resp2.sessionId, 0, 0, 0, L""};
  zime::IpcResponse selResp;
  SendPipeReq(pipe2, sel, &selResp);
  check(selResp.ok && selResp.snapshot.hasCommit &&
            zime::WideToUtf8(selResp.snapshot.commit) == "\xe4\xbd\xa0\xe5\xa5\xbd",
        "SelectCandidate(0) committed '你好'");

  // Test inline calculator (calc_translator.lua: cC1+2*3 -> 7)
  const char* calcKeys = "cC1+2*3";
  zime::IpcResponse calcSnap;
  for (const char* p = calcKeys; *p; ++p) {
    zime::IpcRequest kr;
    kr.op = zime::IpcOp::kProcessKey;
    kr.sessionId = resp2.sessionId;
    kr.arg1 = *p;
    kr.arg2 = (*p >= 'A' && *p <= 'Z') ? 1 : 0;
    kr.arg3 = 0;
    kr.text = L"WeChat.exe";
    SendPipeReq(pipe2, kr, &calcSnap);
  }
  bool hasSeven = false;
  for (const auto& c : calcSnap.snapshot.candidates) {
    if (c.text == L"7") hasSeven = true;
  }
  check(hasSeven, "Inline Lua calculator (cC1+2*3 -> 7)");
  zime::IpcRequest clr = {zime::IpcOp::kClearComposition, resp2.sessionId, 0, 0, 0, L""};
  zime::IpcResponse clrResp;
  SendPipeReq(pipe2, clr, &clrResp);

  // Test live traditionalize toggle (Ctrl+Shift+F)
  zime::IpcRequest togTrad = {zime::IpcOp::kToggleOption, resp2.sessionId, 0, 0, 0, L"traditionalize"};
  zime::IpcResponse togResp;
  check(SendPipeReq(pipe2, togTrad, &togResp) && togResp.ok && togResp.hasUiConfig &&
            togResp.uiConfig.traditionalOutput == true,
        "ToggleOption(traditionalize) enabled OpenCC traditional output");

  // Type "hanyu" in traditional mode -> should produce 漢語
  const char* tradKeys = "hanyu";
  zime::IpcResponse tradSnap;
  for (const char* p = tradKeys; *p; ++p) {
    zime::IpcRequest kr = {zime::IpcOp::kProcessKey, resp2.sessionId, *p, 0, 'A' + (*p - 'a'), L"WeChat.exe"};
    SendPipeReq(pipe2, kr, &tradSnap);
  }
  bool hasTrad = false;
  for (const auto& c : tradSnap.snapshot.candidates) {
    if (zime::WideToUtf8(c.text) == "\xe6\xbc\xa2\xe8\xaa\x9e") hasTrad = true;
  }
  check(hasTrad, "Traditional OpenCC output ('hanyu' -> '漢語')");
  SendPipeReq(pipe2, clr, &clrResp);

  // Test live punctuation toggle (Ctrl+.)
  zime::IpcRequest togPunct = {zime::IpcOp::kToggleOption, resp2.sessionId, 0, 0, 0, L"ascii_punct"};
  check(SendPipeReq(pipe2, togPunct, &togResp) && togResp.ok && togResp.hasUiConfig &&
            togResp.uiConfig.chinesePunctuation == false,
        "ToggleOption(ascii_punct) toggled Chinese/ASCII punctuation");

  // Test server-side UI & Hub relay IPC ops (headless safe)
  zime::IpcRequest updUi;
  updUi.op = zime::IpcOp::kUpdateUi;
  updUi.sessionId = resp2.sessionId;
  updUi.rectLeft = 100;
  updUi.rectTop = 100;
  updUi.rectRight = 102;
  updUi.rectBottom = 120;
  zime::IpcResponse uiResp;
  check(SendPipeReq(pipe2, updUi, &uiResp) && uiResp.ok, "Server-side kUpdateUi acknowledged");

  zime::IpcRequest toastReq;
  toastReq.op = zime::IpcOp::kShowToast;
  toastReq.sessionId = resp2.sessionId;
  toastReq.text = L"\u4E2D";
  check(SendPipeReq(pipe2, toastReq, &uiResp) && uiResp.ok, "Server-side kShowToast acknowledged");

  zime::IpcRequest hideReq;
  hideReq.op = zime::IpcOp::kHideUi;
  hideReq.sessionId = resp2.sessionId;
  check(SendPipeReq(pipe2, hideReq, &uiResp) && uiResp.ok, "Server-side kHideUi acknowledged");

  zime::IpcRequest hubReq;
  hubReq.op = zime::IpcOp::kOpenHub;
  check(SendPipeReq(pipe2, hubReq, &uiResp) && uiResp.ok, "Server-side kOpenHub acknowledged");

  // Test TCP control_endpoint.json
  std::string epJson = ReadTextFile(testUser + L"\\control_endpoint.json");
  check(!epJson.empty() && epJson.find("\"port\":") != std::string::npos, "control_endpoint.json created");
  if (!epJson.empty()) {
    size_t pPos = epJson.find("\"port\":");
    int port = pPos != std::string::npos ? std::atoi(epJson.c_str() + pPos + 7) : 0;
    size_t tPos = epJson.find("\"token\":\"");
    std::string token;
    if (tPos != std::string::npos) {
      size_t tEnd = epJson.find('"', tPos + 9);
      if (tEnd != std::string::npos) token = epJson.substr(tPos + 9, tEnd - (tPos + 9));
    }
    std::string statusReply = SendControlTcp(port, "{\"token\":\"" + token + "\",\"op\":\"server.status\"}");
    check(statusReply.find("\"ok\":true") != std::string::npos, "Control TCP server.status ok");
    std::string schemasReply = SendControlTcp(port, "{\"token\":\"" + token + "\",\"op\":\"rime.schemas\"}");
    check(schemasReply.find("\"ok\":true") != std::string::npos, "Control TCP rime.schemas ok");
  }

  // Shutdown & check typing_stats
  zime::IpcRequest stopReq = {zime::IpcOp::kShutdown, 0, 0, 0, 0, L""};
  zime::IpcResponse stopResp;
  check(SendPipeReq(pipe1, stopReq, &stopResp) && stopResp.ok, "IPC kShutdown acknowledged");
  CloseHandle(pipe1);
  CloseHandle(pipe2);

  DWORD wait = WaitForSingleObject(pi.hProcess, 5000);
  check(wait == WAIT_OBJECT_0, "zime_server.exe exited cleanly");
  if (wait != WAIT_OBJECT_0) TerminateProcess(pi.hProcess, 1);
  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);

  WIN32_FIND_DATAW fd = {};
  HANDLE hFind = FindFirstFileW((testUser + L"\\typing_stats_peers\\win-*.txt").c_str(), &fd);
  bool statsOk = false;
  if (hFind != INVALID_HANDLE_VALUE) {
    std::string statsText = ReadTextFile(testUser + L"\\typing_stats_peers\\" + fd.cFileName);
    statsOk = statsText.find("v=1\n") == 0 && statsText.find("total=2,") != std::string::npos &&
              statsText.find("n:2") != std::string::npos;
    FindClose(hFind);
  }
  check(statsOk, "typing_stats_peers/win-*.txt written in v=1 format with heatmap");

  WSACleanup();
  printf("\n=== MACOS-PARITY IPC SELFTEST %s ===\n", allPass ? "PASSED" : "FAILED");
  return allPass ? 0 : 1;
}
