import 'dart:convert';
import 'dart:io';

typedef WindowsOcrProcessRunner = Future<ProcessResult> Function(
  List<String> command,
);

class WindowsOcrResult {
  const WindowsOcrResult.success(this.text) : error = null;

  const WindowsOcrResult.failure(this.error) : text = '';

  final String text;
  final String? error;

  bool get ok => error == null;
}

/// Maps ZIME's voice locale codes to Windows OCR language tags.
String windowsOcrLanguageTag(String locale) => switch (locale.trim()) {
  'zh-CN' => 'zh-Hans-CN',
  'zh-TW' => 'zh-Hant-TW',
  'en-US' => 'en-US',
  'ja-JP' => 'ja-JP',
  final other => other,
};

/// PowerShell 5.1 script: capture the virtual screen, run Windows.Media.Ocr,
/// and print the recognized lines between marker lines.
const String windowsOcrScript = r'''
param([string]$Lang = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Runtime.WindowsRuntime

[Windows.Storage.StorageFile, Windows.Storage, ContentType=WindowsRuntime] | Out-Null
[Windows.Storage.Streams.IRandomAccessStream, Windows.Storage.Streams, ContentType=WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
[Windows.Globalization.Language, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null

$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
  $_.Name -eq 'AsTask' -and
  $_.GetParameters().Count -eq 1 -and
  $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]

function Await($Operation, [Type]$ResultType) {
  $asTask = $asTaskGeneric.MakeGenericMethod($ResultType)
  $task = $asTask.Invoke($null, @($Operation))
  $task.Wait(-1) | Out-Null
  return $task.Result
}

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('zime-ocr-' + [guid]::NewGuid().ToString('N') + '.png')
try {
  $bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
  if ($bounds.Width -le 0 -or $bounds.Height -le 0) { throw 'NO_SCREEN' }
  $bmp = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
  $graphics = [System.Drawing.Graphics]::FromImage($bmp)
  try {
    $graphics.CopyFromScreen($bounds.Left, $bounds.Top, 0, 0, $bmp.Size)
  } finally {
    $graphics.Dispose()
  }
  try {
    $bmp.Save($tmp, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally {
    $bmp.Dispose()
  }

  $file = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($tmp)) ([Windows.Storage.StorageFile])
  $stream = Await ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
  $bitmap = $null
  try {
    $decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
    $bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])

    $engine = $null
    if ($Lang) {
      try {
        $language = New-Object Windows.Globalization.Language($Lang)
        if ([Windows.Media.Ocr.OcrEngine]::IsLanguageSupported($language)) {
          $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($language)
        }
      } catch {}
    }
    if ($null -eq $engine) {
      $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
    }
    if ($null -eq $engine) { throw 'NO_OCR_ENGINE' }

    $result = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
    Write-Output 'ZIME_OCR_BEGIN'
    if ($null -ne $result -and $null -ne $result.Lines) {
      foreach ($line in $result.Lines) { Write-Output $line.Text }
    }
    Write-Output 'ZIME_OCR_END'
  } finally {
    if ($null -ne $bitmap) { $bitmap.Dispose() }
    $stream.Dispose()
  }
} catch {
  [Console]::Error.WriteLine($_.Exception.Message)
  exit 1
} finally {
  Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
}
''';

const _ocrBeginMarker = 'ZIME_OCR_BEGIN';
const _ocrEndMarker = 'ZIME_OCR_END';

String? parseWindowsOcrOutput(String stdout) {
  final lines = const LineSplitter().convert(stdout);
  final begin = lines.indexOf(_ocrBeginMarker);
  if (begin < 0) return null;
  final end = lines.indexOf(_ocrEndMarker);
  if (end < begin) return null;
  return lines.sublist(begin + 1, end).join('\n').trim();
}

List<String> windowsOcrCommand(String scriptPath, String locale) => [
  'powershell.exe',
  '-NoProfile',
  '-STA',
  '-ExecutionPolicy',
  'Bypass',
  '-File',
  scriptPath,
  windowsOcrLanguageTag(locale),
];

Future<ProcessResult> _defaultRun(List<String> command) => Process.run(
  command.first,
  command.sublist(1),
  stdoutEncoding: utf8,
  stderrEncoding: utf8,
);

Future<WindowsOcrResult> captureWindowsScreen({
  String locale = 'zh-CN',
  WindowsOcrProcessRunner? processRunner,
  Directory? tempDir,
  String? operatingSystem,
}) async {
  if ((operatingSystem ?? Platform.operatingSystem) != 'windows') {
    return const WindowsOcrResult.failure('截屏识字目前仅支持 Windows（Linux 暂未提供）');
  }
  final dir = tempDir ?? Directory.systemTemp;
  final script = File(
    '${dir.path}${Platform.pathSeparator}zime_ocr_${pid}_${DateTime.now().microsecondsSinceEpoch}.ps1',
  );
  try {
    script.writeAsStringSync(windowsOcrScript, flush: true);
    final result = await (processRunner ?? _defaultRun)(
      windowsOcrCommand(script.path, locale),
    );
    final stdout = result.stdout.toString();
    final stderr = result.stderr.toString().trim();
    final text = parseWindowsOcrOutput(stdout);
    if (result.exitCode == 0 && text != null) {
      return WindowsOcrResult.success(text);
    }
    if (stderr.contains('NO_OCR_ENGINE')) {
      return const WindowsOcrResult.failure(
        'Windows 未安装可用的 OCR 语言包，请在系统“语言”设置中添加对应语言',
      );
    }
    if (stderr.contains('NO_SCREEN')) {
      return const WindowsOcrResult.failure('无法截取当前屏幕');
    }
    if (stderr.isNotEmpty) {
      return WindowsOcrResult.failure('截屏识字失败：$stderr');
    }
    return WindowsOcrResult.failure(
      result.exitCode == 0
          ? '截屏识字没有返回结果'
          : '截屏识字失败（PowerShell 退出码 ${result.exitCode}）',
    );
  } catch (error) {
    return WindowsOcrResult.failure('截屏识字失败：$error');
  } finally {
    try {
      if (script.existsSync()) script.deleteSync();
    } catch (_) {}
  }
}
