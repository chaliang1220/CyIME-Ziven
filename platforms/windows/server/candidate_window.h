#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include "../common/ipc_protocol.h"
#include "skin_assets.h"

namespace zime {

// Topmost, non-activating per-pixel alpha layered candidate window with 1:1 macOS parity:
// - GDI+ UpdateLayeredWindow (ULW_ALPHA) for true transparent corners, shadows & overhangs
// - Full V1/V2/V3 SculptedShell (rounded, hexagon, inferno + procedural HornedCrest wings, polygon, image mask)
// - All 8 Base64 PNG sprites (left, right, frame 9-slice, background 9-slice, selection, previous, next, mask)
// - Pixel nearest-neighbor mode (方块旷野) & Gothic diamond ornaments + EmberGlow (烬火圣殿)
// - Per-monitor DPI scaling, left-click selection, right-click delete user word, wheel/button paging
class CandidateWindow {
 public:
  using SelectCallback = std::function<void(int indexOnPage)>;
  using DeleteCallback = std::function<void(int indexOnPage)>;
  using PageCallback = std::function<void(bool backward)>;

  CandidateWindow();
  ~CandidateWindow();

  void SetUserDir(const std::wstring& userDir);
  void SetCallbacks(SelectCallback onSelect, PageCallback onPage, DeleteCallback onDelete = nullptr);
  void SetUiConfig(const UiConfig& config);
  const UiConfig& GetUiConfig() const { return uiConfig_; }

  void Update(const RimeSnapshot& snapshot, const RECT& caretRect);
  void Hide();
  bool IsVisible() const;

 private:
  static LRESULT CALLBACK WndProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam);
  void EnsureWindow();
  void RecalcLayout(int dpi, const SkinAssets& skin, int* outWidth, int* outHeight);
  void RenderLayered(int x, int y, int width, int height);
  int DpiForCaret(const RECT& caretRect) const;
  int CurrentDpi() const;
  int HitTestCandidate(POINT pt) const;

  struct DWriteContext;
  std::unique_ptr<DWriteContext> dwrite_;

  HWND hwnd_ = nullptr;
  UiConfig uiConfig_;
  SkinAssetsCache skinCache_;
  RimeSnapshot snapshot_;
  RECT lastCaretRect_ = {0, 0, 0, 0};
  int lastWinX_ = 0;
  int lastWinY_ = 0;
  int lastWinW_ = 0;
  int lastWinH_ = 0;
  int dpi_ = 96;

  RECT bodyRect_ = {0, 0, 0, 0};
  int capPx_ = 0;
  int outerMargin_ = 0;
  std::vector<RECT> candidateRects_;
  RECT prevBtnRect_ = {0, 0, 0, 0};
  RECT nextBtnRect_ = {0, 0, 0, 0};
  RECT pageNumRect_ = {0, 0, 0, 0};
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
