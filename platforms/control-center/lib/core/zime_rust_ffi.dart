import 'dart:convert';
import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart';

import 'zime_paths.dart';

typedef _FreeStrNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _FreeStrDart = void Function(ffi.Pointer<Utf8>);

typedef _NoArgStrNative = ffi.Pointer<Utf8> Function();
typedef _NoArgStrDart = ffi.Pointer<Utf8> Function();

typedef _OneArgStrNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _OneArgStrDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _TwoArgStrNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _TwoArgStrDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);

typedef _SavePhrasesNative = ffi.Int32 Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _SavePhrasesDart = int Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

typedef _BackupImportNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Int32,
  ffi.Int32,
);
typedef _BackupImportDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  int,
  int,
);

typedef _IntFromStrNative = ffi.Int32 Function(ffi.Pointer<Utf8>);
typedef _IntFromStrDart = int Function(ffi.Pointer<Utf8>);

typedef _GenPairingNative = ffi.Pointer<Utf8> Function(ffi.Uint32);
typedef _GenPairingDart = ffi.Pointer<Utf8> Function(int);
typedef _TwoArgIntNative = ffi.Int32 Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _TwoArgIntDart = int Function(ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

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

/// Dart FFI bridge into ZIME's shared Rust core (`shared/core` / `zime-core`).
class ZimeRustCore {
  static final ZimeRustCore instance = ZimeRustCore._();

  ffi.DynamicLibrary? _lib;
  String? _loadedPath;
  String? _loadError;
  _FreeStrDart? _freeStr;
  _NoArgStrDart? _coreVersion;
  _OneArgStrDart? _phrasesLoad;
  _SavePhrasesDart? _phrasesSave;
  _TwoArgStrDart? _voice;
  Map<String,dynamic> voice(String state, Map<String,dynamic> command) {
    final raw = _callTwo(_voice,state,jsonEncode(command));
    if(raw == null) throw StateError('语音学习引擎不可用，请更新 zime_core.dll');
    final data = jsonDecode(raw) as Map<String,dynamic>;
    if(data['error'] != null) throw StateError(data['error'].toString());
    return data;
  }

  _TwoArgStrDart? _aiPolishPrompt;
  _OneArgStrDart? _mergeStats;
  _GenPairingDart? _genPairing;
  _TwoArgStrDart? _clipboardProfileCreate;
  _OneArgStrDart? _clipboardProfileValidate;
  _TwoArgIntDart? _clipboardVerifyAuth;
  _IntFromStrDart? _phraseCodeValid;
  _TwoArgStrDart? _envelopeEncode;
  _TwoArgStrDart? _envelopeDecode;
  _TwoArgStrDart? _backupExport;
  _BackupImportDart? _backupImport;
  _OneArgStrDart? _statsDecode;
  _OneArgStrDart? _statsEncode;
  _OneArgStrDart? _statsMergeTexts;
  _OneArgStrDart? _statsMergeRecords;
  _TwoArgStrDart? _statsMergeBackup;
  _TwoArgStrDart? _statsMaxWith;

  bool get isLoaded => _lib != null;
  String get loadedLibraryPath => _loadedPath ?? '未加载（使用 Dart 兜底）';
  String? get loadError => _loadError;
  List<String> get searchedPaths => ZimePaths.coreLibraryCandidates();

  ZimeRustCore._() {
    _tryLoad();
  }

  void _tryLoad() {
    final errors = <String>[];
    for (final path in ZimePaths.coreLibraryCandidates()) {
      try {
        final lib = ffi.DynamicLibrary.open(path);
        final freeStr = lib.lookupFunction<_FreeStrNative, _FreeStrDart>(
          'zime_string_free',
        );
        final version = lib.lookupFunction<_NoArgStrNative, _NoArgStrDart>(
          'zime_core_version',
        );
        final loadPhrases = lib
            .lookupFunction<_OneArgStrNative, _OneArgStrDart>(
              'zime_phrases_load_json',
            );
        final savePhrases = lib
            .lookupFunction<_SavePhrasesNative, _SavePhrasesDart>(
              'zime_phrases_save_json',
            );
        if (lib.providesSymbol('zime_voice_memory')) {
          _voice = lib.lookupFunction<_TwoArgStrNative,_TwoArgStrDart>('zime_voice_memory');
        }
        final aiPrompt = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
          'zime_ai_polish_prompt',
        );
        final mergeStats = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>(
          'zime_typing_stats_merge_json',
        );
        final genPairing = lib
            .lookupFunction<_GenPairingNative, _GenPairingDart>(
              'zime_clipboard_generate_pairing_code',
            );
        _TwoArgStrDart? clipboardProfileCreate;
        _OneArgStrDart? clipboardProfileValidate;
        _TwoArgIntDart? clipboardVerifyAuth;
        try {
          clipboardProfileCreate = lib
              .lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
                'zime_clipboard_profile_create',
              );
          clipboardProfileValidate = lib
              .lookupFunction<_OneArgStrNative, _OneArgStrDart>(
                'zime_clipboard_profile_validate',
              );
          clipboardVerifyAuth = lib
              .lookupFunction<_TwoArgIntNative, _TwoArgIntDart>(
                'zime_clipboard_verify_basic_auth',
              );
        } catch (_) {}
        _IntFromStrDart? codeValid;
        try {
          codeValid = lib.lookupFunction<_IntFromStrNative, _IntFromStrDart>(
            'zime_phrase_code_valid',
          );
        } catch (_) {}
        _TwoArgStrDart? envelopeEncode;
        _TwoArgStrDart? envelopeDecode;
        try {
          envelopeEncode = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
            'zime_sync_envelope_encode_b64',
          );
          envelopeDecode = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
            'zime_sync_envelope_decode_b64',
          );
        } catch (_) {}
        _TwoArgStrDart? backupExport;
        _BackupImportDart? backupImport;
        try {
          backupExport = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
            'zime_backup_export_json',
          );
          backupImport = lib.lookupFunction<_BackupImportNative, _BackupImportDart>(
            'zime_backup_import_json',
          );
        } catch (_) {}
        _OneArgStrDart? statsDecode;
        _OneArgStrDart? statsEncode;
        _OneArgStrDart? statsMergeTexts;
        _OneArgStrDart? statsMergeRecords;
        _TwoArgStrDart? statsMergeBackup;
        _TwoArgStrDart? statsMaxWith;
        try {
          statsDecode = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>(
            'zime_typing_stats_decode_json',
          );
          statsEncode = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>(
            'zime_typing_stats_encode_text',
          );
          statsMergeTexts = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>(
            'zime_typing_stats_merge_texts_json',
          );
          statsMergeRecords = lib.lookupFunction<_OneArgStrNative, _OneArgStrDart>(
            'zime_typing_stats_merge_records_json',
          );
          statsMergeBackup = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
            'zime_typing_stats_merge_backup_json',
          );
          statsMaxWith = lib.lookupFunction<_TwoArgStrNative, _TwoArgStrDart>(
            'zime_typing_stats_max_with_json',
          );
        } catch (_) {}
        _lib = lib;
        _loadedPath = path;
        _freeStr = freeStr;
        _coreVersion = version;
        _phrasesLoad = loadPhrases;
        _phrasesSave = savePhrases;
        _aiPolishPrompt = aiPrompt;
        _mergeStats = mergeStats;
        _genPairing = genPairing;
        _clipboardProfileCreate = clipboardProfileCreate;
        _clipboardProfileValidate = clipboardProfileValidate;
        _clipboardVerifyAuth = clipboardVerifyAuth;
        _phraseCodeValid = codeValid;
        _envelopeEncode = envelopeEncode;
        _envelopeDecode = envelopeDecode;
        _backupExport = backupExport;
        _backupImport = backupImport;
        _statsDecode = statsDecode;
        _statsEncode = statsEncode;
        _statsMergeTexts = statsMergeTexts;
        _statsMergeRecords = statsMergeRecords;
        _statsMergeBackup = statsMergeBackup;
        _statsMaxWith = statsMaxWith;
        return;
      } catch (e) {
        errors.add('$path: $e');
      }
    }
    if (errors.isNotEmpty) {
      _loadError = errors.join('\n');
    }
  }

  void reload() {
    _lib = null;
    _loadedPath = null;
    _loadError = null;
    _freeStr = null;
    _coreVersion = null;
    _phrasesLoad = null;
    _phrasesSave = null;
    _aiPolishPrompt = null;
    _mergeStats = null;
    _genPairing = null;
    _clipboardProfileCreate = null;
    _clipboardProfileValidate = null;
    _clipboardVerifyAuth = null;
    _phraseCodeValid = null;
    _envelopeEncode = null;
    _envelopeDecode = null;
    _backupExport = null;
    _backupImport = null;
    _statsDecode = null;
    _statsEncode = null;
    _statsMergeTexts = null;
    _statsMergeRecords = null;
    _statsMergeBackup = null;
    _statsMaxWith = null;
    _tryLoad();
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

  String? createClipboardProfile(String text, {String? source}) {
    if (_clipboardProfileCreate == null) return null;
    final textPtr = text.toNativeUtf8();
    final sourcePtr = source == null
        ? ffi.nullptr.cast<Utf8>()
        : source.toNativeUtf8();
    try {
      final out = _takeRustString(
        _clipboardProfileCreate!(textPtr, sourcePtr),
      );
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    } finally {
      calloc.free(textPtr);
      if (source != null) calloc.free(sourcePtr);
    }
  }

  String? validateClipboardProfile(String profileJson) {
    return _callOne(_clipboardProfileValidate, profileJson);
  }

  bool verifyClipboardBasicAuth(String authHeader, String pairingCode) {
    if (_clipboardVerifyAuth == null) {
      if (pairingCode.length < 16 || pairingCode.length > 128) return false;
      final expected = base64Encode(utf8.encode('zime:$pairingCode'));
      final header = 'Basic $expected';
      if (authHeader.length != header.length) return false;
      var diff = 0;
      for (var i = 0; i < header.length; i++) {
        diff |= authHeader.codeUnitAt(i) ^ header.codeUnitAt(i);
      }
      return diff == 0;
    }
    final authPtr = authHeader.toNativeUtf8();
    final codePtr = pairingCode.toNativeUtf8();
    try {
      return _clipboardVerifyAuth!(authPtr, codePtr) != 0;
    } catch (_) {
      return false;
    } finally {
      calloc.free(authPtr);
      calloc.free(codePtr);
    }
  }

  bool get supportsClipboardProtocol =>
      _clipboardProfileCreate != null &&
      _clipboardProfileValidate != null &&
      _clipboardVerifyAuth != null;

  bool phraseCodeValid(String code) {
    if (_phraseCodeValid != null) {
      final ptr = code.toNativeUtf8();
      try {
        return _phraseCodeValid!(ptr) != 0;
      } finally {
        calloc.free(ptr);
      }
    }
    return RegExp(r'^[a-z]{1,32}$').hasMatch(code);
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

  String? mergeTypingStatsSnapshots(List<String> snapshots) {
    if (_mergeStats == null) return null;
    final ptr = jsonEncode(snapshots).toNativeUtf8();
    try {
      final out = _takeRustString(_mergeStats!(ptr));
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    } finally {
      calloc.free(ptr);
    }
  }

  bool get supportsTypingStatsCore =>
      _statsDecode != null &&
      _statsEncode != null &&
      _statsMergeTexts != null &&
      _statsMergeRecords != null;

  String? _callOne(_OneArgStrDart? fn, String arg) {
    if (fn == null) return null;
    final ptr = arg.toNativeUtf8();
    try {
      final out = _takeRustString(fn(ptr));
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    } finally {
      calloc.free(ptr);
    }
  }

  String? _callTwo(_TwoArgStrDart? fn, String a, String b) {
    if (fn == null) return null;
    final aPtr = a.toNativeUtf8();
    final bPtr = b.toNativeUtf8();
    try {
      final out = _takeRustString(fn(aPtr, bPtr));
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    } finally {
      calloc.free(aPtr);
      calloc.free(bPtr);
    }
  }

  String? decodeTypingStatsJson(String text) {
    return _callOne(_statsDecode, text);
  }

  String? encodeTypingStatsText(String recordJson) {
    return _callOne(_statsEncode, recordJson);
  }

  String? mergeTypingStatsTextsJson(List<String> texts) {
    return _callOne(_statsMergeTexts, jsonEncode(texts));
  }

  String? mergeTypingStatsRecordsJson(List<String> recordsJson) {
    return _callOne(
      _statsMergeRecords,
      '[${recordsJson.join(',')}]',
    );
  }

  Map<String, dynamic>? mergeTypingStatsBackupJson(
    String localJson,
    String backupJson,
  ) {
    final out = _callTwo(_statsMergeBackup, localJson, backupJson);
    if (out == null || out.isEmpty) return null;
    try {
      final decoded = jsonDecode(out);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  String? maxWithTypingStatsJson(String aJson, String bJson) {
    return _callTwo(_statsMaxWith, aJson, bJson);
  }

  bool get supportsSyncEnvelope =>
      _envelopeEncode != null && _envelopeDecode != null;

  /// Encodes UTF-8 JSON text into the cross-platform `ZIMEENC1` / Gzip wire envelope (base64).
  String? encodeSyncEnvelope(String plainJson, String passphrase) {
    if (_envelopeEncode == null) return null;
    final plainPtr = plainJson.toNativeUtf8();
    final passPtr = passphrase.toNativeUtf8();
    try {
      final out = _takeRustString(_envelopeEncode!(plainPtr, passPtr));
      return out.isEmpty ? null : out;
    } finally {
      calloc.free(plainPtr);
      calloc.free(passPtr);
    }
  }

  /// Decodes a base64 `ZIMEENC1` / Gzip envelope back into plain UTF-8 JSON text.
  ({bool ok, String? data, String? error}) decodeSyncEnvelope(
    String encodedBase64,
    String passphrase,
  ) {
    if (_envelopeDecode == null) {
      return (ok: false, data: null, error: 'Rust 核心未加载同步信封解码函数');
    }
    final encPtr = encodedBase64.toNativeUtf8();
    final passPtr = passphrase.toNativeUtf8();
    try {
      final raw = _takeRustString(_envelopeDecode!(encPtr, passPtr));
      if (raw.isEmpty) {
        return (ok: false, data: null, error: '同步信封解码返回为空');
      }
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['ok'] == true && map['data'] is String) {
        return (ok: true, data: map['data'] as String, error: null);
      }
      return (
        ok: false,
        data: null,
        error: (map['error'] ?? '同步信封解码失败').toString(),
      );
    } catch (e) {
      return (ok: false, data: null, error: '$e');
    } finally {
      calloc.free(encPtr);
      calloc.free(passPtr);
    }
  }

  List<ZimePhrase> loadPhrases(String userDir) {
    if (_phrasesLoad == null) return [];
    final dirPtr = userDir.toNativeUtf8();
    try {
      final raw = _takeRustString(_phrasesLoad!(dirPtr));
      if (raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => ZimePhrase.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    } finally {
      calloc.free(dirPtr);
    }
  }

  bool get supportsPortableBackup =>
      _backupExport != null && _backupImport != null;

  String? exportPortableBackup(String prefsJson, String userDir) {
    if (_backupExport == null) return null;
    final prefsPtr = prefsJson.toNativeUtf8();
    final dirPtr = userDir.toNativeUtf8();
    try {
      final out = _takeRustString(_backupExport!(prefsPtr, dirPtr));
      return out.isEmpty ? null : out;
    } finally {
      calloc.free(prefsPtr);
      calloc.free(dirPtr);
    }
  }

  Map<String, dynamic>? importPortableBackup(
    String backupJson,
    String userDir, {
    bool mergePhrases = true,
    bool mergeDictionaries = true,
  }) {
    if (_backupImport == null) return null;
    final jsonPtr = backupJson.toNativeUtf8();
    final dirPtr = userDir.toNativeUtf8();
    try {
      final out = _takeRustString(
        _backupImport!(
          jsonPtr,
          dirPtr,
          mergePhrases ? 1 : 0,
          mergeDictionaries ? 1 : 0,
        ),
      );
      if (out.isEmpty) return null;
      final decoded = jsonDecode(out);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    } finally {
      calloc.free(jsonPtr);
      calloc.free(dirPtr);
    }
  }

  bool savePhrases(String userDir, List<ZimePhrase> phrases) {
    if (_phrasesSave == null) return false;
    final dirPtr = userDir.toNativeUtf8();
    final jsonPtr = jsonEncode(phrases.map((e) => e.toJson()).toList())
        .toNativeUtf8();
    try {
      return _phrasesSave!(dirPtr, jsonPtr) == 0;
    } finally {
      calloc.free(dirPtr);
      calloc.free(jsonPtr);
    }
  }
}
