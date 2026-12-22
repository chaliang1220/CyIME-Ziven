import 'dart:convert';
import 'dart:io';

import 'zime_paths.dart';

/// Reads/writes the native ZIME preferences.
///
/// macOS writes the `com.ziven.inputmethod.ZIME` UserDefaults domain through
/// `defaults`/`plutil`. Windows/Linux use a local JSON file at
/// [ZimePaths.nativePreferencesFile], shaped as
/// `{"version": 1, "domains": {"<domain>": {<key>: <value>}}}`.
class NativePreferences {
  static const defaultDomain = 'com.ziven.inputmethod.ZIME';

  final String domain;
  final String? localConfigPath;

  static String _resolveDomain(String? domain) {
    final value =
        (domain ?? Platform.environment['ZIME_NATIVE_PREFS_DOMAIN'] ?? '')
            .trim();
    return value.isEmpty ? defaultDomain : value;
  }

  NativePreferences({String? domain, this.localConfigPath})
    : domain = _resolveDomain(domain);

  bool get _usesMacOSDefaults => Platform.isMacOS && localConfigPath == null;

  String get storagePath => _usesMacOSDefaults
      ? 'UserDefaults: $domain'
      : (localConfigPath ?? ZimePaths.nativePreferencesFile);

  bool get isSupported =>
      Platform.isMacOS || Platform.isWindows || Platform.isLinux;

  String? _exportPlist() {
    if (!_usesMacOSDefaults) return null;
    final override =
        Platform.environment['ZIME_NATIVE_PREFS_PLIST']?.trim() ?? '';
    if (override.isNotEmpty && File(override).existsSync()) return override;
    final tmp =
        '${Directory.systemTemp.path}/zime_prefs_${pid}_${DateTime.now().microsecondsSinceEpoch}.plist';
    try {
      final res = Process.runSync('defaults', ['export', domain, tmp]);
      if (res.exitCode != 0 || !File(tmp).existsSync()) {
        try {
          File(tmp).deleteSync();
        } catch (_) {}
        return null;
      }
      return tmp;
    } catch (_) {
      return null;
    }
  }

  static String _escapePlistPath(String key) =>
      key.replaceAll('\\', '\\\\').replaceAll('.', '\\.');

  Map<String, dynamic> _readLocalValues() {
    final file = File(localConfigPath ?? ZimePaths.nativePreferencesFile);
    if (!file.existsSync()) return {};
    try {
      final raw = file.readAsStringSync();
      if (raw.trim().isEmpty) return {};
      final parsed = jsonDecode(raw);
      if (parsed is! Map) return {};
      final domains = parsed['domains'];
      if (domains is Map && domains[domain] is Map) {
        return (domains[domain] as Map).cast<String, dynamic>();
      }
      if (!parsed.containsKey('domains')) return parsed.cast<String, dynamic>();
      return {};
    } catch (_) {
      return {};
    }
  }

  bool _writeLocalValue(String key, Object? value) {
    final file = File(localConfigPath ?? ZimePaths.nativePreferencesFile);
    try {
      var root = <String, dynamic>{};
      if (file.existsSync()) {
        final raw = file.readAsStringSync();
        if (raw.trim().isNotEmpty) {
          try {
            final parsed = jsonDecode(raw);
            if (parsed is Map) root = parsed.cast<String, dynamic>();
          } catch (_) {
            root = <String, dynamic>{};
          }
        }
      }
      final domains = root['domains'] is Map
          ? (root['domains'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      final values = domains[domain] is Map
          ? (domains[domain] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      if (value == null) {
        values.remove(key);
      } else {
        values[key] = value;
      }
      domains[domain] = values;
      root['version'] = 1;
      root['domains'] = domains;
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(root),
        flush: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> readAllSync(List<String> keys) {
    final out = <String, dynamic>{};
    if (!isSupported) return out;
    if (!_usesMacOSDefaults) {
      final values = _readLocalValues();
      for (final key in keys) {
        if (values.containsKey(key)) out[key] = values[key];
      }
      return out;
    }
    final override =
        Platform.environment['ZIME_NATIVE_PREFS_PLIST']?.trim() ?? '';
    final plist = _exportPlist();
    if (plist == null) return out;
    try {
      for (final key in keys) {
        final value = _extractValue(plist, key);
        if (value != null) out[key] = value;
      }
    } finally {
      if (override.isEmpty || plist != override) {
        try {
          File(plist).deleteSync();
        } catch (_) {}
      }
    }
    return out;
  }

  static String _unescapeXml(String raw) => raw
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');

  Object? _extractValue(String plist, String key) {
    final escaped = _escapePlistPath(key);
    final xmlRes = Process.runSync('plutil', [
      '-extract',
      escaped,
      'xml1',
      '-o',
      '-',
      plist,
    ]);
    if (xmlRes.exitCode != 0) return null;
    final xml = (xmlRes.stdout as String).trim();
    if (xml.isEmpty) return null;
    if (xml.contains('<array') || xml.contains('<dict')) {
      final jsonRes = Process.runSync('plutil', [
        '-extract',
        escaped,
        'json',
        '-o',
        '-',
        plist,
      ]);
      if (jsonRes.exitCode != 0) return null;
      final raw = (jsonRes.stdout as String).trim();
      if (raw.isEmpty) return null;
      try {
        return jsonDecode(raw);
      } catch (_) {
        return null;
      }
    }
    if (xml.contains('<true/>')) return true;
    if (xml.contains('<false/>')) return false;
    if (xml.contains('<string/>')) return '';
    final strMatch = RegExp(r'<string>([\s\S]*?)</string>').firstMatch(xml);
    if (strMatch != null) return _unescapeXml(strMatch.group(1) ?? '');
    final intMatch = RegExp(r'<integer>([^<]+)</integer>').firstMatch(xml);
    if (intMatch != null) return int.tryParse(intMatch.group(1)!.trim());
    final realMatch = RegExp(r'<real>([^<]+)</real>').firstMatch(xml);
    if (realMatch != null) return double.tryParse(realMatch.group(1)!.trim());
    return null;
  }

  bool _run(List<String> args) {
    if (!_usesMacOSDefaults || !isSupported) return false;
    try {
      final res = Process.runSync('defaults', args);
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  bool writeString(String key, String value) => _usesMacOSDefaults
      ? _run(['write', domain, key, '-string', value])
      : _writeLocalValue(key, value);

  bool writeBool(String key, bool value) => _usesMacOSDefaults
      ? _run(['write', domain, key, '-bool', value ? 'true' : 'false'])
      : _writeLocalValue(key, value);

  bool writeInt(String key, int value) => _usesMacOSDefaults
      ? _run(['write', domain, key, '-int', '$value'])
      : _writeLocalValue(key, value);

  bool writeDouble(String key, double value) => _usesMacOSDefaults
      ? _run(['write', domain, key, '-float', value.toString()])
      : _writeLocalValue(key, value);

  bool writeStringArray(String key, List<String> values) => _usesMacOSDefaults
      ? _run(['write', domain, key, '-array', ...values])
      : _writeLocalValue(key, List<String>.from(values));
}
