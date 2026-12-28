#include <windows.h>
#include <shlobj.h>
#include <cstring>
#include <mutex>

#include "rime_engine.h"
#include "globals.h"

std::string RimeEngine::WideToUtf8(const std::wstring& text) {
  if (text.empty()) return {};
  int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  if (size <= 0) return {};
  std::string out(static_cast<size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size, nullptr, nullptr);
  return out;
}

std::wstring RimeEngine::Utf8ToWide(const std::string& text) {
  if (text.empty()) return {};
  int size = MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  if (size <= 0) return {};
  std::wstring out(static_cast<size_t>(size), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size);
  return out;
}

RimeEngine& RimeEngine::Instance() {
  static RimeEngine engine;
  return engine;
}

bool RimeEngine::EnsureStarted() {
  static std::mutex mutex;
  std::lock_guard<std::mutex> lock(mutex);
  if (_initialized) return true;
  return LoadAndInit();
}

bool RimeEngine::LoadAndInit() {
  wchar_t modulePath[MAX_PATH];
  if (!GetModuleFileNameW(g_hInstance, modulePath, MAX_PATH)) {
    ZimeLog(L"GetModuleFileName failed");
    return false;
  }
  _moduleDir = modulePath;
  size_t slash = _moduleDir.find_last_of(L"\\/");
  _moduleDir = slash == std::wstring::npos ? L"." : _moduleDir.substr(0, slash);
  _sharedDir = _moduleDir + L"\\shared";
  if (GetFileAttributesW(_sharedDir.c_str()) == INVALID_FILE_ATTRIBUTES) {
    ZimeLog(L"shared data dir missing: %s", _sharedDir.c_str());
    return false;
  }
  wchar_t appData[MAX_PATH];
  if (FAILED(SHGetFolderPathW(nullptr, CSIDL_APPDATA, nullptr, 0, appData))) {
    ZimeLog(L"SHGetFolderPathW(APPDATA) failed");
    return false;
  }
  _userDir = std::wstring(appData) + L"\\ZIME\\Rime";
  SHCreateDirectoryExW(nullptr, _userDir.c_str(), nullptr);
  std::wstring logDir = _userDir + L"\\logs";
  SHCreateDirectoryExW(nullptr, logDir.c_str(), nullptr);

  std::wstring enginePath = _moduleDir + L"\\zime_rime.dll";
  _module = LoadLibraryExW(enginePath.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  if (!_module) {
    ZimeLog(L"LoadLibrary %s failed: %lu", enginePath.c_str(), GetLastError());
    return false;
  }
  auto getApi = reinterpret_cast<RimeApi* (*)()>(GetProcAddress(_module, "rime_get_api"));
  if (!getApi) {
    ZimeLog(L"zime_rime.dll has no rime_get_api");
    return false;
  }
  _api = getApi();
  if (!_api) {
    ZimeLog(L"rime_get_api returned null");
    return false;
  }

  _sharedDirUtf8 = WideToUtf8(_sharedDir);
  _userDirUtf8 = WideToUtf8(_userDir);
  _logDirUtf8 = WideToUtf8(logDir);

  RimeTraits traits = {0};
  RIME_STRUCT_INIT(RimeTraits, traits);
  traits.shared_data_dir = _sharedDirUtf8.c_str();
  traits.user_data_dir = _userDirUtf8.c_str();
  traits.log_dir = _logDirUtf8.c_str();
  traits.distribution_name = "ZIME";
  traits.distribution_code_name = "ZIME-Win";
  traits.distribution_version = "1.20.1";
  traits.app_name = "rime.zime";
  traits.min_log_level = 1;

  // Concurrent maintenance on the shared user dir can leave an incomplete build
  // (e.g. missing prism.bin), so serialize deployment across processes.
  HANDLE deployMutex = CreateMutexW(nullptr, FALSE, L"zime_rime_deploy_mutex");
  bool ownsMutex = false;
  if (deployMutex) {
    DWORD wait = WaitForSingleObject(deployMutex, 60000);
    ownsMutex = (wait == WAIT_OBJECT_0 || wait == WAIT_ABANDONED);
    if (!ownsMutex) {
      CloseHandle(deployMutex);
      deployMutex = nullptr;
    }
  }
  _api->setup(&traits);
  _api->initialize(&traits);
  _api->start_maintenance(False);
  _api->join_maintenance_thread();
  if (ownsMutex) ReleaseMutex(deployMutex);
  if (deployMutex) CloseHandle(deployMutex);
  _initialized = true;
  ZimeLog(L"engine ready: librime=%hs shared=%s user=%s", _api->get_version ? _api->get_version() : "?",
          _sharedDir.c_str(), _userDir.c_str());
  return true;
}

RimeSessionId RimeEngine::CreateSession() {
  if (!Ready()) return 0;
  return _api->create_session();
}

void RimeEngine::DestroySession(RimeSessionId id) {
  if (Ready() && id) _api->destroy_session(id);
}

bool RimeEngine::ProcessKey(RimeSessionId id, int keycode, int mask) {
  if (!Ready() || !id) return false;
  return _api->process_key(id, keycode, mask) != False;
}

void RimeEngine::ClearComposition(RimeSessionId id) {
  if (Ready() && id) _api->clear_composition(id);
}

void RimeEngine::Collect(RimeSessionId id, RimeSnapshot* out) {
  *out = RimeSnapshot{};
  if (!Ready() || !id) return;

  RimeStatus status = {0};
  RIME_STRUCT_INIT(RimeStatus, status);
  if (_api->get_status(id, &status)) {
    out->asciiMode = status.is_ascii_mode != False;
    _api->free_status(&status);
  }

  RimeCommit commit = {0};
  RIME_STRUCT_INIT(RimeCommit, commit);
  if (_api->get_commit(id, &commit)) {
    if (commit.text && commit.text[0]) {
      out->hasCommit = true;
      out->commit = Utf8ToWide(commit.text);
    }
    _api->free_commit(&commit);
  }

  RimeContext ctx = {0};
  RIME_STRUCT_INIT(RimeContext, ctx);
  if (_api->get_context(id, &ctx)) {
    if (ctx.composition.preedit) out->preedit = Utf8ToWide(ctx.composition.preedit);
    out->preeditCursor = ctx.composition.cursor_pos;
    out->pageNo = ctx.menu.page_no;
    out->highlighted = ctx.menu.highlighted_candidate_index;
    for (int i = 0; i < ctx.menu.num_candidates; ++i) {
      RimeCandidateItem item;
      const char* text = ctx.menu.candidates ? ctx.menu.candidates[i].text : nullptr;
      const char* comment = ctx.menu.candidates ? ctx.menu.candidates[i].comment : nullptr;
      item.text = text ? Utf8ToWide(text) : L"";
      item.comment = comment ? Utf8ToWide(comment) : L"";
      if (ctx.select_labels && ctx.select_labels[i]) {
        item.label = Utf8ToWide(ctx.select_labels[i]);
      } else {
        item.label = std::to_wstring(i + 1);
      }
      out->candidates.push_back(std::move(item));
    }
    _api->free_context(&ctx);
  }
  out->composing = !out->preedit.empty();
}
