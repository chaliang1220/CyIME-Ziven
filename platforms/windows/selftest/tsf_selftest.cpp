// End-to-end TSF self test: opens a Win32 EDIT window, switches the thread to the ZIME TSF profile,
// synthesizes "nihao " with SendInput, then reads the committed text back with WM_GETTEXT.
// Restores the previously active keyboard profile on exit.
//
//   tsf_selftest.exe [--text "你好"] [--keys "nihao "] [--keep]

#include <windows.h>
#include <objbase.h>
#include <msctf.h>
#include <cstdio>
#include <string>

#include "../tsf/globals.h"

namespace {

void Pump(int milliseconds) {
  DWORD end = GetTickCount() + milliseconds;
  MSG msg;
  do {
    while (PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE)) {
      TranslateMessage(&msg);
      DispatchMessageW(&msg);
    }
    Sleep(10);
  } while (GetTickCount() < end);
}

// A background process cannot always claim the foreground; attach to the current
// foreground thread's input queue so SetForegroundWindow/SetFocus take effect reliably.
void ForceForeground(HWND window, HWND edit) {
  HWND fg = GetForegroundWindow();
  DWORD fgThread = fg ? GetWindowThreadProcessId(fg, nullptr) : 0;
  DWORD ourThread = GetCurrentThreadId();
  bool attached = fgThread && fgThread != ourThread && AttachThreadInput(ourThread, fgThread, TRUE);
  ShowWindow(window, SW_SHOWNORMAL);
  SetForegroundWindow(window);
  SetFocus(edit);
  if (attached) AttachThreadInput(ourThread, fgThread, FALSE);
}

std::string ToUtf8(const std::wstring& text) {
  if (text.empty()) return std::string();
  int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  std::string out(static_cast<size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size, nullptr, nullptr);
  return out;
}

void SendVirtualKey(BYTE vk) {
  INPUT inputs[2] = {};
  inputs[0].type = INPUT_KEYBOARD;
  inputs[0].ki.wVk = vk;
  inputs[1].type = INPUT_KEYBOARD;
  inputs[1].ki.wVk = vk;
  inputs[1].ki.dwFlags = KEYEVENTF_KEYUP;
  SendInput(2, inputs, sizeof(INPUT));
  Pump(120);
}

std::wstring ReadEditText(HWND edit) {
  int length = GetWindowTextLengthW(edit);
  std::wstring text(static_cast<size_t>(length) + 1, L'\0');
  int copied = GetWindowTextW(edit, text.data(), length + 1);
  text.resize(copied > 0 ? static_cast<size_t>(copied) : 0);
  return text;
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  SetConsoleOutputCP(CP_UTF8);
  std::wstring keys = L"nihao ";
  std::wstring keep;
  for (int i = 1; i < argc; ++i) {
    std::wstring arg = argv[i];
    if (arg == L"--keys" && i + 1 < argc) keys = argv[++i];
    else if (arg == L"--keep" && i + 1 < argc) keep = argv[++i];
  }

  HRESULT hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
  if (FAILED(hr)) {
    fprintf(stderr, "CoInitializeEx failed: 0x%08X\n", hr);
    return 1;
  }
  ITfThreadMgr* threadMgr = nullptr;
  TfClientId clientId = 0;
  hr = CoCreateInstance(CLSID_TF_ThreadMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfThreadMgr,
                        reinterpret_cast<void**>(&threadMgr));
  if (SUCCEEDED(hr) && threadMgr) {
    hr = threadMgr->Activate(&clientId);
    printf("ITfThreadMgr::Activate -> 0x%08X clientId=%u\n", hr, static_cast<unsigned>(clientId));
  } else {
    printf("CoCreateInstance(TF_ThreadMgr) failed: 0x%08X\n", hr);
  }

  WNDCLASSW wc = {};
  wc.lpfnWndProc = DefWindowProcW;
  wc.hInstance = GetModuleHandleW(nullptr);
  wc.lpszClassName = L"ZimeSelfTestWindow";
  RegisterClassW(&wc);
  HWND window = CreateWindowExW(WS_EX_APPWINDOW, wc.lpszClassName, L"ZIME TSF self test", WS_OVERLAPPEDWINDOW, 120, 120,
                                720, 220, nullptr, nullptr, wc.hInstance, nullptr);
  HWND edit = CreateWindowExW(0, L"EDIT", L"", WS_CHILD | WS_VISIBLE | WS_BORDER | ES_AUTOHSCROLL, 10, 10, 680, 40,
                              window, nullptr, wc.hInstance, nullptr);
  ForceForeground(window, edit);
  Pump(300);

  ITfInputProcessorProfileMgr* manager = nullptr;
  hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfileMgr,
                        reinterpret_cast<void**>(&manager));
  if (FAILED(hr) || !manager) {
    fprintf(stderr, "CoCreateInstance(TF_InputProcessorProfiles) failed: 0x%08X\n", hr);
    return 1;
  }

  TF_INPUTPROCESSORPROFILE previous = {};
  bool hadPrevious = SUCCEEDED(manager->GetActiveProfile(GUID_TFCAT_TIP_KEYBOARD, &previous));
  if (hadPrevious) {
    printf("previous profile: langid=0x%04X clsid={%08X-...} guidProfile={%08X-...}\n", previous.langid,
           (unsigned)previous.clsid.Data1, (unsigned)previous.guidProfile.Data1);
  }

  const DWORD flagSets[] = {
      TF_IPPMF_FORPROCESS | TF_IPPMF_ENABLEPROFILE,
      TF_IPPMF_FORPROCESS,
      TF_IPPMF_FORPROCESS | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE,
      TF_IPPMF_FORPROCESS | TF_IPPMF_ENABLEPROFILE | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE,
  };
  DWORD flagsUsed = 0;
  bool tipLoaded = false;
  for (int attempt = 1; attempt <= 3 && !tipLoaded; ++attempt) {
    ForceForeground(window, edit);
    Pump(200);
    for (DWORD flags : flagSets) {
      hr = manager->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, kZimeLangId, kClsidZimeTextService,
                                    kGuidZimeProfile, nullptr, flags);
      TF_INPUTPROCESSORPROFILE now = {};
      HRESULT hrGet = manager->GetActiveProfile(GUID_TFCAT_TIP_KEYBOARD, &now);
      if (SUCCEEDED(hrGet) && now.clsid == kClsidZimeTextService && now.guidProfile == kGuidZimeProfile) {
        flagsUsed = flags;
        printf("ActivateProfile flags=0x%08lX -> 0x%08X; active clsid={%08X-...} guidProfile={%08X-...}\n",
               flags, hr, (unsigned)now.clsid.Data1, (unsigned)now.guidProfile.Data1);
        break;
      }
    }
    // TSF loads/activates the TIP asynchronously; wait until it is resident in this process.
    for (int i = 0; i < 30 && !GetModuleHandleW(L"zime_tsf.dll"); ++i) Pump(100);
    Pump(300);
    tipLoaded = GetModuleHandleW(L"zime_tsf.dll") != nullptr;
    if (!tipLoaded) printf("attempt %d: TIP not resident yet (fg=%d focus=%d), retrying\n", attempt,
                           GetForegroundWindow() == window ? 1 : 0, GetFocus() == edit ? 1 : 0);
  }
  if (!flagsUsed) printf("ZIME profile did not become active\n");
  printf("diag: zime_tsf.dll loaded=%d fg=%d focus=%d\n", tipLoaded ? 1 : 0,
         GetForegroundWindow() == window ? 1 : 0, GetFocus() == edit ? 1 : 0);

  for (wchar_t ch : keys) {
    BYTE vk = 0;
    if (ch == L' ') vk = VK_SPACE;
    else if (ch >= L'a' && ch <= L'z') vk = static_cast<BYTE>(L'A' + (ch - L'a'));
    else if (ch >= L'0' && ch <= L'9') vk = static_cast<BYTE>(L'0' + (ch - L'0'));
    else if (ch == L'\b') vk = VK_BACK;
    else if (ch == L'\n') vk = VK_RETURN;
    else if (ch == L'\x1b') vk = VK_ESCAPE;
    if (!vk) continue;
    SendVirtualKey(vk);
  }
  Pump(600);

  std::wstring actual = ReadEditText(edit);
  printf("typed keys: \"%ls\"\n", keys.c_str());
  printf("edit text (utf-8): \"%s\"\n", ToUtf8(actual).c_str());
  bool changed = !actual.empty();
  printf("result: %s (non-empty=%d)\n", changed ? "TEXT RECEIVED" : "EMPTY", changed ? 1 : 0);
  if (!keep.empty()) {
    std::wstring expected = keep;
    printf("expected(utf-8): \"%s\" match=%d\n", ToUtf8(expected).c_str(), (actual == expected) ? 1 : 0);
  }

  if (hadPrevious) {
    hr = manager->ActivateProfile(previous.dwProfileType, previous.langid, previous.clsid, previous.guidProfile,
                                  previous.hkl, TF_IPPMF_FORPROCESS | TF_IPPMF_ENABLEPROFILE);
    printf("restore previous profile -> 0x%08X\n", hr);
  } else {
    ActivateKeyboardLayout(GetKeyboardLayout(0), 0);
  }
  Pump(200);
  manager->Release();
  if (threadMgr) {
    threadMgr->Deactivate();
    threadMgr->Release();
  }
  DestroyWindow(window);
  CoUninitialize();
  return changed ? 0 : 2;
}
