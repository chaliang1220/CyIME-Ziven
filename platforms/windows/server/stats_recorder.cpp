#include "stats_recorder.h"

#include <shlobj.h>
#include <algorithm>
#include <cstdio>
#include <ctime>
#include <sstream>

#include "../common/ipc_protocol.h"

namespace zime {

namespace {

constexpr int kDayChars = 0;
constexpr int kDayKeys = 2;
constexpr int kDayDeletes = 3;
constexpr int kDayPicks = 4;
constexpr int kDayFirstPicks = 5;
constexpr int kDayKeyChars = 10;
constexpr int kDayTypeMs = 11;
constexpr int kDayTypeChars = 12;

constexpr int kSourceQuanpin = 1;
constexpr int kSourceEnglish = 3;

std::string JoinI64(const int64_t* vals, size_t n) {
  std::string out;
  for (size_t i = 0; i < n; ++i) {
    if (i > 0) out.push_back(',');
    out += std::to_string(vals[i]);
  }
  return out;
}

void ParseCsvI64(const std::string& s, int64_t* out, size_t n) {
  size_t idx = 0, pos = 0;
  while (idx < n && pos <= s.size()) {
    size_t comma = s.find(',', pos);
    std::string tok = (comma == std::string::npos) ? s.substr(pos) : s.substr(pos, comma - pos);
    try {
      out[idx] = std::stoll(tok);
    } catch (...) {
      out[idx] = 0;
    }
    ++idx;
    if (comma == std::string::npos) break;
    pos = comma + 1;
  }
}

}  // namespace

std::string StatsRecorder::ComputeMachineDeviceId() {
  // Deterministic 8-hex hash from ComputerName + MachineGuid so the same PC keeps one peer file.
  std::wstring seed;
  wchar_t comp[MAX_COMPUTERNAME_LENGTH + 1] = {};
  DWORD compLen = _countof(comp);
  if (GetComputerNameW(comp, &compLen)) seed += comp;
  HKEY hKey = nullptr;
  if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, L"SOFTWARE\\Microsoft\\Cryptography", 0, KEY_READ | KEY_WOW64_64KEY,
                    &hKey) == ERROR_SUCCESS) {
    wchar_t guid[128] = {};
    DWORD sz = sizeof(guid);
    if (RegQueryValueExW(hKey, L"MachineGuid", nullptr, nullptr, reinterpret_cast<BYTE*>(guid), &sz) ==
        ERROR_SUCCESS) {
      seed += L":";
      seed += guid;
    }
    RegCloseKey(hKey);
  }
  uint32_t h = 2166136261u;
  for (wchar_t ch : seed) {
    h ^= static_cast<uint32_t>(ch & 0xFF);
    h *= 16777619u;
    h ^= static_cast<uint32_t>((ch >> 8) & 0xFF);
    h *= 16777619u;
  }
  char buf[32];
  std::snprintf(buf, sizeof(buf), "win-%08x", h);
  return std::string(buf);
}

int64_t StatsRecorder::CurrentDayIndex() {
  // Local epoch day matching Dart/Rust/macOS currentDayIndex()
  std::time_t now = std::time(nullptr);
  struct tm localTm = {};
  localtime_s(&localTm, &now);
  localTm.tm_hour = 12;
  localTm.tm_min = 0;
  localTm.tm_sec = 0;
  std::time_t noon = std::mktime(&localTm);
  return static_cast<int64_t>(noon / 86400);
}

int StatsRecorder::CurrentHour() {
  SYSTEMTIME st;
  GetLocalTime(&st);
  return std::clamp(static_cast<int>(st.wHour), 0, 23);
}

int StatsRecorder::CountCodepoints(const std::wstring& s) {
  int count = 0;
  for (size_t i = 0; i < s.size(); ++i) {
    wchar_t c = s[i];
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < s.size() && s[i + 1] >= 0xDC00 && s[i + 1] <= 0xDFFF) {
      ++i;
    }
    ++count;
  }
  return count;
}

std::string StatsRecorder::MapKeyToHeatmapId(int vk, int keycode) {
  if (vk >= 'A' && vk <= 'Z') {
    return std::string(1, static_cast<char>('a' + (vk - 'A')));
  }
  if (vk >= '0' && vk <= '9') {
    return std::string(1, static_cast<char>(vk));
  }
  switch (vk) {
    case VK_SPACE: return "space";
    case VK_RETURN: return "enter";
    case VK_BACK: return "backspace";
    case VK_TAB: return "tab";
    case VK_ESCAPE: return "esc";
    case VK_DELETE: return "delete";
    case VK_CAPITAL: return "caps";
    case VK_LSHIFT: return "lshift";
    case VK_RSHIFT: return "rshift";
    case VK_SHIFT: return "lshift";
    case VK_OEM_3: return "grave";
    case VK_OEM_MINUS: return "minus";
    case VK_OEM_PLUS: return "equal";
    case VK_OEM_4: return "lbracket";
    case VK_OEM_6: return "rbracket";
    case VK_OEM_5: return "backslash";
    case VK_OEM_1: return "semicolon";
    case VK_OEM_7: return "quote";
    case VK_OEM_COMMA: return "comma";
    case VK_OEM_PERIOD: return "period";
    case VK_OEM_2: return "slash";
    case VK_LEFT: return "left";
    case VK_RIGHT: return "right";
    case VK_UP: return "up";
    case VK_DOWN: return "down";
    default: break;
  }
  if (keycode >= 'a' && keycode <= 'z') return std::string(1, static_cast<char>(keycode));
  if (keycode >= 'A' && keycode <= 'Z') return std::string(1, static_cast<char>(keycode - 'A' + 'a'));
  if (keycode >= '0' && keycode <= '9') return std::string(1, static_cast<char>(keycode));
  if (keycode == ' ') return "space";
  if (keycode == 0xff08) return "backspace";
  if (keycode == 0xff0d) return "enter";
  return {};
}

void StatsRecorder::Init(const std::wstring& userDir) {
  std::lock_guard<std::mutex> lock(mutex_);
  userDir_ = userDir;
  deviceId_ = ComputeMachineDeviceId();
  std::wstring peersDir = userDir_ + L"\\typing_stats_peers";
  SHCreateDirectoryExW(nullptr, peersDir.c_str(), nullptr);
  filePath_ = peersDir + L"\\" + Utf8ToWide(deviceId_) + L".txt";
  LoadExistingLocked();
  lastFlushTickMs_ = GetTickCount64();
}

void StatsRecorder::LoadExistingLocked() {
  HANDLE file = CreateFileW(filePath_.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return;
  LARGE_INTEGER sz = {};
  if (!GetFileSizeEx(file, &sz) || sz.QuadPart <= 0 || sz.QuadPart > 4 * 1024 * 1024) {
    CloseHandle(file);
    return;
  }
  std::string text(static_cast<size_t>(sz.QuadPart), '\0');
  DWORD read = 0;
  BOOL ok = ReadFile(file, text.data(), static_cast<DWORD>(text.size()), &read, nullptr);
  CloseHandle(file);
  if (!ok) return;
  text.resize(read);

  std::istringstream iss(text);
  std::string line;
  while (std::getline(iss, line)) {
    if (!line.empty() && line.back() == '\r') line.pop_back();
    size_t eq = line.find('=');
    if (eq == std::string::npos) continue;
    std::string k = line.substr(0, eq);
    std::string v = line.substr(eq + 1);
    if (k == "total") {
      ParseCsvI64(v, total_, kDayFields);
    } else if (k == "hours") {
      ParseCsvI64(v, hours_, 24);
    } else if (k == "sources") {
      ParseCsvI64(v, sources_, kSourceCount);
    } else if (k == "fixes") {
      ParseCsvI64(v, fixes_, kFixCount);
    } else if (k == "best") {
      int64_t b[3] = {};
      ParseCsvI64(v, b, 3);
      legacyBestSpeed_ = b[0];
      bestDayChars_ = b[1];
      bestDay_ = b[2];
    } else if (k == "best2") {
      try {
        bestSpeed_ = std::stoll(v);
      } catch (...) {
      }
    } else if (k.size() > 1 && k[0] == 'd' && std::isdigit(static_cast<unsigned char>(k[1]))) {
      try {
        int64_t day = std::stoll(k.substr(1));
        std::vector<int64_t> arr(kDayFields, 0);
        ParseCsvI64(v, arr.data(), kDayFields);
        days_[day] = std::move(arr);
      } catch (...) {
      }
    } else if (k.size() > 1 && k[0] == 'k' && std::isdigit(static_cast<unsigned char>(k[1]))) {
      try {
        int64_t day = std::stoll(k.substr(1));
        auto& map = keyDays_[day];
        size_t pos = 0;
        while (pos < v.size()) {
          size_t comma = v.find(',', pos);
          std::string item = (comma == std::string::npos) ? v.substr(pos) : v.substr(pos, comma - pos);
          size_t colon = item.find(':');
          if (colon != std::string::npos && colon > 0) {
            std::string kid = item.substr(0, colon);
            int64_t cnt = std::stoll(item.substr(colon + 1));
            if (cnt > 0) map[kid] = cnt;
          }
          if (comma == std::string::npos) break;
          pos = comma + 1;
        }
      } catch (...) {
      }
    }
  }
}

void StatsRecorder::RecordKey(int vk, int keycode, bool isDelete) {
  std::lock_guard<std::mutex> lock(mutex_);
  int64_t day = CurrentDayIndex();
  auto& d = days_[day];
  if (d.size() < kDayFields) d.assign(kDayFields, 0);

  total_[kDayKeys] += 1;
  d[kDayKeys] += 1;
  if (isDelete) {
    total_[kDayDeletes] += 1;
    d[kDayDeletes] += 1;
  }

  uint64_t now = GetTickCount64();
  if (lastKeyTickMs_ > 0 && now > lastKeyTickMs_) {
    uint64_t delta = now - lastKeyTickMs_;
    if (delta <= 4000) {
      total_[kDayTypeMs] += static_cast<int64_t>(delta);
      d[kDayTypeMs] += static_cast<int64_t>(delta);
    }
  }
  lastKeyTickMs_ = now;

  std::string kid = MapKeyToHeatmapId(vk, keycode);
  if (!kid.empty()) {
    keyDays_[day][kid] += 1;
  }
  dirty_ = true;
}

void StatsRecorder::RecordCommit(const std::wstring& text, bool isPick, bool isFirstPick, bool isAsciiMode) {
  int chars = CountCodepoints(text);
  if (chars <= 0) return;

  std::lock_guard<std::mutex> lock(mutex_);
  int64_t day = CurrentDayIndex();
  int hour = CurrentHour();
  auto& d = days_[day];
  if (d.size() < kDayFields) d.assign(kDayFields, 0);

  total_[kDayChars] += chars;
  d[kDayChars] += chars;
  total_[kDayKeyChars] += chars;
  d[kDayKeyChars] += chars;
  total_[kDayTypeChars] += chars;
  d[kDayTypeChars] += chars;
  hours_[hour] += chars;

  if (isPick) {
    total_[kDayPicks] += 1;
    d[kDayPicks] += 1;
    if (isFirstPick) {
      total_[kDayFirstPicks] += 1;
      d[kDayFirstPicks] += 1;
    }
  }
  sources_[isAsciiMode ? kSourceEnglish : kSourceQuanpin] += chars;

  if (d[kDayChars] > bestDayChars_) {
    bestDayChars_ = d[kDayChars];
    bestDay_ = day;
  }
  dirty_ = true;
}

void StatsRecorder::FlushIfDirty(bool force) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!dirty_) return;
  uint64_t now = GetTickCount64();
  if (!force && now - lastFlushTickMs_ < 15000) return;
  SaveLocked();
  dirty_ = false;
  lastFlushTickMs_ = now;
}

void StatsRecorder::SaveLocked() {
  if (filePath_.empty()) return;
  std::string out;
  out.reserve(4096);
  out += "v=1\n";
  out += "total=" + JoinI64(total_, kDayFields) + "\n";
  out += "hours=" + JoinI64(hours_, 24) + "\n";
  out += "sources=" + JoinI64(sources_, kSourceCount) + "\n";
  out += "fixes=" + JoinI64(fixes_, kFixCount) + "\n";
  out += "pairs=\n";
  out += "best=" + std::to_string(legacyBestSpeed_) + "," + std::to_string(bestDayChars_) + "," +
         std::to_string(bestDay_) + "\n";
  out += "best2=" + std::to_string(bestSpeed_) + "\n";
  out += "id=" + deviceId_ + "\n";

  for (const auto& kv : days_) {
    if (kv.second.size() == kDayFields) {
      out += "d" + std::to_string(kv.first) + "=" + JoinI64(kv.second.data(), kDayFields) + "\n";
    }
  }
  for (const auto& kv : keyDays_) {
    if (kv.second.empty()) continue;
    std::string line = "k" + std::to_string(kv.first) + "=";
    bool first = true;
    for (const auto& pair : kv.second) {
      if (pair.second <= 0) continue;
      if (!first) line.push_back(',');
      first = false;
      line += pair.first + ":" + std::to_string(pair.second);
    }
    if (!first) {
      out += line + "\n";
    }
  }

  std::wstring tmpPath = filePath_ + L".tmp";
  HANDLE file = CreateFileW(tmpPath.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return;
  DWORD written = 0;
  BOOL ok = WriteFile(file, out.data(), static_cast<DWORD>(out.size()), &written, nullptr);
  CloseHandle(file);
  if (ok && written == out.size()) {
    MoveFileExW(tmpPath.c_str(), filePath_.c_str(), MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH);
  } else {
    DeleteFileW(tmpPath.c_str());
  }
}

}  // namespace zime
