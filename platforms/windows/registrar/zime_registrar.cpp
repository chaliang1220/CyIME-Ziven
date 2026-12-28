// Registers/unregisters the ZIME TSF text service (COM class + TSF language profile).
// Must run elevated (writes HKLM). Usage:
//   zime_registrar.exe install [--dll <zime_tsf.dll>]
//   zime_registrar.exe uninstall [--dll <zime_tsf.dll>]
//   zime_registrar.exe activate
//   zime_registrar.exe status

#include <windows.h>
#include <objbase.h>
#include <msctf.h>
#include <cstdio>
#include <string>

#include "../tsf/globals.h"

namespace {

std::wstring ExeDirectory() {
  wchar_t path[MAX_PATH] = {};
  GetModuleFileNameW(nullptr, path, MAX_PATH);
  std::wstring result = path;
  size_t slash = result.find_last_of(L"\\/");
  return slash == std::wstring::npos ? L"." : result.substr(0, slash);
}

bool IsElevated() {
  HANDLE token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) return false;
  TOKEN_ELEVATION elevation = {};
  DWORD size = 0;
  bool elevated = false;
  if (GetTokenInformation(token, TokenElevation, &elevation, sizeof(elevation), &size)) {
    elevated = elevation.TokenIsElevated != 0;
  }
  CloseHandle(token);
  return elevated;
}

ITfInputProcessorProfileMgr* CreateProfileManager() {
  ITfInputProcessorProfileMgr* manager = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
                                IID_ITfInputProcessorProfileMgr, reinterpret_cast<void**>(&manager));
  if (FAILED(hr)) {
    fprintf(stderr, "CoCreateInstance(TF_InputProcessorProfiles) failed: 0x%08X\n", hr);
    return nullptr;
  }
  return manager;
}

HRESULT RegisterComServerForUser(const std::wstring& dllPath) {
  wchar_t guid[64] = {};
  StringFromGUID2(kClsidZimeTextService, guid, 64);
  std::wstring path = std::wstring(L"Software\\Classes\\CLSID\\") + guid;
  HKEY key = nullptr;
  LONG rc = RegCreateKeyExW(HKEY_CURRENT_USER, path.c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &key, nullptr);
  if (rc != ERROR_SUCCESS) return HRESULT_FROM_WIN32(rc);
  RegSetValueExW(key, nullptr, 0, REG_SZ, reinterpret_cast<const BYTE*>(kZimeDescription),
                 static_cast<DWORD>((wcslen(kZimeDescription) + 1) * sizeof(wchar_t)));
  HKEY inproc = nullptr;
  rc = RegCreateKeyExW(key, L"InprocServer32", 0, nullptr, 0, KEY_WRITE, nullptr, &inproc, nullptr);
  RegCloseKey(key);
  if (rc != ERROR_SUCCESS) return HRESULT_FROM_WIN32(rc);
  RegSetValueExW(inproc, nullptr, 0, REG_SZ, reinterpret_cast<const BYTE*>(dllPath.c_str()),
                 static_cast<DWORD>((dllPath.size() + 1) * sizeof(wchar_t)));
  const wchar_t* threading = L"Apartment";
  RegSetValueExW(inproc, L"ThreadingModel", 0, REG_SZ, reinterpret_cast<const BYTE*>(threading),
                 static_cast<DWORD>((wcslen(threading) + 1) * sizeof(wchar_t)));
  RegCloseKey(inproc);
  return S_OK;
}

HRESULT UnregisterComServerForUser() {
  wchar_t guid[64] = {};
  StringFromGUID2(kClsidZimeTextService, guid, 64);
  std::wstring path = std::wstring(L"Software\\Classes\\CLSID\\") + guid;
  LONG rc = RegDeleteTreeW(HKEY_CURRENT_USER, path.c_str());
  if (rc == ERROR_FILE_NOT_FOUND) return S_OK;
  return rc == ERROR_SUCCESS ? S_OK : HRESULT_FROM_WIN32(rc);
}

HRESULT SetTipCategories(bool registerIt) {
  ITfCategoryMgr* category = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_TF_CategoryMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfCategoryMgr,
                                reinterpret_cast<void**>(&category));
  if (FAILED(hr) || !category) return FAILED(hr) ? hr : E_FAIL;
  // Full Weasel + Microsoft Pinyin parity categories so Windows 11 InputSwitcher (Win+Space)
  // and TrayInputIndicator enumerate ZIME identically to native IMEs.
  const GUID* cats[] = {
      &GUID_TFCAT_CATEGORY_OF_TIP,
      &GUID_TFCAT_TIP_KEYBOARD,
      &GUID_TFCAT_TIPCAP_IMMERSIVESUPPORT,
      &GUID_TFCAT_TIPCAP_SYSTRAYSUPPORT,
      &GUID_TFCAT_TIPCAP_UIELEMENTENABLED,
      &GUID_TFCAT_TIPCAP_INPUTMODECOMPARTMENT,
      &GUID_TFCAT_TIPCAP_SECUREMODE,
      &GUID_TFCAT_TIPCAP_COMLESS,
      &GUID_TFCAT_TIPCAP_WOW16,
      &GUID_TFCAT_DISPLAYATTRIBUTEPROVIDER,
      &GUID_TFCAT_DISPLAYATTRIBUTEPROPERTY,
  };
  HRESULT overall = S_OK;
  for (const GUID* cat : cats) {
    HRESULT h = registerIt ? category->RegisterCategory(kClsidZimeTextService, *cat, kClsidZimeTextService)
                           : category->UnregisterCategory(kClsidZimeTextService, *cat, kClsidZimeTextService);
    if (FAILED(h)) overall = h;
  }
  category->Release();
  return overall;
}

HRESULT SetUserEnabled(BOOL enable) {
  ITfInputProcessorProfiles* profiles = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
                                IID_ITfInputProcessorProfiles, reinterpret_cast<void**>(&profiles));
  if (FAILED(hr) || !profiles) return FAILED(hr) ? hr : E_FAIL;
  hr = profiles->EnableLanguageProfile(kClsidZimeTextService, kZimeLangId, kGuidZimeProfile, enable);
  if (enable) {
    profiles->EnableLanguageProfileByDefault(kClsidZimeTextService, kZimeLangId, kGuidZimeProfile, enable);
  }
  profiles->Release();
  return hr;
}

HRESULT RemoveUserProfile() {
  ITfInputProcessorProfiles* profiles = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
                                IID_ITfInputProcessorProfiles, reinterpret_cast<void**>(&profiles));
  if (FAILED(hr) || !profiles) return FAILED(hr) ? hr : E_FAIL;
  hr = profiles->RemoveLanguageProfile(kClsidZimeTextService, kZimeLangId, kGuidZimeProfile);
  profiles->Release();
  return hr;
}

int Install(const std::wstring& dllPath) {
  bool elevated = IsElevated();
  if (!elevated) {
    fprintf(stderr, "warning: not running elevated; using HKCU COM registration and trying profile registration\n");
  }
  HMODULE dll = LoadLibraryW(dllPath.c_str());
  if (!dll) {
    fprintf(stderr, "LoadLibrary(%ls) failed: %lu\n", dllPath.c_str(), GetLastError());
    return 1;
  }
  auto registerServer = reinterpret_cast<HRESULT(STDAPICALLTYPE*)()>(GetProcAddress(dll, "DllRegisterServer"));
  if (!registerServer) {
    fprintf(stderr, "zime_tsf.dll has no DllRegisterServer\n");
    return 1;
  }
  HRESULT hr = registerServer();
  printf("DllRegisterServer (HKLM) -> 0x%08X\n", hr);
  if (FAILED(hr)) {
    if (elevated) return 1;
    hr = RegisterComServerForUser(dllPath);
    printf("RegisterComServerForUser (HKCU) -> 0x%08X\n", hr);
    if (FAILED(hr)) return 1;
  } else {
    // A per-user HKCU COM override shadows HKLM, so clear any stale one for the machine path to win.
    HRESULT cleared = UnregisterComServerForUser();
    printf("Clear HKCU COM override -> 0x%08X\n", cleared);
  }

  ITfInputProcessorProfileMgr* manager = CreateProfileManager();
  if (!manager) return 1;
  // Register with embedded icon resource (IconIndex=0 inside zime_tsf.dll) for Windows 11 InputSwitcher.
  hr = manager->RegisterProfile(kClsidZimeTextService, kZimeLangId, kGuidZimeProfile, kZimeProfileName,
                                static_cast<ULONG>(wcslen(kZimeProfileName)), dllPath.c_str(),
                                static_cast<ULONG>(dllPath.size()), 0, nullptr, 0, TRUE,
                                TF_RIP_FLAG_FREEUNUSEDLIBRARIES);
  manager->Release();
  printf("RegisterProfile (with icon) -> 0x%08X\n", hr);
  if (FAILED(hr)) return 1;
  hr = SetTipCategories(true);
  printf("RegisterCategory(TIP_KEYBOARD + TIPCAP + DISPLAYATTR) -> 0x%08X\n", hr);
  hr = SetUserEnabled(TRUE);
  printf("EnableLanguageProfile(user) -> 0x%08X\n", hr);
  printf("ZIME TSF profile registered (zh-CN). Switch with Win+Space or Ctrl+Shift.\n");
  return 0;
}

int Uninstall(const std::wstring& dllPath) {
  HRESULT removed = RemoveUserProfile();
  printf("RemoveLanguageProfile(user) -> 0x%08X\n", removed);
  HRESULT uncategorized = SetTipCategories(false);
  printf("UnregisterCategory(TIP_KEYBOARD + TIPCAP) -> 0x%08X\n", uncategorized);
  ITfInputProcessorProfileMgr* manager = CreateProfileManager();
  if (manager) {
    HRESULT hr = manager->UnregisterProfile(kClsidZimeTextService, kZimeLangId, kGuidZimeProfile, 0);
    printf("UnregisterProfile -> 0x%08X\n", hr);
    manager->Release();
  }
  HMODULE dll = LoadLibraryW(dllPath.c_str());
  if (dll) {
    auto unregisterServer = reinterpret_cast<HRESULT(STDAPICALLTYPE*)()>(GetProcAddress(dll, "DllUnregisterServer"));
    if (unregisterServer) {
      HRESULT hr = unregisterServer();
      printf("DllUnregisterServer -> 0x%08X\n", hr);
    }
  } else {
    fprintf(stderr, "warning: LoadLibrary(%ls) failed: %lu\n", dllPath.c_str(), GetLastError());
  }
  HRESULT userCom = UnregisterComServerForUser();
  printf("UnregisterComServerForUser (HKCU) -> 0x%08X\n", userCom);
  wchar_t guid[64] = {};
  StringFromGUID2(kClsidZimeTextService, guid, 64);
  std::wstring tipKey = std::wstring(L"SOFTWARE\\Microsoft\\CTF\\TIP\\") + guid;
  LONG tipRc = RegDeleteTreeW(HKEY_LOCAL_MACHINE, tipKey.c_str());
  printf("Delete CTF TIP key -> %ld\n", tipRc);
  return 0;
}

int Activate() {
  ITfInputProcessorProfileMgr* manager = CreateProfileManager();
  if (!manager) return 1;
  HRESULT hr = manager->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, kZimeLangId, kClsidZimeTextService,
                                        kGuidZimeProfile, nullptr, TF_IPPMF_FORPROCESS | TF_IPPMF_ENABLEPROFILE);
  manager->Release();
  printf("ActivateProfile -> 0x%08X\n", hr);
  return SUCCEEDED(hr) ? 0 : 1;
}

int Status() {
  ITfInputProcessorProfileMgr* manager = CreateProfileManager();
  if (!manager) return 1;
  TF_INPUTPROCESSORPROFILE profile = {};
  HRESULT hr = manager->GetProfile(TF_PROFILETYPE_INPUTPROCESSOR, kZimeLangId, kClsidZimeTextService,
                                   kGuidZimeProfile, nullptr, &profile);
  printf("GetProfile -> 0x%08X\n", hr);
  if (SUCCEEDED(hr)) {
    printf("  type=%lu langid=0x%04X clsid={%08X-...} substitute=%p hkl=%p flags=0x%lX\n", profile.dwProfileType,
           profile.langid, (unsigned)profile.clsid.Data1, profile.hklSubstitute, profile.hkl, profile.dwFlags);
  }
  manager->Release();
  return SUCCEEDED(hr) ? 0 : 1;
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  SetConsoleOutputCP(CP_UTF8);
  if (argc < 2) {
    fprintf(stderr, "usage: zime_registrar.exe <install|uninstall|activate|status|enable|disable> [--dll <path>]\n");
    return 2;
  }
  std::wstring command = argv[1];
  std::wstring dllPath = ExeDirectory() + L"\\zime_tsf.dll";
  for (int i = 2; i < argc; ++i) {
    std::wstring arg = argv[i];
    if (arg == L"--dll" && i + 1 < argc) dllPath = argv[++i];
  }
  if (command != L"install" && command != L"uninstall" && command != L"activate" && command != L"status" &&
      command != L"enable" && command != L"disable" && command != L"category") {
    fprintf(stderr, "unknown command: %ls\n", command.c_str());
    return 2;
  }
  HRESULT init = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  int result = 0;
  if (command == L"install") result = Install(dllPath);
  else if (command == L"uninstall") result = Uninstall(dllPath);
  else if (command == L"activate") result = Activate();
  else if (command == L"enable") {
    HRESULT hr = SetUserEnabled(TRUE);
    printf("EnableLanguageProfile(user) -> 0x%08X\n", hr);
    result = SUCCEEDED(hr) ? 0 : 1;
  } else if (command == L"category") {
    HRESULT hr = SetTipCategories(true);
    printf("RegisterCategory(TIP_KEYBOARD + TIPCAP) -> 0x%08X\n", hr);
    result = SUCCEEDED(hr) ? 0 : 1;
  } else if (command == L"disable") {
    HRESULT hr = SetUserEnabled(FALSE);
    printf("EnableLanguageProfile(user, false) -> 0x%08X\n", hr);
    result = SUCCEEDED(hr) ? 0 : 1;
  } else result = Status();
  if (SUCCEEDED(init)) CoUninitialize();
  return result;
}
