#pragma once
#include <windows.h>
#include <string>
#include <vector>

#include "rime_api.h"

struct RimeCandidateItem {
  std::wstring label;
  std::wstring text;
  std::wstring comment;
};

struct RimeSnapshot {
  bool composing = false;
  bool asciiMode = false;
  std::wstring preedit;
  int preeditCursor = 0;
  int pageNo = 0;
  int highlighted = 0;
  std::vector<RimeCandidateItem> candidates;
  bool hasCommit = false;
  std::wstring commit;
};

// Process-wide Rime engine: loads zime_rime.dll next to this DLL and talks through rime_get_api().
class RimeEngine {
 public:
  static RimeEngine& Instance();

  bool EnsureStarted();
  bool Ready() const { return _api != nullptr && _initialized; }
  RimeApi* api() const { return _api; }

  RimeSessionId CreateSession();
  void DestroySession(RimeSessionId id);
  bool ProcessKey(RimeSessionId id, int keycode, int mask);
  void ClearComposition(RimeSessionId id);
  void Collect(RimeSessionId id, RimeSnapshot* out);

  static std::string WideToUtf8(const std::wstring& text);
  static std::wstring Utf8ToWide(const std::string& text);

 private:
  RimeEngine() = default;
  bool LoadAndInit();

  HMODULE _module = nullptr;
  RimeApi* _api = nullptr;
  bool _initialized = false;
  std::wstring _moduleDir;
  std::wstring _sharedDir;
  std::wstring _userDir;
  std::string _sharedDirUtf8, _userDirUtf8, _logDirUtf8;
};
