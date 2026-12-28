#include <windows.h>
#include <shlobj.h>
#include <cstdarg>
#include <cstdio>
#include <string>

#include "globals.h"

HINSTANCE g_hInstance = nullptr;
LONG g_dllRefCount = 0;

void ZimeLog(const wchar_t* format, ...) {
  wchar_t message[2048];
  va_list args;
  va_start(args, format);
  _vsnwprintf_s(message, _countof(message), _TRUNCATE, format, args);
  va_end(args);
  OutputDebugStringW(message);
  OutputDebugStringW(L"\n");

  wchar_t tempDir[MAX_PATH];
  DWORD length = GetTempPathW(MAX_PATH, tempDir);
  if (length == 0 || length >= MAX_PATH) return;
  std::wstring path = std::wstring(tempDir) + L"zime_winime.log";
  HANDLE file = CreateFileW(path.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                            nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    // TEMP may be a non-Windows path when the process was launched from a POSIX shell.
    wchar_t appData[MAX_PATH];
    if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, appData))) return;
    path = std::wstring(appData) + L"\\Temp\\zime_winime.log";
    file = CreateFileW(path.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                       nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return;
  }
  SYSTEMTIME now;
  GetLocalTime(&now);
  wchar_t line[2200];
  int count = _snwprintf_s(line, _countof(line), _TRUNCATE, L"[%02d:%02d:%02d.%03d] %s\r\n", now.wHour, now.wMinute,
                           now.wSecond, now.wMilliseconds, message);
  if (count > 0) {
    char utf8[4400];
    int bytes = WideCharToMultiByte(CP_UTF8, 0, line, count, utf8, sizeof(utf8), nullptr, nullptr);
    if (bytes > 0) {
      DWORD written = 0;
      WriteFile(file, utf8, static_cast<DWORD>(bytes), &written, nullptr);
    }
  }
  CloseHandle(file);
}
