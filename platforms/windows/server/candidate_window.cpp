#include "candidate_window.h"

#include <d2d1_1.h>
#include <dwrite.h>
#include <wincodec.h>
#include <windowsx.h>
#include <wrl/client.h>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <unordered_map>

#include "../tsf/globals.h"

namespace zime {

namespace {

constexpr wchar_t kWindowClass[] = L"ZimeCandidateWindowV4";

inline int Scale(int value, int dpi) {
  return MulDiv(value, dpi, 96);
}

inline Gdiplus::REAL ScaleF(float value, int dpi) {
  return static_cast<Gdiplus::REAL>(value * dpi / 96.0f);
}

inline Gdiplus::Color ToGpColor(COLORREF c, BYTE alpha = 255) {
  return Gdiplus::Color(alpha, GetRValue(c), GetGValue(c), GetBValue(c));
}

bool ShouldShowComment(const UiConfig& cfg, const std::wstring& comment) {
  if (comment.empty()) return false;
  return cfg.commentMode != 2;  // 2 = hide/never
}

// Builds ChamferShape (octagonal cut corners) matching macOS ChamferShape(cut:)
void AddChamferPath(Gdiplus::GraphicsPath* path, const Gdiplus::RectF& r, Gdiplus::REAL cut) {
  Gdiplus::REAL c = std::min<Gdiplus::REAL>({cut, r.Width * 0.45f, r.Height * 0.45f});
  if (c <= 0.5f) {
    path->AddRectangle(r);
    return;
  }
  Gdiplus::PointF pts[8] = {
      {r.X + c, r.Y},
      {r.X + r.Width - c, r.Y},
      {r.X + r.Width, r.Y + c},
      {r.X + r.Width, r.Y + r.Height - c},
      {r.X + r.Width - c, r.Y + r.Height},
      {r.X + c, r.Y + r.Height},
      {r.X, r.Y + r.Height - c},
      {r.X, r.Y + c},
  };
  path->AddPolygon(pts, 8);
}

void AddRoundedRectPath(Gdiplus::GraphicsPath* path, const Gdiplus::RectF& r, Gdiplus::REAL radius) {
  Gdiplus::REAL rad = std::min<Gdiplus::REAL>({radius, r.Width * 0.5f, r.Height * 0.5f});
  if (rad <= 0.5f) {
    path->AddRectangle(r);
    return;
  }
  Gdiplus::REAL d = rad * 2.0f;
  path->AddArc(r.X, r.Y, d, d, 180.0f, 90.0f);
  path->AddArc(r.X + r.Width - d, r.Y, d, d, 270.0f, 90.0f);
  path->AddArc(r.X + r.Width - d, r.Y + r.Height - d, d, d, 0.0f, 90.0f);
  path->AddArc(r.X, r.Y + r.Height - d, d, d, 90.0f, 90.0f);
  path->CloseFigure();
}

// Builds exact macOS SculptedShell ShellPath (inferno, hexagon, rounded, polygon, image)
void AddShellPath(Gdiplus::GraphicsPath* path, const Gdiplus::RectF& r, const SkinAssets& skin,
                  const SkinPalette& pal, int dpi) {
  if (skin.active && skin.hasShell) {
    if (skin.shellForm == 1 || skin.shellForm == 5) {
      AddRoundedRectPath(path, r, std::min<Gdiplus::REAL>(ScaleF(16.0f, dpi), r.Height * 0.5f));
      return;
    }
    if (skin.shellForm == 4 && skin.shellPoints.size() >= 6 && (skin.shellPoints.size() % 2) == 0) {
      std::vector<Gdiplus::PointF> pts;
      pts.reserve(skin.shellPoints.size() / 2);
      for (size_t i = 0; i < skin.shellPoints.size(); i += 2) {
        pts.emplace_back(r.X + r.Width * skin.shellPoints[i] / 100.0f,
                         r.Y + r.Height * skin.shellPoints[i + 1] / 100.0f);
      }
      path->AddPolygon(pts.data(), static_cast<INT>(pts.size()));
      return;
    }
    if (skin.shellForm == 2 || skin.shellForm == 3) {
      // Exact 12-point ShellPath from SculptedShell.swift
      Gdiplus::REAL d = std::min<Gdiplus::REAL>({ScaleF(14.0f, dpi), r.Width / 5.0f, r.Height / 3.0f});
      Gdiplus::REAL ridge = (skin.shellForm == 3) ? ScaleF(5.0f, dpi) : 0.0f;
      Gdiplus::REAL peakHalf = std::min<Gdiplus::REAL>(ScaleF(20.0f, dpi), std::max<Gdiplus::REAL>(4.0f, r.Width / 2.0f - d));
      Gdiplus::REAL midX = r.X + r.Width * 0.5f;
      Gdiplus::REAL midY = r.Y + r.Height * 0.5f;
      Gdiplus::PointF pts[12] = {
          {r.X, midY},
          {r.X + d, r.Y + ridge},
          {midX - peakHalf, r.Y + ridge},
          {midX, r.Y},
          {midX + peakHalf, r.Y + ridge},
          {r.X + r.Width - d, r.Y + ridge},
          {r.X + r.Width, midY},
          {r.X + r.Width - d, r.Y + r.Height - ridge},
          {midX + peakHalf, r.Y + r.Height - ridge},
          {midX, r.Y + r.Height},
          {midX - peakHalf, r.Y + r.Height - ridge},
          {r.X + d, r.Y + r.Height - ridge},
      };
      path->AddPolygon(pts, 12);
      return;
    }
  }
  // V1/V2 or default: ChamferShape(cut)
  int cutPt = skin.active ? skin.cut : pal.cut;
  if ((skin.active && skin.ornament == 2) || cutPt <= 0) {
    path->AddRectangle(r);
  } else {
    AddChamferPath(path, r, ScaleF(static_cast<float>(cutPt), dpi));
  }
}

// 9-slice image draw matching macOS Image.resizable(capInsets:) + nearest-neighbor in pixel mode
void DrawNineSlice(Gdiplus::Graphics& g, Gdiplus::Bitmap* bmp, const Gdiplus::RectF& dst, int insetSrcPx,
                   bool pixelMode, float opacity = 1.0f) {
  if (!bmp) return;
  const int sw = static_cast<int>(bmp->GetWidth());
  const int sh = static_cast<int>(bmp->GetHeight());
  if (sw <= 0 || sh <= 0 || dst.Width <= 0 || dst.Height <= 0) return;

  Gdiplus::GraphicsState st = g.Save();
  g.SetInterpolationMode(pixelMode ? Gdiplus::InterpolationModeNearestNeighbor
                                   : Gdiplus::InterpolationModeHighQualityBicubic);
  g.SetPixelOffsetMode(pixelMode ? Gdiplus::PixelOffsetModeHalf : Gdiplus::PixelOffsetModeHighQuality);

  Gdiplus::ImageAttributes attrs;
  attrs.SetWrapMode(Gdiplus::WrapModeTileFlipXY);
  if (opacity < 0.999f) {
    Gdiplus::ColorMatrix cm = {
        1, 0, 0, 0, 0,
        0, 1, 0, 0, 0,
        0, 0, 1, 0, 0,
        0, 0, 0, opacity, 0,
        0, 0, 0, 0, 1,
    };
    attrs.SetColorMatrix(&cm, Gdiplus::ColorMatrixFlagsDefault, Gdiplus::ColorAdjustTypeBitmap);
  }

  int n = std::min<int>(insetSrcPx, std::max<int>(0, (std::min<int>(sw, sh) - 1) / 2));
  if (n <= 0 || dst.Width <= n * 2.0f || dst.Height <= n * 2.0f) {
    g.DrawImage(bmp, dst, 0.0f, 0.0f, static_cast<Gdiplus::REAL>(sw), static_cast<Gdiplus::REAL>(sh),
                Gdiplus::UnitPixel, &attrs);
    g.Restore(st);
    return;
  }

  // Destination cap thickness scales proportionally if destination is tight; otherwise 1:1 with source cap.
  Gdiplus::REAL dn = std::min<Gdiplus::REAL>({static_cast<Gdiplus::REAL>(n), dst.Width * 0.4f, dst.Height * 0.4f});
  Gdiplus::REAL sx[4] = {0.0f, static_cast<Gdiplus::REAL>(n), static_cast<Gdiplus::REAL>(sw - n),
                         static_cast<Gdiplus::REAL>(sw)};
  Gdiplus::REAL sy[4] = {0.0f, static_cast<Gdiplus::REAL>(n), static_cast<Gdiplus::REAL>(sh - n),
                         static_cast<Gdiplus::REAL>(sh)};
  Gdiplus::REAL dx[4] = {dst.X, dst.X + dn, dst.X + dst.Width - dn, dst.X + dst.Width};
  Gdiplus::REAL dy[4] = {dst.Y, dst.Y + dn, dst.Y + dst.Height - dn, dst.Y + dst.Height};

  for (int row = 0; row < 3; ++row) {
    for (int col = 0; col < 3; ++col) {
      Gdiplus::RectF dRect(dx[col], dy[row], dx[col + 1] - dx[col], dy[row + 1] - dy[row]);
      Gdiplus::REAL srcW = sx[col + 1] - sx[col];
      Gdiplus::REAL srcH = sy[row + 1] - sy[row];
      if (dRect.Width <= 0.01f || dRect.Height <= 0.01f || srcW <= 0.01f || srcH <= 0.01f) continue;
      g.DrawImage(bmp, dRect, sx[col], sy[row], srcW, srcH, Gdiplus::UnitPixel, &attrs);
    }
  }
  g.Restore(st);
}

void DrawAspectFit(Gdiplus::Graphics& g, Gdiplus::Bitmap* bmp, const Gdiplus::RectF& box, bool pixelMode,
                   float opacity = 1.0f) {
  if (!bmp || box.Width <= 0 || box.Height <= 0) return;
  Gdiplus::REAL sw = static_cast<Gdiplus::REAL>(bmp->GetWidth());
  Gdiplus::REAL sh = static_cast<Gdiplus::REAL>(bmp->GetHeight());
  if (sw <= 0 || sh <= 0) return;

  Gdiplus::REAL scale = std::min<Gdiplus::REAL>(box.Width / sw, box.Height / sh);
  Gdiplus::REAL dw = sw * scale;
  Gdiplus::REAL dh = sh * scale;
  Gdiplus::RectF dst(box.X + (box.Width - dw) * 0.5f, box.Y + (box.Height - dh) * 0.5f, dw, dh);

  Gdiplus::GraphicsState st = g.Save();
  g.SetInterpolationMode(pixelMode ? Gdiplus::InterpolationModeNearestNeighbor
                                   : Gdiplus::InterpolationModeHighQualityBicubic);
  g.SetPixelOffsetMode(pixelMode ? Gdiplus::PixelOffsetModeHalf : Gdiplus::PixelOffsetModeHighQuality);

  Gdiplus::ImageAttributes attrs;
  attrs.SetWrapMode(Gdiplus::WrapModeTileFlipXY);
  if (opacity < 0.999f) {
    Gdiplus::ColorMatrix cm = {
        1, 0, 0, 0, 0,
        0, 1, 0, 0, 0,
        0, 0, 1, 0, 0,
        0, 0, 0, opacity, 0,
        0, 0, 0, 0, 1,
    };
    attrs.SetColorMatrix(&cm, Gdiplus::ColorMatrixFlagsDefault, Gdiplus::ColorAdjustTypeBitmap);
  }
  g.DrawImage(bmp, dst, 0.0f, 0.0f, sw, sh, Gdiplus::UnitPixel, &attrs);
  g.Restore(st);
}

// Procedural metallic demon-horn wings — exact port of SculptedShell.swift HornedCrest!
void DrawHornedCrest(Gdiplus::Graphics& g, const Gdiplus::RectF& box, const SkinPalette& pal, bool leftSide) {
  if (box.Width <= 2 || box.Height <= 2) return;
  Gdiplus::GraphicsState st = g.Save();
  g.SetSmoothingMode(Gdiplus::SmoothingModeHighQuality);

  Gdiplus::REAL scale = std::min<Gdiplus::REAL>(box.Width / 48.0f, box.Height / 76.0f);
  g.TranslateTransform(box.X + box.Width * 0.5f, box.Y + box.Height * 0.5f);
  g.ScaleTransform((leftSide ? 1.0f : -1.0f) * scale, scale);

  Gdiplus::Color brass = ToGpColor(pal.edge);
  Gdiplus::Color gold = ToGpColor(pal.gold);
  Gdiplus::Color dark = ToGpColor(pal.canvas);
  Gdiplus::Color top = ToGpColor(pal.panel);
  Gdiplus::Color amber = ToGpColor(pal.accent);
  Gdiplus::Color sel = ToGpColor(pal.selection);

  auto drawFacet = [&](const std::vector<Gdiplus::PointF>& pts, const std::vector<Gdiplus::Color>& colors,
                       Gdiplus::Color edgeColor, float dir) {
    std::vector<Gdiplus::PointF> mp;
    mp.reserve(pts.size());
    for (const auto& p : pts) mp.emplace_back(p.X * dir, p.Y);
    Gdiplus::GraphicsPath fp;
    fp.AddPolygon(mp.data(), static_cast<INT>(mp.size()));
    Gdiplus::PointF p0 = mp[0];
    Gdiplus::PointF p2 = mp[mp.size() > 2 ? 2 : 1];
    if (std::fabs(p0.X - p2.X) < 0.1f && std::fabs(p0.Y - p2.Y) < 0.1f) p2.Y += 1.0f;
    Gdiplus::LinearGradientBrush br(p0, p2, colors.front(), colors.back());
    if (colors.size() > 2) {
      std::vector<Gdiplus::REAL> pos(colors.size());
      for (size_t i = 0; i < colors.size(); ++i) {
        pos[i] = static_cast<Gdiplus::REAL>(i) / static_cast<Gdiplus::REAL>(colors.size() - 1);
      }
      br.SetInterpolationColors(colors.data(), pos.data(), static_cast<INT>(colors.size()));
    }
    g.FillPath(&br, &fp);
    Gdiplus::Pen pen(edgeColor, 0.7f);
    pen.SetLineJoin(Gdiplus::LineJoinMiter);
    g.DrawPath(&pen, &fp);
  };

  for (float dir : {-1.0f, 1.0f}) {
    drawFacet({{5, -9}, {14, -18}, {20, -36}, {22, -16}, {16, 0}, {6, 6}}, {dark, brass, dark, gold}, brass, dir);
    drawFacet({{19, -30}, {18, -14}, {9, -3}, {14, -17}}, {gold, brass, dark}, brass, dir);
    drawFacet({{0, -23}, {13, -5}, {19, -9}, {13, 14}, {0, 34}}, {brass, dark, brass, dark}, gold, dir);
    drawFacet({{0, -14}, {15, -3}, {10, 14}, {0, 27}}, {dark, top, dark}, brass, dir);
    drawFacet({{0, 3}, {17, -6}, {11, 5}, {4, 8}}, {brass, dark}, brass, dir);
    drawFacet({{3, 6}, {12, 1}, {9, 6}, {5, 8}}, {amber, gold}, amber, dir);
    drawFacet({{0, 6}, {4, 15}, {0, 24}}, {gold, dark}, brass, dir);
    drawFacet({{0, -16}, {5, -7}, {0, 1}}, {gold, amber, sel}, gold, dir);
  }

  g.Restore(st);
}

void DrawDiamond(Gdiplus::Graphics& g, Gdiplus::REAL cx, Gdiplus::REAL cy, Gdiplus::REAL half, Gdiplus::Color fill,
                 Gdiplus::Color stroke) {
  Gdiplus::PointF pts[4] = {{cx, cy - half}, {cx + half, cy}, {cx, cy + half}, {cx - half, cy}};
  Gdiplus::SolidBrush br(fill);
  Gdiplus::Pen pen(stroke, 1.0f);
  g.FillPolygon(&br, pts, 4);
  g.DrawPolygon(&pen, pts, 4);
}

void DrawGothicFrameOrnaments(Gdiplus::Graphics& g, const Gdiplus::RectF& r, int dpi, const SkinPalette& pal) {
  Gdiplus::Color gold = ToGpColor(pal.gold);
  Gdiplus::Color goldSoft = ToGpColor(pal.gold, 118);
  Gdiplus::Color accent = ToGpColor(pal.accent);

  Gdiplus::RectF insetR = r;
  insetR.Inflate(-ScaleF(2.5f, dpi), -ScaleF(2.5f, dpi));
  Gdiplus::GraphicsPath inner;
  AddChamferPath(&inner, insetR, std::max<Gdiplus::REAL>(0.0f, ScaleF(static_cast<float>(pal.cut), dpi) - ScaleF(2.0f, dpi)));
  Gdiplus::Pen innerPen(goldSoft, 0.8f);
  g.DrawPath(&innerPen, &inner);

  Gdiplus::REAL cx = r.X + r.Width * 0.5f;
  Gdiplus::REAL halfW = std::min<Gdiplus::REAL>(ScaleF(28.0f, dpi), r.Width * 0.25f);
  Gdiplus::REAL d = ScaleF(3.0f, dpi);
  for (bool top : {true, false}) {
    Gdiplus::REAL y = top ? (r.Y + ScaleF(3.5f, dpi)) : (r.Y + r.Height - ScaleF(3.5f, dpi));
    Gdiplus::LinearGradientBrush leftGrad(Gdiplus::PointF(cx - halfW, y), Gdiplus::PointF(cx - d, y),
                                          Gdiplus::Color(0, GetRValue(pal.gold), GetGValue(pal.gold), GetBValue(pal.gold)),
                                          gold);
    Gdiplus::Pen lp(&leftGrad, 1.0f);
    g.DrawLine(&lp, cx - halfW, y, cx - d - 1.0f, y);
    Gdiplus::LinearGradientBrush rightGrad(Gdiplus::PointF(cx + d, y), Gdiplus::PointF(cx + halfW, y), gold,
                                           Gdiplus::Color(0, GetRValue(pal.gold), GetGValue(pal.gold), GetBValue(pal.gold)));
    Gdiplus::Pen rp(&rightGrad, 1.0f);
    g.DrawLine(&rp, cx + d + 1.0f, y, cx + halfW, y);
    DrawDiamond(g, cx, y, d, accent, gold);
  }
}

void DrawEmberGlow(Gdiplus::Graphics& g, const Gdiplus::RectF& r, Gdiplus::REAL cut, COLORREF accent) {
  // Multi-ring soft glow matching macOS EmberGlow
  for (int i = 3; i >= 1; --i) {
    Gdiplus::RectF gr = r;
    gr.Inflate(static_cast<Gdiplus::REAL>(i), static_cast<Gdiplus::REAL>(i));
    Gdiplus::GraphicsPath gp;
    AddChamferPath(&gp, gr, cut + i * 0.5f);
    BYTE alpha = static_cast<BYTE>(i == 3 ? 38 : (i == 2 ? 75 : 130));
    Gdiplus::Pen pen(ToGpColor(accent, alpha), 1.5f);
    g.DrawPath(&pen, &gp);
  }
}

// Draws crisp GDI ClearType-like text inside our GDI+ ARGB surface with proper alpha
void DrawTextGdiPlus(Gdiplus::Graphics& g, const std::wstring& text, const Gdiplus::Font& font,
                     const Gdiplus::RectF& rect, Gdiplus::Color color, Gdiplus::StringAlignment align,
                     bool underline = false) {
  if (text.empty()) return;
  Gdiplus::StringFormat fmt(Gdiplus::StringFormat::GenericTypographic());
  fmt.SetAlignment(align);
  fmt.SetLineAlignment(Gdiplus::StringAlignmentCenter);
  fmt.SetFormatFlags(Gdiplus::StringFormatFlagsNoWrap | Gdiplus::StringFormatFlagsMeasureTrailingSpaces);
  Gdiplus::SolidBrush brush(color);
  g.DrawString(text.c_str(), static_cast<INT>(text.size()), &font, rect, &fmt, &brush);
  if (underline) {
    Gdiplus::RectF box;
    g.MeasureString(text.c_str(), static_cast<INT>(text.size()), &font, Gdiplus::PointF(rect.X, rect.Y), &fmt, &box);
    Gdiplus::REAL uy = rect.Y + (rect.Height + box.Height) * 0.5f - 1.0f;
    Gdiplus::Pen up(color, 1.0f);
    g.DrawLine(&up, rect.X, uy, rect.X + std::min<Gdiplus::REAL>(box.Width, rect.Width), uy);
  }
}

Gdiplus::REAL MeasureTextW(Gdiplus::Graphics& g, const std::wstring& text, const Gdiplus::Font& font) {
  if (text.empty()) return 0.0f;
  Gdiplus::StringFormat fmt(Gdiplus::StringFormat::GenericTypographic());
  fmt.SetFormatFlags(Gdiplus::StringFormatFlagsNoWrap | Gdiplus::StringFormatFlagsMeasureTrailingSpaces);
  Gdiplus::RectF box;
  g.MeasureString(text.c_str(), static_cast<INT>(text.size()), &font, Gdiplus::PointF(0, 0), &fmt, &box);
  return box.Width;
}

std::unique_ptr<Gdiplus::Font> MakeFont(const std::wstring& face, Gdiplus::REAL sizePx, INT style) {
  auto f = std::make_unique<Gdiplus::Font>(face.c_str(), sizePx, style, Gdiplus::UnitPixel);
  if (f->GetLastStatus() == Gdiplus::Ok) return f;
  return std::make_unique<Gdiplus::Font>(L"Microsoft YaHei UI", sizePx, style, Gdiplus::UnitPixel);
}

struct TextDrawCmd {
  std::wstring text;
  std::wstring face;
  float sizePx = 15.0f;
  bool bold = false;
  Gdiplus::RectF rect;
  Gdiplus::Color color;
  Gdiplus::StringAlignment align = Gdiplus::StringAlignmentNear;
  bool underline = false;
};

}  // namespace

struct CandidateWindow::DWriteContext {
  Microsoft::WRL::ComPtr<IDWriteFactory> dwrite;
  Microsoft::WRL::ComPtr<ID2D1Factory> d2d;
  Microsoft::WRL::ComPtr<IWICImagingFactory> wic;
  Microsoft::WRL::ComPtr<IDWriteFontCollection> sysFonts;
  std::unordered_map<std::wstring, Microsoft::WRL::ComPtr<IDWriteTextFormat>> formatCache;
  bool ready = false;

  void EnsureInit() {
    if (ready) return;
    HRESULT hr = DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory),
                                     reinterpret_cast<IUnknown**>(dwrite.ReleaseAndGetAddressOf()));
    if (FAILED(hr) || !dwrite) return;
    hr = D2D1CreateFactory(D2D1_FACTORY_TYPE_SINGLE_THREADED, d2d.ReleaseAndGetAddressOf());
    if (FAILED(hr) || !d2d) return;
    hr = CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER,
                          IID_PPV_ARGS(wic.ReleaseAndGetAddressOf()));
    if (FAILED(hr) || !wic) return;
    dwrite->GetSystemFontCollection(sysFonts.ReleaseAndGetAddressOf(), FALSE);
    ready = true;
  }

  std::wstring ResolveFace(const std::wstring& requested) {
    if (!requested.empty() && sysFonts) {
      UINT32 idx = 0;
      BOOL exists = FALSE;
      if (SUCCEEDED(sysFonts->FindFamilyName(requested.c_str(), &idx, &exists)) && exists) {
        return requested;
      }
    }
    return L"Microsoft YaHei UI";
  }

  IDWriteTextFormat* GetFormat(const std::wstring& face, float sizePx, bool bold) {
    EnsureInit();
    if (!ready) return nullptr;
    std::wstring resolved = ResolveFace(face);
    int sizeTenths = static_cast<int>(std::lround(sizePx * 10.0f));
    std::wstring key = resolved + L"|" + std::to_wstring(sizeTenths) + (bold ? L"|B" : L"|R");
    auto it = formatCache.find(key);
    if (it != formatCache.end()) return it->second.Get();

    Microsoft::WRL::ComPtr<IDWriteTextFormat> fmt;
    HRESULT hr = dwrite->CreateTextFormat(
        resolved.c_str(), nullptr, bold ? DWRITE_FONT_WEIGHT_BOLD : DWRITE_FONT_WEIGHT_NORMAL,
        DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, sizePx, L"zh-CN", fmt.GetAddressOf());
    if (FAILED(hr) || !fmt) return nullptr;
    fmt->SetWordWrapping(DWRITE_WORD_WRAPPING_NO_WRAP);
    fmt->SetParagraphAlignment(DWRITE_PARAGRAPH_ALIGNMENT_CENTER);
    if (formatCache.size() > 64) formatCache.clear();
    formatCache[key] = fmt;
    return fmt.Get();
  }

  bool MeasureWidth(const std::wstring& text, const std::wstring& face, float sizePx, bool bold, float* outWidth) {
    if (text.empty()) {
      *outWidth = 0.0f;
      return true;
    }
    IDWriteTextFormat* fmt = GetFormat(face, sizePx, bold);
    if (!fmt) return false;
    Microsoft::WRL::ComPtr<IDWriteTextLayout> layout;
    HRESULT hr = dwrite->CreateTextLayout(text.c_str(), static_cast<UINT32>(text.size()), fmt, 10000.0f, 1000.0f,
                                          layout.GetAddressOf());
    if (FAILED(hr) || !layout) return false;
    DWRITE_TEXT_METRICS metrics = {};
    if (FAILED(layout->GetMetrics(&metrics))) return false;
    DWRITE_OVERHANG_METRICS overhang = {};
    float extraRight = 0.0f;
    if (SUCCEEDED(layout->GetOverhangMetrics(&overhang)) && overhang.right > 0.0f) {
      extraRight = overhang.right;
    }
    *outWidth = metrics.widthIncludingTrailingWhitespace + extraRight;
    return true;
  }

  bool RenderLayer(Gdiplus::Graphics& dstG, int width, int height, const std::vector<TextDrawCmd>& cmds) {
    EnsureInit();
    if (!ready || cmds.empty() || width <= 0 || height <= 0) return ready;

    Microsoft::WRL::ComPtr<IWICBitmap> wicBmp;
    HRESULT hr = wic->CreateBitmap(static_cast<UINT>(width), static_cast<UINT>(height),
                                   GUID_WICPixelFormat32bppPBGRA, WICBitmapCacheOnLoad, wicBmp.GetAddressOf());
    if (FAILED(hr) || !wicBmp) return false;

    D2D1_RENDER_TARGET_PROPERTIES props = D2D1::RenderTargetProperties(
        D2D1_RENDER_TARGET_TYPE_SOFTWARE,
        D2D1::PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_PREMULTIPLIED), 96.0f, 96.0f);
    Microsoft::WRL::ComPtr<ID2D1RenderTarget> rt;
    hr = d2d->CreateWicBitmapRenderTarget(wicBmp.Get(), props, rt.GetAddressOf());
    if (FAILED(hr) || !rt) return false;

    rt->BeginDraw();
    rt->Clear(D2D1::ColorF(0.0f, 0.0f, 0.0f, 0.0f));
    rt->SetTextAntialiasMode(D2D1_TEXT_ANTIALIAS_MODE_GRAYSCALE);

    for (const auto& cmd : cmds) {
      if (cmd.text.empty()) continue;
      IDWriteTextFormat* fmt = GetFormat(cmd.face, cmd.sizePx, cmd.bold);
      if (!fmt) continue;

      float boxW = std::max<float>(4.0f, cmd.rect.Width);
      float boxH = std::max<float>(4.0f, cmd.rect.Height);
      Microsoft::WRL::ComPtr<IDWriteTextLayout> layout;
      if (FAILED(dwrite->CreateTextLayout(cmd.text.c_str(), static_cast<UINT32>(cmd.text.size()), fmt, boxW, boxH,
                                          layout.GetAddressOf())) ||
          !layout) {
        continue;
      }

      DWRITE_TEXT_ALIGNMENT dAlign = DWRITE_TEXT_ALIGNMENT_LEADING;
      if (cmd.align == Gdiplus::StringAlignmentCenter) dAlign = DWRITE_TEXT_ALIGNMENT_CENTER;
      else if (cmd.align == Gdiplus::StringAlignmentFar) dAlign = DWRITE_TEXT_ALIGNMENT_TRAILING;
      layout->SetTextAlignment(dAlign);
      layout->SetParagraphAlignment(DWRITE_PARAGRAPH_ALIGNMENT_CENTER);
      layout->SetWordWrapping(DWRITE_WORD_WRAPPING_NO_WRAP);

      D2D1_COLOR_F colorF = D2D1::ColorF(cmd.color.GetR() / 255.0f, cmd.color.GetG() / 255.0f,
                                         cmd.color.GetB() / 255.0f, cmd.color.GetA() / 255.0f);
      Microsoft::WRL::ComPtr<ID2D1SolidColorBrush> brush;
      if (FAILED(rt->CreateSolidColorBrush(colorF, brush.GetAddressOf())) || !brush) continue;

      rt->DrawTextLayout(D2D1::Point2F(cmd.rect.X, cmd.rect.Y), layout.Get(), brush.Get(),
                         D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT);

      if (cmd.underline) {
        DWRITE_TEXT_METRICS m = {};
        if (SUCCEEDED(layout->GetMetrics(&m))) {
          float uy = cmd.rect.Y + (boxH + m.height) * 0.5f - 1.0f;
          float uw = std::min<float>(m.widthIncludingTrailingWhitespace, boxW);
          rt->DrawLine(D2D1::Point2F(cmd.rect.X, uy), D2D1::Point2F(cmd.rect.X + uw, uy), brush.Get(), 1.0f);
        }
      }
    }

    hr = rt->EndDraw();
    if (FAILED(hr)) return false;

    WICRect lockRect = {0, 0, width, height};
    Microsoft::WRL::ComPtr<IWICBitmapLock> lock;
    hr = wicBmp->Lock(&lockRect, WICBitmapLockRead, lock.GetAddressOf());
    if (FAILED(hr) || !lock) return false;

    UINT stride = 0;
    UINT bufSize = 0;
    BYTE* data = nullptr;
    if (FAILED(lock->GetStride(&stride)) || FAILED(lock->GetDataPointer(&bufSize, &data)) || !data) {
      return false;
    }

    Gdiplus::Bitmap textLayer(width, height, static_cast<INT>(stride), PixelFormat32bppPARGB, data);
    dstG.DrawImage(&textLayer, 0, 0);
    return true;
  }
};

CandidateWindow::CandidateWindow() : dwrite_(std::make_unique<DWriteContext>()) {}

CandidateWindow::~CandidateWindow() {
  if (hwnd_) {
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
  dwrite_.reset();
}

void CandidateWindow::SetUserDir(const std::wstring& userDir) {
  skinCache_.SetUserDir(userDir);
}

void CandidateWindow::SetCallbacks(SelectCallback onSelect, PageCallback onPage, DeleteCallback onDelete) {
  onSelect_ = std::move(onSelect);
  onPage_ = std::move(onPage);
  onDelete_ = std::move(onDelete);
}

void CandidateWindow::SetUiConfig(const UiConfig& config) {
  uiConfig_ = config;
}

bool CandidateWindow::IsVisible() const {
  return hwnd_ != nullptr && IsWindowVisible(hwnd_) != FALSE;
}

int CandidateWindow::DpiForCaret(const RECT& caretRect) const {
  HMONITOR mon = MonitorFromRect(&caretRect, MONITOR_DEFAULTTONEAREST);
  if (mon) {
    using GetDpiForMonitorFn = HRESULT(WINAPI*)(HMONITOR, int, UINT*, UINT*);
    static auto fn = reinterpret_cast<GetDpiForMonitorFn>(
        GetProcAddress(LoadLibraryW(L"shcore.dll"), "GetDpiForMonitor"));
    if (fn) {
      UINT dx = 96, dy = 96;
      if (SUCCEEDED(fn(mon, 0, &dx, &dy)) && dx > 0) {
        return static_cast<int>(dx);
      }
    }
  }
  HWND fg = GetForegroundWindow();
  UINT dpi = fg ? GetDpiForWindow(fg) : 0;
  if (!dpi) dpi = GetDpiForSystem();
  return dpi ? static_cast<int>(dpi) : 96;
}

int CandidateWindow::CurrentDpi() const {
  if (hwnd_) {
    UINT d = GetDpiForWindow(hwnd_);
    if (d > 0) return static_cast<int>(d);
  }
  return dpi_ > 0 ? dpi_ : 96;
}

void CandidateWindow::EnsureWindow() {
  if (hwnd_) return;
  static bool registered = false;
  if (!registered) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.style = CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = WndProc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
    wc.lpszClassName = kWindowClass;
    RegisterClassExW(&wc);
    registered = true;
  }
  hwnd_ = CreateWindowExW(WS_EX_TOPMOST | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW | WS_EX_LAYERED, kWindowClass,
                          L"ZIME", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
  if (hwnd_) {
    SetWindowLongPtrW(hwnd_, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
  }
}

void CandidateWindow::Hide() {
  hoverCandidate_ = -1;
  hoverButton_ = 0;
  candidateRects_.clear();
  if (hwnd_ && IsWindowVisible(hwnd_)) {
    ShowWindow(hwnd_, SW_HIDE);
  }
}

void CandidateWindow::RecalcLayout(int dpi, const SkinAssets& skin, int* outWidth, int* outHeight) {
  candidateRects_.clear();
  prevBtnRect_ = {0, 0, 0, 0};
  nextBtnRect_ = {0, 0, 0, 0};
  pageNumRect_ = {0, 0, 0, 0};
  preeditRect_ = {0, 0, 0, 0};

  const auto& pal = uiConfig_.palette;
  const bool hasShell = skin.active && skin.hasShell;
  const bool inferno = hasShell && skin.shellForm == 3;
  const bool rounded = hasShell && skin.shellForm == 1;
  const bool horizontal = (skin.active && skin.orientationOverride == 1) ||
                          (!(skin.active && skin.orientationOverride == 2) && uiConfig_.horizontal);

  const int spacingPt = skin.active ? skin.spacing : std::clamp(pal.spacing, 2, 16);
  const int itemPadPt = skin.active ? skin.padding : std::clamp(pal.padding, 6, 16);
  const int itemSpacing = Scale(spacingPt, dpi);
  const int itemPadX = Scale(itemPadPt, dpi);
  const int bodyPadX = Scale(hasShell ? (rounded ? 11 : 20) : 10, dpi);
  const int bodyPadY = Scale(hasShell ? (inferno ? 12 : 7) : 7, dpi);
  const int labelGap = Scale(5, dpi);
  const int commentGap = Scale(6, dpi);
  const int fontPx = Scale(std::clamp(uiConfig_.fontSizePt, 11, 28), dpi);
  const int preeditPx = std::max(Scale(12, dpi), fontPx - Scale(1, dpi));
  const int labelPx = std::max(Scale(11, dpi), fontPx - Scale(3, dpi));
  const int rowHeight = std::max(Scale(28, dpi), fontPx + Scale(11, dpi));
  const int headerHeight = std::max(Scale(22, dpi), preeditPx + Scale(7, dpi));

  const bool skinFloating = skin.active && skin.hasFloating && skin.floating;
  showHeader_ = (skinFloating || uiConfig_.showPreedit) && !snapshot_.preedit.empty();
  showPager_ = (snapshot_.pageNo > 0) || !snapshot_.isLastPage;
  const int pagerBtnW = Scale(20, dpi);
  const int pagerNumW = Scale(18, dpi);
  const int pagerGap = Scale(3, dpi);
  const int pagerTotalW = showPager_ ? (pagerBtnW * 2 + pagerNumW + pagerGap * 2 + Scale(8, dpi)) : 0;

  // Measure text using DirectWrite (for accurate color emoji + font fallback widths), falling back to GDI+
  Gdiplus::Bitmap dummy(1, 1, PixelFormat32bppPARGB);
  Gdiplus::Graphics g(&dummy);
  g.SetTextRenderingHint(Gdiplus::TextRenderingHintAntiAliasGridFit);

  std::wstring mainFace = (skin.active && !skin.fontName.empty())
                              ? skin.fontName
                              : (skin.active && skin.ornament == 1 ? L"SimSun" : L"Microsoft YaHei UI");
  std::wstring preFace = (skin.active && !skin.preeditFontName.empty()) ? skin.preeditFontName : mainFace;
  const bool mainBold = skin.active && skin.fontBold;
  auto textFont = MakeFont(mainFace, static_cast<Gdiplus::REAL>(fontPx),
                           mainBold ? Gdiplus::FontStyleBold : Gdiplus::FontStyleRegular);
  auto boldFont = MakeFont(mainFace, static_cast<Gdiplus::REAL>(fontPx), Gdiplus::FontStyleBold);
  auto preFont = MakeFont(preFace, static_cast<Gdiplus::REAL>(preeditPx), Gdiplus::FontStyleBold);
  auto labelFont = MakeFont(L"Consolas", static_cast<Gdiplus::REAL>(labelPx), Gdiplus::FontStyleBold);

  auto measureW = [&](const std::wstring& text, const std::wstring& face, float sizePx, bool bold,
                      const Gdiplus::Font& fallbackFont) -> float {
    float w = 0.0f;
    if (dwrite_ && dwrite_->MeasureWidth(text, face, sizePx, bold, &w)) return w;
    return MeasureTextW(g, text, fallbackFont);
  };

  int headerWidth = 0;
  if (showHeader_) {
    headerWidth =
        static_cast<int>(std::ceil(measureW(snapshot_.preedit, preFace, static_cast<float>(preeditPx), true, *preFont))) +
        Scale(22, dpi);
  }

  // Outer shadow/glow margin + V3 horizontal endpiece caps
  outerMargin_ = Scale(6, dpi);
  const bool hasEndpiece = hasShell && skin.shellCap > 0 && (skin.imgLeft || skin.imgRight || inferno);
  capPx_ = hasEndpiece ? Scale(skin.shellCap, dpi) : 0;

  int bodyW = 0;
  int bodyH = 0;
  int contentTop = bodyPadY + (!hasShell && pal.ornament == 1 ? Scale(3, dpi) : 0);
  if (showHeader_) {
    contentTop += headerHeight + Scale(6, dpi);
  }

  // Measure body dimensions first (relative to body origin 0,0)
  std::vector<RECT> relCandRects;
  if (horizontal) {
    int x = bodyPadX;
    int y = contentTop;
    for (size_t i = 0; i < snapshot_.candidates.size(); ++i) {
      const auto& item = snapshot_.candidates[i];
      const bool isSelected = (static_cast<int>(i) == snapshot_.highlighted);
      int lw = static_cast<int>(std::ceil(measureW(item.label, L"Consolas", static_cast<float>(labelPx), true, *labelFont)));
      int tw = static_cast<int>(std::ceil(measureW(item.text, mainFace, static_cast<float>(fontPx),
                                                   isSelected || mainBold, isSelected ? *boldFont : *textFont)));
      int itemW = itemPadX * 2 + lw + labelGap + tw;
      if (ShouldShowComment(uiConfig_, item.comment)) {
        int cw = static_cast<int>(
            std::ceil(measureW(item.comment, L"Consolas", static_cast<float>(labelPx), true, *labelFont)));
        itemW += commentGap + cw;
      }
      relCandRects.push_back({x, y, x + itemW, y + rowHeight});
      x += itemW + itemSpacing;
    }
    int rowW = relCandRects.empty() ? 0 : (x - itemSpacing - bodyPadX);
    int minW = Scale(hasShell ? 100 : 140, dpi);
    int rowNeedW = bodyPadX * 2 + rowW + (!showHeader_ ? pagerTotalW : 0);
    int hdrNeedW = bodyPadX * 2 + headerWidth + (showHeader_ ? pagerTotalW : 0);
    bodyW = std::max({minW, rowNeedW, hdrNeedW});
    bodyH = contentTop + rowHeight + bodyPadY + (!hasShell && pal.ornament == 1 ? Scale(3, dpi) : 0);
  } else {
    int maxLabelW = 0;
    int maxContentW = 0;
    for (size_t i = 0; i < snapshot_.candidates.size(); ++i) {
      const auto& item = snapshot_.candidates[i];
      const bool isSelected = (static_cast<int>(i) == snapshot_.highlighted);
      int lw = static_cast<int>(std::ceil(measureW(item.label, L"Consolas", static_cast<float>(labelPx), true, *labelFont)));
      if (lw > maxLabelW) maxLabelW = lw;
      int tw = static_cast<int>(std::ceil(measureW(item.text, mainFace, static_cast<float>(fontPx),
                                                   isSelected || mainBold, isSelected ? *boldFont : *textFont)));
      if (ShouldShowComment(uiConfig_, item.comment)) {
        tw += commentGap +
              static_cast<int>(
                  std::ceil(measureW(item.comment, L"Consolas", static_cast<float>(labelPx), true, *labelFont)));
      }
      if (tw > maxContentW) maxContentW = tw;
    }
    int minW = Scale(168, dpi);
    int rowNeedW = bodyPadX * 2 + itemPadX * 2 + maxLabelW + labelGap + maxContentW;
    int hdrNeedW = bodyPadX * 2 + headerWidth + pagerTotalW;
    bodyW = std::max({minW, rowNeedW, hdrNeedW});

    int y = contentTop;
    for (size_t i = 0; i < snapshot_.candidates.size(); ++i) {
      relCandRects.push_back({bodyPadX, y, bodyW - bodyPadX, y + rowHeight});
      y += rowHeight + std::max(Scale(2, dpi), itemSpacing / 2);
    }
    if (!relCandRects.empty()) y -= std::max(Scale(2, dpi), itemSpacing / 2);
    bodyH = y + bodyPadY + (!hasShell && pal.ornament == 1 ? Scale(3, dpi) : 0);
    if (!showHeader_ && showPager_) {
      bodyH += pagerBtnW + Scale(6, dpi);
    }
  }
  bodyH = std::max(bodyH, Scale(38, dpi));

  // Compute total window bounds allowing endpieces (e.g. HornedCrest / grass blocks) to overhang vertically & horizontally
  int endpieceMaxH = 0;
  if (hasEndpiece) {
    int epW = capPx_ + Scale(14, dpi);
    endpieceMaxH = std::min<int>(Scale(96, dpi), static_cast<int>(epW * 1.65f));
  }
  int totalContentW = capPx_ * 2 + bodyW;
  int totalContentH = std::max<int>(bodyH, endpieceMaxH);

  int winW = totalContentW + outerMargin_ * 2;
  int winH = totalContentH + outerMargin_ * 2;

  int bodyLeft = outerMargin_ + capPx_;
  int bodyTop = outerMargin_ + (totalContentH - bodyH) / 2;
  bodyRect_ = {bodyLeft, bodyTop, bodyLeft + bodyW, bodyTop + bodyH};

  for (const auto& r : relCandRects) {
    candidateRects_.push_back({bodyLeft + r.left, bodyTop + r.top, bodyLeft + r.right, bodyTop + r.bottom});
  }

  if (showHeader_) {
    int hdrTop = bodyTop + bodyPadY + (!hasShell && pal.ornament == 1 ? Scale(3, dpi) : 0);
    preeditRect_ = {bodyLeft + bodyPadX, hdrTop, bodyRect_.right - bodyPadX - (showPager_ ? pagerTotalW : 0),
                    hdrTop + headerHeight};
  }

  if (showPager_) {
    int btnTop = 0;
    if (showHeader_) {
      btnTop = preeditRect_.top + (headerHeight - pagerBtnW) / 2;
    } else if (horizontal && !candidateRects_.empty()) {
      btnTop = candidateRects_.front().top + (rowHeight - pagerBtnW) / 2;
    } else {
      btnTop = bodyRect_.bottom - bodyPadY - pagerBtnW;
    }
    int nextRight = bodyRect_.right - bodyPadX;
    nextBtnRect_ = {nextRight - pagerBtnW, btnTop, nextRight, btnTop + pagerBtnW};
    pageNumRect_ = {nextBtnRect_.left - pagerGap - pagerNumW, btnTop, nextBtnRect_.left - pagerGap, btnTop + pagerBtnW};
    prevBtnRect_ = {pageNumRect_.left - pagerGap - pagerBtnW, btnTop, pageNumRect_.left - pagerGap, btnTop + pagerBtnW};
  }

  *outWidth = winW;
  *outHeight = winH;
}

void CandidateWindow::RenderLayered(int x, int y, int width, int height) {
  if (!hwnd_ || width <= 0 || height <= 0) return;

  BITMAPV5HEADER bi = {};
  bi.bV5Size = sizeof(bi);
  bi.bV5Width = width;
  bi.bV5Height = -height;  // top-down DIB
  bi.bV5Planes = 1;
  bi.bV5BitCount = 32;
  bi.bV5Compression = BI_BITFIELDS;
  bi.bV5RedMask = 0x00FF0000;
  bi.bV5GreenMask = 0x0000FF00;
  bi.bV5BlueMask = 0x000000FF;
  bi.bV5AlphaMask = 0xFF000000;

  HDC screen = GetDC(nullptr);
  HDC memDC = CreateCompatibleDC(screen);
  void* bits = nullptr;
  HBITMAP dib = CreateDIBSection(screen, reinterpret_cast<BITMAPINFO*>(&bi), DIB_RGB_COLORS, &bits, nullptr, 0);
  if (!dib || !bits) {
    if (dib) DeleteObject(dib);
    DeleteDC(memDC);
    ReleaseDC(nullptr, screen);
    return;
  }
  std::memset(bits, 0, static_cast<size_t>(width) * height * 4);
  HGDIOBJ oldBmp = SelectObject(memDC, dib);

  const auto& pal = uiConfig_.palette;
  const SkinAssets& skin = skinCache_.Current();
  const int dpi = dpi_ > 0 ? dpi_ : CurrentDpi();
  const bool pixelMode = (skin.active ? (skin.ornament == 2) : (pal.ornament == 2));
  const bool hasShell = skin.active && skin.hasShell;
  const bool inferno = hasShell && skin.shellForm == 3;
  const int cutPt = skin.active ? skin.cut : pal.cut;
  const int itemPadPt = skin.active ? skin.padding : std::clamp(pal.padding, 6, 16);
  const int itemPadX = Scale(itemPadPt, dpi);
  const int labelGap = Scale(5, dpi);
  const int commentGap = Scale(6, dpi);
  const int fontPx = Scale(std::clamp(uiConfig_.fontSizePt, 11, 28), dpi);
  const int preeditPx = std::max(Scale(12, dpi), fontPx - Scale(1, dpi));
  const int labelPx = std::max(Scale(11, dpi), fontPx - Scale(3, dpi));
  const float backingOpacity = std::clamp(skin.active ? skin.opacity : pal.opacity, 50, 100) / 100.0f;
  const BYTE backingAlpha = static_cast<BYTE>(backingOpacity * 255.0f + 0.5f);

  {
    Gdiplus::Bitmap surface(width, height, width * 4, PixelFormat32bppPARGB, static_cast<BYTE*>(bits));
    Gdiplus::Graphics g(&surface);
    g.SetSmoothingMode(pixelMode ? Gdiplus::SmoothingModeNone : Gdiplus::SmoothingModeHighQuality);
    g.SetTextRenderingHint(Gdiplus::TextRenderingHintAntiAliasGridFit);

    Gdiplus::RectF bodyF(static_cast<Gdiplus::REAL>(bodyRect_.left), static_cast<Gdiplus::REAL>(bodyRect_.top),
                         static_cast<Gdiplus::REAL>(bodyRect_.right - bodyRect_.left),
                         static_cast<Gdiplus::REAL>(bodyRect_.bottom - bodyRect_.top));

    Gdiplus::GraphicsPath shellPath;
    AddShellPath(&shellPath, bodyF, skin, pal, dpi);

    // 0. Soft drop shadow underneath the shell
    {
      Gdiplus::GraphicsState st = g.Save();
      Gdiplus::Matrix m;
      m.Translate(0.0f, ScaleF(2.5f, dpi));
      Gdiplus::GraphicsPath shadowPath;
      AddShellPath(&shadowPath, bodyF, skin, pal, dpi);
      shadowPath.Transform(&m);
      Gdiplus::SolidBrush sb(Gdiplus::Color(70, 0, 0, 0));
      g.FillPath(&sb, &shadowPath);
      g.Restore(st);
    }

    // 1. Backing (3-stop gradient [panel, canvas, panel] + optional background.png, clipped to ShellPath or mask.png)
    if (hasShell && skin.shellForm == 5 && skin.imgMask) {
      int bw = std::max<int>(1, static_cast<int>(bodyRect_.right - bodyRect_.left));
      int bh = std::max<int>(1, static_cast<int>(bodyRect_.bottom - bodyRect_.top));
      Gdiplus::Bitmap backingBmp(bw, bh, PixelFormat32bppPARGB);
      Gdiplus::Bitmap maskBmp(bw, bh, PixelFormat32bppPARGB);
      {
        Gdiplus::Graphics bg(&backingBmp);
        Gdiplus::RectF localR(0.0f, 0.0f, static_cast<Gdiplus::REAL>(bw), static_cast<Gdiplus::REAL>(bh));
        Gdiplus::LinearGradientBrush bgGrad(Gdiplus::PointF(0, 0), Gdiplus::PointF(0, localR.Height),
                                            ToGpColor(pal.panel, backingAlpha), ToGpColor(pal.panel, backingAlpha));
        Gdiplus::Color stops[3] = {ToGpColor(pal.panel, backingAlpha), ToGpColor(pal.canvas, backingAlpha),
                                   ToGpColor(pal.panel, backingAlpha)};
        Gdiplus::REAL pos[3] = {0.0f, 0.5f, 1.0f};
        bgGrad.SetInterpolationColors(stops, pos, 3);
        bg.FillRectangle(&bgGrad, localR);
        if (skin.imgBackground) {
          DrawNineSlice(bg, skin.imgBackground.get(), localR, skin.shellInset, pixelMode, backingOpacity);
        }
        Gdiplus::Graphics mg(&maskBmp);
        DrawNineSlice(mg, skin.imgMask.get(), localR, skin.shellInset, pixelMode, 1.0f);
      }
      Gdiplus::Rect lockR(0, 0, bw, bh);
      Gdiplus::BitmapData bd = {}, md = {};
      if (backingBmp.LockBits(&lockR, Gdiplus::ImageLockModeRead | Gdiplus::ImageLockModeWrite, PixelFormat32bppPARGB, &bd) == Gdiplus::Ok &&
          maskBmp.LockBits(&lockR, Gdiplus::ImageLockModeRead, PixelFormat32bppPARGB, &md) == Gdiplus::Ok) {
        for (int row = 0; row < bh; ++row) {
          auto* bp = reinterpret_cast<uint8_t*>(bd.Scan0) + row * bd.Stride;
          auto* mp = reinterpret_cast<const uint8_t*>(md.Scan0) + row * md.Stride;
          for (int col = 0; col < bw; ++col) {
            uint32_t ma = mp[col * 4 + 3];
            bp[col * 4 + 0] = static_cast<uint8_t>((bp[col * 4 + 0] * ma) / 255);
            bp[col * 4 + 1] = static_cast<uint8_t>((bp[col * 4 + 1] * ma) / 255);
            bp[col * 4 + 2] = static_cast<uint8_t>((bp[col * 4 + 2] * ma) / 255);
            bp[col * 4 + 3] = static_cast<uint8_t>((bp[col * 4 + 3] * ma) / 255);
          }
        }
        maskBmp.UnlockBits(&md);
        backingBmp.UnlockBits(&bd);
      }
      g.DrawImage(&backingBmp, bodyF);
    } else {
      Gdiplus::GraphicsState st = g.Save();
      g.SetClip(&shellPath);

      Gdiplus::LinearGradientBrush bgGrad(
          Gdiplus::PointF(bodyF.X, bodyF.Y), Gdiplus::PointF(bodyF.X, bodyF.Y + bodyF.Height),
          ToGpColor(pal.panel, backingAlpha), ToGpColor(pal.panel, backingAlpha));
      Gdiplus::Color stops[3] = {ToGpColor(pal.panel, backingAlpha), ToGpColor(pal.canvas, backingAlpha),
                                 ToGpColor(pal.panel, backingAlpha)};
      Gdiplus::REAL pos[3] = {0.0f, 0.5f, 1.0f};
      bgGrad.SetInterpolationColors(stops, pos, 3);
      g.FillPath(&bgGrad, &shellPath);

      if (skin.imgBackground) {
        DrawNineSlice(g, skin.imgBackground.get(), bodyF, hasShell ? skin.shellInset : 0, pixelMode, backingOpacity);
      }
      g.Restore(st);
    }

    // 2. Shell / Skin Frame Overlay (frame.png 9-slice OR SculptedShell gradient stroke + inferno diamonds OR gothic/default)
    if (skin.imgFrame) {
      int inset = hasShell ? skin.shellInset : 12;
      DrawNineSlice(g, skin.imgFrame.get(), bodyF, inset, pixelMode, 1.0f);
    } else if (hasShell) {
      Gdiplus::LinearGradientBrush edgeGrad(Gdiplus::PointF(bodyF.X, bodyF.Y),
                                            Gdiplus::PointF(bodyF.X, bodyF.Y + bodyF.Height), ToGpColor(pal.gold),
                                            ToGpColor(pal.gold));
      Gdiplus::Color estops[3] = {ToGpColor(pal.gold), ToGpColor(pal.border), ToGpColor(pal.gold)};
      Gdiplus::REAL epos[3] = {0.0f, 0.5f, 1.0f};
      edgeGrad.SetInterpolationColors(estops, epos, 3);
      Gdiplus::Pen edgePen(&edgeGrad, ScaleF(1.5f, dpi));
      edgePen.SetLineJoin(Gdiplus::LineJoinMiter);
      g.DrawPath(&edgePen, &shellPath);

      if (inferno) {
        Gdiplus::RectF insetBody = bodyF;
        insetBody.Inflate(-ScaleF(3.0f, dpi), -ScaleF(3.0f, dpi));
        Gdiplus::GraphicsPath innerPath;
        AddShellPath(&innerPath, insetBody, skin, pal, dpi);
        Gdiplus::Pen innerPen(ToGpColor(pal.edge), ScaleF(0.8f, dpi));
        g.DrawPath(&innerPen, &innerPath);

        Gdiplus::REAL cx = bodyF.X + bodyF.Width * 0.5f;
        Gdiplus::REAL d = ScaleF(3.5f, dpi);
        DrawDiamond(g, cx, bodyF.Y + ScaleF(5.0f, dpi), d, ToGpColor(pal.accent), ToGpColor(pal.gold));
        DrawDiamond(g, cx, bodyF.Y + bodyF.Height - ScaleF(5.0f, dpi), d, ToGpColor(pal.accent), ToGpColor(pal.gold));
      }
    } else {
      Gdiplus::Pen borderPen(ToGpColor(pal.hasCustomSkin ? pal.edge : pal.border), 1.0f);
      g.DrawPath(&borderPen, &shellPath);
      if (pal.ornament == 1) {
        DrawGothicFrameOrnaments(g, bodyF, dpi, pal);
      } else if (pal.ornament == 0) {
        Gdiplus::SolidBrush topAccent(ToGpColor(pal.gold));
        g.FillRectangle(&topAccent, bodyF.X + ScaleF(12.0f, dpi), bodyF.Y + 1.0f,
                        std::max<Gdiplus::REAL>(0.0f, bodyF.Width - ScaleF(24.0f, dpi)), ScaleF(2.0f, dpi));
      }
    }

    // 3. Fonts & DirectWrite text batch (for crisp color emoji + CJK rendering)
    std::wstring mainFace = (skin.active && !skin.fontName.empty())
                                ? skin.fontName
                                : (skin.active && skin.ornament == 1 ? L"SimSun" : L"Microsoft YaHei UI");
    std::wstring preFace = (skin.active && !skin.preeditFontName.empty()) ? skin.preeditFontName : mainFace;
    const bool mainBold = skin.active && skin.fontBold;
    auto textFont = MakeFont(mainFace, static_cast<Gdiplus::REAL>(fontPx),
                             mainBold ? Gdiplus::FontStyleBold : Gdiplus::FontStyleRegular);
    auto boldFont = MakeFont(mainFace, static_cast<Gdiplus::REAL>(fontPx), Gdiplus::FontStyleBold);
    auto preFont = MakeFont(preFace, static_cast<Gdiplus::REAL>(preeditPx), Gdiplus::FontStyleBold);
    auto labelFont = MakeFont(L"Consolas", static_cast<Gdiplus::REAL>(labelPx), Gdiplus::FontStyleBold);

    auto measureW = [&](const std::wstring& text, const std::wstring& face, float sizePx, bool bold,
                        const Gdiplus::Font& fallbackFont) -> float {
      float w = 0.0f;
      if (dwrite_ && dwrite_->MeasureWidth(text, face, sizePx, bold, &w)) return w;
      return MeasureTextW(g, text, fallbackFont);
    };

    std::vector<TextDrawCmd> textCmds;
    textCmds.reserve(snapshot_.candidates.size() * 3 + 4);

    // 4. Preedit Header (3px accent bar + preedit + floating cursor + Rheinmetall rule)
    if (showHeader_ && !snapshot_.preedit.empty()) {
      Gdiplus::REAL barH = std::max<Gdiplus::REAL>(ScaleF(11.0f, dpi), static_cast<Gdiplus::REAL>(preeditPx - 2));
      Gdiplus::REAL barY = preeditRect_.top + (preeditRect_.bottom - preeditRect_.top - barH) * 0.5f;
      Gdiplus::SolidBrush barBr(ToGpColor(pal.accent));
      g.FillRectangle(&barBr, static_cast<Gdiplus::REAL>(preeditRect_.left), barY, ScaleF(3.0f, dpi), barH);

      Gdiplus::RectF pr(static_cast<Gdiplus::REAL>(preeditRect_.left + Scale(8, dpi)),
                        static_cast<Gdiplus::REAL>(preeditRect_.top),
                        static_cast<Gdiplus::REAL>(std::max<LONG>(10, preeditRect_.right - preeditRect_.left - Scale(8, dpi))),
                        static_cast<Gdiplus::REAL>(preeditRect_.bottom - preeditRect_.top));
      textCmds.push_back({snapshot_.preedit, preFace, static_cast<float>(preeditPx), true, pr, ToGpColor(pal.gold),
                          Gdiplus::StringAlignmentNear, skin.active && skin.underline});

      // Rheinmetall rule divider (amber 26pt accent + border line)
      Gdiplus::REAL sepY = static_cast<Gdiplus::REAL>(preeditRect_.bottom + Scale(3, dpi));
      Gdiplus::Pen rulePen(ToGpColor(pal.border, 180), 1.0f);
      g.DrawLine(&rulePen, static_cast<Gdiplus::REAL>(preeditRect_.left), sepY,
                 static_cast<Gdiplus::REAL>(bodyRect_.right - (preeditRect_.left - bodyRect_.left)), sepY);
      Gdiplus::Pen accentRule(ToGpColor(pal.accent), ScaleF(1.5f, dpi));
      g.DrawLine(&accentRule, static_cast<Gdiplus::REAL>(preeditRect_.left), sepY,
                 static_cast<Gdiplus::REAL>(preeditRect_.left) + ScaleF(26.0f, dpi), sepY);
    }

    // 5. Candidates (matching macOS candidateCell: vertical selection->selectionEnd + selection.png + EmberGlow + left accent bar)
    const Gdiplus::REAL itemCut = pixelMode ? 0.0f : ScaleF(static_cast<float>(std::min<int>(6, cutPt)), dpi);
    for (size_t i = 0; i < snapshot_.candidates.size() && i < candidateRects_.size(); ++i) {
      const auto& item = snapshot_.candidates[i];
      const RECT& rc = candidateRects_[i];
      Gdiplus::RectF rf(static_cast<Gdiplus::REAL>(rc.left), static_cast<Gdiplus::REAL>(rc.top),
                        static_cast<Gdiplus::REAL>(rc.right - rc.left), static_cast<Gdiplus::REAL>(rc.bottom - rc.top));
      const bool isSelected = (static_cast<int>(i) == snapshot_.highlighted);
      const bool isHovered = (static_cast<int>(i) == hoverCandidate_);

      Gdiplus::GraphicsPath plate;
      AddChamferPath(&plate, rf, itemCut);

      if (isSelected) {
        if (skin.active && skin.glow) {
          DrawEmberGlow(g, rf, itemCut, pal.accent);
        }
        Gdiplus::LinearGradientBrush selGrad(Gdiplus::PointF(rf.X, rf.Y), Gdiplus::PointF(rf.X, rf.Y + rf.Height),
                                             ToGpColor(pal.selection), ToGpColor(pal.selectionEnd));
        g.FillPath(&selGrad, &plate);

        if (skin.imgSelection) {
          Gdiplus::GraphicsState st = g.Save();
          g.SetClip(&plate);
          DrawNineSlice(g, skin.imgSelection.get(), rf, 0, pixelMode, 1.0f);
          g.Restore(st);
        }

        Gdiplus::Pen selBorder(ToGpColor(pal.edge), 1.0f);
        g.DrawPath(&selBorder, &plate);

        // Left 2px accent indicator bar (matching macOS overlay(alignment: .leading))
        Gdiplus::SolidBrush barBr(ToGpColor(pal.accent));
        g.FillRectangle(&barBr, rf.X + 1.0f, rf.Y + ScaleF(4.0f, dpi), ScaleF(2.0f, dpi),
                        std::max<Gdiplus::REAL>(2.0f, rf.Height - ScaleF(8.0f, dpi)));
      } else if (isHovered) {
        Gdiplus::SolidBrush hovBr(ToGpColor(pal.well, 210));
        Gdiplus::Pen hovPen(ToGpColor(pal.border), 1.0f);
        g.FillPath(&hovBr, &plate);
        g.DrawPath(&hovPen, &plate);
      }

      Gdiplus::REAL xPos = rf.X + static_cast<Gdiplus::REAL>(itemPadX);
      Gdiplus::REAL lw = measureW(item.label, L"Consolas", static_cast<float>(labelPx), true, *labelFont);
      Gdiplus::Color labelColor = isSelected ? ToGpColor(pal.selectedInk, 185) : ToGpColor(pal.muted, 200);
      textCmds.push_back({item.label, L"Consolas", static_cast<float>(labelPx), true,
                          Gdiplus::RectF(xPos, rf.Y, lw + 4.0f, rf.Height), labelColor, Gdiplus::StringAlignmentNear,
                          false});
      xPos += lw + static_cast<Gdiplus::REAL>(labelGap);

      const bool candBold = isSelected || mainBold;
      const Gdiplus::Font& candFont = candBold ? *boldFont : *textFont;
      Gdiplus::REAL tw = measureW(item.text, mainFace, static_cast<float>(fontPx), candBold, candFont);
      Gdiplus::Color textColor = isSelected ? ToGpColor(pal.selectedInk) : ToGpColor(pal.ink);
      textCmds.push_back({item.text, mainFace, static_cast<float>(fontPx), candBold,
                          Gdiplus::RectF(xPos, rf.Y, std::max<Gdiplus::REAL>(4.0f, rf.X + rf.Width - itemPadX - xPos),
                                         rf.Height),
                          textColor, Gdiplus::StringAlignmentNear, false});
      xPos += tw;

      if (ShouldShowComment(uiConfig_, item.comment)) {
        xPos += static_cast<Gdiplus::REAL>(commentGap);
        Gdiplus::Color cColor = isSelected ? ToGpColor(pal.selectedInk, 175) : ToGpColor(pal.muted, 195);
        textCmds.push_back({item.comment, L"Consolas", static_cast<float>(labelPx), true,
                            Gdiplus::RectF(xPos, rf.Y, std::max<Gdiplus::REAL>(4.0f, rf.X + rf.Width - itemPadX - xPos),
                                           rf.Height),
                            cColor, Gdiplus::StringAlignmentNear, false});
      }
    }

    // 6. Pager (< 1 >) with custom previous.png / next.png when supplied
    if (showPager_) {
      auto drawPagerBtn = [&](const RECT& rc, Gdiplus::Bitmap* img, const wchar_t* fallbackGlyph, bool enabled,
                              bool hovered) {
        Gdiplus::RectF rf(static_cast<Gdiplus::REAL>(rc.left), static_cast<Gdiplus::REAL>(rc.top),
                          static_cast<Gdiplus::REAL>(rc.right - rc.left), static_cast<Gdiplus::REAL>(rc.bottom - rc.top));
        Gdiplus::GraphicsPath bp;
        AddChamferPath(&bp, rf, pixelMode ? 0.0f : ScaleF(3.0f, dpi));
        if (enabled) {
          Gdiplus::SolidBrush br(ToGpColor(hovered ? pal.selection : pal.well, 220));
          Gdiplus::Pen pen(ToGpColor(hovered ? pal.edge : pal.border, 205), 0.9f);
          g.FillPath(&br, &bp);
          g.DrawPath(&pen, &bp);
        }
        if (img) {
          Gdiplus::RectF iconBox = rf;
          iconBox.Inflate(-ScaleF(2.0f, dpi), -ScaleF(2.0f, dpi));
          DrawAspectFit(g, img, iconBox, pixelMode, enabled ? 1.0f : 0.3f);
        } else {
          textCmds.push_back({fallbackGlyph, L"Consolas", static_cast<float>(labelPx), true, rf,
                              ToGpColor(enabled ? (hovered ? pal.gold : pal.muted) : pal.muted, enabled ? 255 : 75),
                              Gdiplus::StringAlignmentCenter, false});
        }
      };

      drawPagerBtn(prevBtnRect_, skin.imgPrevious.get(), L"\u2039", snapshot_.pageNo > 0, hoverButton_ == 1);
      std::wstring pageText = std::to_wstring(snapshot_.pageNo + 1);
      Gdiplus::RectF pnf(static_cast<Gdiplus::REAL>(pageNumRect_.left), static_cast<Gdiplus::REAL>(pageNumRect_.top),
                         static_cast<Gdiplus::REAL>(pageNumRect_.right - pageNumRect_.left),
                         static_cast<Gdiplus::REAL>(pageNumRect_.bottom - pageNumRect_.top));
      textCmds.push_back({pageText, L"Consolas", static_cast<float>(labelPx), true, pnf, ToGpColor(pal.muted),
                          Gdiplus::StringAlignmentCenter, false});
      drawPagerBtn(nextBtnRect_, skin.imgNext.get(), L"\u203A", !snapshot_.isLastPage, hoverButton_ == 2);
    }

    // 6.5 Composite DirectWrite + Direct2D color-emoji text layer onto surface (with GDI+ fallback)
    if (!dwrite_ || !dwrite_->RenderLayer(g, width, height, textCmds)) {
      for (const auto& cmd : textCmds) {
        auto fallbackFont =
            MakeFont(cmd.face, cmd.sizePx, cmd.bold ? Gdiplus::FontStyleBold : Gdiplus::FontStyleRegular);
        DrawTextGdiPlus(g, cmd.text, *fallbackFont, cmd.rect, cmd.color, cmd.align, cmd.underline);
      }
    }

    // 7. V3 Left & Right Endpieces (overlaid on top of body edges, extending capPx outside and 14pt inward!)
    if (capPx_ > 0) {
      Gdiplus::REAL epW = static_cast<Gdiplus::REAL>(capPx_ + Scale(14, dpi));
      Gdiplus::REAL epH = std::min<Gdiplus::REAL>(ScaleF(96.0f, dpi), epW * 1.65f);
      Gdiplus::REAL epY = bodyF.Y + (bodyF.Height - epH) * 0.5f;

      Gdiplus::RectF leftBox(static_cast<Gdiplus::REAL>(outerMargin_), epY, epW, epH);
      Gdiplus::RectF rightBox(static_cast<Gdiplus::REAL>(width - outerMargin_) - epW, epY, epW, epH);

      if (skin.imgLeft) {
        DrawAspectFit(g, skin.imgLeft.get(), leftBox, pixelMode, 1.0f);
      } else if (inferno) {
        DrawHornedCrest(g, leftBox, pal, true);
      }

      if (skin.imgRight) {
        DrawAspectFit(g, skin.imgRight.get(), rightBox, pixelMode, 1.0f);
      } else if (inferno) {
        DrawHornedCrest(g, rightBox, pal, false);
      }
    }
  }

  POINT ptDst = {x, y};
  SIZE szWnd = {width, height};
  POINT ptSrc = {0, 0};
  BLENDFUNCTION blend = {};
  blend.BlendOp = AC_SRC_OVER;
  blend.SourceConstantAlpha = 255;
  blend.AlphaFormat = AC_SRC_ALPHA;

  UpdateLayeredWindow(hwnd_, screen, &ptDst, &szWnd, memDC, &ptSrc, 0, &blend, ULW_ALPHA);

  SelectObject(memDC, oldBmp);
  DeleteObject(dib);
  DeleteDC(memDC);
  ReleaseDC(nullptr, screen);
}

void CandidateWindow::Update(const RimeSnapshot& snapshot, const RECT& caretRect) {
  const SkinAssets& skin = skinCache_.Current();
  const bool skinFloating = skin.active && skin.hasFloating && skin.floating;
  const bool hasPreedit = (skinFloating || uiConfig_.showPreedit) && !snapshot.preedit.empty();
  if (snapshot.candidates.empty() && !hasPreedit) {
    Hide();
    return;
  }
  EnsureWindow();
  if (!hwnd_) return;

  snapshot_ = snapshot;
  lastCaretRect_ = caretRect;
  hoverCandidate_ = -1;
  hoverButton_ = 0;
  dpi_ = DpiForCaret(caretRect);

  int width = 0, height = 0;
  RecalcLayout(dpi_, skin, &width, &height);

  int gap = Scale(6, dpi_);
  int x = caretRect.left - outerMargin_ - capPx_;
  int y = caretRect.bottom + gap - outerMargin_;
  if (caretRect.left == 0 && caretRect.top == 0 && caretRect.right == 0 && caretRect.bottom == 0) {
    POINT pt = {};
    GetCursorPos(&pt);
    x = pt.x + Scale(12, dpi_);
    y = pt.y + Scale(20, dpi_);
  }

  HMONITOR monitor = MonitorFromRect(&caretRect, MONITOR_DEFAULTTONEAREST);
  MONITORINFO info = {};
  info.cbSize = sizeof(info);
  if (monitor && GetMonitorInfoW(monitor, &info)) {
    if (x + width > info.rcWork.right) x = info.rcWork.right - width;
    if (x < info.rcWork.left) x = info.rcWork.left;
    if (y + height > info.rcWork.bottom) y = caretRect.top - gap - height + outerMargin_;
    if (y < info.rcWork.top) y = info.rcWork.top;
  }

  lastWinX_ = x;
  lastWinY_ = y;
  lastWinW_ = width;
  lastWinH_ = height;

  RenderLayered(x, y, width, height);
  SetWindowPos(hwnd_, HWND_TOPMOST, x, y, width, height, SWP_NOACTIVATE | SWP_SHOWWINDOW | SWP_NOMOVE | SWP_NOSIZE);
}

int CandidateWindow::HitTestCandidate(POINT pt) const {
  for (size_t i = 0; i < candidateRects_.size(); ++i) {
    if (PtInRect(&candidateRects_[i], pt)) {
      return static_cast<int>(i);
    }
  }
  return -1;
}

LRESULT CALLBACK CandidateWindow::WndProc(HWND hwnd, UINT message, WPARAM wParam, LPARAM lParam) {
  auto* self = reinterpret_cast<CandidateWindow*>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  switch (message) {
    case WM_ERASEBKGND:
      return 1;
    case WM_MOUSEACTIVATE:
      return MA_NOACTIVATE;
    case WM_NCHITTEST:
      return HTCLIENT;
    case WM_SETCURSOR:
      if (self && (self->hoverCandidate_ >= 0 || self->hoverButton_ != 0)) {
        SetCursor(LoadCursorW(nullptr, IDC_HAND));
        return TRUE;
      }
      SetCursor(LoadCursorW(nullptr, IDC_ARROW));
      return TRUE;
    case WM_MOUSEMOVE:
      if (self) {
        if (!self->trackingMouse_) {
          TRACKMOUSEEVENT tme = {};
          tme.cbSize = sizeof(tme);
          tme.dwFlags = TME_LEAVE;
          tme.hwndTrack = hwnd;
          TrackMouseEvent(&tme);
          self->trackingMouse_ = true;
        }
        POINT pt = {GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam)};
        int nextCand = self->HitTestCandidate(pt);
        int nextBtn = 0;
        if (self->showPager_) {
          if (PtInRect(&self->prevBtnRect_, pt)) nextBtn = 1;
          else if (PtInRect(&self->nextBtnRect_, pt)) nextBtn = 2;
        }
        if (nextCand != self->hoverCandidate_ || nextBtn != self->hoverButton_) {
          self->hoverCandidate_ = nextCand;
          self->hoverButton_ = nextBtn;
          self->RenderLayered(self->lastWinX_, self->lastWinY_, self->lastWinW_, self->lastWinH_);
        }
      }
      return 0;
    case WM_MOUSELEAVE:
      if (self) {
        self->trackingMouse_ = false;
        if (self->hoverCandidate_ != -1 || self->hoverButton_ != 0) {
          self->hoverCandidate_ = -1;
          self->hoverButton_ = 0;
          self->RenderLayered(self->lastWinX_, self->lastWinY_, self->lastWinW_, self->lastWinH_);
        }
      }
      return 0;
    case WM_LBUTTONUP:
      if (self) {
        POINT pt = {GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam)};
        int idx = self->HitTestCandidate(pt);
        if (idx >= 0 && self->onSelect_) {
          self->onSelect_(idx);
          return 0;
        }
        if (self->showPager_ && self->onPage_) {
          if (PtInRect(&self->prevBtnRect_, pt) && self->snapshot_.pageNo > 0) {
            self->onPage_(true);
            return 0;
          }
          if (PtInRect(&self->nextBtnRect_, pt) && !self->snapshot_.isLastPage) {
            self->onPage_(false);
            return 0;
          }
        }
      }
      return 0;
    case WM_RBUTTONUP:
      if (self && self->onDelete_) {
        POINT pt = {GET_X_LPARAM(lParam), GET_Y_LPARAM(lParam)};
        int idx = self->HitTestCandidate(pt);
        if (idx >= 0) {
          self->onDelete_(idx);
          return 0;
        }
      }
      return 0;
    case WM_MOUSEWHEEL:
      if (self && self->onPage_) {
        short delta = GET_WHEEL_DELTA_WPARAM(wParam);
        if (delta > 0 && self->snapshot_.pageNo > 0) {
          self->onPage_(true);
        } else if (delta < 0 && !self->snapshot_.isLastPage) {
          self->onPage_(false);
        }
      }
      return 0;
    case WM_DPICHANGED:
      if (self) {
        self->dpi_ = HIWORD(wParam);
        if (self->IsVisible()) {
          self->Update(self->snapshot_, self->lastCaretRect_);
        }
      }
      return 0;
    default:
      return DefWindowProcW(hwnd, message, wParam, lParam);
  }
}

}  // namespace zime
