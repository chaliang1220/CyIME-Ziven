import 'dart:io';

import 'package:flutter/services.dart';

typedef ProcessRunner = Future<ProcessResult> Function(List<String> command);

/// Cross-platform desktop shell helpers for the Hub:
/// startup item registration, global shortcut hints, and native window actions.
class DesktopShell {
  DesktopShell({
    String? homeDir,
    String? executablePath,
    String? operatingSystem,
    Map<String, String>? environment,
    ProcessRunner? processRunner,
  }) : homeDir =
           homeDir ??
           Platform.environment['HOME'] ??
           Platform.environment['USERPROFILE'] ??
           '',
       executablePath = executablePath ?? Platform.resolvedExecutable,
       os = operatingSystem ?? Platform.operatingSystem,
       environment = environment ?? Platform.environment,
       _run = processRunner ?? _defaultRun;

  final String homeDir;
  final String executablePath;
  final String os;
  final Map<String, String> environment;
  final ProcessRunner _run;

  static Future<ProcessResult> _defaultRun(List<String> command) =>
      Process.run(command.first, command.sublist(1));

  static const channel = MethodChannel('com.ziven.zime/desktop_shell');
  static const startupId = 'com.ziven.zime.hub';
  static const macShortcut = '⌥⇧⌘Z';
  static const otherShortcut = 'Ctrl+Alt+Shift+Z';

  bool get isMacOS => os == 'macos';
  bool get isWindows => os == 'windows';
  bool get isLinux => os == 'linux';
  bool get supportsTray => isMacOS || isWindows || isLinux;

  String get shortcutLabel => isMacOS ? macShortcut : otherShortcut;

  String get trayDescription => switch (os) {
    'macos' => '关闭窗口后继续在后台运行',
    'windows' => '系统托盘常驻，关闭窗口后继续在后台运行',
    'linux' => '系统托盘常驻，关闭窗口后继续在后台运行',
    _ => '当前平台不支持托盘常驻',
  };

  /// macOS LaunchAgent plist path.
  String get macStartupFile =>
      '$homeDir/Library/LaunchAgents/$startupId.plist';

  /// Linux XDG autostart desktop entry path.
  String get linuxStartupFile {
    final config = environment['XDG_CONFIG_HOME']?.trim() ?? '';
    final base = config.isNotEmpty ? config : '$homeDir/.config';
    return '$base/autostart/zime-hub.desktop';
  }

  String get macPlistContent => '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$startupId</string>
  <key>ProgramArguments</key>
  <array>
    <string>${_xmlEscape(executablePath)}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>ProcessType</key>
  <string>Interactive</string>
</dict>
</plist>
''';

  String get linuxDesktopEntry => '''[Desktop Entry]
Type=Application
Name=ZIME Hub
Comment=ZIME 跨端控制中心
Exec="${_desktopExecEscape(executablePath)}"
Terminal=false
X-GNOME-Autostart-enabled=true
''';

  static String _xmlEscape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  static String _desktopExecEscape(String value) =>
      value.replaceAll('\\', '\\\\').replaceAll('"', '\\"');

  String? get startupPath {
    if (isMacOS) return macStartupFile;
    if (isLinux) return linuxStartupFile;
    return null;
  }

  Future<bool> isStartupEnabled() async {
    if (isMacOS) return File(macStartupFile).existsSync();
    if (isLinux) return File(linuxStartupFile).existsSync();
    if (isWindows) {
      try {
        final result = await _run([
          'reg',
          'query',
          r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
          '/v',
          'ZIMEHub',
        ]);
        return result.exitCode == 0;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  Future<bool> setStartupEnabled(bool enabled) async {
    if (isMacOS) return _setStartupFile(File(macStartupFile), enabled);
    if (isLinux) return _setStartupFile(File(linuxStartupFile), enabled);
    if (isWindows) {
      try {
        final result = enabled
            ? await _run([
                'reg',
                'add',
                r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
                '/v',
                'ZIMEHub',
                '/t',
                'REG_SZ',
                '/d',
                '"$executablePath"',
                '/f',
              ])
            : await _run([
                'reg',
                'delete',
                r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
                '/v',
                'ZIMEHub',
                '/f',
              ]);
        return result.exitCode == 0;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  bool _setStartupFile(File file, bool enabled) {
    try {
      if (!enabled) {
        if (file.existsSync()) file.deleteSync();
        return true;
      }
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        isMacOS ? macPlistContent : linuxDesktopEntry,
        flush: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool?> menuBarOnly() async {
    if (!isMacOS) return null;
    try {
      return await channel.invokeMethod<bool>('getMenuBarOnly');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> setMenuBarOnly(bool enabled) async {
    if (!isMacOS) return false;
    try {
      await channel.invokeMethod<void>('setMenuBarOnly', enabled);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Brings the Hub window back and focuses it. Returns false when no native shell.
  Future<bool> showWindow() async {
    if (!supportsTray) return false;
    try {
      await channel.invokeMethod<void>('showWindow');
      return true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hideToTray() async {
    if (!supportsTray) return false;
    try {
      await channel.invokeMethod<void>('hideWindow');
      return true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
