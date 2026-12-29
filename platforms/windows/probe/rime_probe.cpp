// Console probe for zime_rime.dll: initializes the ZIME engine against a SharedSupport dir and
// feeds a key sequence, printing preedit, candidates and committed text (UTF-8 console output).
//
//   rime_probe.exe --shared <sharedDir> --user <userDir> [--dll <zime_rime.dll>] [--deploy] [--sync]
//                  [--schema <id>] [--keys <string>]
// Without --keys it reads one key sequence per line from stdin (:deploy, :schema <id>, :quit).

#include <windows.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include <rime_api.h>

namespace {

RimeApi* g_api = nullptr;

void NotificationHandler(void*, RimeSessionId, const char* type, const char* value) {
  fprintf(stderr, "[notify] %s: %s\n", type ? type : "", value ? value : "");
  fflush(stderr);
}

void PrintContext(RimeSessionId session, bool printCommit) {
  if (!g_api || !session) return;
  RimeStatus status = {0};
  RIME_STRUCT_INIT(RimeStatus, status);
  if (g_api->get_status(session, &status)) {
    fprintf(stdout, "schema: %s (%s) ascii=%d composing=%d\n", status.schema_id ? status.schema_id : "?",
            status.schema_name ? status.schema_name : "?", status.is_ascii_mode ? 1 : 0, status.is_composing ? 1 : 0);
    g_api->free_status(&status);
  }
  RimeContext ctx = {0};
  RIME_STRUCT_INIT(RimeContext, ctx);
  if (g_api->get_context(session, &ctx)) {
    fprintf(stdout, "preedit: %s (cursor %d)\n", ctx.composition.preedit ? ctx.composition.preedit : "",
            ctx.composition.cursor_pos);
    fprintf(stdout, "candidates (page %d, highlighted %d, last=%d):\n", ctx.menu.page_no,
            ctx.menu.highlighted_candidate_index, ctx.menu.is_last_page ? 1 : 0);
    for (int i = 0; i < ctx.menu.num_candidates; ++i) {
      const RimeCandidate& cand = ctx.menu.candidates[i];
      const char* label = (ctx.select_labels && ctx.select_labels[i]) ? ctx.select_labels[i] : "";
      fprintf(stdout, "  [%s] %s%s%s\n", label, cand.text ? cand.text : "", cand.comment ? "  # " : "",
              cand.comment ? cand.comment : "");
    }
    g_api->free_context(&ctx);
  }
  if (printCommit) {
    RimeCommit commit = {0};
    RIME_STRUCT_INIT(RimeCommit, commit);
    if (g_api->get_commit(session, &commit)) {
      fprintf(stdout, "commit: %s\n", commit.text ? commit.text : "");
      g_api->free_commit(&commit);
    }
  }
  fflush(stdout);
}

int KeycodeForChar(char ch) {
  unsigned char c = static_cast<unsigned char>(ch);
  if (c == '\b') return 0xff08;
  if (c == '\n' || c == '\r') return 0xff0d;
  if (c == '\x1b') return 0xff1b;
  if (c == '\t') return 0xff09;
  if (c >= 0x20 && c <= 0x7e) return c;
  return 0;
}

bool ProcessKeys(RimeSessionId session, const std::string& keys) {
  bool any = false;
  for (unsigned char c : keys) {
    int keycode = KeycodeForChar(static_cast<char>(c));
    if (!keycode) continue;
    bool handled = g_api->process_key(session, keycode, 0) != False;
    fprintf(stdout, "key '%c' (0x%X) -> handled=%d\n", c >= 0x20 && c <= 0x7e ? c : '?', keycode, handled ? 1 : 0);
    any = true;
  }
  fflush(stdout);
  return any;
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  SetConsoleOutputCP(CP_UTF8);
  std::wstring sharedDir, userDir, dllPath, schema, keys;
  bool deploy = false, sync = false, hasKeys = false;
  for (int i = 1; i < argc; ++i) {
    std::wstring arg = argv[i];
    if (arg == L"--shared" && i + 1 < argc) sharedDir = argv[++i];
    else if (arg == L"--user" && i + 1 < argc) userDir = argv[++i];
    else if (arg == L"--dll" && i + 1 < argc) dllPath = argv[++i];
    else if (arg == L"--schema" && i + 1 < argc) schema = argv[++i];
    else if (arg == L"--keys" && i + 1 < argc) { keys = argv[++i]; hasKeys = true; }
    else if (arg == L"--sync") sync = true;
    else if (arg == L"--deploy") deploy = true;
  }
  if (sharedDir.empty() || userDir.empty()) {
    fprintf(stderr, "usage: rime_probe.exe --shared <sharedDir> --user <userDir> [--dll <path>] [--deploy] [--sync] [--schema <id>] [--keys <string>]\n");
    return 2;
  }
  if (dllPath.empty()) {
    wchar_t modulePath[MAX_PATH] = {};
    GetModuleFileNameW(nullptr, modulePath, MAX_PATH);
    std::wstring path = modulePath;
    size_t slash = path.find_last_of(L"\\/");
    dllPath = (slash == std::wstring::npos ? L"." : path.substr(0, slash)) + L"\\zime_rime.dll";
  }

  HMODULE module = LoadLibraryExW(dllPath.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  if (!module) {
    fprintf(stderr, "LoadLibrary(%ls) failed: %lu\n", dllPath.c_str(), GetLastError());
    return 1;
  }
  auto getApi = reinterpret_cast<RimeApi* (*)()>(GetProcAddress(module, "rime_get_api"));
  if (!getApi) {
    fprintf(stderr, "rime_get_api not found in %ls\n", dllPath.c_str());
    return 1;
  }
  g_api = getApi();
  if (!g_api) {
    fprintf(stderr, "rime_get_api returned null\n");
    return 1;
  }

  CreateDirectoryW(userDir.c_str(), nullptr);
  std::wstring logDir = userDir + L"\\logs";
  CreateDirectoryW(logDir.c_str(), nullptr);

  auto toUtf8 = [](const std::wstring& text) {
    if (text.empty()) return std::string();
    int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
    std::string out(static_cast<size_t>(size), '\0');
    WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size, nullptr, nullptr);
    return out;
  };
  std::string sharedUtf8 = toUtf8(sharedDir);
  std::string userUtf8 = toUtf8(userDir);
  std::string logUtf8 = toUtf8(logDir);

  RimeTraits traits = {0};
  RIME_STRUCT_INIT(RimeTraits, traits);
  traits.shared_data_dir = sharedUtf8.c_str();
  traits.user_data_dir = userUtf8.c_str();
  traits.log_dir = logUtf8.c_str();
  traits.distribution_name = "ZIME";
  traits.distribution_code_name = "ZIME-Win";
  traits.distribution_version = "1.20.1";
  traits.app_name = "rime.zime";
  traits.min_log_level = 0;

  g_api->setup(&traits);
  g_api->set_notification_handler(NotificationHandler, nullptr);
  g_api->initialize(&traits);
  fprintf(stdout, "librime version: %s\n", g_api->get_version ? g_api->get_version() : "?");
  if (deploy) {
    fprintf(stdout, "deploying (full check)...\n");
    fflush(stdout);
    g_api->start_maintenance(True);
    g_api->join_maintenance_thread();
    fprintf(stdout, "deploy done\n");
  } else {
    g_api->start_maintenance(False);
    g_api->join_maintenance_thread();
  }

  if (sync) {
    if (!g_api->sync_user_data || !g_api->sync_user_data()) {
      g_api->finalize();
      return 1;
    }
    g_api->join_maintenance_thread();
  }
  RimeSessionId session = g_api->create_session();
  if (!session) {
    fprintf(stderr, "create_session failed\n");
    g_api->finalize();
    return 1;
  }
  if (!schema.empty()) {
    std::string schemaUtf8 = toUtf8(schema);
    Bool ok = g_api->select_schema(session, schemaUtf8.c_str());
    fprintf(stdout, "select_schema(%s) -> %d\n", schemaUtf8.c_str(), ok ? 1 : 0);
  }

  if (hasKeys) {
    std::string utf8Keys;
    int size = WideCharToMultiByte(CP_UTF8, 0, keys.data(), static_cast<int>(keys.size()), nullptr, 0, nullptr, nullptr);
    utf8Keys.resize(static_cast<size_t>(size));
    WideCharToMultiByte(CP_UTF8, 0, keys.data(), static_cast<int>(keys.size()), utf8Keys.data(), size, nullptr, nullptr);
    ProcessKeys(session, utf8Keys);
    PrintContext(session, true);
  } else {
    char line[4096];
    while (fgets(line, sizeof(line), stdin)) {
      size_t length = strlen(line);
      while (length && (line[length - 1] == '\n' || line[length - 1] == '\r')) line[--length] = '\0';
      if (strcmp(line, ":quit") == 0) break;
      if (strcmp(line, ":deploy") == 0) {
        g_api->start_maintenance(True);
        g_api->join_maintenance_thread();
        fprintf(stdout, "deploy done\n");
        continue;
      }
      if (strncmp(line, ":schema ", 8) == 0) {
        Bool ok = g_api->select_schema(session, line + 8);
        fprintf(stdout, "select_schema(%s) -> %d\n", line + 8, ok ? 1 : 0);
        continue;
      }
      ProcessKeys(session, line);
      PrintContext(session, true);
    }
  }

  g_api->destroy_session(session);
  g_api->finalize();
  FreeLibrary(module);
  return 0;
}
