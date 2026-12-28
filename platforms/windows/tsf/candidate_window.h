#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <functional>
#include <vector>

#include "../common/ipc_protocol.h"

namespace zime {

// Topmost, non-activating interactive candidate popup with full V2/V3 skin parity:
// - Horizontal & vertical layouts
// - Chamfered corners (cut), V3 shell forms (rounded / hexagon / inferno / polygon)
// - Gradient selection highlight (selection -> selectionEnd), gothic / pixel / plain ornaments
// - Per-monitor DPI scaling, left-click selection, right-click delete user word, wheel/button paging
class CandidateWindow {
 public:
  using SelectCallback = std::function<void(int indexOnPage)>;
  using DeleteCallback = std::function<void(int indexOnPage)>;
  using PageCallback = std::function<void(bool backward)>;

  CandidateWindow() = default;
  ~CandidateWindow();

  void SetCallbacks(SelectCallback onSelect, PageCallback onPage, DeleteCallback onDelete = nullptr);
  void SetUiConfig(const UiConfig& config);
  const UiConfig& GetUiConfig() const { return uiConfig_; }

  void Update(const RimeSnapshot& snapshot, const RECT& caretRect);
  void Hide();
  bool IsVisible() const;

 private:
  static LRESULT CALLBACK WndProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam);
  void EnsureWindow();
  void RecalcLayout(int dpi, int* outWidth, int* outHeight);
  void Paint(HDC hdc, const RECT& client);
  std::vector<POINT> BuildShellPolygon(int width, int height, int dpi) const;
  int DpiForCaret(const RECT& caretRect) const;
  int CurrentDpi() const;
  int HitTestCandidate(POINT pt) const;

  HWND hwnd_ = nullptr;
  UiConfig uiConfig_;
  RimeSnapshot snapshot_;
  RECT lastCaretRect_ = {0, 0, 0, 0};
  int dpi_ = 96;

  std::vector<RECT> candidateRects_;
  RECT prevBtnRect_ = {0, 0, 0, 0};
  RECT nextBtnRect_ = {0, 0, 0, 0};
  RECT preeditRect_ = {0, 0, 0, 0};
  bool showPager_ = false;
  bool showHeader_ = false;

  int hoverCandidate_ = -1;
  int hoverButton_ = 0;  // 0=none, 1=prev, 2=next
  bool trackingMouse_ = false;

  SelectCallback onSelect_;
  PageCallback onPage_;
  DeleteCallback onDelete_;
};

}  // namespace zime
