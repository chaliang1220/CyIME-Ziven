#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <functional>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

#include <rime_api.h>

#include "../common/ipc_protocol.h"
#include "../common/ui_config.h"
#include "stats_recorder.h"

namespace zime {

struct SchemaInfo {
  std::string id;
  std::string name;
};

struct ServerStatusSnapshot {
  bool ready = false;
  bool asciiMode = false;
  bool traditional = false;
  bool chinesePunctuation = true;
  std::string schemaId;
  std::string schemaName;
  std::string librimeVersion;
  std::wstring userDir;
  std::wstring rimeUserDir;
  std::wstring statsPath;
  uint32_t configRevision = 1;
  size_t activeSessions = 0;
};

// Single-process Rime engine host owned by zime_server.exe.
// Mirrors macOS RimeEngine + ZIMEInputController options, fuzzy pinyin, and cell dicts.
class EngineHost {
 public:
  using StatusCallback = std::function<void(bool asciiMode, const std::wstring& schemaName)>;
  using CandidateUiCallback =
      std::function<void(uint64_t clientHwnd, const RimeSnapshot& snap, const RECT& caretRect, const UiConfig& ui)>;
  using HideUiCallback = std::function<void()>;
  using ToastUiCallback =
      std::function<void(const std::wstring& badge, const RECT& caretRect, const SkinPalette& pal)>;
  using OpenHubCallback = std::function<void()>;
  using ShowContextMenuCallback = std::function<void(int x, int y)>;

  EngineHost() = default;
  ~EngineHost();

  bool Initialize(const std::wstring& exeDir, const std::wstring& userDirOverride = L"");
  void Shutdown();

  void SetStatusCallback(StatusCallback cb);
  void SetUiCallbacks(CandidateUiCallback onCand, HideUiCallback onHide, ToastUiCallback onToast,
                      OpenHubCallback onOpenHub, ShowContextMenuCallback onShowMenu = nullptr);

  // IPC request dispatcher
  IpcResponse HandleRequest(const IpcRequest& req);

  // Control / Tray operations
  bool Deploy();
  bool SyncUserData();
  bool ReloadConfig(bool force = true);
  bool CheckConfigChanged();
  void FlushStats(bool force = false);
  bool ToggleAsciiModeGlobal();
  bool ToggleTraditionalGlobal();
  bool ToggleChinesePunctGlobal();
  bool SelectSchemaGlobal(const std::string& schemaId);
  std::vector<SchemaInfo> ListSchemas();
  ServerStatusSnapshot GetStatusSnapshot();

  const std::wstring& UserDir() const { return userDir_; }
  const std::wstring& RimeUserDir() const { return rimeUserDir_; }
  const std::wstring& ExeDir() const { return exeDir_; }

 private:
  struct SessionMeta {
    RimeSessionId id = 0;
    std::wstring clientExe;
    int32_t lastHighlighted = 0;
    bool hadComposing = false;
  };

  void CollectSnapshotLocked(RimeSessionId id, RimeSnapshot* out);
  void ApplyRuntimeOptionsLocked(RimeSessionId id);
  void ApplyAppSwitchLocked(RimeSessionId id, const std::wstring& clientExe);
  void NotifyStatusLocked(const RimeSnapshot& snap);
  bool ApplyYamlPatchesLocked();
  static std::wstring NormalizeExeName(const std::wstring& exe);

  mutable std::mutex mutex_;
  HMODULE rimeModule_ = nullptr;
  RimeApi* api_ = nullptr;
  bool initialized_ = false;

  std::wstring exeDir_;
  std::wstring sharedDir_;
  std::wstring userDir_;
  std::wstring rimeUserDir_;
  std::string sharedDirUtf8_;
  std::string rimeUserDirUtf8_;
  std::string logDirUtf8_;

  uint32_t configRevision_ = 1;
  uint64_t configStamp_ = 0;
  uint64_t customPhraseStamp_ = 0;
  LoadedConfig config_;

  std::unordered_map<uint64_t, SessionMeta> sessions_;
  RimeSessionId lastActiveSession_ = 0;
  bool lastAsciiMode_ = false;
  std::string lastSchemaId_;
  std::string lastSchemaName_;

  StatsRecorder stats_;
  StatusCallback statusCb_;
  CandidateUiCallback candidateUiCb_;
  HideUiCallback hideUiCb_;
  ToastUiCallback toastUiCb_;
  OpenHubCallback openHubCb_;
  ShowContextMenuCallback showMenuCb_;
};

}  // namespace zime
