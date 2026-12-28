#include "skin_assets.h"

#include <shlwapi.h>
#include <wincrypt.h>
#include <algorithm>
#include <cstdlib>
#include <cstring>

#include "../common/ipc_protocol.h"
#include "../tsf/globals.h"

namespace zime {

namespace {

uint64_t SkinFileStamp(const std::wstring& path) {
  WIN32_FILE_ATTRIBUTE_DATA data = {};
  if (!GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &data)) return 0;
  uint64_t t = (static_cast<uint64_t>(data.ftLastWriteTime.dwHighDateTime) << 32) |
               static_cast<uint64_t>(data.ftLastWriteTime.dwLowDateTime);
  return t ^ (static_cast<uint64_t>(data.nFileSizeLow) << 7) ^ 0xA5A55A5AULL;
}

std::string ReadSkinFile(const std::wstring& path) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                         OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return {};
  LARGE_INTEGER sz = {};
  if (!GetFileSizeEx(f, &sz) || sz.QuadPart <= 0 || sz.QuadPart > 3 * 1024 * 1024) {
    CloseHandle(f);
    return {};
  }
  std::string out(static_cast<size_t>(sz.QuadPart), '\0');
  DWORD read = 0;
  BOOL ok = ReadFile(f, out.data(), static_cast<DWORD>(out.size()), &read, nullptr);
  CloseHandle(f);
  if (!ok) return {};
  out.resize(read);
  return out;
}

void SkipWs(const std::string& s, size_t& i) {
  while (i < s.size() && (s[i] == ' ' || s[i] == '\t' || s[i] == '\r' || s[i] == '\n')) ++i;
}

bool ParseJsonStringAt(const std::string& s, size_t& i, std::string* out) {
  SkipWs(s, i);
  if (i >= s.size() || s[i] != '"') return false;
  ++i;
  std::string res;
  while (i < s.size()) {
    char c = s[i++];
    if (c == '"') {
      *out = std::move(res);
      return true;
    }
    if (c == '\\' && i < s.size()) {
      char esc = s[i++];
      switch (esc) {
        case '"': res.push_back('"'); break;
        case '\\': res.push_back('\\'); break;
        case '/': res.push_back('/'); break;
        case 'n': res.push_back('\n'); break;
        case 'r': res.push_back('\r'); break;
        case 't': res.push_back('\t'); break;
        default: res.push_back(esc); break;
      }
    } else {
      res.push_back(c);
    }
  }
  return false;
}

bool FindKeyValue(const std::string& json, const std::string& key, size_t start, size_t end, size_t* outPos) {
  std::string needle = "\"" + key + "\"";
  size_t pos = start;
  while (pos < end) {
    size_t found = json.find(needle, pos);
    if (found == std::string::npos || found >= end) return false;
    size_t after = found + needle.size();
    SkipWs(json, after);
    if (after < end && json[after] == ':') {
      ++after;
      SkipWs(json, after);
      if (after < end) {
        *outPos = after;
        return true;
      }
    }
    pos = found + needle.size();
  }
  return false;
}

bool FindDelimited(const std::string& json, const std::string& key, char openCh, char closeCh, size_t start, size_t end,
                   size_t* outStart, size_t* outEnd) {
  size_t valPos = 0;
  if (!FindKeyValue(json, key, start, end, &valPos)) return false;
  if (valPos >= end || json[valPos] != openCh) return false;
  int depth = 0;
  bool inStr = false;
  for (size_t i = valPos; i < end; ++i) {
    char c = json[i];
    if (inStr) {
      if (c == '\\') ++i;
      else if (c == '"') inStr = false;
      continue;
    }
    if (c == '"') inStr = true;
    else if (c == openCh) ++depth;
    else if (c == closeCh) {
      --depth;
      if (depth == 0) {
        *outStart = valPos;
        *outEnd = i + 1;
        return true;
      }
    }
  }
  return false;
}

bool GetStr(const std::string& json, const std::string& key, size_t start, size_t end, std::string* out) {
  size_t valPos = 0;
  if (!FindKeyValue(json, key, start, end, &valPos)) return false;
  return ParseJsonStringAt(json, valPos, out);
}

bool GetBool(const std::string& json, const std::string& key, size_t start, size_t end, bool* out) {
  size_t valPos = 0;
  if (!FindKeyValue(json, key, start, end, &valPos)) return false;
  if (json.compare(valPos, 4, "true") == 0) {
    *out = true;
    return true;
  }
  if (json.compare(valPos, 5, "false") == 0) {
    *out = false;
    return true;
  }
  return false;
}

bool GetInt(const std::string& json, const std::string& key, size_t start, size_t end, int* out) {
  size_t valPos = 0;
  if (!FindKeyValue(json, key, start, end, &valPos)) return false;
  char* endPtr = nullptr;
  long v = std::strtol(json.c_str() + valPos, &endPtr, 10);
  if (endPtr == json.c_str() + valPos) return false;
  *out = static_cast<int>(v);
  return true;
}

void ParsePoints(const std::string& json, size_t start, size_t end, std::vector<int32_t>* out) {
  out->clear();
  size_t i = start;
  while (i < end) {
    size_t lb = json.find('[', i);
    if (lb == std::string::npos || lb >= end) break;
    size_t rb = json.find(']', lb + 1);
    if (rb == std::string::npos || rb >= end) break;
    size_t comma = json.find(',', lb + 1);
    if (comma != std::string::npos && comma < rb) {
      int x = std::clamp(std::atoi(json.c_str() + lb + 1), 0, 100);
      int y = std::clamp(std::atoi(json.c_str() + comma + 1), 0, 100);
      out->push_back(x);
      out->push_back(y);
      if (out->size() >= 64) break;
    }
    i = rb + 1;
  }
}

std::unique_ptr<Gdiplus::Bitmap> DecodeBase64Png(const std::string& b64) {
  if (b64.empty() || b64.size() > 400000) return nullptr;
  DWORD binLen = 0;
  if (!CryptStringToBinaryA(b64.c_str(), static_cast<DWORD>(b64.size()), CRYPT_STRING_BASE64, nullptr, &binLen, nullptr,
                            nullptr)) {
    return nullptr;
  }
  if (binLen < 24 || binLen > 262144) return nullptr;
  std::vector<BYTE> bytes(binLen);
  if (!CryptStringToBinaryA(b64.c_str(), static_cast<DWORD>(b64.size()), CRYPT_STRING_BASE64, bytes.data(), &binLen,
                            nullptr, nullptr)) {
    return nullptr;
  }
  // Validate PNG signature [137, 80, 78, 71, 13, 10, 26, 10]
  static const BYTE kPngSig[8] = {137, 80, 78, 71, 13, 10, 26, 10};
  if (std::memcmp(bytes.data(), kPngSig, 8) != 0) return nullptr;

  IStream* stream = SHCreateMemStream(bytes.data(), binLen);
  if (!stream) return nullptr;

  std::unique_ptr<Gdiplus::Bitmap> decoded(Gdiplus::Bitmap::FromStream(stream));
  if (!decoded || decoded->GetLastStatus() != Gdiplus::Ok) {
    stream->Release();
    return nullptr;
  }
  UINT w = decoded->GetWidth();
  UINT h = decoded->GetHeight();
  if (w == 0 || h == 0 || w > 1024 || h > 1024) {
    stream->Release();
    return nullptr;
  }
  // Clone into an independent 32-bit PARGB bitmap so we can release IStream immediately!
  auto copy = std::make_unique<Gdiplus::Bitmap>(static_cast<INT>(w), static_cast<INT>(h), PixelFormat32bppPARGB);
  if (copy->GetLastStatus() == Gdiplus::Ok) {
    Gdiplus::Graphics g(copy.get());
    g.SetCompositingMode(Gdiplus::CompositingModeSourceCopy);
    g.DrawImage(decoded.get(), 0, 0, static_cast<INT>(w), static_cast<INT>(h));
  } else {
    copy.reset();
  }
  decoded.reset();
  stream->Release();
  return copy;
}

}  // namespace

std::wstring MapSkinFontToWindows(const std::wstring& raw, bool* outBold) {
  if (outBold) *outBold = false;
  if (raw.empty()) return L"Microsoft YaHei UI";
  std::wstring s = raw;
  auto stripSuffix = [&](const std::wstring& suf) -> bool {
    if (s.size() > suf.size() && s.compare(s.size() - suf.size(), suf.size(), suf) == 0) {
      s.resize(s.size() - suf.size());
      return true;
    }
    return false;
  };
  if (stripSuffix(L"-Bold") || stripSuffix(L" Bold")) {
    if (outBold) *outBold = true;
  }
  stripSuffix(L"-Regular");
  stripSuffix(L"-Medium");

  if (s == L"Songti SC" || s == L"STSong" || s == L"Songti TC") return L"SimSun";
  if (s == L"Menlo" || s == L"SF Mono" || s == L"Monaco") return L"Consolas";
  if (s == L"PingFang SC" || s == L"Hiragino Sans GB" || s == L"Heiti SC") return L"Microsoft YaHei UI";
  if (s == L"Kaiti SC" || s == L"STKaiti") return L"KaiTi";
  if (s == L"FangSong" || s == L"STFangsong") return L"FangSong";
  return s;
}

void SkinAssetsCache::SetUserDir(const std::wstring& userDir) {
  if (userDir_ != userDir) {
    userDir_ = userDir;
    lastStamp_ = 0;
    loadedOnce_ = false;
  }
}

const SkinAssets& SkinAssetsCache::Current() {
  if (userDir_.empty()) return assets_;
  std::wstring path = userDir_ + L"\\active-skin.json";
  uint64_t stamp = SkinFileStamp(path);
  if (loadedOnce_ && stamp == lastStamp_) {
    return assets_;
  }
  loadedOnce_ = true;
  lastStamp_ = stamp;
  assets_ = SkinAssets{};

  if (stamp == 0) {
    return assets_;
  }

  std::string json = ReadSkinFile(path);
  if (json.empty()) return assets_;

  size_t start = 0, end = json.size();
  int ver = 1;
  if (!GetInt(json, "version", start, end, &ver) || ver < 1 || ver > 3) {
    return assets_;
  }
  assets_.active = true;
  assets_.version = ver;

  std::string strVal;
  if (GetStr(json, "id", start, end, &strVal)) assets_.id = Utf8ToWide(strVal);

  int intVal = 0;
  if (GetInt(json, "cut", start, end, &intVal)) assets_.cut = std::clamp(intVal, 0, 10);

  if (GetStr(json, "ornament", start, end, &strVal)) {
    if (strVal == "gothic") assets_.ornament = 1;
    else if (strVal == "pixel") assets_.ornament = 2;
    else assets_.ornament = 0;
  }

  // V3 shell object
  if (ver == 3) {
    size_t sStart = 0, sEnd = 0;
    if (FindDelimited(json, "shell", '{', '}', start, end, &sStart, &sEnd)) {
      assets_.hasShell = true;
      if (GetStr(json, "form", sStart, sEnd, &strVal)) {
        if (strVal == "rounded") assets_.shellForm = 1;
        else if (strVal == "hexagon") assets_.shellForm = 2;
        else if (strVal == "inferno") assets_.shellForm = 3;
        else if (strVal == "polygon") assets_.shellForm = 4;
        else if (strVal == "image") assets_.shellForm = 5;
      }
      if (GetInt(json, "cap", sStart, sEnd, &intVal)) assets_.shellCap = std::clamp(intVal, 0, 64);
      if (GetInt(json, "inset", sStart, sEnd, &intVal)) assets_.shellInset = std::clamp(intVal, 0, 16);
      size_t pStart = 0, pEnd = 0;
      if (FindDelimited(json, "points", '[', ']', sStart, sEnd, &pStart, &pEnd)) {
        ParsePoints(json, pStart + 1, pEnd - 1, &assets_.shellPoints);
      }
    }
  }

  // V2/V3 candidate options
  if (ver >= 2) {
    size_t cStart = 0, cEnd = 0;
    if (FindDelimited(json, "candidate", '{', '}', start, end, &cStart, &cEnd)) {
      bool bVal = false;
      if (GetBool(json, "floating", cStart, cEnd, &bVal)) {
        assets_.hasFloating = true;
        assets_.floating = bVal;
      }
      if (GetBool(json, "glow", cStart, cEnd, &bVal)) assets_.glow = bVal;
      if (GetBool(json, "underline", cStart, cEnd, &bVal)) assets_.underline = bVal;
      if (GetInt(json, "spacing", cStart, cEnd, &intVal)) assets_.spacing = std::clamp(intVal, 0, 16);
      if (GetInt(json, "padding", cStart, cEnd, &intVal)) assets_.padding = std::clamp(intVal, 4, 20);
      if (GetInt(json, "opacity", cStart, cEnd, &intVal)) assets_.opacity = std::clamp(intVal, 50, 100);
      if (GetStr(json, "orientation", cStart, cEnd, &strVal)) {
        if (strVal == "horizontal") assets_.orientationOverride = 1;
        else if (strVal == "vertical") assets_.orientationOverride = 2;
        else assets_.orientationOverride = 0;
      }
      if (GetStr(json, "font", cStart, cEnd, &strVal) && !strVal.empty()) {
        assets_.fontName = MapSkinFontToWindows(Utf8ToWide(strVal), &assets_.fontBold);
      }
      if (GetStr(json, "preeditFont", cStart, cEnd, &strVal) && !strVal.empty()) {
        assets_.preeditFontName = MapSkinFontToWindows(Utf8ToWide(strVal), &assets_.preeditFontBold);
      }
    }

    // V2/V3 Base64 PNG sprites
    size_t iStart = 0, iEnd = 0;
    if (FindDelimited(json, "images", '{', '}', start, end, &iStart, &iEnd)) {
      auto loadImg = [&](const char* key, std::unique_ptr<Gdiplus::Bitmap>& target) {
        std::string b64;
        if (GetStr(json, key, iStart, iEnd, &b64)) {
          target = DecodeBase64Png(b64);
        }
      };
      loadImg("background", assets_.imgBackground);
      loadImg("selection", assets_.imgSelection);
      loadImg("frame", assets_.imgFrame);
      loadImg("previous", assets_.imgPrevious);
      loadImg("next", assets_.imgNext);
      loadImg("left", assets_.imgLeft);
      loadImg("right", assets_.imgRight);
      loadImg("mask", assets_.imgMask);
    }
  }

  ZimeLog(L"[skin] loaded active-skin id=%s v=%d ornament=%d shell=%d(cap=%d,inset=%d) imgs(L=%d,R=%d,F=%d,S=%d,B=%d,P=%d,N=%d,M=%d)",
          assets_.id.c_str(), assets_.version, assets_.ornament, assets_.hasShell ? assets_.shellForm : -1,
          assets_.shellCap, assets_.shellInset, assets_.imgLeft ? 1 : 0, assets_.imgRight ? 1 : 0,
          assets_.imgFrame ? 1 : 0, assets_.imgSelection ? 1 : 0, assets_.imgBackground ? 1 : 0,
          assets_.imgPrevious ? 1 : 0, assets_.imgNext ? 1 : 0, assets_.imgMask ? 1 : 0);
  return assets_;
}

}  // namespace zime
