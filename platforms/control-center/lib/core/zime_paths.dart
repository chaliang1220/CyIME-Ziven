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

  static String get downloadsDir {
    final env = Platform.environment['ZIME_DOWNLOAD_DIR']?.trim() ?? '';
    if (env.isNotEmpty) return env;
    return '$homeDir/Downloads/ZIME-LocalSend';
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
