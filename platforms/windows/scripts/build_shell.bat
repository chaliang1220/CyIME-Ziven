@echo off
rem Builds the ZIME Windows IME shell (WeaselServer-style):
rem   - zime_server.exe: resident engine + tray + CandidateWindow + ModeToast + Hub control + stats
rem   - zime_tsf.dll: ultra-thin stable TSF forwarding shim (zero GDI candidate UI!)
rem   - zime_registrar.exe, rime_probe.exe, tsf_selftest.exe, ipc_selftest.exe
setlocal enabledelayedexpansion

for %%I in ("%~dp0..\..\..") do set "REPO=%%~fI"
set "WIN=%REPO%\platforms\windows"
set "OUT=%WIN%\build\dist"
set "OBJ=%WIN%\build\obj"
set "RIME_INC=%REPO%\app\src\main\jni\librime\src"

set "VCVARS="
for %%P in (
  "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
  "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat"
  "C:\Program Files\Microsoft Visual Studio\2022\Professional\VC\Auxiliary\Build\vcvars64.bat"
  "C:\Program Files\Microsoft Visual Studio\2022\Enterprise\VC\Auxiliary\Build\vcvars64.bat"
) do (
  if not defined VCVARS if exist %%P set "VCVARS=%%~P"
)
if not defined VCVARS (
  echo [shell] vcvars64.bat not found
  exit /b 1
)
call "%VCVARS%" >nul
if errorlevel 1 exit /b 1

if not exist "%OUT%" mkdir "%OUT%"
for %%D in (srv tsf probe reg tsftest ipctest) do (
  if not exist "%OBJ%\%%D" mkdir "%OBJ%\%%D"
)
pushd "%WIN%"

echo [shell] compiling ZIME icon resource
rc /nologo /i "%REPO%\platforms\control-center\windows\runner\resources" /fo"%OBJ%\tsf\zime_tsf.res" tsf\zime_tsf.rc
if errorlevel 1 goto :fail

echo [shell] building zime_server.exe
cl /nologo /utf-8 /std:c++17 /EHsc /MT /O2 /DNOMINMAX /DUNICODE /D_UNICODE /D_WINDOWS /I "%RIME_INC%" ^
  /Fo"%OBJ%\srv\\" /Fe"%OUT%\zime_server.exe" ^
  tsf\globals.cpp common\ipc_protocol.cpp common\ui_config.cpp ^
  server\stats_recorder.cpp server\rime_patcher.cpp server\engine_host.cpp server\control_server.cpp ^
  server\pipe_server.cpp server\skin_assets.cpp server\candidate_window.cpp server\mode_toast.cpp server\tray_icon.cpp server\server_main.cpp ^
  "%OBJ%\tsf\zime_tsf.res" ^
  /link /SUBSYSTEM:WINDOWS ole32.lib user32.lib gdi32.lib gdiplus.lib d2d1.lib dwrite.lib windowscodecs.lib msimg32.lib advapi32.lib shell32.lib shlwapi.lib crypt32.lib ws2_32.lib bcrypt.lib uuid.lib
if errorlevel 1 goto :fail

echo [shell] building zime_tsf.dll (thin shim)
cl /nologo /utf-8 /std:c++17 /EHsc /LD /MT /O2 /DNOMINMAX /DUNICODE /D_UNICODE /D_WINDOWS ^
  /Fo"%OBJ%\tsf\\" /Fe"%OUT%\zime_tsf.dll" ^
  tsf\globals.cpp common\ipc_protocol.cpp tsf\ipc_client.cpp ^
  tsf\lang_bar_button.cpp tsf\text_service.cpp tsf\dllmain.cpp ^
  "%OBJ%\tsf\zime_tsf.res" ^
  /link /DEF:tsf\zime_tsf.def ole32.lib oleaut32.lib user32.lib gdi32.lib advapi32.lib shell32.lib uuid.lib
if errorlevel 1 goto :fail

echo [shell] building rime_probe.exe
cl /nologo /utf-8 /std:c++17 /EHsc /MT /O2 /DUNICODE /D_UNICODE /I "%RIME_INC%" ^
  /Fo"%OBJ%\probe\\" /Fe"%OUT%\rime_probe.exe" probe\rime_probe.cpp
if errorlevel 1 goto :fail

echo [shell] building zime_registrar.exe
cl /nologo /utf-8 /std:c++17 /EHsc /MT /O2 /DUNICODE /D_UNICODE ^
  /Fo"%OBJ%\reg\\" /Fe"%OUT%\zime_registrar.exe" registrar\zime_registrar.cpp ^
  /link ole32.lib oleaut32.lib user32.lib advapi32.lib shell32.lib uuid.lib
if errorlevel 1 goto :fail

echo [shell] building tsf_selftest.exe
cl /nologo /utf-8 /std:c++17 /EHsc /MT /O2 /DUNICODE /D_UNICODE ^
  /Fo"%OBJ%\tsftest\\" /Fe"%OUT%\tsf_selftest.exe" selftest\tsf_selftest.cpp ^
  /link ole32.lib oleaut32.lib user32.lib advapi32.lib shell32.lib uuid.lib
if errorlevel 1 goto :fail

echo [shell] building ipc_selftest.exe
cl /nologo /utf-8 /std:c++17 /EHsc /MT /O2 /DUNICODE /D_UNICODE ^
  /Fo"%OBJ%\ipctest\\" /Fe"%OUT%\ipc_selftest.exe" ^
  common\ipc_protocol.cpp selftest\ipc_selftest.cpp ^
  /link ws2_32.lib shell32.lib advapi32.lib user32.lib
if errorlevel 1 goto :fail

popd
echo [shell] done -^> %OUT%
exit /b 0

:fail
popd
echo [shell] BUILD FAILED
exit /b 1
