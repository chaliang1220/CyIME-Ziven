import 'dart:io';

/// Lightweight native file chooser without extra Flutter plugins.
/// Returns an absolute path, or null when cancelled / unsupported.
Future<String?> pickLocalFile({String title = '选择文件'}) async {
  try {
    if (Platform.isMacOS) {
      final safe = title.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
      final res = await Process.run('osascript', [
        '-e',
        'POSIX path of (choose file with prompt "$safe")',
      ]);
      if (res.exitCode != 0) return null;
      final path = (res.stdout as String).trim();
      return path.isEmpty ? null : path;
    }
    if (Platform.isWindows) {
      final safe = title.replaceAll("'", "''");
      final script = [
        'Add-Type -AssemblyName System.Windows.Forms;',
        '\$f = New-Object System.Windows.Forms.OpenFileDialog;',
        "\$f.Title = '$safe';",
        "if (\$f.ShowDialog() -eq 'OK') { Write-Output \$f.FileName }",
      ].join(' ');
      final res = await Process.run('powershell', [
        '-NoProfile',
        '-STA',
        '-Command',
        script,
      ]);
      if (res.exitCode != 0) return null;
      final path = (res.stdout as String).trim();
      return path.isEmpty ? null : path;
    }
    if (Platform.isLinux) {
      for (final cmd in [
        ['zenity', '--file-selection', '--title=$title'],
        ['kdialog', '--getopenfilename', '.', '--title', title],
      ]) {
        try {
          final res = await Process.run(cmd.first, cmd.sublist(1));
          if (res.exitCode == 0) {
            final path = (res.stdout as String).trim();
            if (path.isNotEmpty) return path;
          }
        } catch (_) {}
      }
    }
  } catch (_) {}
  return null;
}

/// Native save dialog. Returns an absolute path, or null when cancelled / unsupported.
Future<String?> pickSavePath({
  String title = '保存文件',
  String defaultName = 'export.json',
  String? defaultDir,
}) async {
  try {
    if (Platform.isMacOS) {
      final safe = title.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
      final safeName = defaultName.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
      final location = (defaultDir == null || defaultDir.isEmpty)
          ? ''
          : ' default location POSIX file "${defaultDir.replaceAll('"', '\\"')}"';
      final res = await Process.run('osascript', [
        '-e',
        'POSIX path of (choose file name with prompt "$safe" default name "$safeName"$location)',
      ]);
      if (res.exitCode != 0) return null;
      final path = (res.stdout as String).trim();
      return path.isEmpty ? null : path;
    }
    if (Platform.isWindows) {
      final safeTitle = title.replaceAll("'", "''");
      final safeName = defaultName.replaceAll("'", "''");
      final script = [
        'Add-Type -AssemblyName System.Windows.Forms;',
        '\$f = New-Object System.Windows.Forms.SaveFileDialog;',
        "\$f.Title = '$safeTitle';",
        "\$f.FileName = '$safeName';",
        "if (\$f.ShowDialog() -eq 'OK') { Write-Output \$f.FileName }",
      ].join(' ');
      final res = await Process.run('powershell', [
        '-NoProfile',
        '-STA',
        '-Command',
        script,
      ]);
      if (res.exitCode != 0) return null;
      final path = (res.stdout as String).trim();
      return path.isEmpty ? null : path;
    }
    if (Platform.isLinux) {
      for (final cmd in [
        [
          'zenity',
          '--file-selection',
          '--save',
          '--confirm-overwrite',
          '--title=$title',
          '--filename=$defaultName',
        ],
        [
          'kdialog',
          '--getsavefilename',
          defaultDir ?? '.',
          '--title',
          title,
        ],
      ]) {
        try {
          final res = await Process.run(cmd.first, cmd.sublist(1));
          if (res.exitCode == 0) {
            final path = (res.stdout as String).trim();
            if (path.isNotEmpty) return path;
          }
        } catch (_) {}
      }
    }
  } catch (_) {}
  return null;
}
