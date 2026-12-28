#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <shlobj.h>
#include <algorithm>
#include <set>
#include <sstream>
#include <unordered_map>

#include "../common/ipc_protocol.h"
#include "rime_patcher.h"

namespace zime {

namespace {

constexpr const char* kStartMarker = "# BEGIN ZIME SPELLING";
constexpr const char* kEndMarker = "# END ZIME SPELLING";
constexpr const char* kAlgebraKey = "speller/algebra";

bool FileExistsW(const std::wstring& path) {
  return GetFileAttributesW(path.c_str()) != INVALID_FILE_ATTRIBUTES;
}

std::string ReadUtf8(const std::wstring& path) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return {};
  LARGE_INTEGER sz = {};
  if (!GetFileSizeEx(f, &sz) || sz.QuadPart <= 0 || sz.QuadPart > 8 * 1024 * 1024) {
    CloseHandle(f);
    return {};
  }
  std::string out(static_cast<size_t>(sz.QuadPart), '\0');
  DWORD r = 0;
  BOOL ok = ReadFile(f, out.data(), static_cast<DWORD>(out.size()), &r, nullptr);
  CloseHandle(f);
  if (!ok) return {};
  out.resize(r);
  return out;
}

bool WriteUtf8Atomic(const std::wstring& path, const std::string& content) {
  std::wstring tmp = path + L".tmp";
  HANDLE f = CreateFileW(tmp.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return false;
  DWORD w = 0;
  BOOL ok = WriteFile(f, content.data(), static_cast<DWORD>(content.size()), &w, nullptr);
  CloseHandle(f);
  if (ok && w == content.size()) {
    return MoveFileExW(tmp.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING) != FALSE;
  }
  DeleteFileW(tmp.c_str());
  return false;
}

void CopyDirIfMissing(const std::wstring& src, const std::wstring& dst) {
  SHCreateDirectoryExW(nullptr, dst.c_str(), nullptr);
  WIN32_FIND_DATAW fd = {};
  HANDLE h = FindFirstFileW((src + L"\\*").c_str(), &fd);
  if (h == INVALID_HANDLE_VALUE) return;
  do {
    std::wstring name = fd.cFileName;
    if (name == L"." || name == L"..") continue;
    std::wstring s = src + L"\\" + name;
    std::wstring d = dst + L"\\" + name;
    if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      CopyDirIfMissing(s, d);
    } else if (!FileExistsW(d)) {
      CopyFileW(s.c_str(), d.c_str(), TRUE);
    }
  } while (FindNextFileW(h, &fd));
  FindClose(h);
}

std::string Trim(const std::string& s) {
  size_t b = s.find_first_not_of(" \t\r\n");
  if (b == std::string::npos) return {};
  size_t e = s.find_last_not_of(" \t\r\n");
  return s.substr(b, e - b + 1);
}

std::vector<std::string> SplitLines(const std::string& s) {
  std::vector<std::string> lines;
  std::istringstream iss(s);
  std::string line;
  while (std::getline(iss, line)) {
    if (!line.empty() && line.back() == '\r') line.pop_back();
    lines.push_back(std::move(line));
  }
  return lines;
}

std::vector<std::string> FuzzyRulesForIds(const std::vector<std::string>& ids) {
  static const std::vector<std::pair<std::string, std::vector<std::string>>> kGroups = {
      {"z_zh", {"fuzz/^zh/z/", "fuzz/^z([^h])/zh$1/"}},
      {"c_ch", {"fuzz/^ch/c/", "fuzz/^c([^h])/ch$1/"}},
      {"s_sh", {"fuzz/^sh/s/", "fuzz/^s([^h])/sh$1/"}},
      {"n_l", {"fuzz/^n/l/", "fuzz/^l/n/"}},
      {"f_h", {"fuzz/^f/h/", "fuzz/^h/f/"}},
      {"r_l", {"fuzz/^r/l/", "fuzz/^l/r/"}},
      {"an_ang", {"fuzz/(^|[^iu])ang$/$1an/", "fuzz/(^|[^iu])an$/$1ang/"}},
      {"en_eng", {"fuzz/eng$/en/", "fuzz/en$/eng/"}},
      {"in_ing", {"fuzz/ing$/in/", "fuzz/in$/ing/"}},
      {"ian_iang", {"fuzz/iang$/ian/", "fuzz/ian$/iang/"}},
      {"uan_uang", {"fuzz/uang$/uan/", "fuzz/uan$/uang/"}},
  };
  std::set<std::string> selected(ids.begin(), ids.end());
  std::vector<std::string> out;
  for (const auto& g : kGroups) {
    if (selected.count(g.first)) {
      out.insert(out.end(), g.second.begin(), g.second.end());
    }
  }
  return out;
}

std::string StripYamlComment(const std::string& raw) {
  std::string out;
  char quote = 0;
  bool escaped = false;
  char prev = ' ';
  for (char ch : raw) {
    if (escaped) {
      out.push_back(ch);
      escaped = false;
      prev = ch;
      continue;
    }
    if (quote == '"' && ch == '\\') {
      out.push_back(ch);
      escaped = true;
      prev = ch;
      continue;
    }
    if (quote) {
      out.push_back(ch);
      if (ch == quote) quote = 0;
      prev = ch;
      continue;
    }
    if (ch == '"' || ch == '\'') {
      quote = ch;
      out.push_back(ch);
      prev = ch;
      continue;
    }
    if (ch == '#' && (prev == ' ' || prev == '\t')) break;
    out.push_back(ch);
    prev = ch;
  }
  return out;
}

std::string UnquoteScalar(const std::string& val) {
  if (val.size() >= 2 && val.front() == '"' && val.back() == '"') {
    std::string inner = val.substr(1, val.size() - 2);
    std::string res;
    for (size_t i = 0; i < inner.size(); ++i) {
      if (inner[i] == '\\' && i + 1 < inner.size()) {
        res.push_back(inner[++i]);
      } else {
        res.push_back(inner[i]);
      }
    }
    return res;
  }
  if (val.size() >= 2 && val.front() == '\'' && val.back() == '\'') {
    std::string inner = val.substr(1, val.size() - 2);
    std::string res;
    for (size_t i = 0; i < inner.size(); ++i) {
      if (inner[i] == '\'' && i + 1 < inner.size() && inner[i + 1] == '\'') {
        res.push_back('\'');
        ++i;
      } else {
        res.push_back(inner[i]);
      }
    }
    return res;
  }
  return val;
}

std::string QuoteYaml(const std::string& val) {
  std::string out = "\"";
  for (char c : val) {
    if (c == '\\' || c == '"') out.push_back('\\');
    out.push_back(c);
  }
  out.push_back('"');
  return out;
}

bool ExtractAlgebraRules(const std::string& schema, std::vector<std::string>* rules) {
  rules->clear();
  auto lines = SplitLines(schema);
  bool inSpeller = false;
  int algebraIndent = -1;
  bool found = false;

  for (const auto& raw : lines) {
    std::string trimmed = Trim(raw);
    if (trimmed.empty() || trimmed[0] == '#') continue;
    int indent = 0;
    while (indent < static_cast<int>(raw.size()) && (raw[indent] == ' ' || raw[indent] == '\t')) ++indent;
    if (!inSpeller) {
      if (indent == 0 && trimmed == "speller:") inSpeller = true;
      continue;
    }
    if (indent == 0) break;
    if (algebraIndent < 0) {
      if (trimmed == "algebra:" || trimmed.rfind("algebra: #", 0) == 0) {
        algebraIndent = indent;
        found = true;
      }
      continue;
    }
    if (indent <= algebraIndent && trimmed.rfind("- ", 0) != 0 && trimmed != "-") {
      break;
    }
    if (trimmed.rfind("- ", 0) == 0) {
      std::string item = Trim(StripYamlComment(trimmed.substr(2)));
      if (!item.empty()) rules->push_back(UnquoteScalar(item));
    }
  }
  return found;
}

std::string StripManagedBlock(const std::string& original, bool* valid) {
  auto lines = SplitLines(original);
  int starts = 0, ends = 0;
  for (const auto& l : lines) {
    std::string t = Trim(l);
    if (t == kStartMarker) ++starts;
    if (t == kEndMarker) ++ends;
  }
  if (starts != ends || starts > 1) {
    *valid = false;
    return original;
  }
  *valid = true;
  std::string out;
  bool skipping = false;
  for (const auto& l : lines) {
    std::string t = Trim(l);
    if (t == kStartMarker) {
      skipping = true;
      continue;
    }
    if (skipping) {
      if (t == kEndMarker) skipping = false;
      continue;
    }
    out += l + "\n";
  }
  return out;
}

bool PatchCustomYaml(const std::wstring& userDir, const std::string& id, const std::vector<std::string>& lines) {
  std::wstring customPath = userDir + L"\\" + Utf8ToWide(id) + L".custom.yaml";
  bool existed = FileExistsW(customPath);
  std::string original = existed ? ReadUtf8(customPath) : "";
  bool valid = true;
  std::string base = StripManagedBlock(original, &valid);
  if (!valid) return false;

  std::vector<std::string> wanted = lines;
  if (!wanted.empty() && base.find(kAlgebraKey) != std::string::npos) {
    // Respect explicit speller/algebra patch outside our managed block.
    wanted.clear();
  }

  std::string updated = base;
  if (!wanted.empty()) {
    std::string block = std::string("  ") + kStartMarker + "\n";
    for (const auto& l : wanted) {
      block += "  " + l + "\n";
    }
    block += std::string("  ") + kEndMarker + "\n";

    auto baseLines = SplitLines(base);
    int patchIdx = -1;
    for (int i = 0; i < static_cast<int>(baseLines.size()); ++i) {
      std::string t = Trim(baseLines[i]);
      if (t == "patch:" || t.rfind("patch: #", 0) == 0) {
        patchIdx = i;
        break;
      }
    }
    if (patchIdx >= 0) {
      updated.clear();
      for (int i = 0; i < static_cast<int>(baseLines.size()); ++i) {
        updated += baseLines[i] + "\n";
        if (i == patchIdx) updated += block;
      }
    } else {
      std::string head = Trim(base);
      if (head.size() >= 3 && head.substr(head.size() - 3) == "...") {
        head = Trim(head.substr(0, head.size() - 3));
      }
      updated = (head.empty() ? "" : head + "\n") + "patch:\n" + block;
    }
  }

  if (updated == original) return false;

  bool meaningful = false;
  for (const auto& l : SplitLines(updated)) {
    std::string t = Trim(l);
    if (!t.empty() && t[0] != '#' && t != "patch:") {
      meaningful = true;
      break;
    }
  }
  if (!meaningful) {
    if (existed) {
      DeleteFileW(customPath.c_str());
      return true;
    }
    return false;
  }
  SHCreateDirectoryExW(nullptr, userDir.c_str(), nullptr);
  return WriteUtf8Atomic(customPath, updated);
}

}  // namespace

void MigrateLegacyRimeSubdir(const std::wstring& userDir) {
  std::wstring legacyDir = userDir + L"\\Rime";
  if (!FileExistsW(legacyDir)) return;
  WIN32_FIND_DATAW fd = {};
  HANDLE h = FindFirstFileW((legacyDir + L"\\*").c_str(), &fd);
  if (h == INVALID_HANDLE_VALUE) return;
  do {
    std::wstring name = fd.cFileName;
    if (name == L"." || name == L".." || name == L"build" || name == L"logs") continue;
    std::wstring src = legacyDir + L"\\" + name;
    std::wstring dst = userDir + L"\\" + name;
    if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      if (name == L"sync" || (name.size() > 7 && name.substr(name.size() - 7) == L".userdb")) {
        if (!FileExistsW(dst)) CopyDirIfMissing(src, dst);
      }
    } else {
      if (!FileExistsW(dst)) CopyFileW(src.c_str(), dst.c_str(), TRUE);
    }
  } while (FindNextFileW(h, &fd));
  FindClose(h);
}

bool ApplyFuzzyPinyinPatches(const std::wstring& sharedDir, const std::wstring& userDir,
                             const std::vector<std::string>& fuzzyIds, bool fuzzyDoublePinyin) {
  auto fuzzy = FuzzyRulesForIds(fuzzyIds);
  std::vector<std::string> targets = {"rime_ice"};

  WIN32_FIND_DATAW fd = {};
  HANDLE h = FindFirstFileW((sharedDir + L"\\double_pinyin*.schema.yaml").c_str(), &fd);
  if (h != INVALID_HANDLE_VALUE) {
    std::vector<std::string> doubles;
    do {
      std::string name = WideToUtf8(fd.cFileName);
      const std::string suffix = ".schema.yaml";
      if (name.size() > suffix.size()) {
        doubles.push_back(name.substr(0, name.size() - suffix.size()));
      }
    } while (FindNextFileW(h, &fd));
    FindClose(h);
    std::sort(doubles.begin(), doubles.end());
    targets.insert(targets.end(), doubles.begin(), doubles.end());
  }

  bool changed = false;
  for (const auto& id : targets) {
    std::wstring schemaPath = sharedDir + L"\\" + Utf8ToWide(id) + L".schema.yaml";
    if (!FileExistsW(schemaPath)) continue;
    bool active = !fuzzy.empty() && (id == "rime_ice" || fuzzyDoublePinyin);
    std::vector<std::string> patchLines;
    if (active) {
      std::string schemaText = ReadUtf8(schemaPath);
      std::vector<std::string> algebra;
      if (!ExtractAlgebraRules(schemaText, &algebra)) continue;
      std::vector<std::string> combined;
      for (const auto& r : algebra) {
        if (r.rfind("xform/", 0) == 0 || r.rfind("xlit/", 0) == 0) break;
        if (r.rfind("erase/", 0) == 0) combined.push_back(r);
      }
      combined.insert(combined.end(), fuzzy.begin(), fuzzy.end());
      combined.insert(combined.end(), algebra.begin(), algebra.end());
      patchLines.push_back(std::string("\"") + kAlgebraKey + "\":");
      for (const auto& r : combined) {
        patchLines.push_back("  - " + QuoteYaml(r));
      }
    }
    if (PatchCustomYaml(userDir, id, patchLines)) {
      changed = true;
    }
  }
  return changed;
}

bool ApplyCellDictionariesPatch(const std::wstring& sharedDir, const std::wstring& userDir,
                                const std::vector<std::string>& enabledIds) {
  std::wstring overridePath = userDir + L"\\rime_ice.dict.yaml";
  std::vector<std::string> validIds;
  std::set<std::string> seen;
  for (const auto& id : enabledIds) {
    if (id.empty() || !seen.insert(id).second) continue;
    std::wstring fname = Utf8ToWide(id) + L".dict.yaml";
    if (FileExistsW(sharedDir + L"\\" + fname) || FileExistsW(userDir + L"\\" + fname)) {
      validIds.push_back(id);
    }
  }

  if (validIds.empty()) {
    if (FileExistsW(overridePath)) {
      DeleteFileW(overridePath.c_str());
      return true;
    }
    return false;
  }

  std::string yaml =
      "# Rime dictionary (managed by ZIME)\n"
      "# encoding: utf-8\n"
      "---\n"
      "name: rime_ice\n"
      "version: \"zime-cells\"\n"
      "import_tables:\n"
      "  - cn_dicts/8105\n"
      "  - cn_dicts/base\n"
      "  - cn_dicts/ext\n"
      "  - cn_dicts/tencent\n"
      "  - cn_dicts/others\n";
  for (const auto& id : validIds) {
    yaml += "  - " + id + "\n";
  }
  yaml += "...\n";

  std::string existing = ReadUtf8(overridePath);
  if (existing == yaml) return false;
  SHCreateDirectoryExW(nullptr, userDir.c_str(), nullptr);
  return WriteUtf8Atomic(overridePath, yaml);
}

}  // namespace zime
