#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <objidl.h>
#include <algorithm>
namespace Gdiplus {
using std::max;
using std::min;
}  // namespace Gdiplus
#include <gdiplus.h>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace zime {

// Full V1/V2/V3 skin snapshot loaded directly from %APPDATA%\ZIME\active-skin.json,
// mirroring macOS CandidateSkin.swift & SculptedShell.swift 1:1 (including Base64 PNG sprites).
struct SkinAssets {
  bool active = false;
  int version = 1;
  std::wstring id;
  int cut = 6;
  int ornament = 0;  // 0=plain, 1=gothic, 2=pixel

  // Shell (V3 SculptedShell)
  bool hasShell = false;
  int shellForm = 0;  // 0=chamfer, 1=rounded, 2=hexagon, 3=inferno, 4=polygon, 5=image
  int shellCap = 0;   // 0..64 pt
  int shellInset = 0; // 0..16 pt
  std::vector<int32_t> shellPoints;  // [x0,y0, x1,y1, ...] in 0..100

  // Candidate options (V2/V3)
  bool hasFloating = false;
  bool floating = false;
  bool glow = false;
  bool underline = false;
  int spacing = 4;
  int padding = 10;
  int opacity = 100;
  int orientationOverride = 0;  // 0=user, 1=horizontal, 2=vertical
  std::wstring fontName;
  bool fontBold = false;
  std::wstring preeditFontName;
  bool preeditFontBold = false;

  // Decoded GDI+ PNG images (up to 1024x1024, <=256 KiB each, exact macOS limits)
  std::unique_ptr<Gdiplus::Bitmap> imgBackground;
  std::unique_ptr<Gdiplus::Bitmap> imgSelection;
  std::unique_ptr<Gdiplus::Bitmap> imgFrame;
  std::unique_ptr<Gdiplus::Bitmap> imgPrevious;
  std::unique_ptr<Gdiplus::Bitmap> imgNext;
  std::unique_ptr<Gdiplus::Bitmap> imgLeft;
  std::unique_ptr<Gdiplus::Bitmap> imgRight;
  std::unique_ptr<Gdiplus::Bitmap> imgMask;
};

class SkinAssetsCache {
 public:
  void SetUserDir(const std::wstring& userDir);
  const SkinAssets& Current();

 private:
  std::wstring userDir_;
  uint64_t lastStamp_ = 0;
  bool loadedOnce_ = false;
  SkinAssets assets_;
};

// Maps macOS font names (e.g. "Songti SC", "Menlo-Bold") to crisp Windows equivalents.
std::wstring MapSkinFontToWindows(const std::wstring& raw, bool* outBold);

}  // namespace zime
