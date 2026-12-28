#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <shellapi.h>
#include <cstdint>
#include <string>
#include <vector>

#include "candidate_window.h"
#include "engine_host.h"
#include "mode_toast.h"

namespace zime {

// Resident Win32 UI host for zime_server.exe:
// - Owns the system tray icon & context menu
// - Owns CandidateWindow & ModeToast (server-side rendering, WeaselServer style!)
// - Relays mouse clicks/paging/deletes back to the active TSF client HWND_MESSAGE
// - Watches config changes and flushes typing stats periodically
class TrayHost {
 public:
  TrayHost(HINSTANCE hInstance, EngineHost* host, bool headless);
  ~TrayHost();

  bool Create();
  void RunMessageLoop();
  void RequestExit();
  void PostStatusUpdate(bool asciiMode, const std::wstring& schemaName);
  void PostUpdateCandidate(uint64_t clientHwnd, const RimeSnapshot& snap, const RECT& caretRect, const UiConfig& ui);
  void PostHideCandidate();
  void PostShowToast(const std::wstring& badge, const RECT& caretRect, const SkinPalette& pal);
  void PostOpenHub();
  void PostShowContextMenu(int x, int y);

 private:
  static LRESULT CALLBACK WndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam);
  LRESULT HandleMessage(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam);

  void InstallTrayIcon();
  void UpdateTrayVisual(bool asciiMode, const std::wstring& schemaName);
  void RemoveTrayIcon();
  void ShowContextMenu(int x = -1, int y = -1);
  void OpenZimeHub();
  void OpenUserDir();
  void OpenLogFile();
  void SendClientAction(WPARAM action, LPARAM arg);
  HICON CreateModeIcon(bool asciiMode);

  HINSTANCE hInstance_ = nullptr;
  EngineHost* host_ = nullptr;
  bool headless_ = false;
  HWND hwnd_ = nullptr;
  UINT clientActionMsg_ = 0;
  uint64_t activeClientHwnd_ = 0;

  bool trayInstalled_ = false;
  HICON currentIcon_ = nullptr;
  bool asciiMode_ = false;
  std::wstring schemaName_ = L"ZIME";
  std::vector<SchemaInfo> cachedSchemas_;

  CandidateWindow candidateWindow_;
  ModeToast modeToast_;
};

}  // namespace zime
