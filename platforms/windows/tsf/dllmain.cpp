#include <windows.h>
#include <objbase.h>
#include <msctf.h>
#include <string>

#include "globals.h"
#include "text_service.h"

namespace {

class ClassFactory : public IClassFactory {
 public:
  STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
    if (!ppv) return E_POINTER;
    if (riid == IID_IUnknown || riid == IID_IClassFactory) {
      *ppv = static_cast<IClassFactory*>(this);
      AddRef();
      return S_OK;
    }
    *ppv = nullptr;
    return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&_refCount); }
  STDMETHODIMP_(ULONG) Release() override {
    LONG count = InterlockedDecrement(&_refCount);
    if (count == 0) delete this;
    return count;
  }
  STDMETHODIMP CreateInstance(IUnknown* outer, REFIID riid, void** ppv) override {
    if (ppv) *ppv = nullptr;
    if (outer) return CLASS_E_NOAGGREGATION;
    auto* service = new CTextService();
    HRESULT hr = service->QueryInterface(riid, ppv);
    service->Release();
    return hr;
  }
  STDMETHODIMP LockServer(BOOL lock) override {
    if (lock) {
      InterlockedIncrement(&g_dllRefCount);
    } else {
      InterlockedDecrement(&g_dllRefCount);
    }
    return S_OK;
  }

 private:
  LONG _refCount = 1;
};

std::wstring ClsidKeyPath() {
  wchar_t guid[64] = {};
  StringFromGUID2(kClsidZimeTextService, guid, 64);
  return std::wstring(L"SOFTWARE\\Classes\\CLSID\\") + guid;
}

HRESULT SetRegString(HKEY key, const wchar_t* name, const wchar_t* value) {
  LONG rc = RegSetValueExW(key, name, 0, REG_SZ, reinterpret_cast<const BYTE*>(value),
                           static_cast<DWORD>((wcslen(value) + 1) * sizeof(wchar_t)));
  return HRESULT_FROM_WIN32(rc);
}

}  // namespace

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID) {
  if (reason == DLL_PROCESS_ATTACH) {
    g_hInstance = module;
    DisableThreadLibraryCalls(module);
  }
  return TRUE;
}

STDAPI DllGetClassObject(REFCLSID rclsid, REFIID riid, LPVOID* ppv) {
  if (!ppv) return E_POINTER;
  *ppv = nullptr;
  if (rclsid != kClsidZimeTextService) return CLASS_E_CLASSNOTAVAILABLE;
  auto* factory = new ClassFactory();
  HRESULT hr = factory->QueryInterface(riid, ppv);
  factory->Release();
  return hr;
}

STDAPI DllCanUnloadNow() {
  return g_dllRefCount == 0 ? S_OK : S_FALSE;
}

HRESULT RegisterComServer(const wchar_t* dllPath) {
  std::wstring clsidPath = ClsidKeyPath();
  HKEY clsidKey = nullptr;
  LONG rc = RegCreateKeyExW(HKEY_LOCAL_MACHINE, clsidPath.c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &clsidKey,
                            nullptr);
  if (rc != ERROR_SUCCESS) return HRESULT_FROM_WIN32(rc);
  HRESULT hr = SetRegString(clsidKey, nullptr, kZimeDescription);
  HKEY inprocKey = nullptr;
  if (SUCCEEDED(hr)) {
    rc = RegCreateKeyExW(clsidKey, L"InprocServer32", 0, nullptr, 0, KEY_WRITE, nullptr, &inprocKey, nullptr);
    if (rc != ERROR_SUCCESS) hr = HRESULT_FROM_WIN32(rc);
  }
  RegCloseKey(clsidKey);
  if (SUCCEEDED(hr)) {
    hr = SetRegString(inprocKey, nullptr, dllPath);
    if (SUCCEEDED(hr)) hr = SetRegString(inprocKey, L"ThreadingModel", L"Apartment");
    RegCloseKey(inprocKey);
  }
  return hr;
}

HRESULT UnregisterComServer() {
  std::wstring clsidPath = ClsidKeyPath();
  LONG rc = RegDeleteTreeW(HKEY_LOCAL_MACHINE, clsidPath.c_str());
  if (rc == ERROR_FILE_NOT_FOUND) return S_OK;
  return rc == ERROR_SUCCESS ? S_OK : HRESULT_FROM_WIN32(rc);
}

STDAPI DllRegisterServer() {
  wchar_t path[MAX_PATH] = {};
  if (!GetModuleFileNameW(g_hInstance, path, MAX_PATH)) return HRESULT_FROM_WIN32(GetLastError());
  return RegisterComServer(path);
}

STDAPI DllUnregisterServer() {
  return UnregisterComServer();
}
