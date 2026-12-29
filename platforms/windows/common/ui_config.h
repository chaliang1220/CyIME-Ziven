#pragma once

#include <string>
#include <unordered_map>
#include <vector>

#include "ipc_protocol.h"

namespace zime {

struct AppSwitchConfig {
  bool enabled = false;
  // lowercase exe name (e.g. "code.exe") -> true for English, false for Chinese
  std::unordered_map<std::wstring, bool> exeToEnglish;
};

struct LoadedConfig {
  UiConfig ui;
  AppSwitchConfig appSwitch;
  std::string activeSchemaId;
  bool traditionalOutput = false;
  bool chinesePunctuation = true;
  bool cnEnAutoSpace = true;
  bool datetimeCandidates = true;
  bool calculator = true;
  bool pairedSymbols = true;
  bool shiftToggleAscii = true;
  bool fuzzyDoublePinyin = false;
  std::vector<std::string> fuzzyPinyinIds;
  std::vector<std::string> enabledCellDictIds;
};

// Resolves %APPDATA%\ZIME (or ZIME_USER_DIR override).
std::wstring ResolveZimeUserDir();

// Returns true if Windows system apps theme is currently Light.
bool IsWindowsLightTheme();

// Loads native_preferences.json and active-skin.json from userDir.
LoadedConfig LoadZimeConfig(const std::wstring& userDir, uint32_t revision);

// Returns a fast fingerprint (last-write-times) of native_preferences.json and active-skin.json.
uint64_t ComputeConfigFilesStamp(const std::wstring& userDir);

// Returns a fast fingerprint (last-write-time + size) of custom_phrase.txt.
uint64_t ComputeCustomPhraseStamp(const std::wstring& userDir);

}  // namespace zime
