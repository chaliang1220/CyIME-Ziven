#include "ipc_protocol.h"

#include <cstring>

namespace zime {

namespace {

class ByteWriter {
 public:
  void WriteU8(uint8_t v) { buf_.push_back(v); }
  void WriteU32(uint32_t v) {
    const uint8_t* p = reinterpret_cast<const uint8_t*>(&v);
    buf_.insert(buf_.end(), p, p + sizeof(v));
  }
  void WriteI32(int32_t v) { WriteU32(static_cast<uint32_t>(v)); }
  void WriteU64(uint64_t v) {
    const uint8_t* p = reinterpret_cast<const uint8_t*>(&v);
    buf_.insert(buf_.end(), p, p + sizeof(v));
  }
  void WriteBool(bool v) { WriteU8(v ? 1 : 0); }
  void WriteWString(const std::wstring& s) {
    std::string utf8 = WideToUtf8(s);
    WriteU32(static_cast<uint32_t>(utf8.size()));
    if (!utf8.empty()) {
      const uint8_t* p = reinterpret_cast<const uint8_t*>(utf8.data());
      buf_.insert(buf_.end(), p, p + utf8.size());
    }
  }
  std::vector<uint8_t> Take() { return std::move(buf_); }

 private:
  std::vector<uint8_t> buf_;
};

class ByteReader {
 public:
  ByteReader(const uint8_t* data, size_t size) : data_(data), size_(size) {}

  bool ReadU8(uint8_t* v) {
    if (pos_ + 1 > size_) return false;
    *v = data_[pos_++];
    return true;
  }
  bool ReadU32(uint32_t* v) {
    if (pos_ + sizeof(uint32_t) > size_) return false;
    std::memcpy(v, data_ + pos_, sizeof(uint32_t));
    pos_ += sizeof(uint32_t);
    return true;
  }
  bool ReadI32(int32_t* v) {
    uint32_t u = 0;
    if (!ReadU32(&u)) return false;
    *v = static_cast<int32_t>(u);
    return true;
  }
  bool ReadU64(uint64_t* v) {
    if (pos_ + sizeof(uint64_t) > size_) return false;
    std::memcpy(v, data_ + pos_, sizeof(uint64_t));
    pos_ += sizeof(uint64_t);
    return true;
  }
  bool ReadBool(bool* v) {
    uint8_t b = 0;
    if (!ReadU8(&b)) return false;
    *v = (b != 0);
    return true;
  }
  bool ReadWString(std::wstring* out) {
    uint32_t len = 0;
    if (!ReadU32(&len)) return false;
    if (len > kMaxIpcPayloadBytes || pos_ + len > size_) return false;
    if (len == 0) {
      out->clear();
      return true;
    }
    std::string utf8(reinterpret_cast<const char*>(data_ + pos_), len);
    pos_ += len;
    *out = Utf8ToWide(utf8);
    return true;
  }

 private:
  const uint8_t* data_;
  size_t size_;
  size_t pos_ = 0;
};

void WriteSnapshot(ByteWriter& w, const RimeSnapshot& s) {
  w.WriteBool(s.composing);
  w.WriteBool(s.asciiMode);
  w.WriteBool(s.traditional);
  w.WriteBool(s.asciiPunct);
  w.WriteBool(s.hasCommit);
  w.WriteBool(s.isLastPage);
  w.WriteI32(s.preeditCursor);
  w.WriteI32(s.pageNo);
  w.WriteI32(s.highlighted);
  w.WriteI32(s.pageSize);
  w.WriteWString(s.schemaId);
  w.WriteWString(s.schemaName);
  w.WriteWString(s.preedit);
  w.WriteWString(s.commit);
  w.WriteU32(static_cast<uint32_t>(s.candidates.size()));
  for (const auto& c : s.candidates) {
    w.WriteWString(c.label);
    w.WriteWString(c.text);
    w.WriteWString(c.comment);
  }
}

bool ReadSnapshot(ByteReader& r, RimeSnapshot* s) {
  if (!r.ReadBool(&s->composing) || !r.ReadBool(&s->asciiMode) || !r.ReadBool(&s->traditional) ||
      !r.ReadBool(&s->asciiPunct) || !r.ReadBool(&s->hasCommit) || !r.ReadBool(&s->isLastPage) ||
      !r.ReadI32(&s->preeditCursor) || !r.ReadI32(&s->pageNo) || !r.ReadI32(&s->highlighted) ||
      !r.ReadI32(&s->pageSize) || !r.ReadWString(&s->schemaId) || !r.ReadWString(&s->schemaName) ||
      !r.ReadWString(&s->preedit) || !r.ReadWString(&s->commit)) {
    return false;
  }
  uint32_t count = 0;
  if (!r.ReadU32(&count) || count > 128) return false;
  s->candidates.clear();
  s->candidates.reserve(count);
  for (uint32_t i = 0; i < count; ++i) {
    CandidateItem item;
    if (!r.ReadWString(&item.label) || !r.ReadWString(&item.text) || !r.ReadWString(&item.comment)) {
      return false;
    }
    s->candidates.push_back(std::move(item));
  }
  return true;
}

void WriteUiConfig(ByteWriter& w, const UiConfig& u) {
  w.WriteU32(u.revision);
  w.WriteBool(u.horizontal);
  w.WriteBool(u.showPreedit);
  w.WriteBool(u.floatingPreedit);
  w.WriteI32(u.commentMode);
  w.WriteI32(u.fontSizePt);
  w.WriteBool(u.shiftToggleAscii);
  w.WriteBool(u.pairedSymbols);
  w.WriteBool(u.chinesePunctuation);
  w.WriteBool(u.traditionalOutput);
  const auto& p = u.palette;
  w.WriteU32(p.canvas);
  w.WriteU32(p.panel);
  w.WriteU32(p.well);
  w.WriteU32(p.border);
  w.WriteU32(p.edge);
  w.WriteU32(p.gold);
  w.WriteU32(p.accent);
  w.WriteU32(p.ink);
  w.WriteU32(p.muted);
  w.WriteU32(p.selection);
  w.WriteU32(p.selectionEnd);
  w.WriteU32(p.selectedInk);
  w.WriteI32(p.cut);
  w.WriteI32(p.spacing);
  w.WriteI32(p.padding);
  w.WriteI32(p.opacity);
  w.WriteI32(p.ornament);
  w.WriteI32(p.shellForm);
  w.WriteU32(static_cast<uint32_t>(p.shellPoints.size()));
  for (int32_t v : p.shellPoints) w.WriteI32(v);
  w.WriteBool(p.hasCustomSkin);
  w.WriteWString(p.skinId);
  w.WriteWString(p.fontName);
}

bool ReadUiConfig(ByteReader& r, UiConfig* u) {
  auto& p = u->palette;
  if (!r.ReadU32(&u->revision) || !r.ReadBool(&u->horizontal) || !r.ReadBool(&u->showPreedit) ||
      !r.ReadBool(&u->floatingPreedit) || !r.ReadI32(&u->commentMode) || !r.ReadI32(&u->fontSizePt) ||
      !r.ReadBool(&u->shiftToggleAscii) || !r.ReadBool(&u->pairedSymbols) || !r.ReadBool(&u->chinesePunctuation) ||
      !r.ReadBool(&u->traditionalOutput) || !r.ReadU32(&p.canvas) || !r.ReadU32(&p.panel) || !r.ReadU32(&p.well) ||
      !r.ReadU32(&p.border) || !r.ReadU32(&p.edge) || !r.ReadU32(&p.gold) || !r.ReadU32(&p.accent) ||
      !r.ReadU32(&p.ink) || !r.ReadU32(&p.muted) || !r.ReadU32(&p.selection) || !r.ReadU32(&p.selectionEnd) ||
      !r.ReadU32(&p.selectedInk) || !r.ReadI32(&p.cut) || !r.ReadI32(&p.spacing) || !r.ReadI32(&p.padding) ||
      !r.ReadI32(&p.opacity) || !r.ReadI32(&p.ornament) || !r.ReadI32(&p.shellForm)) {
    return false;
  }
  uint32_t ptCount = 0;
  if (!r.ReadU32(&ptCount) || ptCount > 64) return false;
  p.shellPoints.resize(ptCount);
  for (uint32_t i = 0; i < ptCount; ++i) {
    if (!r.ReadI32(&p.shellPoints[i])) return false;
  }
  return r.ReadBool(&p.hasCustomSkin) && r.ReadWString(&p.skinId) && r.ReadWString(&p.fontName);
}

bool WriteAll(HANDLE pipe, const uint8_t* data, size_t size) {
  size_t total = 0;
  while (total < size) {
    DWORD written = 0;
    DWORD chunk = static_cast<DWORD>(size - total);
    if (!WriteFile(pipe, data + total, chunk, &written, nullptr) || written == 0) {
      return false;
    }
    total += written;
  }
  return true;
}

bool ReadAll(HANDLE pipe, uint8_t* data, size_t size) {
  size_t total = 0;
  while (total < size) {
    DWORD read = 0;
    DWORD chunk = static_cast<DWORD>(size - total);
    if (!ReadFile(pipe, data + total, chunk, &read, nullptr) || read == 0) {
      return false;
    }
    total += read;
  }
  return true;
}

}  // namespace

std::wstring GetServerPipeName() {
  DWORD sessionId = 0;
  ProcessIdToSessionId(GetCurrentProcessId(), &sessionId);
  return L"\\\\.\\pipe\\zime_ime_server_" + std::to_wstring(sessionId);
}

std::wstring GetServerMutexName() {
  DWORD sessionId = 0;
  ProcessIdToSessionId(GetCurrentProcessId(), &sessionId);
  return L"Local\\ZimeImeServerSingleInstance_" + std::to_wstring(sessionId);
}

std::string WideToUtf8(const std::wstring& text) {
  if (text.empty()) return {};
  int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  if (size <= 0) return {};
  std::string out(static_cast<size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size, nullptr, nullptr);
  return out;
}

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) return {};
  int size = MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  if (size <= 0) return {};
  std::wstring out(static_cast<size_t>(size), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), size);
  return out;
}

std::vector<uint8_t> SerializeRequest(const IpcRequest& req) {
  ByteWriter w;
  w.WriteU32(kIpcMagic);
  w.WriteU32(kIpcVersion);
  w.WriteU32(static_cast<uint32_t>(req.op));
  w.WriteU64(req.sessionId);
  w.WriteI32(req.arg1);
  w.WriteI32(req.arg2);
  w.WriteI32(req.arg3);
  w.WriteWString(req.text);
  w.WriteU64(req.clientHwnd);
  w.WriteI32(req.rectLeft);
  w.WriteI32(req.rectTop);
  w.WriteI32(req.rectRight);
  w.WriteI32(req.rectBottom);
  return w.Take();
}

bool DeserializeRequest(const uint8_t* data, size_t size, IpcRequest* out) {
  ByteReader r(data, size);
  uint32_t magic = 0, version = 0, op = 0;
  if (!r.ReadU32(&magic) || magic != kIpcMagic || !r.ReadU32(&version) || version != kIpcVersion || !r.ReadU32(&op)) {
    return false;
  }
  out->op = static_cast<IpcOp>(op);
  return r.ReadU64(&out->sessionId) && r.ReadI32(&out->arg1) && r.ReadI32(&out->arg2) && r.ReadI32(&out->arg3) &&
         r.ReadWString(&out->text) && r.ReadU64(&out->clientHwnd) && r.ReadI32(&out->rectLeft) &&
         r.ReadI32(&out->rectTop) && r.ReadI32(&out->rectRight) && r.ReadI32(&out->rectBottom);
}

std::vector<uint8_t> SerializeResponse(const IpcResponse& resp) {
  ByteWriter w;
  w.WriteU32(kIpcMagic);
  w.WriteU32(kIpcVersion);
  w.WriteBool(resp.ok);
  w.WriteBool(resp.handled);
  w.WriteU64(resp.sessionId);
  w.WriteU32(resp.serverPid);
  w.WriteU32(resp.configRevision);
  w.WriteWString(resp.error);
  WriteSnapshot(w, resp.snapshot);
  w.WriteBool(resp.hasUiConfig);
  if (resp.hasUiConfig) {
    WriteUiConfig(w, resp.uiConfig);
  }
  return w.Take();
}

bool DeserializeResponse(const uint8_t* data, size_t size, IpcResponse* out) {
  ByteReader r(data, size);
  uint32_t magic = 0, version = 0;
  if (!r.ReadU32(&magic) || magic != kIpcMagic || !r.ReadU32(&version) || version != kIpcVersion) {
    return false;
  }
  if (!r.ReadBool(&out->ok) || !r.ReadBool(&out->handled) || !r.ReadU64(&out->sessionId) ||
      !r.ReadU32(&out->serverPid) || !r.ReadU32(&out->configRevision) || !r.ReadWString(&out->error) ||
      !ReadSnapshot(r, &out->snapshot) || !r.ReadBool(&out->hasUiConfig)) {
    return false;
  }
  if (out->hasUiConfig && !ReadUiConfig(r, &out->uiConfig)) {
    return false;
  }
  return true;
}

bool WritePipeFrame(HANDLE pipe, const std::vector<uint8_t>& payload) {
  if (payload.size() > kMaxIpcPayloadBytes) return false;
  uint32_t len = static_cast<uint32_t>(payload.size());
  if (!WriteAll(pipe, reinterpret_cast<const uint8_t*>(&len), sizeof(len))) return false;
  if (len == 0) return true;
  return WriteAll(pipe, payload.data(), len);
}

bool ReadPipeFrame(HANDLE pipe, std::vector<uint8_t>* payload) {
  uint32_t len = 0;
  if (!ReadAll(pipe, reinterpret_cast<uint8_t*>(&len), sizeof(len))) return false;
  if (len > kMaxIpcPayloadBytes) return false;
  payload->resize(len);
  if (len == 0) return true;
  return ReadAll(pipe, payload->data(), len);
}

}  // namespace zime
