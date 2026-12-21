@echo off
setlocal
set "ZIME_DELIVERY_ROOT=%~dp0."
for /f "delims=" %%I in ('git -C "%~dp0." config --local --get zime.integrationRoot 2^>nul') do set "ZIME_DELIVERY_ROOT=%%I"
if not exist "%ZIME_DELIVERY_ROOT%\scripts\auto-deliver.py" (
  echo ZIME delivery entry is missing in "%ZIME_DELIVERY_ROOT%".
  echo Check the repository's zime.integrationRoot setting.
  exit /b 1
)
where py >nul 2>nul
if not errorlevel 1 goto python_launcher
where python >nul 2>nul
if not errorlevel 1 goto python_direct
echo Python 3.10+ is required.
exit /b 1
:python_launcher
py -3 -B "%ZIME_DELIVERY_ROOT%\scripts\auto-deliver.py" --entry-root "%~dp0." %*
exit /b %errorlevel%
:python_direct
python -B "%ZIME_DELIVERY_ROOT%\scripts\auto-deliver.py" --entry-root "%~dp0." %*
exit /b %errorlevel%
