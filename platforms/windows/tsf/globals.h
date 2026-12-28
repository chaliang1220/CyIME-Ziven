#pragma once
#include <windows.h>
#include <msctf.h>

// TSF text service CLSID: {2F6A8D1E-9C4B-4E7A-B5D3-1A8C6E2F9B40}
// {2f6a8d1e-9c4b-4e7a-b5d3-1a8c6e2f9b40}
inline constexpr GUID kClsidZimeTextService = {
    0x2f6a8d1e, 0x9c4b, 0x4e7a, {0xb5, 0xd3, 0x1a, 0x8c, 0x6e, 0x2f, 0x9b, 0x40}};

// Language profile GUID (zh-CN): {B7E3C5A2-6D1F-4A8C-9E2B-4C7F1D9A6E53}
inline constexpr GUID kGuidZimeProfile = {
    0xb7e3c5a2, 0x6d1f, 0x4a8c, {0x9e, 0x2b, 0x4c, 0x7f, 0x1d, 0x9a, 0x6e, 0x53}};

inline constexpr LANGID kZimeLangId = 0x0804;  // zh-CN
inline constexpr wchar_t kZimeDescription[] = L"\u5b57\u7b26 ZIME \u8f93\u5165\u6cd5";  // 字符 ZIME 输入法
inline constexpr wchar_t kZimeProfileName[] = L"ZIME";                                  // display name in language bar

extern HINSTANCE g_hInstance;
extern LONG g_dllRefCount;

// Appends a line to %TEMP%\zime_winime.log (prototype diagnostics).
void ZimeLog(const wchar_t* format, ...);

// Installs/uninstalls this DLL's COM class registration under HKLM (needs administrator).
HRESULT RegisterComServer(const wchar_t* dllPath);
HRESULT UnregisterComServer();
