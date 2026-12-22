import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef _FreeStrNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _FreeStrDart = void Function(ffi.Pointer<Utf8>);

typedef _NoArgStrNative = ffi.Pointer<Utf8> Function();
typedef _NoArgStrDart = ffi.Pointer<Utf8> Function();

typedef _OneArgStrNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _OneArgStrDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _TwoArgStrNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);
typedef _TwoArgStrDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

typedef _SavePhrasesNative = ffi.Int32 Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);
typedef _SavePhrasesDart = int Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

typedef _GenPairingNative = ffi.Pointer<Utf8> Function(ffi.Uint32);
typedef _GenPairingDart = ffi.Pointer<Utf8> Function(int);

class ZimePhrase {
  final String code;
  final String text;
  final int? weight;

  const ZimePhrase({required this.code, required this.text, this.weight});

  factory ZimePhrase.fromJson(Map<String, dynamic> j) => ZimePhrase(
        code: (j['Code'] ?? '').toString(),
        text: (j['Text'] ?? '').toString(),
        weight: j['Weight'] is num ? (j['Weight'] as num).toInt() : null,
      );

  Map<String, dynamic> toJson() => {
        'Code': code,
        'Text': text,
        if (weight != null) 'Weight': weight,
      };
}

class MergedStatsSummary {
  final int totalChars;
  final int totalKeys;
  final int totalDeletes;
  final int bestSpeed;
  final List<int> hours;
  final int peerFileCount;

  const MergedStatsSummary({
    required this.totalChars,
    required this.totalKeys,
    required this.totalDeletes,
    required this.bestSpeed,
    required this.hours,
    required this.peerFileCount,
  });
}

/// Dart FFI bridge into ZIME's shared Rust core (`shared/core` / `zime-core`).
class ZimeRustCore {
  static final ZimeRustCore instance = ZimeRustCore._();

  ffi.DynamicLibrary? _lib;
  String? _loadedPath;
  _FreeStrDart? _freeStr;
  _NoArgStrDart? _coreVersion;
  _OneArgStrDart? _phrasesLoad;
  _SavePhrasesDart? _phrasesSave;
  _TwoArgStrDart? _aiPolishPrompt;
  _OneArgStrDart? _mergeStats;
  _GenPairingDart? _genPairing;

  bool get isLoaded => _lib != null;
  String get loadedLibraryPath => _loadedPath ?? '未加载（使用 Dart 兜底）';

  ZimeRustCore._() {
    _tryLoad();
  }

  void _tryLoad() {
    final candidates = <String>[];
    if (Platform.isMacOS) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      candidates.addAll([
        '$exeDir/../Frameworks/libzime_core.dylib',
        '${Directory.current.path}/../../shared/core/target/release/libzime_core.dylib',
        '${Platform.environment['HOME'] ?? ''}/Public/Code/shurufa/CyIME/shared/core/target/release/libzime_core.dylib',
        'libzime_core.dylib',
      ]);
    } else if (Platform.isAndroid || Platform.isLinux) {
      candidates.addAll(['libzime_core.so', 'libzime_core_jni.so']);
    } else if (Platform.isWindows) {
      candidates.add('zime_core.dll');
    }

    for (final path in candidates) {
      try {
        final lib = ffi.DynamicLibrary.open(path);
        _lib = lib;
        _loadedPath = path;
        _freeStr = lib.lookupFunction<_FreeStrNative, _FreeStrDart>('zime_string_free');
        _coreVersion = lib.lookupFunction<_NoArgStrNative, _NoArgStrDart>('zime_core_version');
        _phrasesLoad = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>('zime_phrases_load_json');
        _phrasesSave = lib.lookupFunction<_SavePhrasesNative, _SavePhrasesDart>('zime_phrases_save_json');
        _aiPolishPrompt = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>('zime_ai_polish_prompt');
        _mergeStats = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>('zime_typing_stats_merge_json');
        _genPairing = lib.lookupFunction<_GenPairingNative, _GenPairingDart>('zime_clipboard_generate_pairing_code');
        return;
      } catch (_) {}
    }
  }

  String _takeRustString(ffi.Pointer<Utf8> ptr) {
    if (ptr == ffi.nullptr) return '';
    try {
      return ptr.toDartString();
    } finally {
      _freeStr?.call(ptr);
    }
  }

  String coreVersion() {
    if (_coreVersion == null) return 'fallback (Dart)';
    return _takeRustString(_coreVersion!());
  }

  String generatePairingCode({int length = 24}) {
    if (_genPairing != null) {
      final s = _takeRustString(_genPairing!(length));
      if (s.isNotEmpty) return s;
    }
    return 'ZIME-${DateTime.now().millisecondsSinceEpoch}';
  }

  String aiPolishPrompt(String styleId, List<String> hotwords) {
    if (_aiPolishPrompt == null) return 'Rust 核心未加载，使用默认提示词（$styleId）';
    final sPtr = styleId.toNativeUtf8();
    final hPtr = jsonEncode(hotwords).toNativeUtf8();
    try {
      return _takeRustString(_aiPolishPrompt!(sPtr, hPtr));
    } finally {
      calloc.free(sPtr);
      calloc.free(hPtr);
    }
  }

  static String defaultUserDataDir() {
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';
    if (Platform.isMacOS) return '$home/Library/ZIME';
    if (Platform.isWindows) return '${Platform.environment['APPDATA'] ?? home}\\ZIME';
    return '$home/.local/share/zime';
  }

  List<ZimePhrase> loadPhrases(String userDir) {
    if (_phrasesLoad == null) return [];
    final dirPtr = userDir.toNativeUtf8();
    try {
      final raw = _takeRustString(_phrasesLoad!(dirPtr));
      if (raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => ZimePhrase.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    } finally {
      calloc.free(dirPtr);
    }
  }

  bool savePhrases(String userDir, List<ZimePhrase> phrases) {
    if (_phrasesSave == null) return false;
    final dirPtr = userDir.toNativeUtf8();
    final jsonPtr = jsonEncode(phrases.map((e) => e.toJson()).toList()).toNativeUtf8();
    try {
      return _phrasesSave!(dirPtr, jsonPtr) == 0;
    } finally {
      calloc.free(dirPtr);
      calloc.free(jsonPtr);
    }
  }

  MergedStatsSummary loadMergedTypingStats(String userDir) {
    final snapshots = <String>[];
    final macFile = File('$userDir/typing_stats_mac.txt');
    if (macFile.existsSync()) {
      snapshots.add(macFile.readAsStringSync());
    }
    int peerCount = 0;
    final peersDir = Directory('$userDir/typing_stats_peers');
    if (peersDir.existsSync()) {
      for (final entity in peersDir.listSync()) {
        if (entity is File && entity.path.endsWith('.txt')) {
          snapshots.add(entity.readAsStringSync());
          peerCount++;
        }
      }
    }
    String mergedText = '';
    if (_mergeStats != null && snapshots.isNotEmpty) {
      final ptr = jsonEncode(snapshots).toNativeUtf8();
      try {
        mergedText = _takeRustString(_mergeStats!(ptr));
      } finally {
        calloc.free(ptr);
      }
    } else if (snapshots.isNotEmpty) {
      mergedText = snapshots.first;
    }

    int chars = 0, keys = 0, deletes = 0, bestSpeed = 0;
    final hours = List<int>.filled(24, 0);
    for (final line in const LineSplitter().convert(mergedText)) {
      final eq = line.indexOf('=');
      if (eq <= 0) continue;
      final k = line.substring(0, eq);
      final v = line.substring(eq + 1);
      if (k == 'total') {
        final parts = v.split(',').map((s) => int.tryParse(s.trim()) ?? 0).toList();
        if (parts.isNotEmpty) chars = parts[0];
        if (parts.length > 1) keys = parts[1];
        if (parts.length > 2) deletes = parts[2];
      } else if (k == 'best2') {
        bestSpeed = int.tryParse(v.trim()) ?? 0;
      } else if (k == 'hours') {
        final parts = v.split(',').map((s) => int.tryParse(s.trim()) ?? 0).toList();
        for (int i = 0; i < 24 && i < parts.length; i++) {
          hours[i] = parts[i];
        }
      }
    }
    return MergedStatsSummary(
      totalChars: chars,
      totalKeys: keys,
      totalDeletes: deletes,
      bestSpeed: bestSpeed,
      hours: hours,
      peerFileCount: peerCount,
    );
  }
}
