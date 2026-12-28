#pragma once

#include <string>
#include <vector>

namespace zime {

// Exact C++ ports of macOS FuzzyPinyinPatcher & CellDictionaryManager, plus one-time
// non-destructive migration from legacy %APPDATA%\ZIME\Rime to %APPDATA%\ZIME.

// Copies userdb / custom_phrase / custom yaml from <userDir>\Rime into <userDir> if absent.
void MigrateLegacyRimeSubdir(const std::wstring& userDir);

// Patches rime_ice.custom.yaml (and double_pinyin*.custom.yaml when fuzzyDoublePinyin=true).
// Returns true if any file on disk changed (caller should trigger Rime redeploy).
bool ApplyFuzzyPinyinPatches(const std::wstring& sharedDir, const std::wstring& userDir,
                             const std::vector<std::string>& fuzzyIds, bool fuzzyDoublePinyin);

// Generates or removes <userDir>\rime_ice.dict.yaml importing enabled built-in/custom cell dicts.
// Returns true if rime_ice.dict.yaml was created, updated, or removed.
bool ApplyCellDictionariesPatch(const std::wstring& sharedDir, const std::wstring& userDir,
                                const std::vector<std::string>& enabledIds);

}  // namespace zime
