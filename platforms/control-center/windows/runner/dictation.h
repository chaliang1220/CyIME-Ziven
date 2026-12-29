#pragma once
#include <windows.h>
#include <mmsystem.h>
#include <array>
#include <vector>
#pragma comment(lib, "winmm.lib")

// All calls run on the platform thread. WinMM owns queued buffers until DONE.
class Dictation {
 public:
  HWND target = nullptr;
  ~Dictation() { Close(); }

  bool Start() {
    Close();
    WAVEFORMATEX fmt = {WAVE_FORMAT_PCM, 1, 16000, 32000, 2, 16, 0};
    if (waveInOpen(&mic_, WAVE_MAPPER, &fmt, 0, 0, CALLBACK_NULL)) return false;
    next_ = 0;
    for (auto& b : buffers_) {
      b.header = {};
      b.header.lpData = b.data;
      b.header.dwBufferLength = sizeof(b.data);
      if (waveInPrepareHeader(mic_, &b.header, sizeof(WAVEHDR)) ||
          waveInAddBuffer(mic_, &b.header, sizeof(WAVEHDR))) {
        Close();
        return false;
      }
    }
    if (!waveInStart(mic_)) return true;
    Close();
    return false;
  }

  bool Read(bool stop, std::vector<uint8_t>& out) {
    if (!mic_) return false;
    if (stop) waveInReset(mic_);
    for (size_t i = 0; i < buffers_.size(); ++i) {
      auto& h = buffers_[next_].header;
      if (!(h.dwFlags & WHDR_DONE)) break;
      out.insert(out.end(), h.lpData, h.lpData + h.dwBytesRecorded);
      next_ = (next_ + 1) % buffers_.size();
      if (!stop && waveInAddBuffer(mic_, &h, sizeof(h))) {
        Close();
        return false;
      }
    }
    if (stop) Close();
    return true;
  }

  void Close() {
    if (!mic_) return;
    waveInReset(mic_);
    for (auto& b : buffers_) {
      if (b.header.dwFlags & WHDR_PREPARED)
        waveInUnprepareHeader(mic_, &b.header, sizeof(WAVEHDR));
    }
    waveInClose(mic_);
    mic_ = nullptr;
  }

  bool Insert(const std::string& text) {
    if (!target || !IsWindow(target) || !SetForegroundWindow(target)) return false;
    int n = MultiByteToWideChar(CP_UTF8, 0, text.c_str(), -1, nullptr, 0);
    if (n < 2) return false;
    std::vector<wchar_t> wide(n);
    MultiByteToWideChar(CP_UTF8, 0, text.c_str(), -1, wide.data(), n);
    std::vector<INPUT> keys;
    for (auto c : wide) {
      if (!c) break;
      INPUT key = {};
      key.type = INPUT_KEYBOARD;
      key.ki.wScan = c;
      key.ki.dwFlags = KEYEVENTF_UNICODE;
      keys.push_back(key);
      key.ki.dwFlags |= KEYEVENTF_KEYUP;
      keys.push_back(key);
    }
    const auto count = static_cast<UINT>(keys.size());
    return GetForegroundWindow() == target &&
           SendInput(count, keys.data(), sizeof(INPUT)) == count;
  }

 private:
  struct Buffer { WAVEHDR header; char data[3200]; };
  std::array<Buffer, 16> buffers_{};
  HWAVEIN mic_ = nullptr;
  size_t next_ = 0;
};
