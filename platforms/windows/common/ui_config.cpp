#include "ui_config.h"

#include <shlobj.h>
#include <algorithm>
#include <cctype>
#include <cstdlib>
#include <sstream>

namespace zime {

namespace {

std::string ReadFileUtf8(const std::wstring& path) {
  HANDLE file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                            nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return {};
  LARGE_INTEGER sz = {};
  if (!GetFileSizeEx(file, &sz) || sz.QuadPart <= 0 || sz.QuadPart > 3 * 1024 * 1024) {
    CloseHandle(file);
    return {};
  }
  std::string out(static_cast<size_t>(sz.QuadPart), '\0');
  DWORD read = 0;
  BOOL ok = ReadFile(file, out.data(), static_cast<DWORD>(out.size()), &read, nullptr);
  CloseHandle(file);
  if (!ok) return {};
  out.resize(read);
  return out;
}

uint64_t FileStamp(const std::wstring& path) {
  WIN32_FILE_ATTRIBUTE_DATA data = {};
  if (!GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &data)) return 0;
  uint64_t t = (static_cast<uint64_t>(data.ftLastWriteTime.dwHighDateTime) << 32) |
               static_cast<uint64_t>(data.ftLastWriteTime.dwLowDateTime);
  return t ^ (static_cast<uint64_t>(data.nFileSizeLow) << 7);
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
        case 'b': res.push_back('\b'); break;
        case 'f': res.push_back('\f'); break;
        case 'n': res.push_back('\n'); break;
        case 'r': res.push_back('\r'); break;
        case 't': res.push_back('\t'); break;
        case 'u':
          if (i + 4 <= s.size()) {
            unsigned int code = 0;
            for (int k = 0; k < 4; ++k) {
              char h = s[i++];
              code <<= 4;
              if (h >= '0' && h <= '9') code |= (h - '0');
              else if (h >= 'a' && h <= 'f') code |= (h - 'a' + 10);
              else if (h >= 'A' && h <= 'F') code |= (h - 'A' + 10);
            }
            if (code < 0x80) {
              res.push_back(static_cast<char>(code));
            } else if (code < 0x800) {
              res.push_back(static_cast<char>(0xC0 | (code >> 6)));
              res.push_back(static_cast<char>(0x80 | (code & 0x3F)));
            } else {
              res.push_back(static_cast<char>(0xE0 | (code >> 12)));
              res.push_back(static_cast<char>(0x80 | ((code >> 6) & 0x3F)));
              res.push_back(static_cast<char>(0x80 | (code & 0x3F)));
            }
          }
          break;
        default:
          res.push_back(esc);
          break;
      }
    } else {
      res.push_back(c);
    }
  }
  return false;
}

bool FindJsonKeyValuePos(const std::string& json, const std::string& key, size_t start, size_t end,
                         size_t* valuePos) {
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
        *valuePos = after;
        return true;
      }
    }
    pos = found + needle.size();
  }
  return false;
}

bool FindJsonDelimited(const std::string& json, const std::string& key, char openCh, char closeCh,
                       size_t start, size_t end, size_t* outStart, size_t* outEnd) {
  size_t valPos = 0;
  if (!FindJsonKeyValuePos(json, key, start, end, &valPos)) return false;
  if (valPos >= end || json[valPos] != openCh) return false;
  int depth = 0;
  bool inStr = false;
  for (size_t i = valPos; i < end; ++i) {
    char c = json[i];
    if (inStr) {
      if (c == '\\') {
        ++i;
      } else if (c == '"') {
        inStr = false;
      }
      continue;
    }
    if (c == '"') {
      inStr = true;
    } else if (c == openCh) {
      ++depth;
    } else if (c == closeCh) {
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

bool GetJsonString(const std::string& json, const std::string& key, size_t start, size_t end, std::string* out) {
  size_t valPos = 0;
  if (!FindJsonKeyValuePos(json, key, start, end, &valPos)) return false;
  return ParseJsonStringAt(json, valPos, out);
}

bool GetJsonBool(const std::string& json, const std::string& key, size_t start, size_t end, bool* out) {
  size_t valPos = 0;
  if (!FindJsonKeyValuePos(json, key, start, end, &valPos)) return false;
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

bool GetJsonNumber(const std::string& json, const std::string& key, size_t start, size_t end, double* out) {
  size_t valPos = 0;
  if (!FindJsonKeyValuePos(json, key, start, end, &valPos)) return false;
  char* endPtr = nullptr;
  double val = std::strtod(json.c_str() + valPos, &endPtr);
  if (endPtr == json.c_str() + valPos) return false;
  *out = val;
  return true;
}

// Reads either a JSON string array `["a","b"]` or a JSON string `"a,b"` / `"[\"a\",\"b\"]"`
bool GetJsonStringList(const std::string& json, const std::string& key, size_t start, size_t end,
                       std::vector<std::string>* out) {
  size_t arrStart = 0, arrEnd = 0;
  if (FindJsonDelimited(json, key, '[', ']', start, end, &arrStart, &arrEnd)) {
    out->clear();
    size_t i = arrStart + 1;
    while (i < arrEnd) {
      SkipWs(json, i);
      if (i >= arrEnd || json[i] == ']') break;
      if (json[i] == ',') {
        ++i;
        continue;
      }
      std::string item;
      if (ParseJsonStringAt(json, i, &item)) {
        if (!item.empty()) out->push_back(std::move(item));
      } else {
        ++i;
      }
    }
    return true;
  }
  std::string raw;
  if (GetJsonString(json, key, start, end, &raw)) {
    out->clear();
    if (!raw.empty() && raw[0] == '[') {
      size_t i = 1;
      while (i < raw.size()) {
        SkipWs(raw, i);
        if (i >= raw.size() || raw[i] == ']') break;
        if (raw[i] == ',') {
          ++i;
          continue;
        }
        std::string item;
        if (ParseJsonStringAt(raw, i, &item)) {
          if (!item.empty()) out->push_back(std::move(item));
        } else {
          ++i;
        }
      }
      return true;
    }
    std::istringstream iss(raw);
    std::string tok;
    while (std::getline(iss, tok, ',')) {
      size_t b = tok.find_first_not_of(" \t\r\n");
      size_t e = tok.find_last_not_of(" \t\r\n");
      if (b != std::string::npos && e != std::string::npos) {
        out->push_back(tok.substr(b, e - b + 1));
      }
    }
    return true;
  }
  return false;
}

bool ParseHexColor(const std::string& hex, uint32_t* out) {
  std::string s = hex;
  if (!s.empty() && s[0] == '#') s.erase(0, 1);
  if (s.size() != 6) return false;
  unsigned int rgb = 0;
  for (char c : s) {
    rgb <<= 4;
    if (c >= '0' && c <= '9') rgb |= (c - '0');
    else if (c >= 'a' && c <= 'f') rgb |= (c - 'a' + 10);
    else if (c >= 'A' && c <= 'F') rgb |= (c - 'A' + 10);
    else return false;
  }
  uint8_t r = static_cast<uint8_t>((rgb >> 16) & 0xFF);
  uint8_t g = static_cast<uint8_t>((rgb >> 8) & 0xFF);
  uint8_t b = static_cast<uint8_t>(rgb & 0xFF);
  *out = RGB(r, g, b);
  return true;
}

std::wstring ToLowerW(std::wstring s) {
  for (auto& ch : s) {
    if (ch >= L'A' && ch <= L'Z') ch = static_cast<wchar_t>(ch - L'A' + L'a');
  }
  return s;
}

void ApplyLightTheme(SkinPalette* p) {
  p->canvas = RGB(248, 250, 252);
  p->panel = RGB(255, 255, 255);
  p->well = RGB(241, 245, 249);
  p->border = RGB(203, 213, 225);
  p->edge = RGB(148, 163, 184);
  p->gold = RGB(180, 83, 9);
  p->accent = RGB(37, 99, 235);
  p->ink = RGB(15, 23, 42);
  p->muted = RGB(100, 116, 139);
  p->selection = RGB(219, 234, 254);
  p->selectionEnd = RGB(191, 219, 254);
  p->selectedInk = RGB(15, 23, 42);
}

void ParseAppSwitchRules(const std::string& rulesJson, AppSwitchConfig* out) {
  size_t pos = 0;
  while (pos < rulesJson.size()) {
    size_t objStart = rulesJson.find('{', pos);
    if (objStart == std::string::npos) break;
    size_t objEnd = rulesJson.find('}', objStart);
    if (objEnd == std::string::npos) break;
    std::string bundleId, mode;
    if (GetJsonString(rulesJson, "bundleId", objStart, objEnd + 1, &bundleId) &&
        GetJsonString(rulesJson, "mode", objStart, objEnd + 1, &mode)) {
      if (!bundleId.empty() && (mode == "english" || mode == "chinese")) {
        std::wstring key = ToLowerW(Utf8ToWide(bundleId));
        out->exeToEnglish[key] = (mode == "english");
      }
    }
    pos = objEnd + 1;
  }
}

void ParsePolygonPoints(const std::string& json, size_t start, size_t end, std::vector<int32_t>* out) {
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

}  // namespace

std::wstring ResolveZimeUserDir() {
  wchar_t envBuf[MAX_PATH] = {};
  DWORD envLen = GetEnvironmentVariableW(L"ZIME_USER_DIR", envBuf, MAX_PATH);
  if (envLen > 0 && envLen < MAX_PATH) {
    return std::wstring(envBuf, envLen);
  }
  wchar_t appData[MAX_PATH] = {};
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_APPDATA, nullptr, 0, appData))) {
    return std::wstring(appData) + L"\\ZIME";
  }
  return L".\\ZIME";
}

bool IsWindowsLightTheme() {
  HKEY key = nullptr;
  if (RegOpenKeyExW(HKEY_CURRENT_USER,
                    L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize", 0, KEY_READ,
                    &key) != ERROR_SUCCESS) {
    return false;
  }
  DWORD value = 0;
  DWORD size = sizeof(value);
  bool light = false;
  if (RegQueryValueExW(key, L"AppsUseLightTheme", nullptr, nullptr, reinterpret_cast<BYTE*>(&value), &size) ==
      ERROR_SUCCESS) {
    light = (value != 0);
  }
  RegCloseKey(key);
  return light;
}

uint64_t ComputeConfigFilesStamp(const std::wstring& userDir) {
  uint64_t a = FileStamp(userDir + L"\\native_preferences.json");
  uint64_t b = FileStamp(userDir + L"\\active-skin.json");
  return a ^ (b * 1315423911ULL + 0x9E3779B97F4A7C15ULL);
}

uint64_t ComputeCustomPhraseStamp(const std::wstring& userDir) {
  return FileStamp(userDir + L"\\custom_phrase.txt");
}

LoadedConfig LoadZimeConfig(const std::wstring& userDir, uint32_t revision) {
  LoadedConfig cfg;
  cfg.ui.revision = revision;

  // 1. Load native_preferences.json (matches macOS ZIMEPreferences.Keys 1:1)
  std::string prefs = ReadFileUtf8(userDir + L"\\native_preferences.json");
  if (!prefs.empty()) {
    size_t start = 0, end = prefs.size();
    std::string strVal;
    bool boolVal = false;
    double numVal = 0.0;

    if (GetJsonString(prefs, "zime.candidate.orientation", start, end, &strVal)) {
      cfg.ui.horizontal = (strVal != "vertical");
    }
    if (GetJsonString(prefs, "zime.candidate.theme", start, end, &strVal)) {
      if (strVal == "light" || strVal == "paper" || strVal == "daylight") {
        ApplyLightTheme(&cfg.ui.palette);
      } else if (strVal == "system") {
        if (IsWindowsLightTheme()) ApplyLightTheme(&cfg.ui.palette);
      } else if (strVal == "glass") {
        cfg.ui.palette.opacity = 92;
      }
    }
    if (GetJsonNumber(prefs, "zime.candidate.fontSize", start, end, &numVal)) {
      cfg.ui.fontSizePt = std::clamp(static_cast<int>(numVal + 0.5), 11, 28);
    }
    if (GetJsonBool(prefs, "zime.candidate.showPreedit", start, end, &boolVal)) {
      cfg.ui.showPreedit = boolVal;
    }
    if (GetJsonString(prefs, "zime.candidate.preeditPosition", start, end, &strVal)) {
      cfg.ui.floatingPreedit = (strVal == "candidate" || strVal == "floating");
    }
    if (GetJsonString(prefs, "zime.candidate.comments", start, end, &strVal)) {
      if (strVal == "show" || strVal == "always") cfg.ui.commentMode = 1;
      else if (strVal == "hide" || strVal == "never" || strVal == "off") cfg.ui.commentMode = 2;
      else cfg.ui.commentMode = 0;
    }
    if (GetJsonBool(prefs, "zime.behavior.shiftToggleAscii", start, end, &boolVal)) {
      cfg.shiftToggleAscii = boolVal;
      cfg.ui.shiftToggleAscii = boolVal;
    }
    if (GetJsonString(prefs, "zime.rime.activeSchemaId", start, end, &strVal)) {
      cfg.activeSchemaId = strVal;
    }
    if (GetJsonBool(prefs, "zime.typing.traditionalOutput", start, end, &boolVal)) {
      cfg.traditionalOutput = boolVal;
      cfg.ui.traditionalOutput = boolVal;
    }
    if (GetJsonBool(prefs, "zime.typing.chinesePunctuation", start, end, &boolVal)) {
      cfg.chinesePunctuation = boolVal;
      cfg.ui.chinesePunctuation = boolVal;
    }
    if (GetJsonBool(prefs, "zime.typing.cnEnAutoSpace", start, end, &boolVal)) {
      cfg.cnEnAutoSpace = boolVal;
    }
    if (GetJsonBool(prefs, "zime.typing.datetimeCandidates", start, end, &boolVal)) {
      cfg.datetimeCandidates = boolVal;
    }
    if (GetJsonBool(prefs, "zime.typing.calculator", start, end, &boolVal)) {
      cfg.calculator = boolVal;
    }
    if (GetJsonBool(prefs, "zime.typing.pairedSymbols", start, end, &boolVal)) {
      cfg.pairedSymbols = boolVal;
      cfg.ui.pairedSymbols = boolVal;
    }
    if (GetJsonBool(prefs, "zime.typing.fuzzyDoublePinyin", start, end, &boolVal)) {
      cfg.fuzzyDoublePinyin = boolVal;
    }
    GetJsonStringList(prefs, "zime.typing.fuzzyPinyin", start, end, &cfg.fuzzyPinyinIds);
    GetJsonStringList(prefs, "zime.dictionaries.enabledIds", start, end, &cfg.enabledCellDictIds);

    if (GetJsonBool(prefs, "zime.appSwitch.enabled", start, end, &boolVal)) {
      cfg.appSwitch.enabled = boolVal;
    }
    if (GetJsonString(prefs, "zime.appSwitch.rules", start, end, &strVal)) {
      ParseAppSwitchRules(strVal, &cfg.appSwitch);
    }
  }

  // 2. Load active-skin.json (V1 / V2 / V3 parity with macOS CandidateSkin.swift)
  std::string skin = ReadFileUtf8(userDir + L"\\active-skin.json");
  if (!skin.empty()) {
    size_t start = 0, end = skin.size();
    std::string strVal;
    double numVal = 0.0;
    bool boolVal = false;

    if (GetJsonString(skin, "id", start, end, &strVal)) {
      cfg.ui.palette.skinId = Utf8ToWide(strVal);
      cfg.ui.palette.hasCustomSkin = true;
    }
    if (GetJsonNumber(skin, "cut", start, end, &numVal)) {
      cfg.ui.palette.cut = std::clamp(static_cast<int>(numVal + 0.5), 0, 12);
    }
    if (GetJsonString(skin, "ornament", start, end, &strVal)) {
      if (strVal == "gothic") cfg.ui.palette.ornament = 1;
      else if (strVal == "pixel") cfg.ui.palette.ornament = 2;
      else cfg.ui.palette.ornament = 0;
    }

    size_t cStart = 0, cEnd = 0;
    if (FindJsonDelimited(skin, "colors", '{', '}', start, end, &cStart, &cEnd)) {
      auto readColor = [&](const char* key, uint32_t* target) {
        std::string hex;
        if (GetJsonString(skin, key, cStart, cEnd, &hex)) {
          ParseHexColor(hex, target);
        }
      };
      readColor("canvas", &cfg.ui.palette.canvas);
      readColor("panel", &cfg.ui.palette.panel);
      readColor("well", &cfg.ui.palette.well);
      readColor("border", &cfg.ui.palette.border);
      readColor("edge", &cfg.ui.palette.edge);
      readColor("gold", &cfg.ui.palette.gold);
      readColor("accent", &cfg.ui.palette.accent);
      readColor("ink", &cfg.ui.palette.ink);
      readColor("muted", &cfg.ui.palette.muted);
      readColor("selection", &cfg.ui.palette.selection);
      readColor("selectionEnd", &cfg.ui.palette.selectionEnd);
      readColor("selectedInk", &cfg.ui.palette.selectedInk);
      cfg.ui.palette.hasCustomSkin = true;
    }

    size_t candStart = 0, candEnd = 0;
    if (FindJsonDelimited(skin, "candidate", '{', '}', start, end, &candStart, &candEnd)) {
      if (GetJsonBool(skin, "floating", candStart, candEnd, &boolVal)) {
        cfg.ui.floatingPreedit = boolVal;
      }
      if (GetJsonString(skin, "orientation", candStart, candEnd, &strVal)) {
        if (strVal == "horizontal") cfg.ui.horizontal = true;
        else if (strVal == "vertical") cfg.ui.horizontal = false;
      }
      if (GetJsonString(skin, "font", candStart, candEnd, &strVal) && !strVal.empty()) {
        cfg.ui.palette.fontName = Utf8ToWide(strVal);
      }
      if (GetJsonNumber(skin, "spacing", candStart, candEnd, &numVal)) {
        cfg.ui.palette.spacing = std::clamp(static_cast<int>(numVal + 0.5), 0, 16);
      }
      if (GetJsonNumber(skin, "padding", candStart, candEnd, &numVal)) {
        cfg.ui.palette.padding = std::clamp(static_cast<int>(numVal + 0.5), 4, 20);
      }
      if (GetJsonNumber(skin, "opacity", candStart, candEnd, &numVal)) {
        cfg.ui.palette.opacity = std::clamp(static_cast<int>(numVal + 0.5), 50, 100);
      }
    }

    size_t shellStart = 0, shellEnd = 0;
    if (FindJsonDelimited(skin, "shell", '{', '}', start, end, &shellStart, &shellEnd)) {
      if (GetJsonString(skin, "form", shellStart, shellEnd, &strVal)) {
        if (strVal == "rounded") cfg.ui.palette.shellForm = 1;
        else if (strVal == "hexagon") cfg.ui.palette.shellForm = 2;
        else if (strVal == "inferno") cfg.ui.palette.shellForm = 3;
        else if (strVal == "polygon") cfg.ui.palette.shellForm = 4;
      }
      size_t ptsStart = 0, ptsEnd = 0;
      if (FindJsonDelimited(skin, "points", '[', ']', shellStart, shellEnd, &ptsStart, &ptsEnd)) {
        ParsePolygonPoints(skin, ptsStart + 1, ptsEnd - 1, &cfg.ui.palette.shellPoints);
      }
    }
  }

  return cfg;
}

}  // namespace zime
