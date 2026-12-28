import 'dart:io';

/// Cross-platform path resolution for the ZIME control center.
/// Honors `ZIME_USER_DIR`, `ZIME_SHARED_SUPPORT`, `ZIME_CORE_LIB`, `ZIME_DOWNLOAD_DIR`.
class ZimePaths {
  ZimePaths._();

  static String get homeDir =>
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';

  static String get _envUserDir {
    final v = Platform.environment['ZIME_USER_DIR']?.trim() ?? '';
    return v;
  }

  static String get userDataDir {
    if (_envUserDir.isNotEmpty) return _envUserDir;
    return defaultUserDataDir();
  }

  static String defaultUserDataDir() {
    final home = homeDir;
    if (Platform.isMacOS) return '$home/Library/ZIME';
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'] ?? home;
      return '$appData\\ZIME';
    }
    return '$home/.local/share/zime';
  }

  static String get finalUserDataDir => userDataDir;

  /// Windows/Linux Hub 写回的本机偏好文件，与 macOS UserDefaults 域同构。
  static String get nativePreferencesFile =>
      '$userDataDir${Platform.pathSeparator}native_preferences.json';

  /// Hub-managed desktop clipboard history file.
  static String get clipboardHistoryFile =>
      '$userDataDir${Platform.pathSeparator}clipboard_history.json';

  static List<String> sharedDataDirCandidates() {
    final out = <String>[];
    final env = Platform.environment['ZIME_SHARED_SUPPORT']?.trim() ?? '';
    if (env.isNotEmpty) out.add(env);
    final home = homeDir;
    if (Platform.isMacOS) {
      out.add('$home/Library/Input Methods/ZIME.app/Contents/Resources/SharedSupport');
      out.add('$home/Library/ZIME/SharedSupport');
    } else if (Platform.isWindows) {
      out.add('${Platform.environment['APPDATA'] ?? home}\\ZIME\\SharedSupport');
      final pf = Platform.environment['ProgramFiles']?.trim() ?? r'C:\Program Files';
      out.add('$pf\\ZIME\\WinIME\\shared');
    } else {
      out.add('$home/.local/share/zime/SharedSupport');
    }
    for (final root in _projectRootCandidates()) {
      out.add('$root/shared/rime');
    }
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    out.add('$exeDir/../Resources/SharedSupport');
    return _dedupe(out);
  }

  static List<String> manifestCandidates() {
    final out = <String>[];
    final shared = Platform.environment['ZIME_SHARED_SUPPORT']?.trim() ?? '';
    if (shared.isNotEmpty) out.add('$shared/manifest.json');
    for (final dir in sharedDataDirCandidates()) {
      out.add('$dir/manifest.json');
    }
    final home = homeDir;
    if (Platform.isMacOS) {
      out.add('$home/Library/ZIME/SharedSupport/manifest.json');
    }
    return _dedupe(out);
  }

  static String resolveSharedDataDir() {
    for (final dir in sharedDataDirCandidates()) {
      if (File('$dir/manifest.json').existsSync()) return dir;
    }
    return sharedDataDirCandidates().first;
  }

  static String? resolveManifestPath() {
    for (final path in manifestCandidates()) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  static List<String> coreLibraryCandidates() {
    final out = <String>[];
    final env = Platform.environment['ZIME_CORE_LIB']?.trim() ?? '';
    if (env.isNotEmpty) out.add(env);
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    if (Platform.isMacOS) {
      out.add('$exeDir/../Frameworks/libzime_core.dylib');
      out.add('$exeDir/../../Frameworks/libzime_core.dylib');
    } else if (Platform.isWindows) {
      out.add('$exeDir\\zime_core.dll');
      out.add('$exeDir\\data\\flutter_assets\\zime_core.dll');
      out.add('zime_core.dll');
    } else {
      out.add('$exeDir/../lib/libzime_core.so');
      out.add('$exeDir/libzime_core.so');
      out.add('libzime_core.so');
    }
    for (final root in _projectRootCandidates()) {
      if (Platform.isMacOS) {
        out.add('$root/shared/core/target/release/libzime_core.dylib');
        out.add('$root/shared/core/target/debug/libzime_core.dylib');
      } else if (Platform.isWindows) {
        out.add('$root\\shared\\core\\target\\release\\zime_core.dll');
        out.add('$root\\shared\\core\\target\\debug\\zime_core.dll');
      } else {
        out.add('$root/shared/core/target/release/libzime_core.so');
        out.add('$root/shared/core/target/debug/libzime_core.so');
      }
    }
    return _dedupe(out);
  }

  static String get downloadsDir => resolveDownloadsDir(
    os: Platform.operatingSystem,
    home: homeDir,
    environment: Platform.environment,
  );

  static String resolveDownloadsDir({
    required String os,
    required String home,
    Map<String, String> environment = const {},
  }) {
    final env = environment['ZIME_DOWNLOAD_DIR']?.trim() ?? '';
    if (env.isNotEmpty) return env;
    if (os == 'windows') {
      final userProfile = environment['USERPROFILE']?.trim() ?? '';
      final base = userProfile.isNotEmpty ? userProfile : home;
      final downloads = environment['ZIME_DOWNLOADS_DIR']?.trim() ?? '';
      if (downloads.isNotEmpty) {
        return '$downloads\\ZIME-LocalSend';
      }
      return '$base\\Downloads\\ZIME-LocalSend';
    }
    if (os == 'linux') {
      final xdg = _linuxXdgDownloadDir(
        home: home,
        environment: environment,
      );
      return '${xdg ?? '$home/Downloads'}/ZIME-LocalSend';
    }
    return '$home/Downloads/ZIME-LocalSend';
  }

  static String? _linuxXdgDownloadDir({
    required String home,
    required Map<String, String> environment,
  }) {
    try {
      final envConfig = environment['XDG_CONFIG_HOME']?.trim() ?? '';
      final configHome = envConfig.isNotEmpty ? envConfig : '$home/.config';
      final file = File('$configHome/user-dirs.dirs');
      if (!file.existsSync()) return null;
      for (final line in file.readAsLinesSync()) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('XDG_DOWNLOAD_DIR=')) continue;
        var value = trimmed.substring('XDG_DOWNLOAD_DIR='.length).trim();
        if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
          value = value.substring(1, value.length - 1);
        }
        value = value.replaceAll(r'$HOME', home);
        if (value.isNotEmpty) return value;
      }
    } catch (_) {}
    return null;
  }

  static List<String> _projectRootCandidates() {
    final roots = <String>[];
    void walk(String start) {
      var dir = Directory(start).absolute;
      for (var i = 0; i < 7; i++) {
        final root = dir.path;
        if (File('$root/shared/core/Cargo.toml').existsSync() ||
            File('$root/shared/rime/manifest.json').existsSync()) {
          roots.add(root);
        }
        final parent = dir.parent;
        if (parent.path == dir.path) break;
        dir = parent;
      }
    }

    walk(Directory.current.path);
    walk(File(Platform.resolvedExecutable).parent.path);
    return _dedupe(roots);
  }

  static List<String> _dedupe(List<String> input) {
    final seen = <String>{};
    final out = <String>[];
    for (final s in input) {
      if (s.isEmpty || !seen.add(s)) continue;
      out.add(s);
    }
    return out;
  }
}
