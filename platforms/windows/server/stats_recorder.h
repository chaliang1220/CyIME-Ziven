#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <cstdint>
#include <map>
#include <mutex>
#include <string>
#include <vector>

namespace zime {

// Records typing statistics in ZIME's v=1 wire format under
// %APPDATA%\ZIME\typing_stats_peers\win-<8hex>.txt so ZIME Hub
// automatically merges Windows stats with macOS and Android.
class StatsRecorder {
 public:
  void Init(const std::wstring& userDir);
  void RecordKey(int vk, int keycode, bool isDelete);
  void RecordCommit(const std::wstring& text, bool isPick, bool isFirstPick, bool isAsciiMode);
  void FlushIfDirty(bool force = false);

  std::wstring StatsFilePath() const { return filePath_; }
  std::string DeviceId() const { return deviceId_; }

 private:
  static constexpr int kDayFields = 14;
  static constexpr int kSourceCount = 7;
  static constexpr int kFixCount = 4;

  static int64_t CurrentDayIndex();
  static int CurrentHour();
  static std::string MapKeyToHeatmapId(int vk, int keycode);
  static int CountCodepoints(const std::wstring& s);
  static std::string ComputeMachineDeviceId();

  void LoadExistingLocked();
  void SaveLocked();

  mutable std::mutex mutex_;
  std::wstring userDir_;
  std::wstring filePath_;
  std::string deviceId_;

  int64_t total_[kDayFields] = {};
  int64_t hours_[24] = {};
  int64_t sources_[kSourceCount] = {};
  int64_t fixes_[kFixCount] = {};
  int64_t bestSpeed_ = 0;
  int64_t bestDayChars_ = 0;
  int64_t bestDay_ = 0;
  int64_t legacyBestSpeed_ = 0;
  std::map<int64_t, std::vector<int64_t>> days_;
  std::map<int64_t, std::map<std::string, int64_t>> keyDays_;

  uint64_t lastKeyTickMs_ = 0;
  bool dirty_ = false;
  uint64_t lastFlushTickMs_ = 0;
};

}  // namespace zime
