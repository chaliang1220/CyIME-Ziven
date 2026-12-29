#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <objbase.h>
#include <objidl.h>
#include <algorithm>
namespace Gdiplus {
using std::max;
using std::min;
}  // namespace Gdiplus
#include <gdiplus.h>
#include <shellapi.h>
#include <string>

#include "../common/ipc_protocol.h"
#include "../tsf/globals.h"
#include "control_server.h"
#include "engine_host.h"
#include "pipe_server.h"
#include "tray_icon.h"

namespace {

std::wstring GetExeDir() {
  wchar_t path[MAX_PATH] = {};
  GetModuleFileNameW(nullptr, path, MAX_PATH);
  std::wstring s = path;
  size_t slash = s.find_last_of(L"\\/");
  return slash == std::wstring::npos ? L"." : s.substr(0, slash);
}

bool SendShutdownToExisting() {
  std::wstring pipeName = zime::GetServerPipeName();
  if (!WaitNamedPipeW(pipeName.c_str(), 1500)) return false;
  HANDLE pipe = CreateFileW(pipeName.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
  if (pipe == INVALID_HANDLE_VALUE) return false;
  zime::IpcRequest req;
  req.op = zime::IpcOp::kShutdown;
  bool ok = zime::WritePipeFrame(pipe, zime::SerializeRequest(req));
  if (ok) {
    std::vector<uint8_t> resp;
    zime::ReadPipeFrame(pipe, &resp);
  }
  CloseHandle(pipe);
  return ok;
}

}  // namespace

int WINAPI wWinMain(HINSTANCE hInstance, HINSTANCE, PWSTR, int) {
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  HRESULT comHr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  ULONG_PTR gdiplusToken = 0;
  Gdiplus::GdiplusStartupInput gdiplusInput;
  Gdiplus::GdiplusStartup(&gdiplusToken, &gdiplusInput, nullptr);

  int argc = 0;
  LPWSTR* argv = CommandLineToArgvW(GetCommandLineW(), &argc);
  std::wstring userDirOverride;
  bool headless = false;
  bool stopExisting = false;

  for (int i = 1; i < argc; ++i) {
    std::wstring arg = argv[i];
    if (arg == L"--user" && i + 1 < argc) {
      userDirOverride = argv[++i];
    } else if (arg == L"--headless") {
      headless = true;
    } else if (arg == L"--stop") {
      stopExisting = true;
    }
  }
  if (argv) LocalFree(argv);

  if (stopExisting) {
    return SendShutdownToExisting() ? 0 : 1;
  }

  std::wstring mutexName = zime::GetServerMutexName();
  HANDLE instanceMutex = CreateMutexW(nullptr, TRUE, mutexName.c_str());
  if (instanceMutex && GetLastError() == ERROR_ALREADY_EXISTS) {
    ZimeLog(L"[server] already running, exiting duplicate instance");
    CloseHandle(instanceMutex);
    return 0;
  }

  int exitCode = 0;
  {
    std::wstring exeDir = GetExeDir();
    zime::EngineHost host;
    if (!host.Initialize(exeDir, userDirOverride)) {
      ZimeLog(L"[server] EngineHost::Initialize failed");
      exitCode = 1;
    } else {
      zime::TrayHost tray(hInstance, &host, headless);
      if (!tray.Create()) {
        ZimeLog(L"[server] TrayHost::Create failed");
        host.Shutdown();
        exitCode = 1;
      } else {
        host.SetStatusCallback([&tray](bool asciiMode, const std::wstring& schemaName) {
          tray.PostStatusUpdate(asciiMode, schemaName);
        });
        host.SetUiCallbacks(
            [&tray](uint64_t clientHwnd, const zime::RimeSnapshot& snap, const RECT& caretRect, const zime::UiConfig& ui) {
              tray.PostUpdateCandidate(clientHwnd, snap, caretRect, ui);
            },
            [&tray]() { tray.PostHideCandidate(); },
            [&tray](const std::wstring& badge, const RECT& caretRect, const zime::SkinPalette& pal) {
              tray.PostShowToast(badge, caretRect, pal);
            },
            [&tray]() { tray.PostOpenHub(); },
            [&tray](int x, int y) { tray.PostShowContextMenu(x, y); });

        auto requestStop = [&tray]() { tray.RequestExit(); };
        zime::PipeServer pipeServer(&host, requestStop);
        zime::ControlServer controlServer(&host, requestStop);

        pipeServer.Start();
        controlServer.Start();

        ZimeLog(L"[server] ZIME Windows server started (pid=%lu headless=%d)", GetCurrentProcessId(), headless ? 1 : 0);
        tray.RunMessageLoop();

        ZimeLog(L"[server] shutting down...");
        controlServer.Stop();
        pipeServer.Stop();
        host.Shutdown();
      }
    }
  }
  if (instanceMutex) {
    ReleaseMutex(instanceMutex);
    CloseHandle(instanceMutex);
  }
  if (gdiplusToken) Gdiplus::GdiplusShutdown(gdiplusToken);
  if (SUCCEEDED(comHr)) CoUninitialize();
  ZimeLog(L"[server] exited cleanly");
  return exitCode;
}
