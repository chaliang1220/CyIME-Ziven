#pragma once

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif

#include <windows.h>
#include <cstdint>
#include <string>
#include <vector>

namespace zime {

constexpr uint32_t kIpcMagic = 0x5A494D45;  // 'ZIME'
constexpr uint32_t kIpcVersion = 3;
constexpr uint32_t kMaxIpcPayloadBytes = 1024 * 1024;  // 1 MiB safety cap

// Registered window message posted from zime_server.exe to a TSF client's HWND_MESSAGE
// when the user interacts with the server-rendered CandidateWindow.
constexpr wchar_t kClientActionMessageName[] = L"ZimeServerClientActionMsg";
constexpr WPARAM kClientActionSelectCandidate = 1;  // lParam = indexOnPage
constexpr WPARAM kClientActionChangePage = 2;       // lParam = backward ? 1 : 0
constexpr WPARAM kClientActionDeleteCandidate = 3;  // lParam = indexOnPage

enum class IpcOp : uint32_t {
  kPing = 1,
  kCreateSession = 2,
  kDestroySession = 3,
  kProcessKey = 4,
  kSelectCandidate = 5,
  kChangePage = 6,
  kClearComposition = 7,
  kFocusIn = 8,
  kGetSnapshot = 9,
  kSetAsciiMode = 10,
  kDeploy = 11,
  kSyncUserData = 12,
  kReloadConfig = 13,
  kGetUiConfig = 14,
  kShutdown = 15,
  kDeleteCandidate = 16,
  kToggleOption = 17,  // text="traditionalize"|"ascii_punct"
  kUpdateUi = 18,      // rect=caretRect, clientHwnd=HWND_MESSAGE -> server updates/hides CandidateWindow
  kHideUi = 19,        // server hides CandidateWindow
  kShowToast = 20,     // rect=caretRect, text=badge -> server shows ModeToast
  kOpenHub = 21,       // server opens/activates ZIME Hub (works even from AppContainer apps!)
  kShowContextMenu = 22,  // arg1=x, arg2=y -> server shows full ZIME context menu at (x,y)
};

struct CandidateItem {
  std::wstring label;
  std::wstring text;
  std::wstring comment;
};

struct RimeSnapshot {
  bool composing = false;
  bool asciiMode = false;
  bool traditional = false;
  bool asciiPunct = false;
  bool hasCommit = false;
  bool isLastPage = true;
  int32_t preeditCursor = 0;
  int32_t pageNo = 0;
  int32_t highlighted = 0;
  int32_t pageSize = 5;
  std::wstring schemaId;
  std::wstring schemaName;
  std::wstring preedit;
  std::wstring commit;
  std::vector<CandidateItem> candidates;
};

struct SkinPalette {
  // Default Rheinmetall Dark Gunmetal theme
  uint32_t canvas = RGB(17, 19, 21);          // #111315
  uint32_t panel = RGB(26, 29, 33);           // #1A1D21
  uint32_t well = RGB(20, 23, 27);            // #14171B
  uint32_t border = RGB(52, 58, 66);          // #343A42
  uint32_t edge = RGB(82, 92, 106);           // #525C6A
  uint32_t gold = RGB(229, 169, 60);          // #E5A93C
  uint32_t accent = RGB(217, 119, 6);         // #D97706
  uint32_t ink = RGB(241, 245, 249);          // #F1F5F9
  uint32_t muted = RGB(148, 163, 184);        // #94A3B8
  uint32_t selection = RGB(42, 52, 65);       // #2A3441
  uint32_t selectionEnd = RGB(56, 68, 84);    // #384454
  uint32_t selectedInk = RGB(255, 255, 255);  // #FFFFFF
  int32_t cut = 6;
  int32_t spacing = 6;
  int32_t padding = 10;
  int32_t opacity = 96;
  int32_t ornament = 0;   // 0=plain, 1=gothic, 2=pixel
  int32_t shellForm = 0;  // 0=chamfer, 1=rounded, 2=hexagon, 3=inferno, 4=polygon
  std::vector<int32_t> shellPoints;
  bool hasCustomSkin = false;
  std::wstring skinId;
  std::wstring fontName = L"Microsoft YaHei UI";
};

struct UiConfig {
  uint32_t revision = 1;
  bool horizontal = true;
  bool showPreedit = true;
  bool floatingPreedit = false;
  int32_t commentMode = 0;
  int32_t fontSizePt = 15;
  bool shiftToggleAscii = true;
  bool pairedSymbols = true;
  bool chinesePunctuation = true;
  bool traditionalOutput = false;
  SkinPalette palette;
};

struct IpcRequest {
  IpcOp op = IpcOp::kPing;
  uint64_t sessionId = 0;
  int32_t arg1 = 0;
  int32_t arg2 = 0;
  int32_t arg3 = 0;
  std::wstring text;
  uint64_t clientHwnd = 0;
  int32_t rectLeft = 0;
  int32_t rectTop = 0;
  int32_t rectRight = 0;
  int32_t rectBottom = 0;
};

struct IpcResponse {
  bool ok = false;
  bool handled = false;
  uint64_t sessionId = 0;
  uint32_t serverPid = 0;
  uint32_t configRevision = 0;
  std::wstring error;
  RimeSnapshot snapshot;
  UiConfig uiConfig;
  bool hasUiConfig = false;
};

std::wstring GetServerPipeName();
std::wstring GetServerMutexName();

std::string WideToUtf8(const std::wstring& text);
std::wstring Utf8ToWide(const std::string& text);

std::vector<uint8_t> SerializeRequest(const IpcRequest& req);
bool DeserializeRequest(const uint8_t* data, size_t size, IpcRequest* out);

std::vector<uint8_t> SerializeResponse(const IpcResponse& resp);
bool DeserializeResponse(const uint8_t* data, size_t size, IpcResponse* out);

bool WritePipeFrame(HANDLE pipe, const std::vector<uint8_t>& payload);
bool ReadPipeFrame(HANDLE pipe, std::vector<uint8_t>* payload);

}  // namespace zime
