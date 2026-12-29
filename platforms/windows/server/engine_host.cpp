#include "engine_host.h"

#include <shlobj.h>
#include <algorithm>
#include <cstring>

#include "../tsf/globals.h"
#include "rime_patcher.h"

namespace zime {

namespace {

constexpr int kXK_BackSpace = 0xff08;
constexpr int kXK_Delete = 0xffff;

}  // namespace

EngineHost::~EngineHost() {
  Shutdown();
}

void EngineHost::SetStatusCallback(StatusCallback cb) {
  std::lock_guard<std::mutex> lock(mutex_);
  statusCb_ = std::move(cb);
}

void EngineHost::SetUiCallbacks(CandidateUiCallback onCand, HideUiCallback onHide, ToastUiCallback onToast,
                                OpenHubCallback onOpenHub, ShowContextMenuCallback onShowMenu) {
  std::lock_guard<std::mutex> lock(mutex_);
  candidateUiCb_ = std::move(onCand);
  hideUiCb_ = std::move(onHide);
  toastUiCb_ = std::move(onToast);
  openHubCb_ = std::move(onOpenHub);
  showMenuCb_ = std::move(onShowMenu);
}

std::wstring EngineHost::NormalizeExeName(const std::wstring& exe) {
  std::wstring name = exe;
  size_t slash = name.find_last_of(L"\\/");
  if (slash != std::wstring::npos) name = name.substr(slash + 1);
  for (auto& ch : name) {
    if (ch >= L'A' && ch <= L'Z') ch = static_cast<wchar_t>(ch - L'A' + L'a');
  }
  return name;
}

bool EngineHost::ApplyYamlPatchesLocked() {
  bool fuzzyChanged =
      ApplyFuzzyPinyinPatches(sharedDir_, rimeUserDir_, config_.fuzzyPinyinIds, config_.fuzzyDoublePinyin);
  bool cellChanged = ApplyCellDictionariesPatch(sharedDir_, rimeUserDir_, config_.enabledCellDictIds);
  return fuzzyChanged || cellChanged;
}

void EngineHost::ApplyRuntimeOptionsLocked(RimeSessionId id) {
  if (!api_ || !id) return;
  api_->set_option(id, "traditionalization", config_.traditionalOutput ? True : False);
  api_->set_option(id, "traditionalize", config_.traditionalOutput ? True : False);
  api_->set_option(id, "ascii_punct", config_.chinesePunctuation ? False : True);
  api_->set_option(id, "_zime_datetime_off", config_.datetimeCandidates ? False : True);
  api_->set_option(id, "_zime_calc_off", config_.calculator ? False : True);
  api_->set_option(id, "_zime_cn_en_spacer_off", config_.cnEnAutoSpace ? False : True);
}

bool EngineHost::Initialize(const std::wstring& exeDir, const std::wstring& userDirOverride) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (initialized_) return true;

  exeDir_ = exeDir;
  sharedDir_ = exeDir_ + L"\\shared";
  if (GetFileAttributesW(sharedDir_.c_str()) == INVALID_FILE_ATTRIBUTES) {
    ZimeLog(L"[server] shared dir missing: %s", sharedDir_.c_str());
    return false;
  }

  userDir_ = userDirOverride.empty() ? ResolveZimeUserDir() : userDirOverride;
  SHCreateDirectoryExW(nullptr, userDir_.c_str(), nullptr);

  // Align Rime user_data_dir directly with ZIME Hub userDir (%APPDATA%\ZIME), matching macOS ~/Library/ZIME.
  rimeUserDir_ = userDir_;
  MigrateLegacyRimeSubdir(userDir_);

  std::wstring logDir = rimeUserDir_ + L"\\logs";
  SHCreateDirectoryExW(nullptr, logDir.c_str(), nullptr);

  // Load config & apply fuzzy/cell YAML patches BEFORE initial Rime maintenance so they take effect immediately.
  configStamp_ = ComputeConfigFilesStamp(userDir_);
  customPhraseStamp_ = ComputeCustomPhraseStamp(userDir_);
  config_ = LoadZimeConfig(userDir_, configRevision_);
  bool patchedOnBoot = ApplyYamlPatchesLocked();

  std::wstring dllPath = exeDir_ + L"\\zime_rime.dll";
  rimeModule_ = LoadLibraryExW(dllPath.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  if (!rimeModule_) {
    ZimeLog(L"[server] LoadLibrary(%s) failed: %lu", dllPath.c_str(), GetLastError());
    return false;
  }
  auto getApi = reinterpret_cast<RimeApi* (*)()>(GetProcAddress(rimeModule_, "rime_get_api"));
  if (!getApi) {
    ZimeLog(L"[server] rime_get_api missing");
    return false;
  }
  api_ = getApi();
  if (!api_) {
    ZimeLog(L"[server] rime_get_api returned null");
    return false;
  }

  sharedDirUtf8_ = WideToUtf8(sharedDir_);
  rimeUserDirUtf8_ = WideToUtf8(rimeUserDir_);
  logDirUtf8_ = WideToUtf8(logDir);

  RimeTraits traits = {0};
  RIME_STRUCT_INIT(RimeTraits, traits);
  traits.shared_data_dir = sharedDirUtf8_.c_str();
  traits.user_data_dir = rimeUserDirUtf8_.c_str();
  traits.log_dir = logDirUtf8_.c_str();
  traits.distribution_name = "ZIME";
  traits.distribution_code_name = "ZIME-Win";
  traits.distribution_version = "1.22.0";
  traits.app_name = "rime.zime";
  traits.min_log_level = 1;

  api_->setup(&traits);
  api_->initialize(&traits);
  api_->start_maintenance(patchedOnBoot ? True : False);
  api_->join_maintenance_thread();

  stats_.Init(userDir_);

  RimeSessionId probe = api_->create_session();
  if (probe) {
    if (!config_.activeSchemaId.empty()) {
      api_->select_schema(probe, config_.activeSchemaId.c_str());
    }
    ApplyRuntimeOptionsLocked(probe);
    RimeSnapshot snap;
    CollectSnapshotLocked(probe, &snap);
    lastAsciiMode_ = snap.asciiMode;
    lastSchemaId_ = WideToUtf8(snap.schemaId);
    lastSchemaName_ = WideToUtf8(snap.schemaName);
    api_->destroy_session(probe);
  }

  initialized_ = true;
  ZimeLog(L"[server] engine ready: librime=%hs shared=%s userDir=%s schema=%hs trad=%d punct=%d fuzzy=%zu cells=%zu",
          api_->get_version ? api_->get_version() : "?", sharedDir_.c_str(), rimeUserDir_.c_str(),
          lastSchemaId_.c_str(), config_.traditionalOutput ? 1 : 0, config_.chinesePunctuation ? 1 : 0,
          config_.fuzzyPinyinIds.size(), config_.enabledCellDictIds.size());
  return true;
}

void EngineHost::Shutdown() {
  std::lock_guard<std::mutex> lock(mutex_);
  stats_.FlushIfDirty(true);
  if (initialized_ && api_) {
    for (const auto& kv : sessions_) {
      if (kv.second.id) api_->destroy_session(kv.second.id);
    }
    sessions_.clear();
    api_->finalize();
  }
  initialized_ = false;
  api_ = nullptr;
  if (rimeModule_) {
    FreeLibrary(rimeModule_);
    rimeModule_ = nullptr;
  }
}

void EngineHost::CollectSnapshotLocked(RimeSessionId id, RimeSnapshot* out) {
  *out = RimeSnapshot{};
  if (!initialized_ || !api_ || !id) return;

  RimeStatus status = {0};
  RIME_STRUCT_INIT(RimeStatus, status);
  if (api_->get_status(id, &status)) {
    out->asciiMode = status.is_ascii_mode != False;
    out->traditional = status.is_simplified != False;
    out->asciiPunct = status.is_ascii_punct != False;
    if (status.schema_id) out->schemaId = Utf8ToWide(status.schema_id);
    if (status.schema_name) out->schemaName = Utf8ToWide(status.schema_name);
    api_->free_status(&status);
  }
  if (api_->get_option) {
    out->traditional = (api_->get_option(id, "traditionalization") != False) ||
                       (api_->get_option(id, "traditionalize") != False);
    out->asciiPunct = api_->get_option(id, "ascii_punct") != False;
  }

  RimeCommit commit = {0};
  RIME_STRUCT_INIT(RimeCommit, commit);
  if (api_->get_commit(id, &commit)) {
    if (commit.text && commit.text[0]) {
      out->hasCommit = true;
      out->commit = Utf8ToWide(commit.text);
      for (auto& ch : out->commit) {
        if (ch == L'\u2028' || ch == L'\u2029') ch = L'\n';
      }
    }
    api_->free_commit(&commit);
  }

  RimeContext ctx = {0};
  RIME_STRUCT_INIT(RimeContext, ctx);
  if (api_->get_context(id, &ctx)) {
    if (ctx.composition.preedit) out->preedit = Utf8ToWide(ctx.composition.preedit);
    out->preeditCursor = ctx.composition.cursor_pos;
    out->pageNo = ctx.menu.page_no;
    out->highlighted = ctx.menu.highlighted_candidate_index;
    out->pageSize = ctx.menu.page_size > 0 ? ctx.menu.page_size : 5;
    out->isLastPage = ctx.menu.is_last_page != False;
    for (int i = 0; i < ctx.menu.num_candidates; ++i) {
      CandidateItem item;
      const char* text = ctx.menu.candidates ? ctx.menu.candidates[i].text : nullptr;
      const char* comment = ctx.menu.candidates ? ctx.menu.candidates[i].comment : nullptr;
      item.text = text ? Utf8ToWide(text) : L"";
      for (auto& ch : item.text) {
        if (ch == L'\u2028' || ch == L'\u2029') ch = L' ';
      }
      item.comment = comment ? Utf8ToWide(comment) : L"";
      if (ctx.select_labels && ctx.select_labels[i]) {
        item.label = Utf8ToWide(ctx.select_labels[i]);
      } else {
        item.label = std::to_wstring(i + 1);
      }
      out->candidates.push_back(std::move(item));
    }
    api_->free_context(&ctx);
  }
  out->composing = !out->preedit.empty();
}

void EngineHost::ApplyAppSwitchLocked(RimeSessionId id, const std::wstring& clientExe) {
  if (!config_.appSwitch.enabled || clientExe.empty() || !api_ || !id) return;
  std::wstring norm = NormalizeExeName(clientExe);
  auto it = config_.appSwitch.exeToEnglish.find(norm);
  if (it != config_.appSwitch.exeToEnglish.end()) {
    api_->set_option(id, "ascii_mode", it->second ? True : False);
  }
}

void EngineHost::NotifyStatusLocked(const RimeSnapshot& snap) {
  std::string sid = WideToUtf8(snap.schemaId);
  std::string sname = WideToUtf8(snap.schemaName);
  bool changed = (snap.asciiMode != lastAsciiMode_) || (!sid.empty() && sid != lastSchemaId_);
  lastAsciiMode_ = snap.asciiMode;
  if (!sid.empty()) lastSchemaId_ = sid;
  if (!sname.empty()) lastSchemaName_ = sname;
  if (changed && statusCb_) {
    statusCb_(lastAsciiMode_, Utf8ToWide(lastSchemaName_));
  }
}

IpcResponse EngineHost::HandleRequest(const IpcRequest& req) {
  std::lock_guard<std::mutex> lock(mutex_);
  IpcResponse resp;
  resp.serverPid = GetCurrentProcessId();
  resp.configRevision = configRevision_;

  if (!initialized_ || !api_) {
    resp.ok = false;
    resp.error = L"engine not initialized";
    return resp;
  }

  switch (req.op) {
    case IpcOp::kPing: {
      resp.ok = true;
      resp.hasUiConfig = true;
      resp.uiConfig = config_.ui;
      return resp;
    }

    case IpcOp::kCreateSession: {
      RimeSessionId sid = api_->create_session();
      if (!sid) {
        resp.ok = false;
        resp.error = L"create_session failed";
        return resp;
      }
      if (!lastSchemaId_.empty()) {
        api_->select_schema(sid, lastSchemaId_.c_str());
      } else if (!config_.activeSchemaId.empty()) {
        api_->select_schema(sid, config_.activeSchemaId.c_str());
      }
      ApplyRuntimeOptionsLocked(sid);
      ApplyAppSwitchLocked(sid, req.text);

      SessionMeta meta;
      meta.id = sid;
      meta.clientExe = req.text;
      sessions_[static_cast<uint64_t>(sid)] = meta;
      lastActiveSession_ = sid;

      CollectSnapshotLocked(sid, &resp.snapshot);
      NotifyStatusLocked(resp.snapshot);
      resp.ok = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      resp.hasUiConfig = true;
      resp.uiConfig = config_.ui;
      return resp;
    }

    case IpcOp::kDestroySession: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (sid && api_->find_session(sid)) {
        api_->destroy_session(sid);
      }
      sessions_.erase(req.sessionId);
      if (lastActiveSession_ == sid) lastActiveSession_ = 0;
      resp.ok = true;
      return resp;
    }

    case IpcOp::kFocusIn: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        sid = api_->create_session();
        if (sid) {
          if (!lastSchemaId_.empty()) api_->select_schema(sid, lastSchemaId_.c_str());
          ApplyRuntimeOptionsLocked(sid);
          SessionMeta meta;
          meta.id = sid;
          meta.clientExe = req.text;
          sessions_[static_cast<uint64_t>(sid)] = meta;
        }
      }
      if (!sid) {
        resp.ok = false;
        resp.error = L"focus session unavailable";
        return resp;
      }
      lastActiveSession_ = sid;
      if (!req.text.empty()) {
        sessions_[static_cast<uint64_t>(sid)].clientExe = req.text;
        ApplyAppSwitchLocked(sid, req.text);
      }
      CollectSnapshotLocked(sid, &resp.snapshot);
      NotifyStatusLocked(resp.snapshot);
      resp.ok = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      resp.hasUiConfig = true;
      resp.uiConfig = config_.ui;
      return resp;
    }

    case IpcOp::kProcessKey: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        sid = api_->create_session();
        if (sid) {
          if (!lastSchemaId_.empty()) api_->select_schema(sid, lastSchemaId_.c_str());
          ApplyRuntimeOptionsLocked(sid);
          SessionMeta meta;
          meta.id = sid;
          meta.clientExe = req.text;
          sessions_[static_cast<uint64_t>(sid)] = meta;
          ApplyAppSwitchLocked(sid, req.text);
        }
      }
      if (!sid) {
        resp.ok = false;
        resp.error = L"invalid session";
        return resp;
      }
      lastActiveSession_ = sid;
      auto& meta = sessions_[static_cast<uint64_t>(sid)];
      bool isRelease = (req.arg2 & (1 << 30)) != 0;
      bool isDelete = (req.arg1 == kXK_BackSpace || req.arg1 == kXK_Delete);
      if (!isRelease) {
        stats_.RecordKey(req.arg3, req.arg1, isDelete);
      }

      bool handled = api_->process_key(sid, req.arg1, req.arg2) != False;
      CollectSnapshotLocked(sid, &resp.snapshot);

      if (resp.snapshot.hasCommit && !resp.snapshot.commit.empty()) {
        bool isPick = meta.hadComposing;
        bool isFirstPick = isPick && (meta.lastHighlighted == 0);
        stats_.RecordCommit(resp.snapshot.commit, isPick, isFirstPick, resp.snapshot.asciiMode);
      }
      meta.hadComposing = resp.snapshot.composing;
      meta.lastHighlighted = resp.snapshot.highlighted;

      NotifyStatusLocked(resp.snapshot);
      resp.ok = true;
      resp.handled = handled;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kSelectCandidate: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        resp.ok = false;
        resp.error = L"session not found";
        return resp;
      }
      lastActiveSession_ = sid;
      bool ok = false;
      if (api_->select_candidate_on_current_page) {
        ok = api_->select_candidate_on_current_page(sid, static_cast<size_t>(std::max(0, req.arg1))) != False;
      }
      CollectSnapshotLocked(sid, &resp.snapshot);
      if (resp.snapshot.hasCommit && !resp.snapshot.commit.empty()) {
        stats_.RecordCommit(resp.snapshot.commit, true, req.arg1 == 0, resp.snapshot.asciiMode);
      }
      sessions_[static_cast<uint64_t>(sid)].hadComposing = resp.snapshot.composing;
      sessions_[static_cast<uint64_t>(sid)].lastHighlighted = resp.snapshot.highlighted;
      NotifyStatusLocked(resp.snapshot);
      resp.ok = true;
      resp.handled = ok;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kDeleteCandidate: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        resp.ok = false;
        resp.error = L"session not found";
        return resp;
      }
      bool ok = false;
      if (api_->delete_candidate_on_current_page) {
        ok = api_->delete_candidate_on_current_page(sid, static_cast<size_t>(std::max(0, req.arg1))) != False;
      }
      CollectSnapshotLocked(sid, &resp.snapshot);
      resp.ok = true;
      resp.handled = ok;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kToggleOption: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        sid = api_->create_session();
        if (sid) {
          if (!lastSchemaId_.empty()) api_->select_schema(sid, lastSchemaId_.c_str());
          ApplyRuntimeOptionsLocked(sid);
          SessionMeta meta;
          meta.id = sid;
          sessions_[static_cast<uint64_t>(sid)] = meta;
        }
      }
      std::string opt = WideToUtf8(req.text);
      if (opt == "traditionalize") {
        config_.traditionalOutput = !config_.traditionalOutput;
        config_.ui.traditionalOutput = config_.traditionalOutput;
        ++configRevision_;
        config_.ui.revision = configRevision_;
        for (const auto& kv : sessions_) {
          if (kv.second.id && api_->find_session(kv.second.id)) {
            api_->set_option(kv.second.id, "traditionalization", config_.traditionalOutput ? True : False);
      api_->set_option(kv.second.id, "traditionalize", config_.traditionalOutput ? True : False);
          }
        }
      } else if (opt == "ascii_punct") {
        config_.chinesePunctuation = !config_.chinesePunctuation;
        config_.ui.chinesePunctuation = config_.chinesePunctuation;
        ++configRevision_;
        config_.ui.revision = configRevision_;
        for (const auto& kv : sessions_) {
          if (kv.second.id && api_->find_session(kv.second.id)) {
            api_->set_option(kv.second.id, "ascii_punct", config_.chinesePunctuation ? False : True);
          }
        }
      }
      if (sid && api_->find_session(sid)) {
        CollectSnapshotLocked(sid, &resp.snapshot);
      }
      resp.ok = true;
      resp.handled = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      resp.configRevision = configRevision_;
      resp.hasUiConfig = true;
      resp.uiConfig = config_.ui;
      return resp;
    }

    case IpcOp::kChangePage: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        resp.ok = false;
        resp.error = L"session not found";
        return resp;
      }
      lastActiveSession_ = sid;
      bool ok = false;
      if (api_->change_page) {
        ok = api_->change_page(sid, req.arg1 != 0 ? True : False) != False;
      }
      CollectSnapshotLocked(sid, &resp.snapshot);
      resp.ok = true;
      resp.handled = ok;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kClearComposition: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (sid && api_->find_session(sid)) {
        api_->clear_composition(sid);
        CollectSnapshotLocked(sid, &resp.snapshot);
        sessions_[static_cast<uint64_t>(sid)].hadComposing = false;
      }
      resp.ok = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kGetSnapshot: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (sid && api_->find_session(sid)) {
        CollectSnapshotLocked(sid, &resp.snapshot);
      }
      resp.ok = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kSetAsciiMode: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (!sid || !api_->find_session(sid)) {
        sid = api_->create_session();
        if (sid) {
          if (!lastSchemaId_.empty()) api_->select_schema(sid, lastSchemaId_.c_str());
          ApplyRuntimeOptionsLocked(sid);
          SessionMeta meta;
          meta.id = sid;
          sessions_[static_cast<uint64_t>(sid)] = meta;
        }
      }
      if (sid && api_->find_session(sid)) {
        api_->set_option(sid, "ascii_mode", req.arg1 != 0 ? True : False);
        CollectSnapshotLocked(sid, &resp.snapshot);
        NotifyStatusLocked(resp.snapshot);
      }
      resp.ok = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kGetUiConfig: {
      resp.ok = true;
      resp.hasUiConfig = true;
      resp.uiConfig = config_.ui;
      return resp;
    }

    case IpcOp::kDeploy: {
      ApplyYamlPatchesLocked();
      api_->start_maintenance(True);
      api_->join_maintenance_thread();
      resp.ok = true;
      return resp;
    }

    case IpcOp::kSyncUserData: {
      bool ok = api_->sync_user_data ? (api_->sync_user_data() != False) : false;
      resp.ok = ok;
      return resp;
    }

    case IpcOp::kReloadConfig: {
      configStamp_ = ComputeConfigFilesStamp(userDir_);
      customPhraseStamp_ = ComputeCustomPhraseStamp(userDir_);
      ++configRevision_;
      config_ = LoadZimeConfig(userDir_, configRevision_);
      bool yamlChanged = ApplyYamlPatchesLocked();
      if (yamlChanged) {
        api_->start_maintenance(True);
        api_->join_maintenance_thread();
      }
      for (const auto& kv : sessions_) {
        if (kv.second.id && api_->find_session(kv.second.id)) {
          if (!config_.activeSchemaId.empty()) {
            api_->select_schema(kv.second.id, config_.activeSchemaId.c_str());
          }
          ApplyRuntimeOptionsLocked(kv.second.id);
        }
      }
      resp.ok = true;
      resp.configRevision = configRevision_;
      resp.hasUiConfig = true;
      resp.uiConfig = config_.ui;
      return resp;
    }

    case IpcOp::kUpdateUi: {
      RimeSessionId sid = static_cast<RimeSessionId>(req.sessionId);
      if (sid && api_->find_session(sid)) {
        CollectSnapshotLocked(sid, &resp.snapshot);
        RECT caret = {req.rectLeft, req.rectTop, req.rectRight, req.rectBottom};
        bool want = !resp.snapshot.preedit.empty() &&
                    (!resp.snapshot.candidates.empty() || config_.ui.showPreedit);
        if (want && candidateUiCb_) {
          candidateUiCb_(req.clientHwnd, resp.snapshot, caret, config_.ui);
        } else if (hideUiCb_) {
          hideUiCb_();
        }
      } else if (hideUiCb_) {
        hideUiCb_();
      }
      resp.ok = true;
      resp.sessionId = static_cast<uint64_t>(sid);
      return resp;
    }

    case IpcOp::kHideUi: {
      if (hideUiCb_) hideUiCb_();
      resp.ok = true;
      return resp;
    }

    case IpcOp::kShowToast: {
      if (toastUiCb_ && !req.text.empty()) {
        RECT caret = {req.rectLeft, req.rectTop, req.rectRight, req.rectBottom};
        toastUiCb_(req.text, caret, config_.ui.palette);
      }
      resp.ok = true;
      return resp;
    }

    case IpcOp::kOpenHub: {
      if (openHubCb_) openHubCb_();
      resp.ok = true;
      return resp;
    }

    case IpcOp::kShowContextMenu: {
      if (showMenuCb_) showMenuCb_(req.arg1, req.arg2);
      resp.ok = true;
      return resp;
    }

    case IpcOp::kShutdown: {
      if (hideUiCb_) hideUiCb_();
      resp.ok = true;
      return resp;
    }
  }

  resp.ok = false;
  resp.error = L"unknown op";
  return resp;
}

bool EngineHost::Deploy() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!initialized_ || !api_) return false;
  ZimeLog(L"[server] redeploy requested");
  customPhraseStamp_ = ComputeCustomPhraseStamp(userDir_);
  ApplyYamlPatchesLocked();
  api_->start_maintenance(True);
  api_->join_maintenance_thread();
  for (const auto& kv : sessions_) {
    if (kv.second.id && api_->find_session(kv.second.id)) {
      ApplyRuntimeOptionsLocked(kv.second.id);
    }
  }
  ZimeLog(L"[server] redeploy complete");
  return true;
}

bool EngineHost::SyncUserData() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!initialized_ || !api_ || !api_->sync_user_data) return false;
  ZimeLog(L"[server] sync_user_data requested");
  return api_->sync_user_data() != False;
}

bool EngineHost::ReloadConfig(bool force) {
  std::lock_guard<std::mutex> lock(mutex_);
  uint64_t stamp = ComputeConfigFilesStamp(userDir_);
  uint64_t phraseStamp = ComputeCustomPhraseStamp(userDir_);
  bool configChanged = (stamp != configStamp_);
  bool phraseChanged = (phraseStamp != customPhraseStamp_);
  if (!force && !configChanged && !phraseChanged) return false;
  configStamp_ = stamp;
  customPhraseStamp_ = phraseStamp;
  if (configChanged || force) {
    ++configRevision_;
    config_ = LoadZimeConfig(userDir_, configRevision_);
  }

  bool yamlChanged = (configChanged || force) ? ApplyYamlPatchesLocked() : false;
  if ((yamlChanged || phraseChanged) && initialized_ && api_) {
    ZimeLog(L"[server] %s changed, redeploying...",
            phraseChanged ? (yamlChanged ? L"yaml+custom_phrase" : L"custom_phrase") : L"fuzzy/cell YAML");
    api_->start_maintenance(True);
    api_->join_maintenance_thread();
  }

  if (initialized_ && api_) {
    const std::string& targetSchema = !config_.activeSchemaId.empty() ? config_.activeSchemaId : lastSchemaId_;
    for (const auto& kv : sessions_) {
      if (kv.second.id && api_->find_session(kv.second.id)) {
        if (!targetSchema.empty() && (yamlChanged || phraseChanged || !config_.activeSchemaId.empty())) {
          api_->select_schema(kv.second.id, targetSchema.c_str());
        }
        ApplyRuntimeOptionsLocked(kv.second.id);
      }
    }
  }
  ZimeLog(L"[server] config reloaded rev=%u horizontal=%d font=%d trad=%d punct=%d paired=%d skin=%s",
          configRevision_, config_.ui.horizontal ? 1 : 0, config_.ui.fontSizePt,
          config_.traditionalOutput ? 1 : 0, config_.chinesePunctuation ? 1 : 0, config_.pairedSymbols ? 1 : 0,
          config_.ui.palette.skinId.c_str());
  return true;
}

bool EngineHost::CheckConfigChanged() {
  return ReloadConfig(false);
}

void EngineHost::FlushStats(bool force) {
  stats_.FlushIfDirty(force);
}

bool EngineHost::ToggleAsciiModeGlobal() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!initialized_ || !api_) return false;
  bool nextAscii = !lastAsciiMode_;
  for (const auto& kv : sessions_) {
    if (kv.second.id && api_->find_session(kv.second.id)) {
      api_->set_option(kv.second.id, "ascii_mode", nextAscii ? True : False);
    }
  }
  lastAsciiMode_ = nextAscii;
  if (statusCb_) statusCb_(lastAsciiMode_, Utf8ToWide(lastSchemaName_));
  return true;
}

bool EngineHost::ToggleTraditionalGlobal() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!initialized_ || !api_) return false;
  config_.traditionalOutput = !config_.traditionalOutput;
  config_.ui.traditionalOutput = config_.traditionalOutput;
  ++configRevision_;
  config_.ui.revision = configRevision_;
  for (const auto& kv : sessions_) {
    if (kv.second.id && api_->find_session(kv.second.id)) {
      api_->set_option(kv.second.id, "traditionalization", config_.traditionalOutput ? True : False);
      api_->set_option(kv.second.id, "traditionalize", config_.traditionalOutput ? True : False);
    }
  }
  return true;
}

bool EngineHost::ToggleChinesePunctGlobal() {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!initialized_ || !api_) return false;
  config_.chinesePunctuation = !config_.chinesePunctuation;
  config_.ui.chinesePunctuation = config_.chinesePunctuation;
  ++configRevision_;
  config_.ui.revision = configRevision_;
  for (const auto& kv : sessions_) {
    if (kv.second.id && api_->find_session(kv.second.id)) {
      api_->set_option(kv.second.id, "ascii_punct", config_.chinesePunctuation ? False : True);
    }
  }
  return true;
}

bool EngineHost::SelectSchemaGlobal(const std::string& schemaId) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (!initialized_ || !api_ || schemaId.empty()) return false;
  bool anyOk = false;
  for (const auto& kv : sessions_) {
    if (kv.second.id && api_->find_session(kv.second.id)) {
      if (api_->select_schema(kv.second.id, schemaId.c_str())) {
        ApplyRuntimeOptionsLocked(kv.second.id);
        anyOk = true;
      }
    }
  }
  RimeSessionId probe = api_->create_session();
  if (probe) {
    if (api_->select_schema(probe, schemaId.c_str())) {
      ApplyRuntimeOptionsLocked(probe);
      anyOk = true;
      RimeSnapshot snap;
      CollectSnapshotLocked(probe, &snap);
      NotifyStatusLocked(snap);
    }
    api_->destroy_session(probe);
  }
  return anyOk;
}

std::vector<SchemaInfo> EngineHost::ListSchemas() {
  std::lock_guard<std::mutex> lock(mutex_);
  std::vector<SchemaInfo> result;
  if (!initialized_ || !api_ || !api_->get_schema_list) return result;
  RimeSchemaList list = {0};
  if (api_->get_schema_list(&list)) {
    for (size_t i = 0; i < list.size; ++i) {
      SchemaInfo info;
      if (list.list[i].schema_id) info.id = list.list[i].schema_id;
      if (list.list[i].name) info.name = list.list[i].name;
      if (!info.id.empty()) result.push_back(std::move(info));
    }
    api_->free_schema_list(&list);
  }
  return result;
}

ServerStatusSnapshot EngineHost::GetStatusSnapshot() {
  std::lock_guard<std::mutex> lock(mutex_);
  ServerStatusSnapshot s;
  s.ready = initialized_;
  s.asciiMode = lastAsciiMode_;
  s.traditional = config_.traditionalOutput;
  s.chinesePunctuation = config_.chinesePunctuation;
  s.schemaId = lastSchemaId_;
  s.schemaName = lastSchemaName_;
  s.librimeVersion = (api_ && api_->get_version) ? api_->get_version() : "";
  s.userDir = userDir_;
  s.rimeUserDir = rimeUserDir_;
  s.statsPath = stats_.StatsFilePath();
  s.configRevision = configRevision_;
  s.activeSessions = sessions_.size();
  return s;
}

}  // namespace zime
