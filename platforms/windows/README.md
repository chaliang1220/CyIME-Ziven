# ZIME Windows IME Shell (TSF C/S Architecture)

Native Windows Text Services Framework (TSF) input method shell for ZIME, split into a
**resident engine/tray server** (`zime_server.exe`) and a **thin in-process TSF client DLL**
(`zime_tsf.dll`) connected over a per-session, AppContainer-accessible Windows Named Pipe.

Typing flow:
`App -> zime_tsf.dll (TSF) --[Named Pipe IPC]--> zime_server.exe (librime + stats + tray + Hub control)`
-> `CandidateWindow` (horizontal/vertical, mouse click/wheel, DPI-aware, Rheinmetall / `active-skin.json` theme)
-> atomic TSF composition commit.

## Layout

| Path | Purpose |
| --- | --- |
| `common/` | `ipc_protocol.{h,cpp}` (length-prefixed binary Named Pipe protocol), `ui_config.{h,cpp}` (parses `%APPDATA%\ZIME\native_preferences.json` & `active-skin.json`). |
| `server/` | `zime_server.exe`: single-instance resident process hosting `zime_rime.dll` (`EngineHost`), AppContainer-accessible Named Pipe server (`PipeServer`), ZIME Hub loopback TCP control endpoint (`ControlServer` -> `control_endpoint.json`), v=1 typing stats & heatmap recorder (`StatsRecorder` -> `typing_stats_peers/win-*.txt`), and system tray icon/menu (`TrayHost`). |
| `tsf/` | Thin COM/TSF in-proc DLL `zime_tsf.dll`: `CTextService` (key sink, Shift tap toggle, per-app auto-switch, atomic composition commit, compartment status), `IpcClient` (auto-launches/reconnects `zime_server.exe`), `CandidateWindow` (interactive horizontal/vertical candidate bar with mouse selection, paging, wheel scroll, per-monitor DPI, and live skin colors). |
| `engine/` | Builds `zime_rime.dll` (+ `onnxruntime.dll`) from `app/src/main/jni` with Android NDK clang + MSVC link. |
| `registrar/` | `zime_registrar.exe`: COM + TSF profile + 9 TSF categories registration (`install`, `uninstall`, `activate`, `status`, `enable`, `disable`). |
| `probe/` | `rime_probe.exe`: standalone console probe for `zime_rime.dll`. |
| `selftest/` | `ipc_selftest.exe` (headless multi-client C/S, app-auto-switch, paging, click-select, control endpoint, and stats verification) & `tsf_selftest.exe` (desktop EDIT `SendInput` TSF verification). |
| `scripts/` | `sync_assets.py`, `build_shell.bat`, `install.bat` / `install.ps1` / `uninstall.bat`. |

## Build

From the repository root (Windows, VS 2022 Build Tools + Android NDK + JDK 17 + Python 3):

```bash
# 1. Engine (only rebuilds when --fresh is passed)
python platforms/windows/engine/build_engine.py --out platforms/windows/build/engine

# 2. SharedSupport
python platforms/windows/scripts/sync_assets.py --out platforms/windows/build/dist/shared

# 3. Resident server, thin TSF DLL, registrar, probe, selftests
cmd /c platforms\windows\scripts\build_shell.bat

# 4. Stage engine DLLs next to the shell binaries (if not already present)
cp platforms/windows/build/engine/zime_rime.dll platforms/windows/build/engine/onnxruntime.dll platforms/windows/build/dist/
```

## Verify

```bash
# Headless end-to-end C/S IPC + AppAutoSwitch + skin + Hub TCP control + typing stats verification
platforms/windows/build/dist/ipc_selftest.exe

# Desktop TSF end-to-end verification (requires active interactive Windows desktop)
platforms/windows/build/dist/tsf_selftest.exe --keep "你好"
```

## Install / Uninstall

Run `platforms\windows\scripts\install.bat` (self-elevates via UAC):
- Stops any existing `zime_server.exe`, copies `build/dist/*` to `%ProgramFiles%\ZIME\WinIME`
- Registers COM server, TSF profile, and all 9 TSF categories in HKLM
- Adds ZIME to the user's `zh-CN` `InputMethodTips` (Win+Space), enables the profile in HKCU, registers `ZIMEServer` HKCU startup entry, and launches `zime_server.exe` (system tray icon).

Run `platforms\windows\scripts\uninstall.bat` to stop `zime_server.exe`, remove autostart, unregister COM/TSF/language tip, and delete the install directory.

## Runtime Data & ZIME Hub Integration

- User root: `%APPDATA%\ZIME`
  - Rime user data: `%APPDATA%\ZIME\Rime` (single-process hosted by `zime_server.exe` — zero LevelDB `LOCK` conflicts across apps)
  - Preferences: `%APPDATA%\ZIME\native_preferences.json` (auto-reloaded every 2s or immediately on `prefs.reload`)
  - Skin: `%APPDATA%\ZIME\active-skin.json` (live palette, corner cut, orientation, font, opacity)
  - Control endpoint: `%APPDATA%\ZIME\control_endpoint.json` (loopback TCP JSON-lines API for ZIME Hub `ZimeNativeBridge` / `ZimeControlClient`)
  - Typing stats: `%APPDATA%\ZIME\typing_stats_peers\win-<8hex>.txt` (v=1 wire format, automatically merged by ZIME Hub & `zime-core`)
- Diagnostics log: `%TEMP%\zime_winime.log`
