#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <string>

#include "../common/ipc_protocol.h"

namespace zime {

// Lightweight, non-activating floating mode indicator pill ("中" / "英" / "繁" / "简")
// shown briefly near the caret on mode switches, matching macOS ZIME behavior.
class ModeToast {
 public:
  ModeToast() = default;
  ~ModeToast();

  void Show(const std::wstring& badge, const RECT& anchorRect, const SkinPalette& palette);
  void Hide();

 private:
  static LRESULT CALLBACK WndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam);
  void EnsureWindow();
  void Paint(HDC hdc, const RECT& client);

  HWND hwnd_ = nullptr;
  std::wstring badge_;
  SkinPalette palette_;
  int dpi_ = 96;
  int alpha_ = 235;
  int holdTicks_ = 0;
};

}  // namespace zime
