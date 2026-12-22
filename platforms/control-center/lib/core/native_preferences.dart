import 'dart:convert';
import 'dart:io';

/// Reads/writes the native ZIME macOS UserDefaults domain through `defaults`/`plutil`.
/// On non-macOS platforms this is a safe no-op so the console still runs standalone.
class NativePreferences {
  static const defaultDomain = 'com.ziven.inputmethod.ZIME';

  final String domain;

  static String _resolveDomain(String? domain) {
    final value =
        (domain ?? Platform.environment['ZIME_NATIVE_PREFS_DOMAIN'] ?? '')
            .trim();
    return value.isEmpty ? defaultDomain : value;
  }

  NativePreferences({String? domain}) : domain = _resolveDomain(domain);

  bool get isSupported => Platform.isMacOS;

  String? _exportPlist() {
    if (!isSupported) return null;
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

  Map<String, dynamic> readAllSync(List<String> keys) {
    final out = <String, dynamic>{};
    if (!isSupported) return out;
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
    if (!isSupported) return false;
    try {
      final res = Process.runSync('defaults', args);
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  bool writeString(String key, String value) =>
      _run(['write', domain, key, '-string', value]);

  bool writeBool(String key, bool value) =>
      _run(['write', domain, key, '-bool', value ? 'true' : 'false']);

  bool writeInt(String key, int value) =>
      _run(['write', domain, key, '-int', '$value']);

  bool writeDouble(String key, double value) =>
      _run(['write', domain, key, '-float', value.toString()]);

  bool writeStringArray(String key, List<String> values) =>
      _run(['write', domain, key, '-array', ...values]);
}
