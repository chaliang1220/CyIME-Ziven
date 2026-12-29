param([switch]$Uninstall, [switch]$ServerOnly, [switch]$RestartExplorer)
$ErrorActionPreference = 'Stop'

$WindowsDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Dist = Join-Path $WindowsDir 'build\dist'
$Target = Join-Path $env:ProgramFiles 'ZIME\WinIME'
$Log = Join-Path $env:TEMP 'zime_winime_install.log'
$ZimeLangId = '0804'
$ZimeTip = '0804:{2F6A8D1E-9C4B-4E7A-B5D3-1A8C6E2F9B40}{B7E3C5A2-6D1F-4A8C-9E2B-4C7F1D9A6E53}'
$RunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'

function Test-Admin {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = New-Object Security.Principal.WindowsPrincipal($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Stop-ZimeServer {
  $srv = Join-Path $Target 'zime_server.exe'
  if (Test-Path $srv) {
    try { & $srv --stop | Out-Null } catch {}
  }
  Start-Sleep -Milliseconds 300
  Get-Process -Name 'zime_server' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

function Stop-InputHostElevated {
  # Runs inside the elevated installer so killing ctfmon/TextInputHost never hits Access Denied.
  # Does not close any user applications; ctfmon is restarted in the user session immediately after.
  foreach ($proc in @('ctfmon', 'TextInputHost')) {
    try {
      Get-Process -Name $proc -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    } catch {}
  }
}

function Start-InputHostUser {
  try {
    if (-not (Get-Process -Name 'ctfmon' -ErrorAction SilentlyContinue)) {
      Start-Process -FilePath "$env:SystemRoot\System32\ctfmon.exe" -WindowStyle Hidden -ErrorAction SilentlyContinue
    }
  } catch {}
}

function Test-ExplorerHasStaleZimeDll {
  $expected = Join-Path $Target 'zime_tsf.dll'
  try {
    foreach ($p in (Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)) {
      foreach ($m in $p.Modules) {
        if ($m.FileName -like '*zime_tsf.dll' -and $m.FileName -ine $expected) {
          return $true
        }
      }
    }
  } catch {}
  return $false
}

function Refresh-ExplorerShell {
  # Taskbar-only refresh (~1s flash; does not close user apps like browsers/WeChat/terminals).
  # Required when explorer.exe still has an old zime_tsf.dll loaded or cached pre-install InputSwitcher list.
  Write-Host "Refreshing Windows taskbar (explorer.exe) so Win+Space and taskbar IME menu reload immediately..."
  try {
    Stop-Process -Name 'explorer' -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 600
    if (-not (Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)) {
      Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ErrorAction SilentlyContinue
    }
    Start-Sleep -Milliseconds 1200
  } catch {}
}

function Set-ZimeServerAutostart([bool]$Enable) {
  if ($Enable) {
    $srv = Join-Path $Target 'zime_server.exe'
    if (Test-Path $srv) {
      Set-ItemProperty -Path $RunKey -Name 'ZIMEServer' -Value "`"$srv`""
    }
  } else {
    Remove-ItemProperty -Path $RunKey -Name 'ZIMEServer' -ErrorAction SilentlyContinue
  }
}

# Registering the TSF profile alone does not surface ZIME in Win+Space; it must also be
# added to the user's language InputMethodTips (what Settings > "Add a keyboard" does).
function Set-ZimeKeyboard([bool]$Add) {
  $ll = Get-WinUserLanguageList
  if ($Add) {
    $target = $ll | Where-Object {
      try { ([Globalization.CultureInfo]::GetCultureInfo($_.LanguageTag).LCID).ToString('X4') -ieq $ZimeLangId }
      catch { $false }
    } | Select-Object -First 1
    if (-not $target) {
      Write-Host "note: Chinese (Simplified) language not installed; add it in Settings > Language to use ZIME"
      return
    }
    if ($target.InputMethodTips -notcontains $ZimeTip) { [void]$target.InputMethodTips.Add($ZimeTip) }
    # Always call Set-WinUserLanguageList -Force to nudge Windows 11 InputSwitcher to re-enumerate profiles.
    Set-WinUserLanguageList $ll -Force
  } else {
    $changed = $false
    foreach ($l in $ll) {
      if ($l.InputMethodTips -contains $ZimeTip) { [void]$l.InputMethodTips.Remove($ZimeTip); $changed = $true }
    }
    if ($changed) { Set-WinUserLanguageList $ll -Force }
  }
}

function Prune-OldFiles {
  $parent = Split-Path -Parent $Target
  if (Test-Path $parent) {
    Get-ChildItem -Path $parent -Directory -Filter 'WinIME.old*' -ErrorAction SilentlyContinue | ForEach-Object {
      Remove-Item $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
  if (Test-Path $Target) {
    Get-ChildItem -Path $Target -File -Filter '*.old.*' -ErrorAction SilentlyContinue | ForEach-Object {
      Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
    }
  }
}

function Test-SameFileHash([string]$a, [string]$b) {
  if (-not (Test-Path $a) -or -not (Test-Path $b)) { return $false }
  try {
    return (Get-FileHash -Algorithm SHA256 -Path $a).Hash -eq (Get-FileHash -Algorithm SHA256 -Path $b).Hash
  } catch {
    return $false
  }
}

function Replace-FileHot([string]$src, [string]$dst) {
  $dstDir = Split-Path -Parent $dst
  New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
  if (Test-Path $dst) {
    try {
      Copy-Item $src $dst -Force -ErrorAction Stop
      return
    } catch {
      # File is mapped in running processes: rename in-place (same directory so ModuleDir stays canonical!)
      $stamp = Get-Date -Format 'yyyyMMddHHmmss'
      $ext = [System.IO.Path]::GetExtension($dst)
      $base = $dst.Substring(0, $dst.Length - $ext.Length)
      $archived = "$base.old.$stamp$ext"
      Move-Item -Path $dst -Destination $archived -Force
      Write-Host "in-use file $(Split-Path -Leaf $dst) archived in-place to $(Split-Path -Leaf $archived) (existing apps keep working!)"
    }
  }
  Copy-Item $src $dst -Force
}

function Clear-InstallDir {
  Prune-OldFiles
  if (-not (Test-Path $Target)) { return }
  $stamp = Get-Date -Format 'yyyyMMddHHmmss'
  $backup = "$Target.old.$stamp"
  Move-Item -Path $Target -Destination $backup -Force
  try {
    Remove-Item $backup -Recurse -Force -ErrorAction Stop
  } catch {
    Write-Host "previous DLL in use; archived to $backup (safe to ignore, auto-pruned on next upgrade)"
  }
}

if (-not (Test-Admin)) {
  Stop-ZimeServer
  $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
  if ($Uninstall) { $arguments += '-Uninstall' }
  if ($ServerOnly) { $arguments += '-ServerOnly' }
  if ($RestartExplorer) { $arguments += '-RestartExplorer' }
  $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -Verb RunAs -Wait -PassThru
  Write-Host "elevated installer exit code: $($process.ExitCode); log: $Log"
  if (Test-Path $Log) { Get-Content $Log -Encoding UTF8 }
  if ($process.ExitCode -ne 0) { exit $process.ExitCode }

  if ($Uninstall) {
    Set-ZimeServerAutostart $false
    Set-ZimeKeyboard $false
    Start-InputHostUser
    Write-Host "ZIME removed from the input switcher."
  } else {
    $reg = Join-Path $Target 'zime_registrar.exe'
    $srv = Join-Path $Target 'zime_server.exe'
    if (-not $ServerOnly) {
      Set-ZimeKeyboard $true
      if (Test-Path $reg) { & $reg enable | Out-Host }
      Set-ZimeServerAutostart $true
      if ($RestartExplorer -or (Test-ExplorerHasStaleZimeDll)) {
        Refresh-ExplorerShell
      }
      Start-InputHostUser
    }
    if (Test-Path $srv) { Start-Process -FilePath $srv -WorkingDirectory $Target }
    Write-Host "ZIME resident server started. Switch input method with Win+Space (or Ctrl+Shift)."
  }
  exit 0
}

Start-Transcript -Path $Log -Force | Out-Null
try {
  Stop-ZimeServer
  if ($Uninstall) {
    if (Test-Path (Join-Path $Target 'zime_registrar.exe')) {
      & (Join-Path $Target 'zime_registrar.exe') uninstall
    }
    Clear-InstallDir
    Stop-InputHostElevated
    Write-Host "ZIME Windows IME removed from $Target"
    exit 0
  }

  if ($ServerOnly) {
    $srvSrc = Join-Path $Dist 'zime_server.exe'
    if (-not (Test-Path $srvSrc)) { throw "missing $srvSrc" }
    Replace-FileHot $srvSrc (Join-Path $Target 'zime_server.exe')
    Prune-OldFiles
    Write-Host "Hot-updated zime_server.exe (zero app restarts needed!)"
    exit 0
  }

  $required = @('zime_server.exe', 'zime_tsf.dll', 'zime_rime.dll', 'onnxruntime.dll', 'zime_registrar.exe', 'shared\default.yaml')
  foreach ($file in $required) {
    if (-not (Test-Path (Join-Path $Dist $file))) {
      throw "missing build output: $(Join-Path $Dist $file). Run build_engine.py, build_shell.bat and sync_assets.py first."
    }
  }

  $clsidKey = 'Registry::HKEY_CLASSES_ROOT\CLSID\{2F6A8D1E-9C4B-4E7A-B5D3-1A8C6E2F9B40}\InprocServer32'
  $alreadyRegisteredAtTarget = $false
  if (Test-Path $clsidKey) {
    $curDll = (Get-ItemProperty -Path $clsidKey -ErrorAction SilentlyContinue).'(default)'
    if ($curDll -ieq (Join-Path $Target 'zime_tsf.dll')) { $alreadyRegisteredAtTarget = $true }
  }
  $tsfUnchanged = Test-SameFileHash (Join-Path $Dist 'zime_tsf.dll') (Join-Path $Target 'zime_tsf.dll')

  Prune-OldFiles
  New-Item -ItemType Directory -Force -Path $Target | Out-Null

  # In-place hot-upgrade: keep C:\Program Files\ZIME\WinIME intact and never kill ctfmon/TextInputHost
  # unless this is a first-time install or COM path migration (prevents detaching TSF in open windows!).
  foreach ($item in (Get-ChildItem -Path $Dist)) {
    $dstPath = Join-Path $Target $item.Name
    if ($item.PSIsContainer) {
      Copy-Item $item.FullName $Target -Recurse -Force
    } elseif ($item.Name -ieq 'zime_tsf.dll' -and $tsfUnchanged) {
      Write-Host "zime_tsf.dll unchanged; skipping replacement (zero window detachment)"
    } else {
      Replace-FileHot $item.FullName $dstPath
    }
  }

  if (-not $alreadyRegisteredAtTarget -or -not $tsfUnchanged) {
    & (Join-Path $Target 'zime_registrar.exe') install
    if ($LASTEXITCODE -ne 0) { throw "zime_registrar.exe install failed with exit code $LASTEXITCODE" }
  }
  if (-not $alreadyRegisteredAtTarget) {
    Stop-InputHostElevated
  }
  Write-Host "ZIME Windows IME installed to $Target (in-place hot-upgrade, existing apps preserved)"
} finally {
  Stop-Transcript | Out-Null
}
