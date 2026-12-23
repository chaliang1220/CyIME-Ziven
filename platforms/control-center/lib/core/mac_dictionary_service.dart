import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../dictionary/dictionary_host.dart';
import '../dictionary/models/dictionary_settings.dart';
import 'cell_dictionary_catalog.dart';
import 'dictionary_formats.dart';
import 'dictionary_repository.dart';
import 'file_picker.dart';
import 'learned_words.dart';
import 'native_bridge.dart';
import 'zime_paths.dart';
import 'zime_rust_ffi.dart';

const _phraseLineBreak = '\u2028';
const _pinFileName = 'zime_pins.txt';
const _hiddenFileName = 'zime-hidden-candidates.txt';
const _schemaStart = '# BEGIN ZIME DICTIONARY';
const _schemaEnd = '# END ZIME DICTIONARY';

class _PinRecord {
  final String code;
  final String word;
  final int place;
  final String schema;
  final int pinnedAt;
  _PinRecord({
    required this.code,
    required this.word,
    required this.place,
    required this.schema,
    required this.pinnedAt,
  });
}

class _Installed {
  final String id;
  final String name;
  final String category;
  final int count;
  final int skipped;
  final String sourceUrl;
  final String sha256;
  final int english;
  final int stroke;
  final int annotated;
  final int known;
  final bool readingsChecked;
  final bool weightsKept;
  final int weightFormat;
  const _Installed({
    required this.id,
    required this.name,
    required this.category,
    required this.count,
    this.skipped = 0,
    this.sourceUrl = '',
    required this.sha256,
    this.english = 0,
    this.stroke = 0,
    this.annotated = 0,
    this.known = 0,
    this.readingsChecked = false,
    this.weightsKept = true,
    this.weightFormat = 3,
  });
  factory _Installed.fromJson(Map<String, dynamic> j) => _Installed(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
        count: (j['count'] as num?)?.toInt() ?? 0,
        skipped: (j['skipped'] as num?)?.toInt() ?? 0,
        sourceUrl: (j['sourceUrl'] ?? '').toString(),
        sha256: (j['sha256'] ?? '').toString(),
        english: (j['english'] as num?)?.toInt() ?? 0,
        stroke: (j['stroke'] as num?)?.toInt() ?? 0,
        annotated: (j['annotated'] as num?)?.toInt() ?? 0,
        known: (j['known'] as num?)?.toInt() ?? 0,
        readingsChecked: j['readingsChecked'] == true,
        weightsKept: j['weightsKept'] != false,
        weightFormat: (j['weightFormat'] as num?)?.toInt() ?? 3,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'count': count,
        'skipped': skipped,
        'sourceUrl': sourceUrl,
        'sha256': sha256,
        'english': english,
        'stroke': stroke,
        'annotated': annotated,
        'known': known,
        'readingsChecked': readingsChecked,
        'weightsKept': weightsKept,
        'weightFormat': weightFormat,
      };
  InstalledCellDictionary toModel() => InstalledCellDictionary(
        id: id,
        name: name,
        category: category,
        count: count,
        skipped: skipped,
        sourceUrl: sourceUrl,
        sha256: sha256,
        english: english,
        stroke: stroke,
        annotated: annotated,
        known: known,
        readingsChecked: readingsChecked,
        weightsKept: weightsKept,
        weightFormat: weightFormat,
      );
}

class _CellState {
  List<_Installed> installed;
  Set<String> selected;
  Set<String> applied;
  Set<String> seeded;
  bool selectedEnglish;
  bool appliedEnglish;
  bool autoUpdate;
  int downloadedWordRevision;
  int appliedWordRevision;
  _CellState({
    required this.installed,
    required this.selected,
    required this.applied,
    required this.seeded,
    this.selectedEnglish = false,
    this.appliedEnglish = false,
    this.autoUpdate = true,
    this.downloadedWordRevision = 0,
    this.appliedWordRevision = 0,
  });
  factory _CellState.fromJson(Map<String, dynamic> j) => _CellState(
        installed: ((j['installed'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => _Installed.fromJson(Map<String, dynamic>.from(m)))
            .toList(),
        selected: ((j['selected'] as List?) ?? const [])
            .map((e) => e.toString())
            .toSet(),
        applied: ((j['applied'] as List?) ?? const [])
            .map((e) => e.toString())
            .toSet(),
        seeded: ((j['seeded'] as List?) ?? const [])
            .map((e) => e.toString())
            .toSet(),
        selectedEnglish: j['selectedEnglish'] == true,
        appliedEnglish: j['appliedEnglish'] == true,
        autoUpdate: j['autoUpdate'] != false,
        downloadedWordRevision:
            (j['downloadedWordRevision'] as num?)?.toInt() ?? 0,
        appliedWordRevision: (j['appliedWordRevision'] as num?)?.toInt() ?? 0,
      );
  Map<String, dynamic> toJson() => {
        'installed': installed.map((e) => e.toJson()).toList(),
        'selected': selected.toList(),
        'applied': applied.toList(),
        'seeded': seeded.toList(),
        'selectedEnglish': selectedEnglish,
        'appliedEnglish': appliedEnglish,
        'autoUpdate': autoUpdate,
        'downloadedWordRevision': downloadedWordRevision,
        'appliedWordRevision': appliedWordRevision,
      };
  bool get pending =>
      !_setEquals(selected, applied) ||
      selectedEnglish != appliedEnglish ||
      downloadedWordRevision != appliedWordRevision;
}

bool _setEquals(Set<String> a, Set<String> b) =>
    a.length == b.length && a.every(b.contains);

List<String> _readLines(File file) {
  if (!file.existsSync()) return const [];
  try {
    return decodeTextBytes(file.readAsBytesSync())
        .replaceAll('\r\n', '\n')
        .split('\n');
  } catch (_) {
    return const [];
  }
}

Future<void> _writeTextAtomic(String path, String text) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final tmp = File('$path.tmp');
  await tmp.writeAsString(text, flush: true);
  try {
    await tmp.rename(path);
  } catch (_) {
    await tmp.copy(path);
    try {
      await tmp.delete();
    } catch (_) {}
  }
}

String _sha256File(String path) {
  try {
    final res = Process.runSync('/usr/bin/shasum', ['-a', '256', path]);
    if (res.exitCode == 0) {
      final out = (res.stdout as String).trim().split(RegExp(r'\s+'));
      if (out.isNotEmpty && out.first.length == 64) return out.first;
    }
  } catch (_) {}
  return DateTime.now().microsecondsSinceEpoch.toRadixString(16).padLeft(24, '0');
}

String _phraseKey(String code) =>
    code.trim().toLowerCase().replaceAll(' ', '').replaceAll("'", '');

bool _phraseCodeValid(String code) =>
    RegExp(r'^[a-z]{1,32}$').hasMatch(code.toLowerCase());

String _sanitizeIdPart(String raw) {
  final s = raw.replaceAll(RegExp(r'[^a-z0-9]'), '');
  return s.isEmpty ? 'x' : s;
}

final RegExp _managedBlockPattern = RegExp(
  '^[ \\t]*${RegExp.escape(_schemaStart)}[^\\n]*\\n'
  '[\\s\\S]*?^[ \\t]*${RegExp.escape(_schemaEnd)}[^\\n]*\\n?',
  multiLine: true,
);

class MacDictionaryService implements DictionaryHost {
  MacDictionaryService({
    String? userDir,
    String? sharedDir,
    this.redeploy = true,
  }) : userDir = userDir ?? ZimePaths.userDataDir,
       sharedDir = sharedDir ?? ZimePaths.resolveSharedDataDir();

  final String userDir;
  final String sharedDir;
  final bool redeploy;
  final ZimeRustCore _rust = ZimeRustCore.instance;

  String get _stateDir => '$userDir/cell-dictionaries';
  String get _statePath => '$_stateDir/state.json';
  String get _pinsPath => '$userDir/$_pinFileName';
  String get _hiddenPath => '$userDir/$_hiddenFileName';

  // ---------------------------------------------------------------------------
  // Phrases & pins

  List<ZimePhrase> _loadPhrasesInternal() {
    var list = _rust.loadPhrases(userDir);
    if (list.isEmpty) {
      final file = File('$userDir/custom_phrase.txt');
      if (file.existsSync()) {
        final out = <ZimePhrase>[];
        final seen = <String>{};
        for (final raw in _readLines(file)) {
          final line = raw.trim();
          if (line.isEmpty || line.startsWith('#')) continue;
          final parts = line.split('\t');
          if (parts.length < 2) continue;
          final text = parts[0];
          final code = parts[1].trim().toLowerCase();
          final weight = parts.length >= 3 ? int.tryParse(parts[2]) : null;
          if (!_phraseCodeValid(code) || text.isEmpty) continue;
          if (seen.add('$code\t$text')) {
            out.add(ZimePhrase(code: code, text: text, weight: weight));
          }
        }
        list = out;
      }
    }
    return list;
  }

  bool _savePhrasesInternal(List<ZimePhrase> phrases) {
    if (_rust.savePhrases(userDir, phrases)) return true;
    final lines = <String>[
      '# Rime table',
      '# coding: utf-8',
      '#@db_name\tcustom_phrase.txt',
      '',
    ];
    for (final p in phrases) {
      lines.add(
        '${p.text.replaceAll(RegExp(r'[\r\n\t]'), '')}\t${p.code}\t${p.weight ?? 1}',
      );
    }
    try {
      File('$userDir/custom_phrase.txt').writeAsStringSync('${lines.join('\n')}\n');
      return true;
    } catch (_) {
      return false;
    }
  }

  List<_PinRecord> _loadPins() {
    final out = <_PinRecord>[];
    for (final raw in _readLines(File(_pinsPath))) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split('\t');
      if (parts.length < 4) continue;
      final code = parts[0];
      final word = parts[1];
      if (code.isEmpty || word.isEmpty) continue;
      out.add(
        _PinRecord(
          code: code,
          word: word,
          pinnedAt: int.tryParse(parts[2]) ?? 0,
          place: int.tryParse(parts[3]) ?? 0,
          schema: parts.length > 4 ? parts[4] : '',
        ),
      );
    }
    return out;
  }

  Future<void> _savePins(List<_PinRecord> pins) async {
    final buf = StringBuffer();
    for (final p in pins) {
      buf.writeln('${p.code}\t${p.word}\t${p.pinnedAt}\t${p.place}\t${p.schema}');
    }
    await _writeTextAtomic(_pinsPath, buf.toString());
    await _applySchemaPatches();
  }

  List<String> _schemaIdsWithPinFilter() {
    final out = <String>[];
    final dir = Directory(sharedDir);
    if (!dir.existsSync()) return out;
    try {
      for (final f in dir.listSync()) {
        if (f is! File || !f.path.endsWith('.schema.yaml')) continue;
        try {
          final text = f.readAsStringSync();
          if (text.contains('lua_filter@*pin_cand_filter')) {
            final name = f.uri.pathSegments.last;
            out.add(name.substring(0, name.length - '.schema.yaml'.length));
          }
        } catch (_) {}
      }
    } catch (_) {}
    return out;
  }

  String _patchSchemaText(String original, List<String> managedLines) {
    var base = original.replaceAll(_managedBlockPattern, '');
    if (managedLines.isEmpty) return base;
    final body = StringBuffer()
      ..writeln('  $_schemaStart')
      ..writeln('  # Managed by ZIME macOS Hub; edits here are replaced.');
    for (final line in managedLines) {
      body.writeln('  $line');
    }
    body.writeln('  $_schemaEnd');
    final patchLine = RegExp(r'^patch:[ \t]*(?:#[^\n]*)?\n', multiLine: true).firstMatch(base);
    if (patchLine != null) {
      final at = patchLine.end;
      return '${base.substring(0, at)}$body${base.substring(at)}';
    }
    final trimmed = base.trimRight();
    final lead = trimmed.isEmpty
        ? ''
        : (trimmed.endsWith('\n') ? trimmed : '$trimmed\n');
    return '${lead}patch:\n$body';
  }

  ({bool enabled, List<String> words}) _appliedEnglishWords() {
    final words = <String>[];
    final seen = <String>{};
    var enabled = false;
    try {
      final f = File(_statePath);
      if (f.existsSync()) {
        final map = jsonDecode(f.readAsStringSync());
        if (map is Map<String, dynamic> && map['appliedEnglish'] == true) {
          enabled = true;
          final ids = (map['applied'] as List? ?? const [])
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList();
          for (final id in ids) {
            final en = File('$userDir/cell_$id.en.txt');
            if (!en.existsSync()) continue;
            for (final raw in _readLines(en)) {
              final word = raw.trim();
              if (word.isNotEmpty && seen.add(word.toLowerCase())) words.add(word);
            }
          }
        }
      }
    } catch (_) {}
    return (enabled: enabled, words: words);
  }

  Future<void> _writeIfChanged(File file, String text) async {
    if (file.existsSync()) {
      try {
        if (file.readAsStringSync() == text) return;
      } catch (_) {}
    }
    await file.writeAsString(text, flush: true);
  }

  Future<void> _applyEnglishCellTable({
    required bool enabled,
    required List<String> words,
  }) async {
    final dictFile = File('$userDir/user_zime_cells_en26.dict.yaml');
    final schemaFile = File('$userDir/user_zime_cells_en26.schema.yaml');
    if (!enabled || words.isEmpty) {
      for (final f in [dictFile, schemaFile]) {
        if (f.existsSync()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      return;
    }
    final dict = StringBuffer()
      ..writeln('# Imported dictionary English words; managed by ZIME')
      ..writeln('---')
      ..writeln('name: user_zime_cells_en26')
      ..writeln('version: "1"')
      ..writeln('sort: by_weight')
      ..writeln('...');
    var count = 0;
    for (final word in words) {
      final code = word
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (code.length < 2) continue;
      dict.writeln('${word.replaceAll(RegExp(r'[\t\r\n]'), '')}\t$code\t100');
      count++;
    }
    if (count == 0) {
      for (final f in [dictFile, schemaFile]) {
        if (f.existsSync()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      return;
    }
    await _writeIfChanged(dictFile, dict.toString());
    await _writeIfChanged(
      schemaFile,
      '''# Internal dependency for English words from imported dictionaries; managed by ZIME
schema:
  schema_id: user_zime_cells_en26
  name: 导入词库英文依赖
  version: "1"
engine:
  processors: [speller, selector, express_editor]
  segmentors: [abc_segmentor]
  translators: [table_translator]
speller:
  alphabet: "zyxwvutsrqponmlkjihgfedcba9876543210"
  algebra: []
translator:
  dictionary: user_zime_cells_en26
  enable_completion: false
  enable_sentence: false
''',
    );
  }

  Future<void> _applySchemaPatches() async {
    final pins = _loadPins();
    final hiddenCount = _readLines(File(_hiddenPath))
        .where((l) => l.trim().isNotEmpty)
        .length;
    final schemaIds = _schemaIdsWithPinFilter();
    if (schemaIds.isEmpty) return;
    final english = _appliedEnglishWords();
    await _applyEnglishCellTable(
      enabled: english.enabled,
      words: english.words,
    );
    final grouped = <String, List<_PinRecord>>{};
    for (final p in pins) {
      if (p.word.trim().isEmpty) continue;
      final key = p.code.trim().replaceAll("'", '');
      grouped.putIfAbsent(key, () => []).add(p);
    }
    final managed = <String>[];
    if (grouped.isNotEmpty) {
      managed.add('pin_cand_filter:');
      final keys = grouped.keys.toList()..sort();
      for (final key in keys) {
        final list = grouped[key]!
          ..sort((a, b) {
            final pa = a.place == 0 ? 0 : a.place;
            final pb = b.place == 0 ? 0 : b.place;
            if (pa != pb) return pa.compareTo(pb);
            return a.pinnedAt.compareTo(b.pinnedAt);
          });
        final words = <String>[];
        for (final p in list) {
          if (!words.contains(p.word)) words.add(p.word);
        }
        final value = '$key\t${words.join(' ')}'
            .replaceAll('\\', '\\\\')
            .replaceAll('"', '\\"')
            .replaceAll('\t', '\\t');
        managed.add('  - "$value"');
      }
    }
    if (hiddenCount > 0) {
      managed.add('engine/filters/+:');
      managed.add('  - lua_filter@*zime_hidden_filter');
    }
    final addEnglish = english.enabled && english.words.isNotEmpty;
    final englishBlock = <String>[
      '"schema/dependencies/+":',
      '  - user_zime_cells_en26',
      '"engine/translators/+":',
      '  - table_translator@zime_cells_en',
      'zime_cells_en:',
      '  dictionary: user_zime_cells_en26',
      '  enable_sentence: false',
      '  enable_user_dict: false',
      '  initial_quality: 1.15',
      '  comment_format:',
      '    - "xform/.*//"',
    ];
    for (final schemaId in schemaIds) {
      final file = File('$userDir/$schemaId.custom.yaml');
      var original = '';
      if (file.existsSync()) {
        try {
          original = file.readAsStringSync();
        } catch (_) {}
      }
      final withoutManaged = original.replaceAll(_managedBlockPattern, '');
      final hasExistingPin = RegExp(r'^[ \t]*pin_cand_filter:', multiLine: true)
          .hasMatch(withoutManaged);
      final hasExistingFilters =
          RegExp(r'^[ \t]*"?engine/filters/\+"?\s*:', multiLine: true).hasMatch(withoutManaged);
      final usable = <String>[];
      for (var i = 0; i < managed.length; i++) {
        final line = managed[i];
        if (line == 'pin_cand_filter:' && hasExistingPin) {
          while (i + 1 < managed.length && managed[i + 1].startsWith('  - ')) {
            i++;
          }
          continue;
        }
        if (line == 'engine/filters/+:' && hasExistingFilters) {
          if (i + 1 < managed.length && managed[i + 1].startsWith('  - ')) i++;
          continue;
        }
        usable.add(line);
      }
      if (addEnglish && schemaId == 'rime_ice') {
        final hasEnglishConflict = RegExp(
          r'^[ \t]*"?schema/dependencies/\+"?\s*:|^[ \t]*"?engine/translators/\+"?\s*:|^[ \t]*zime_cells_en\s*:',
          multiLine: true,
        ).hasMatch(withoutManaged);
        if (!hasEnglishConflict) usable.addAll(englishBlock);
      }
      final patched = _patchSchemaText(original, usable);
      if (patched == original) continue;
      if (usable.isEmpty && original.isEmpty) continue;
      await _writeTextAtomic(file.path, patched);
    }
  }

  static String _placeText(int place) => place == 0 ? '排第一' : '第 $place 位';

  static String _legacyGroup(String code) {
    if (code.isNotEmpty && RegExp(r'^\d+$').hasMatch(code)) return '中文九键';
    if (RegExp(r'[A-Z]').hasMatch(code)) return '中文14键';
    return '字母键盘（旧）';
  }

  DictionaryPhrasesData _phrasesData({String? message}) {
    final phrases = _loadPhrasesInternal();
    final pins = _loadPins();
    final entries = <DictionaryPhraseEntry>[];
    final phraseCodesByWord = <String, Set<String>>{};
    for (final p in phrases) {
      final word = p.text;
      entries.add(
        DictionaryPhraseEntry(
          word: word,
          shownWord: word.replaceAll(_phraseLineBreak, '↵'),
          typedWord: word.replaceAll(_phraseLineBreak, '\n'),
          code: p.code,
          weight: p.weight,
        ),
      );
      phraseCodesByWord.putIfAbsent(word, () => <String>{}).add(_phraseKey(p.code));
    }
    final phrasePins = <_PinRecord>[];
    final ownPins = <_PinRecord>[];
    for (final pin in pins) {
      final codes = phraseCodesByWord[pin.word];
      if (pin.schema.isEmpty && codes != null && codes.contains(_phraseKey(pin.code))) {
        phrasePins.add(pin);
      } else {
        ownPins.add(pin);
      }
    }
    final rows = <DictionaryPinRow>[];
    final grouped = <String, List<_PinRecord>>{};
    for (final pin in phrasePins) {
      grouped.putIfAbsent('${pin.word}\u0001${pin.place}', () => []).add(pin);
    }
    for (final group in grouped.values) {
      final word = group.first.word;
      final place = group.first.place;
      final codes = group.map((p) => p.code).toSet().toList()..sort();
      rows.add(
        DictionaryPinRow(
          word: word,
          shownWord: word.replaceAll(_phraseLineBreak, '↵'),
          codes: codes,
          place: place,
          group: '我的短语',
          detail: '我的短语 · 编码 ${codes.join(' / ')} · ${_placeText(place)}',
          pins: [
            for (final p in group)
              DictionaryPin(
                code: p.code,
                word: p.word,
                place: p.place,
                schema: p.schema,
              ),
          ],
        ),
      );
    }
    for (final pin in ownPins) {
      final group = pin.schema.isEmpty ? _legacyGroup(pin.code) : '全拼';
      rows.add(
        DictionaryPinRow(
          word: pin.word,
          shownWord: pin.word,
          codes: [pin.code],
          place: pin.place,
          group: group,
          detail: '编码 ${pin.code} · $group · ${_placeText(pin.place)}',
          pins: [
            DictionaryPin(
              code: pin.code,
              word: pin.word,
              place: pin.place,
              schema: pin.schema,
            ),
          ],
        ),
      );
    }
    rows.sort((a, b) {
      int ga() => a.group == '我的短语' ? 0 : (a.group == '字母键盘（旧）' ? 2 : 1);
      int gb() => b.group == '我的短语' ? 0 : (b.group == '字母键盘（旧）' ? 2 : 1);
      if (ga() != gb()) return ga().compareTo(gb());
      if (a.group != b.group) return a.group.compareTo(b.group);
      final ca = a.codes.isEmpty ? '' : a.codes.first;
      final cb = b.codes.isEmpty ? '' : b.codes.first;
      final c = ca.compareTo(cb);
      return c != 0 ? c : a.place.compareTo(b.place);
    });
    final groups = <String>[];
    for (final r in rows) {
      if (!groups.contains(r.group)) groups.add(r.group);
    }
    return DictionaryPhrasesData(
      entries: entries,
      pinRows: rows,
      pinGroups: groups,
      currentPinGroup: '我的短语',
      importMessage: message,
    );
  }

  void _setPhrasePin(List<_PinRecord> pins, String word, String code, int? place) {
    final key = _phraseKey(code);
    pins.removeWhere(
      (p) =>
          p.word == word &&
          (_phraseKey(p.code) == key || p.schema.isEmpty && p.code == code),
    );
    if (place != null && place >= 1 && place <= 27) {
      pins.add(
        _PinRecord(
          code: key,
          word: word,
          pinnedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          place: place,
          schema: '',
        ),
      );
    }
  }

  @override
  Future<DictionaryPhrasesData> getDictionaryPhrases() async => _phrasesData();

  @override
  Future<DictionaryPhrasesData> addPhrase({
    required String word,
    required String code,
    int? weight,
    int? place,
  }) async {
    final text = word.trim().replaceAll('\r\n', '\n').replaceAll('\n', _phraseLineBreak);
    final cleanCode = code.trim().toLowerCase();
    if (text.isEmpty) throw const FormatException('短语内容不能为空');
    if (!_phraseCodeValid(cleanCode)) {
      throw const FormatException('编码只能使用小写字母（1–32 个）');
    }
    if (place != null && (place < 1 || place > 27)) {
      throw const FormatException('固定位置只能是 1–27');
    }
    final phrases = _loadPhrasesInternal();
    if (phrases.any((p) => p.code == cleanCode && p.text == text)) {
      throw const FormatException('相同编码和内容的短语已存在');
    }
    phrases.add(ZimePhrase(code: cleanCode, text: text, weight: weight));
    if (!_savePhrasesInternal(phrases)) throw const FormatException('写入短语失败');
    final pins = _loadPins();
    _setPhrasePin(pins, text, cleanCode, place);
    await _savePins(pins);
    if (redeploy) await ZimeNativeBridge.redeployRime();
    return _phrasesData();
  }

  @override
  Future<DictionaryPhrasesData> updatePhrase({
    required int index,
    required String word,
    required String code,
    int? weight,
    int? place,
  }) async {
    final phrases = _loadPhrasesInternal();
    if (index < 0 || index >= phrases.length) {
      throw const FormatException('短语已不存在，请刷新');
    }
    final text = word.trim().replaceAll('\r\n', '\n').replaceAll('\n', _phraseLineBreak);
    final cleanCode = code.trim().toLowerCase();
    if (text.isEmpty) throw const FormatException('短语内容不能为空');
    if (!_phraseCodeValid(cleanCode)) {
      throw const FormatException('编码只能使用小写字母（1–32 个）');
    }
    if (place != null && (place < 1 || place > 27)) {
      throw const FormatException('固定位置只能是 1–27');
    }
    final old = phrases[index];
    phrases[index] = ZimePhrase(code: cleanCode, text: text, weight: weight);
    if (!_savePhrasesInternal(phrases)) throw const FormatException('写入短语失败');
    final pins = _loadPins();
    pins.removeWhere(
      (p) => p.schema.isEmpty && p.word == old.text && _phraseKey(p.code) == _phraseKey(old.code),
    );
    _setPhrasePin(pins, text, cleanCode, place);
    await _savePins(pins);
    if (redeploy) await ZimeNativeBridge.redeployRime();
    return _phrasesData();
  }

  @override
  Future<DictionaryPhrasesData> deletePhrase(int index) async {
    final phrases = _loadPhrasesInternal();
    if (index < 0 || index >= phrases.length) {
      throw const FormatException('短语已不存在，请刷新');
    }
    final old = phrases.removeAt(index);
    if (!_savePhrasesInternal(phrases)) throw const FormatException('写入短语失败');
    final pins = _loadPins();
    pins.removeWhere(
      (p) => p.schema.isEmpty && p.word == old.text && _phraseKey(p.code) == _phraseKey(old.code),
    );
    await _savePins(pins);
    if (redeploy) await ZimeNativeBridge.redeployRime();
    return _phrasesData();
  }

  @override
  Future<DictionaryPhrasesData> unpinPins(List<DictionaryPin> targets) async {
    final pins = _loadPins();
    final before = pins.length;
    pins.removeWhere((p) {
      for (final t in targets) {
        if (p.code == t.code &&
            p.word == t.word &&
            p.place == t.place &&
            p.schema == t.schema) {
          return true;
        }
      }
      return false;
    });
    if (pins.length != before) {
      await _savePins(pins);
      if (redeploy) await ZimeNativeBridge.redeployRime();
    }
    return _phrasesData();
  }

  @override
  Future<DictionaryPhrasesData> importPhrases() async {
    final source = await pickLocalFile(title: '选择短语文件');
    if (source == null) return _phrasesData();
    if (!File(source).existsSync()) throw const FormatException('文件不存在');
    final lines = decodeTextBytes(File(source).readAsBytesSync())
        .replaceAll('\r\n', '\n')
        .split('\n');
    final parsed = <({String word, String code, int? weight, int? place})>[];
    var badPlaces = 0;
    var skipped = 0;
    var gboard = false;
    final sogou = RegExp(r"([A-Za-z][A-Za-z']*),(\d+)=(.+)");
    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i].trim();
      if (raw.isEmpty) continue;
      if (i == 0 && raw.startsWith('# Gboard Dictionary')) {
        gboard = true;
        continue;
      }
      if (raw.startsWith('#') || raw.startsWith(';')) continue;
      String? word;
      String? code;
      int? weight;
      int? place;
      if (gboard) {
        final cols = raw.split('\t');
        if (cols.length >= 2) {
          code = cols[0].trim().toLowerCase();
          word = cols[1].trim();
        }
      } else {
        final sm = sogou.firstMatch(raw);
        if (sm != null) {
          code = sm.group(1)!.toLowerCase();
          place = int.tryParse(sm.group(2)!);
          word = sm.group(3)!.trim();
        } else {
          final cols = raw.split('\t');
          if (cols.length == 1) {
            final c = raw.split(',');
            if (c.length >= 2) {
              word = c[0].trim();
              code = c[1].trim().toLowerCase();
              if (c.length >= 3 && c[2].trim().isNotEmpty) weight = int.tryParse(c[2].trim());
              if (c.length >= 4 && c[3].trim().isNotEmpty) place = int.tryParse(c[3].trim());
            }
          } else {
            word = cols[0].trim();
            code = cols[1].trim().toLowerCase();
            if (cols.length >= 3 && cols[2].trim().isNotEmpty) weight = int.tryParse(cols[2].trim());
            if (cols.length >= 4 && cols[3].trim().isNotEmpty) place = int.tryParse(cols[3].trim());
          }
        }
      }
      if (word == null || word.isEmpty || code == null || code.isEmpty) {
        skipped++;
        continue;
      }
      if (!_phraseCodeValid(code)) {
        skipped++;
        continue;
      }
      if (place != null && (place < 1 || place > 27)) {
        badPlaces++;
        place = null;
      }
      parsed.add((word: word, code: code, weight: weight, place: place));
    }
    final phrases = _loadPhrasesInternal();
    final pins = _loadPins();
    var updated = 0;
    var added = 0;
    for (final item in parsed) {
      final text = item.word.replaceAll('\r\n', '\n').replaceAll('\n', _phraseLineBreak);
      final existing = phrases.indexWhere((p) => p.code == item.code && p.text == text);
      if (existing >= 0) {
        phrases[existing] = ZimePhrase(
          code: item.code,
          text: text,
          weight: item.weight ?? phrases[existing].weight,
        );
        updated++;
      } else {
        phrases.add(ZimePhrase(code: item.code, text: text, weight: item.weight));
        added++;
      }
      if (item.place != null) _setPhrasePin(pins, text, item.code, item.place);
    }
    if (parsed.isNotEmpty) {
      if (!_savePhrasesInternal(phrases)) throw const FormatException('写入短语失败');
      await _savePins(pins);
      if (redeploy) await ZimeNativeBridge.redeployRime();
    }
    final parts = <String>[];
    if (added > 0) parts.add('新增 $added 条');
    if (updated > 0) parts.add('更新 $updated 条');
    if (skipped > 0) parts.add('跳过 $skipped 行');
    if (badPlaces > 0) parts.add('$badPlaces 个固定位置无效');
    final message = parts.isEmpty ? '没有读到可导入的短语' : '已导入：${parts.join('，')}';
    return _phrasesData(message: message);
  }

  @override
  Future<DictionaryPhrasesData> exportPhrases() async {
    final phrases = _loadPhrasesInternal();
    final pins = _loadPins();
    final target = await pickSavePath(
      title: '导出短语',
      defaultName: 'zime-phrases.txt',
      defaultDir: _defaultExportDir(),
    );
    if (target == null) return _phrasesData();
    final buf = StringBuffer('# 短语\t编码\t排序\t固定在第几位\n');
    for (final p in phrases) {
      final key = _phraseKey(p.code);
      final place = pins
          .where((pin) =>
              pin.schema.isEmpty &&
              pin.word == p.text &&
              _phraseKey(pin.code) == key &&
              pin.place > 0)
          .map((pin) => pin.place)
          .firstOrNull;
      final word = p.text.replaceAll(_phraseLineBreak, ' ');
      final cols = <String>[
        word,
        p.code,
        p.weight?.toString() ?? '',
        place?.toString() ?? '',
      ];
      while (cols.length > 2 && cols.last.isEmpty) {
        cols.removeLast();
      }
      buf.writeln(cols.join('\t'));
    }
    await File(target).writeAsString(buf.toString(), flush: true);
    return _phrasesData(message: '已导出 ${phrases.length} 条短语：$target');
  }

  // ---------------------------------------------------------------------------
  // Cell dictionaries

  Future<_CellState> _loadState() async {
    final file = File(_statePath);
    _CellState state;
    if (file.existsSync()) {
      try {
        state = _CellState.fromJson(
          jsonDecode(await file.readAsString()) as Map<String, dynamic>,
        );
      } catch (_) {
        state = _CellState(
          installed: [],
          selected: {},
          applied: {},
          seeded: {},
        );
      }
    } else {
      state = await _migrateLegacyState();
    }
    final changed = await _syncBuiltins(state);
    if (changed || !file.existsSync()) await _saveState(state);
    return state;
  }

  Future<void> _saveState(_CellState state) async {
    await _writeTextAtomic(_statePath, const JsonEncoder.withIndent('  ').convert(state.toJson()));
  }

  Future<_CellState> _migrateLegacyState() async {
    final enabled = readEnabledDictionaryIds(userDir).toSet();
    final state = _CellState(
      installed: [],
      selected: {},
      applied: {},
      seeded: {},
    );
    // Built-ins that are already in rime_ice.dict.yaml keep their switch.
    for (final b in macBuiltinCellDictionaries) {
      state.seeded.add(b.id);
      if (enabled.contains(b.fileId)) {
        state.selected.add(b.id);
        state.applied.add(b.id);
      }
    }
    final dir = Directory(userDir);
    if (dir.existsSync()) {
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) {
            final n = f.uri.pathSegments.last;
            return n.startsWith('cell_custom_') && n.endsWith('.dict.yaml');
          })
          .toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      for (final file in files) {
        final fileName = file.uri.pathSegments.last;
        final oldId = fileName.substring(0, fileName.length - '.dict.yaml'.length);
        var id = 'custom_${_sanitizeIdPart(oldId.replaceFirst('cell_custom_', ''))}';
        String name = extractDisplayName(file) ?? oldId;
        String category = '我导入的';
        String sourceUrl = '';
        MacCellDictionaryOffer? offer;
        final sogouId = RegExp(r'^cell_custom_(sogou_\d+)$').firstMatch(oldId)?.group(1);
        if (sogouId != null) {
          id = sogouId;
          offer = macCellDictionaryOffers
              .where((o) => o.id == sogouId)
              .firstOrNull;
          if (offer != null) {
            name = offer.name;
            category = offer.category;
            sourceUrl = offer.sourceUrl;
          }
        }
        final dest = File('$_stateDir/cell_$id.dict.yaml');
        try {
          await dest.parent.create(recursive: true);
          if (!dest.existsSync()) await file.copy(dest.path);
        } catch (_) {
          continue;
        }
        final count = parsedDictEntryCount(dest);
        final enFile = File('$_stateDir/cell_$id.en.txt');
        var english = 0;
        if (enFile.existsSync()) {
          english = _readLines(enFile).where((l) => l.trim().isNotEmpty).length;
        }
        state.installed.removeWhere((e) => e.id == id);
        state.installed.add(
          _Installed(
            id: id,
            name: name,
            category: category,
            count: count,
            sourceUrl: sourceUrl,
            sha256: _sha256File(dest.path),
            english: english,
          ),
        );
        if (enabled.contains(oldId)) {
          state.selected.add(id);
          state.applied.add(id);
        }
      }
    }
    return state;
  }

  int parsedDictEntryCount(File file) {
    var inBody = false;
    var count = 0;
    for (final line in _readLines(file)) {
      if (!inBody) {
        if (line.trim() == '...') inBody = true;
        continue;
      }
      final t = line.trim();
      if (t.isNotEmpty && !t.startsWith('#') && line.contains('\t')) count++;
    }
    return count;
  }

  Future<bool> _syncBuiltins(_CellState state) async {
    var changed = false;
    for (final b in macBuiltinCellDictionaries) {
      final src = File('$sharedDir/${b.fileId}.dict.yaml');
      if (!src.existsSync()) continue;
      final dest = File('$_stateDir/${b.fileId}.dict.yaml');
      try {
        final existing = state.installed.where((e) => e.id == b.id).firstOrNull;
        if (existing != null &&
            dest.existsSync() &&
            src.lengthSync() == dest.lengthSync() &&
            !src.lastModifiedSync().isAfter(dest.lastModifiedSync())) {
          if (!state.seeded.contains(b.id)) {
            state.seeded.add(b.id);
            changed = true;
          }
          continue;
        }
        await dest.parent.create(recursive: true);
        final srcText = await src.readAsString();
        final needsCopy = !dest.existsSync() ||
            await dest.readAsString() != srcText;
        if (needsCopy) await dest.writeAsString(srcText, flush: true);
        final enSrc = File('$sharedDir/${b.fileId}.en.txt');
        final enDest = File('$_stateDir/${b.fileId}.en.txt');
        var english = 0;
        if (enSrc.existsSync()) {
          final enText = await enSrc.readAsString();
          english = enText.split('\n').where((l) => l.trim().isNotEmpty).length;
          if (!enDest.existsSync() || await enDest.readAsString() != enText) {
            await enDest.writeAsString(enText, flush: true);
          }
        }
        final count = parsedDictEntryCount(dest);
        final hash = _sha256File(dest.path);
        final old = state.installed.where((e) => e.id == b.id).firstOrNull;
        if (old == null ||
            old.count != count ||
            old.english != english ||
            old.sha256 != hash ||
            old.name != b.name ||
            old.category != b.category) {
          state.installed.removeWhere((e) => e.id == b.id);
          state.installed.add(
            _Installed(
              id: b.id,
              name: b.name,
              category: b.category,
              count: count,
              sourceUrl: b.sourceUrl,
              sha256: hash,
              english: english,
            ),
          );
          changed = true;
        }
        if (!state.seeded.contains(b.id)) {
          state.seeded.add(b.id);
          changed = true;
        }
      } catch (_) {}
    }
    return changed;
  }

  CellDictionaryData _cellData(
    _CellState state, {
    String? message,
    bool error = false,
  }) {
    return CellDictionaryData(
      dictionaries: CellDictionaryStateData(
        installed: state.installed.map((e) => e.toModel()).toList(),
        selected: Set<String>.from(state.selected),
        applied: Set<String>.from(state.applied),
        selectedEnglish: state.selectedEnglish,
        appliedEnglish: state.appliedEnglish,
        pending: state.pending,
      ),
      autoUpdate: state.autoUpdate,
      builtins: [
        for (final b in macBuiltinCellDictionaries)
          BuiltinCellDictionary(
            id: b.id,
            name: b.name,
            category: b.category,
            sourceUrl: b.sourceUrl,
            defaultOn: b.defaultOn,
          ),
      ],
      offers: [
        for (final o in macCellDictionaryOffers)
          CellDictionaryOffer(
            id: o.id,
            sourceId: o.sourceId,
            name: o.name,
            category: o.category,
            entryCount: o.entryCount,
            downloadBytes: o.downloadBytes,
            sourceUrl: o.sourceUrl,
            aliases: o.aliases,
          ),
      ],
      exportFormats: [
        for (final f in macExportFormats)
          DictionaryExportFormatOption(
            name: f.name,
            label: f.label,
            note: f.note,
            extension: f.extension,
          ),
      ],
      sourceUrl: macDictionaryCatalogSourceUrl,
      costCurve: DictionaryCostCurve.desktop,
      message: message,
      error: error,
    );
  }

  String _dictFile(String id) => '$_stateDir/cell_$id.dict.yaml';
  String _enFile(String id) => '$_stateDir/cell_$id.en.txt';
  String _strokeFile(String id) => '$_stateDir/cell_$id.stroke.txt';

  String? _defaultExportDir() {
    final dl = ZimePaths.downloadsDir;
    if (dl.isNotEmpty && Directory(dl).existsSync()) return dl;
    return userDir;
  }

  @override
  Future<CellDictionaryData> getCellDictionaries() async {
    final state = await _loadState();
    return _cellData(state);
  }

  @override
  Future<CellDictionaryData> cellDictionaryDownload(String id) async {
    final state = await _loadState();
    final offer = macCellDictionaryOffers.where((o) => o.id == id).firstOrNull;
    if (offer == null) {
      return _cellData(state, message: '未找到该词库', error: true);
    }
    if (state.installed.any((e) => e.id == id) && File(_dictFile(id)).existsSync()) {
      state.selected.add(id);
      await _saveState(state);
      return _cellData(state);
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..userAgent = 'ZIME macOS';
    try {
      final req = await client
          .getUrl(Uri.parse(offer.downloadUrl))
          .timeout(const Duration(seconds: 20));
      req.headers.set(HttpHeaders.refererHeader, offer.sourceUrl);
      final resp = await req.close().timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        throw HttpException('HTTP ${resp.statusCode}');
      }
      final bytes = <int>[];
      await for (final chunk in resp.timeout(const Duration(seconds: 60))) {
        bytes.addAll(chunk);
        if (bytes.length > 16 * 1024 * 1024) {
          throw const FormatException('词库文件超过 16 MB');
        }
      }
      final parsed = parseScelDictionary(bytes);
      await _installParsed(
        state,
        id: offer.id,
        name: offer.name,
        category: offer.category,
        sourceUrl: offer.sourceUrl,
        sha: _shaBytes(bytes),
        parsed: parsed,
      );
      state.selected.add(id);
      await _saveState(state);
      return _cellData(state, message: '已下载「${offer.name}」，应用更改后生效');
    } catch (error) {
      return _cellData(state, message: '下载失败：${_friendlyError(error)}', error: true);
    } finally {
      client.close(force: true);
    }
  }

  String _shaBytes(List<int> bytes) {
    final tmp = File(
      '${Directory.systemTemp.path}/zime_hash_${pid}_${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      tmp.writeAsBytesSync(bytes);
      return _sha256File(tmp.path);
    } finally {
      try {
        tmp.deleteSync();
      } catch (_) {}
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    if (error is TimeoutException) return '连接超时，请检查网络';
    if (error is SocketException) return '网络不可用，请稍后重试';
    if (text.startsWith('FormatException: ')) {
      return text.substring('FormatException: '.length);
    }
    return text.replaceFirst(RegExp(r'^\w+Exception: '), '');
  }

  Future<void> _installParsed(
    _CellState state, {
    required String id,
    required String name,
    required String category,
    required String sourceUrl,
    required String sha,
    required ParsedDictionary parsed,
  }) async {
    await Directory(_stateDir).create(recursive: true);
    final rime = rimeDictionaryText('cell_$id', parsed.entries);
    await File(_dictFile(id)).writeAsString(rime, flush: true);
    if (parsed.english.isEmpty) {
      final f = File(_enFile(id));
      if (f.existsSync()) await f.delete();
    } else {
      await File(_enFile(id)).writeAsString('${parsed.english.join('\n')}\n', flush: true);
    }
    if (parsed.strokeWords.isEmpty) {
      final f = File(_strokeFile(id));
      if (f.existsSync()) await f.delete();
    } else {
      await File(_strokeFile(id)).writeAsString('${parsed.strokeWords.join('\n')}\n', flush: true);
    }
    state.installed.removeWhere((e) => e.id == id);
    state.installed.add(
      _Installed(
        id: id,
        name: name,
        category: category,
        count: parsed.entries.length,
        skipped: parsed.skipped,
        sourceUrl: sourceUrl,
        sha256: sha,
        english: parsed.english.length,
        stroke: parsed.strokeWords.length,
        annotated: parsed.annotated,
        known: parsed.known,
        readingsChecked: true,
      ),
    );
  }

  @override
  Future<CellDictionaryData> cellDictionaryImport() async {
    final state = await _loadState();
    final path = await pickLocalFile(title: '选择词库文件');
    if (path == null) return _cellData(state);
    final file = File(path);
    if (!file.existsSync()) {
      return _cellData(state, message: '文件不存在', error: true);
    }
    try {
      final length = await file.length();
      if (length > 128 * 1024 * 1024) {
        throw const FormatException('词库超过 128 MB，请拆分后导入');
      }
      final bytes = await file.readAsBytes();
      final lower = path.toLowerCase();
      final isScel = bytes.length >= 4 &&
          bytes[0] == 0x40 &&
          bytes[1] == 0x15 &&
          bytes[2] == 0 &&
          bytes[3] == 0;
      final firstNonSpace = bytes
          .cast<int?>()
          .firstWhere((b) => b != null && ![0x20, 0x0A, 0x0D, 0x09].contains(b), orElse: () => null);
      final isJson = firstNonSpace == 0x7B;
      ParsedDictionary parsed;
      var hash = _shaBytes(bytes);
      var id = 'local_${hash.substring(0, 24)}';
      if (isScel || isJson) {
        if (bytes.length > 16 * 1024 * 1024) {
          throw const FormatException('SCEL 和 JSON 词库最大 16 MB');
        }
        parsed = isScel ? parseScelDictionary(bytes) : parseZimeJsonDictionary(bytes);
      } else if (lower.endsWith('.dctx')) {
        final text = extractDctxText(path);
        if (text == null) throw const FormatException('没有识别到微软拼音词库内容');
        parsed = parseTextDictionary(utf8.encode(text), allowStroke: true);
      } else if (lower.endsWith('.zip')) {
        final text = extractZipText(path);
        if (text == null) throw const FormatException('压缩包里没有找到 dictionary.txt');
        parsed = parseTextDictionary(utf8.encode(text), allowStroke: true);
      } else {
        parsed = parseTextDictionary(bytes, fallbackName: _baseName(path), allowStroke: true);
      }
      if (parsed.entries.isEmpty && parsed.english.isEmpty && parsed.strokeWords.isEmpty) {
        throw const FormatException('没有读到带拼音或笔画编码的词条');
      }
      final name = parsed.name.trim().isEmpty ? '本地词库' : parsed.name.trim();
      await _installParsed(
        state,
        id: id,
        name: name,
        category: '我导入的',
        sourceUrl: '',
        sha: hash,
        parsed: parsed,
      );
      state.selected.add(id);
      await _saveState(state);
      final parts = <String>['${parsed.entries.length} 词'];
      if (parsed.english.isNotEmpty) parts.add('${parsed.english.length} 英文');
      if (parsed.strokeWords.isNotEmpty) parts.add('${parsed.strokeWords.length} 笔画');
      if (parsed.skipped > 0) parts.add('跳过 ${parsed.skipped} 行');
      return _cellData(state, message: '已导入「$name」：${parts.join('，')}');
    } catch (error) {
      return _cellData(state, message: '导入失败：${_friendlyError(error)}', error: true);
    }
  }

  String _baseName(String path) {
    final name = path.split(Platform.pathSeparator).last;
    for (final suffix in ['.dict.yaml', '.yaml', '.txt', '.tsv', '.csv']) {
      if (name.toLowerCase().endsWith(suffix)) {
        return name.substring(0, name.length - suffix.length);
      }
    }
    return name;
  }

  @override
  Future<CellDictionaryData> cellDictionarySelect(String id, bool selected) async {
    final state = await _loadState();
    if (selected &&
        (!state.installed.any((e) => e.id == id) || !File(_dictFile(id)).existsSync())) {
      return _cellData(state, message: '请先下载词库', error: true);
    }
    if (selected) {
      state.selected.add(id);
    } else {
      state.selected.remove(id);
    }
    await _saveState(state);
    return _cellData(state);
  }

  @override
  Future<CellDictionaryData> cellDictionarySelectEnglish(bool enabled) async {
    final state = await _loadState();
    state.selectedEnglish = enabled;
    await _saveState(state);
    return _cellData(state);
  }

  @override
  Future<CellDictionaryData> cellDictionarySetAutoUpdate(bool enabled) async {
    final state = await _loadState();
    state.autoUpdate = enabled;
    await _saveState(state);
    return _cellData(state, message: enabled ? '将每天检查一次词库更新（只下载不上传）' : '已关闭自动更新');
  }

  @override
  Future<CellDictionaryData> cellDictionaryApply() async {
    final state = await _loadState();
    final ids = state.selected
        .where((id) =>
            state.installed.any((e) => e.id == id) && File(_dictFile(id)).existsSync())
        .toList()
      ..sort();
    try {
      for (final id in ids) {
        await File(_dictFile(id)).copy('$userDir/cell_$id.dict.yaml');
        final en = File(_enFile(id));
        if (en.existsSync()) {
          await en.copy('$userDir/cell_$id.en.txt');
        }
      }
      // Apply downloaded online word updates on top of built-in packs.
      final updates = await _readWordUpdates();
      if (updates != null) {
        for (final id in ids) {
          if (!id.startsWith('builtin_')) continue;
          final words = (updates['dictionaries'] as Map?)?[id];
          if (words is! List || words.isEmpty) continue;
          final f = File('$userDir/cell_$id.dict.yaml');
          var text = await f.readAsString();
          final existing = <String>{};
          var inBody = false;
          for (final line in const LineSplitter().convert(text)) {
            if (!inBody) {
              if (line.trim() == '...') inBody = true;
              continue;
            }
            final cols = line.split('\t');
            if (cols.length >= 2) existing.add('${cols[0]}\t${cols[1]}');
          }
          final add = StringBuffer();
          for (final w in words) {
            if (w is! Map) continue;
            final word = (w['word'] ?? '').toString();
            final code = (w['code'] ?? '').toString();
            if (!isDictionaryHanWord(word, min: 1) || code.isEmpty) continue;
            if (existing.add('$word\t$code')) add.writeln('$word\t$code\t1200');
          }
          if (add.isNotEmpty) {
            if (!text.endsWith('\n')) text += '\n';
            text += add.toString();
            await f.writeAsString(text, flush: true);
          }
        }
        final main = (updates['main'] as List?) ?? const [];
        if (main.isNotEmpty) {
          final buf = StringBuffer()
            ..writeln('---')
            ..writeln('name: zime_main_words')
            ..writeln('version: "${updates['revision']}"')
            ..writeln('sort: by_weight')
            ..writeln('...');
          for (final w in main) {
            if (w is! Map) continue;
            final word = (w['word'] ?? '').toString();
            final code = (w['code'] ?? '').toString();
            final weight = (w['weight'] as num?)?.toInt() ?? 1000;
            if (!isDictionaryHanWord(word, min: 1) || code.isEmpty) continue;
            buf.writeln('$word\t$code\t$weight');
          }
          final mainFile = File('$userDir/zime_cells/zime_main_words.dict.yaml');
          await mainFile.parent.create(recursive: true);
          await mainFile.writeAsString(buf.toString(), flush: true);
        }
      }
      final ok = saveEnabledDictionaryIds(
        userDir,
        [for (final id in ids) 'cell_$id'],
        sharedDataDir: sharedDir,
      );
      if (!ok) throw const FormatException('写入 rime_ice.dict.yaml 失败');
      final mainFile = File('$userDir/zime_cells/zime_main_words.dict.yaml');
      if (mainFile.existsSync()) {
        final rimeFile = File('$userDir/rime_ice.dict.yaml');
        if (rimeFile.existsSync()) {
          final rimeText = rimeFile.readAsStringSync();
          if (!rimeText.contains('zime_cells/zime_main_words')) {
            rimeFile.writeAsStringSync(
              rimeText.replaceFirst(
                '\n...',
                '\n  - zime_cells/zime_main_words\n...',
              ),
              flush: true,
            );
          }
        }
      }
      state.applied = Set<String>.from(ids);
      state.appliedEnglish = state.selectedEnglish;
      if (updates != null) {
        state.appliedWordRevision =
            (updates['revision'] as num?)?.toInt() ?? state.downloadedWordRevision;
      }
      await _saveState(state);
      await _applySchemaPatches();
      if (redeploy) await ZimeNativeBridge.redeployRime();
      return _cellData(state, message: '词库更改已生效');
    } catch (error) {
      return _cellData(state, message: '应用失败：${_friendlyError(error)}', error: true);
    }
  }

  Future<Map<String, dynamic>?> _readWordUpdates() async {
    final f = File('$_stateDir/word-updates.json');
    if (!f.existsSync()) return null;
    try {
      final map = jsonDecode(await f.readAsString());
      if (map is Map<String, dynamic> &&
          map['format'] == 'zime.cell-words.v1' &&
          (map['revision'] as num?) != null) {
        return map;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<CellDictionaryData> cellDictionaryRemove(String id) async {
    final state = await _loadState();
    if (id.startsWith('builtin_')) {
      return _cellData(state, message: '内置词库不能删除，可以关闭', error: true);
    }
    if (state.applied.contains(id)) {
      return _cellData(state, message: '请先停用此词库并应用更改，然后再删除', error: true);
    }
    for (final p in [_dictFile(id), _enFile(id), _strokeFile(id)]) {
      final f = File(p);
      if (f.existsSync()) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
    state.installed.removeWhere((e) => e.id == id);
    state.selected.remove(id);
    await _saveState(state);
    return _cellData(state, message: '已删除词库');
  }

  static const _updateBases = [
    'https://www.modelscope.cn/models/Cyletix/cyime-model/resolve/master/store/',
    'https://cdn.jsdelivr.net/gh/Cyletix/CyIME@main/store/',
    'https://fastly.jsdelivr.net/gh/Cyletix/CyIME@main/store/',
    'https://raw.githubusercontent.com/Cyletix/CyIME/main/store/',
  ];

  @override
  Future<CellDictionaryData> cellDictionaryCheckUpdates() async {
    final state = await _loadState();
    Object? lastError;
    for (final base in _updateBases) {
      final url = '${base}app/src/main/assets/cell_dictionaries/word_updates.json';
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10)
        ..userAgent = 'ZIME macOS';
      try {
        final req = await client.getUrl(Uri.parse(url));
        final resp = await req.close().timeout(const Duration(seconds: 15));
        if (resp.statusCode != 200) {
          await resp.drain<void>();
          lastError = HttpException('HTTP ${resp.statusCode}');
          continue;
        }
        final bytes = <int>[];
        await for (final chunk in resp) {
          bytes.addAll(chunk);
          if (bytes.length > 512 * 1024) {
            throw const FormatException('词库更新超过 512 KiB');
          }
        }
        final map = jsonDecode(utf8.decode(bytes));
        if (map is! Map<String, dynamic> ||
            map['format'] != 'zime.cell-words.v1') {
          throw const FormatException('不支持的词库更新格式');
        }
        final revision = (map['revision'] as num?)?.toInt() ?? 0;
        if (revision <= 0) throw const FormatException('词库更新版本无效');
        final total = ((map['dictionaries'] as Map?)?.values
                    .whereType<List>()
                    .fold<int>(0, (s, l) => s + l.length) ??
                0) +
            ((map['main'] as List?) ?? const []).length;
        if (total > 4096) throw const FormatException('词库更新条数过多');
        if (revision <= state.appliedWordRevision) {
          return _cellData(state, message: '内置词库已是最新（修订 $revision）');
        }
        await Directory(_stateDir).create(recursive: true);
        await _writeTextAtomic(
          '$_stateDir/word-updates.json',
          const JsonEncoder.withIndent('  ').convert(map),
        );
        state.downloadedWordRevision = revision;
        await _saveState(state);
        return _cellData(
          state,
          message: '发现词库更新（修订 $revision，共 $total 条），点击「应用更改」后生效',
        );
      } catch (error) {
        lastError = error;
      } finally {
        client.close(force: true);
      }
    }
    return _cellData(
      state,
      message: '词库更新源暂不可用：${lastError == null ? '网络错误' : _friendlyError(lastError)}',
      error: true,
    );
  }

  @override
  Future<CellDictionaryData> cellDictionaryExport({
    required String? source,
    required String name,
    required String format,
  }) async {
    final state = await _loadState();
    final words = <ExportWord>[];
    String defaultName;
    if (source == null) {
      for (final p in _loadPhrasesInternal()) {
        words.add(ExportWord(p.text.replaceAll(_phraseLineBreak, ''), p.code, p.weight ?? 1));
      }
      for (final w in loadLearnedWords(userDir, limit: 0)) {
        words.add(ExportWord(w.word, w.code.replaceAll(' ', ''), math.max(1, w.commits)));
      }
      defaultName = 'zime_my_words';
    } else {
      final entry = state.installed.where((e) => e.id == source).firstOrNull;
      if (entry == null) {
        return _cellData(state, message: '未找到该词库', error: true);
      }
      final dict = File(_dictFile(source));
      if (!dict.existsSync()) {
        return _cellData(state, message: '词库文件缺失', error: true);
      }
      for (final line in _readLines(dict)) {
        final cols = line.split('\t');
        if (cols.length >= 2) {
          words.add(ExportWord(cols[0], cols[1], int.tryParse(cols.length > 2 ? cols[2] : '') ?? 100));
        }
      }
      final en = File(_enFile(source));
      if (en.existsSync()) {
        for (final line in _readLines(en)) {
          if (line.trim().isNotEmpty) words.add(ExportWord(line.trim(), '', 1));
        }
      }
      defaultName = '${entry.name}_export';
    }
    final option = macExportFormats.where((f) => f.name == format).firstOrNull;
    if (option == null) {
      return _cellData(state, message: '不支持的导出格式', error: true);
    }
    final target = await pickSavePath(
      title: '导出词库',
      defaultName: '$defaultName.${option.extension}',
      defaultDir: _defaultExportDir(),
    );
    if (target == null) return _cellData(state);
    try {
      final result = exportDictionaryWords(
        format,
        source == null ? '我的字词' : name,
        words,
      );
      await File(target).writeAsBytes(result.bytes, flush: true);
      return _cellData(
        state,
        message: '已导出 ${result.written} 个词到 $target${result.skipped > 0 ? '（跳过 ${result.skipped} 条不兼容项）' : ''}',
      );
    } catch (error) {
      return _cellData(state, message: '导出失败：${_friendlyError(error)}', error: true);
    }
  }

  // ---------------------------------------------------------------------------
  // Deleted candidates

  List<String> _loadHidden() => _readLines(File(_hiddenPath))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('#'))
      .toList();

  Future<void> _saveHidden(List<String> words) async {
    final unique = <String>[];
    for (final w in words) {
      if (w.trim().isNotEmpty && !unique.contains(w.trim())) unique.add(w.trim());
    }
    await _writeTextAtomic(_hiddenPath, '${unique.join('\n')}${unique.isEmpty ? '' : '\n'}');
    await _applySchemaPatches();
  }

  @override
  Future<List<DeletedCandidate>> getDeletedCandidates() async {
    return [
      for (final word in _loadHidden()) DeletedCandidate(word: word, t9: false),
    ];
  }

  @override
  Future<bool> restoreDeletedCandidate(String word) async {
    final hidden = _loadHidden();
    if (!hidden.remove(word.trim())) return false;
    await _saveHidden(hidden);
    if (redeploy) await ZimeNativeBridge.redeployRime();
    return true;
  }

  @override
  Future<bool> lookupDelete(String word) async {
    final clean = word.trim();
    if (clean.isEmpty) return false;
    final hidden = _loadHidden();
    if (!hidden.contains(clean)) {
      hidden.add(clean);
      await _saveHidden(hidden);
    }
    if (redeploy) await ZimeNativeBridge.redeployRime();
    return true;
  }

  @override
  Future<bool> lookupRestore(String word) async => restoreDeletedCandidate(word);

  // ---------------------------------------------------------------------------
  // Lookup

  List<String> _lookupDictionaryFiles(_CellState state) {
    final files = <String>[];
    final rime = File('$sharedDir/rime_ice.dict.yaml');
    if (rime.existsSync()) {
      var inImports = false;
      for (final line in _readLines(rime)) {
        final t = line.trim();
        if (!inImports) {
          if (t == 'import_tables:') inImports = true;
          continue;
        }
        if (t.startsWith('- ')) {
          final id = t
              .substring(2)
              .split('#')
              .first
              .trim();
          if (id.isEmpty || id.contains('..')) continue;
          final path = '$sharedDir/$id.dict.yaml';
          if (File(path).existsSync()) files.add(path);
        } else if (t.isNotEmpty && !t.startsWith('#')) {
          break;
        }
      }
    }
    for (final id in state.applied) {
      final p = '$userDir/cell_$id.dict.yaml';
      if (File(p).existsSync()) files.add(p);
      final local = _dictFile(id);
      if (File(local).existsSync() && !files.contains(local)) files.add(local);
    }
    final dir = Directory(userDir);
    if (dir.existsSync()) {
      for (final f in dir.listSync().whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (name.startsWith('cell_custom_') && name.endsWith('.dict.yaml')) {
          files.add(f.path);
        }
      }
    }
    return files.toSet().toList();
  }

  Future<_LookupScan> _scanLookup(
    String word,
    String code,
    _CellState state,
    List<_PinRecord> pins,
    List<String> hidden,
  ) async {
    final result = _LookupScan();
    final codeKey = code.replaceAll(' ', '');
    final phrases = _loadPhrasesInternal();
    final phraseByCode = <String>[];
    for (final p in phrases) {
      if (_phraseKey(p.code) == codeKey || (codeKey.isEmpty && p.text == word)) {
        phraseByCode.add(p.code);
      }
    }
    final pinWords = pins
        .where((p) => p.code.replaceAll(' ', '') == codeKey && p.word.isNotEmpty)
        .map((p) => p.word)
        .toSet();
    final hiddenSet = hidden.toSet();
    final installedById = <String, _Installed>{
      for (final e in state.installed) e.id: e,
    };
    final candidatesByWord = <String, _LookupHit>{};
    final charCodes = <String, String>{};
    for (final path in _lookupDictionaryFiles(state)) {
      final isShared = path.startsWith(sharedDir);
      String? cellId;
      if (!isShared) {
        final name = path.split(Platform.pathSeparator).last;
        final m = RegExp(r'^cell_(.+)\.dict\.yaml$').firstMatch(name);
        if (m != null) cellId = m.group(1);
        if (name.startsWith('cell_custom_')) {
          final oldId = m?.group(1) ?? '';
          final sogou = RegExp(r'^custom_(sogou_\d+)$').firstMatch(oldId)?.group(1);
          if (sogou != null && state.applied.contains(sogou)) cellId = sogou;
        }
      }
      final installed = cellId == null ? null : installedById[cellId];
      // Both full dict.yaml files and cn_dicts files have a `...` body marker.
      final lines = _readLines(File(path));
      var body = false;
      var lineCount = 0;
      for (final line in lines) {
        lineCount++;
        if (!body) {
          if (line.trim() == '...') body = true;
          continue;
        }
        if (line.isEmpty || line.startsWith('#')) continue;
        final cols = line.split('\t');
        if (cols.length < 2) continue;
        final w = cols[0];
        final c = cols[1].trim();
        final weight = int.tryParse(cols.length > 2 ? cols[2].trim() : '') ?? 100;
        final ck = c.replaceAll(' ', '');
        if (w.runes.length == 1) {
          charCodes.putIfAbsent(w, () => c);
        }
        if (w == word) {
          result.targetCodes.putIfAbsent(c, () => weight);
          if (result.targetCodes[c] == null || weight > result.targetCodes[c]!) {
            result.targetCodes[c] = weight;
          }
          if (isShared || (cellId != null && state.applied.contains(cellId))) {
            final prev = result.builtInWeights[w] ?? 0;
            if (weight > prev) result.builtInWeights[w] = weight;
          }
          if (isShared) {
            result.builtInWeight = math.max(result.builtInWeight ?? 0, weight);
          }
          if (cellId != null && installed != null) {
            result.importedHits.putIfAbsent(installed.id, () => installed);
          }
          if (!result.targetDictCodes.contains(c)) {
            result.targetDictCodes.add(c);
          }
        }
        if (codeKey.isNotEmpty && ck == codeKey) {
          final old = candidatesByWord[w];
          if (old == null || weight > old.weight) {
            candidatesByWord[w] = _LookupHit(w, weight, isShared, cellId != null);
          }
        }
        final isAppliedPack = isShared || (cellId != null && state.applied.contains(cellId));
        if (isAppliedPack && codeKey.isNotEmpty && ck == codeKey) {
          final prev = result.builtInWeights[w] ?? 0;
          if (weight > prev) result.builtInWeights[w] = weight;
        }
        if (lineCount > 5000000) break;
      }
      if (installed != null && state.applied.contains(installed.id)) {
        // Candidate flags for applied packs; actual membership is checked below via hits.
      }
    }
    final learnedHits = loadLearnedWords(userDir, limit: 0)
        .where((l) => l.code.replaceAll(' ', '').replaceAll("'", '') == codeKey)
        .toList();
    final learnedWords = learnedHits.map((l) => l.word).toSet();
    for (final hit in candidatesByWord.values) {
      if (learnedWords.contains(hit.word)) hit.learned = true;
    }
    final phraseWordSet = <String>{};
    for (final p in phrases) {
      if (phraseByCode.contains(p.code)) phraseWordSet.add(p.text);
    }
    // Merge all candidate sources.
    final allWords = <String>{
      ...candidatesByWord.keys,
      ...learnedWords,
      ...phraseWordSet,
      ...pinWords,
    };
    final sorted = allWords.toList()
      ..sort((a, b) {
        final wa = candidatesByWord[a]?.weight ?? 0;
        final wb = candidatesByWord[b]?.weight ?? 0;
        if (wa != wb) return wb.compareTo(wa);
        final pa = pinWords.contains(a) ? 1 : 0;
        final pb = pinWords.contains(b) ? 1 : 0;
        if (pa != pb) return pb.compareTo(pa);
        return a.compareTo(b);
      });
    var rank = 0;
    for (final w in sorted) {
      if (hiddenSet.contains(w) && w != word) continue;
      if (hiddenSet.contains(w) && w == word) continue;
      if (rank >= 20) break;
      final hit = candidatesByWord[w];
      rank++;
      result.candidates.add(
        LookupCandidate(
          text: w,
          rank: rank,
          weight: result.builtInWeights[w],
          single: w.runes.length == 1,
          builtIn: result.builtInWeights.containsKey(w),
          imported: hit?.imported ?? false,
          phrase: phraseWordSet.contains(w),
          learned: learnedWords.contains(w),
          pinned: pinWords.contains(w),
          deleted: false,
        ),
      );
    }
    if (hiddenSet.contains(word) &&
        !result.candidates.any((c) => c.text == word)) {
      result.candidates.add(
        LookupCandidate(
          text: word,
          rank: null,
          weight: result.builtInWeights[word],
          single: word.runes.length == 1,
          builtIn: result.builtInWeights.containsKey(word),
          imported: result.importedHits.isNotEmpty,
          phrase: phraseWordSet.contains(word),
          learned: learnedWords.contains(word),
          pinned: pinWords.contains(word),
          deleted: true,
        ),
      );
    }
    // Choose reading.
    String? reading;
    var guessed = true;
    for (final c in result.targetDictCodes) {
      if (c.split(' ').length == word.runes.length) {
        reading = c;
        guessed = false;
        break;
      }
    }
    if (reading == null && word.runes.length > 1) {
      final parts = <String>[];
      var ok = true;
      for (final r in word.runes) {
        final c = charCodes[String.fromCharCode(r)];
        if (c == null || c.contains(' ')) {
          ok = false;
          break;
        }
        parts.add(c);
      }
      if (ok) reading = parts.join(' ');
    }
    result.reading = reading ?? '';
    result.readingGuessed = guessed;
    result.phraseCodes = phraseByCode;
    result.phraseWordSet = phraseWordSet;
    result.learnedWords = learnedWords;
    result.hidden = hiddenSet;
    result.code = reading == null ? codeKey : reading.replaceAll(' ', '');
    return result;
  }

  @override
  Future<LookupResponse> lookupWord(String word, {String? reading}) async {
    final target = word.trim();
    if (target.isEmpty) {
      return const LookupResponse(word: null, japanese: null, error: true);
    }
    final state = await _loadState();
    final pins = _loadPins();
    final hidden = _loadHidden();
    final scan = await _scanLookup(
      target,
      reading?.trim().replaceAll(' ', '') ?? '',
      state,
      pins,
      hidden,
    );
    final chosenReading = (reading != null && reading.trim().isNotEmpty)
        ? reading.trim().replaceAll(RegExp(r'\s+'), ' ')
        : scan.reading;
    final keyboardCode = chosenReading.replaceAll(' ', '');
    // If no reading override was given, scan again with the discovered code for candidates.
    var candidates = scan.candidates;
    List<LookupKeyboard> keyboards = const [];
    if (keyboardCode.isNotEmpty) {
      final overridden = reading != null && reading.trim().isNotEmpty;
      if (!overridden || scan.code != keyboardCode) {
        final second = await _scanLookup(
          target,
          keyboardCode,
          state,
          pins,
          hidden,
        );
        candidates = second.candidates;
        scan.importedHits.addAll(second.importedHits);
        scan.phraseCodes = second.phraseCodes;
        scan.phraseWordSet = second.phraseWordSet;
        scan.learnedWords = second.learnedWords;
        scan.builtInWeight ??= second.builtInWeight;
      }
      keyboards = [
        LookupKeyboard(label: '全拼', schemaId: 'rime_ice', code: keyboardCode),
      ];
    }
    final phrases = _loadPhrasesInternal();
    final phraseCodes = phrases
        .where((p) => p.text == target)
        .map((p) => p.code)
        .toList();
    final sources = <LookupSource>[];
    if (scan.builtInWeight != null) {
      sources.add(
        LookupSource(name: '内置词库', detail: '权重 ${scan.builtInWeight}'),
      );
    }
    for (final entry in scan.importedHits.values) {
      final applied = state.applied.contains(entry.id);
      sources.add(
        LookupSource(
          name: '导入「${entry.name}」',
          detail: applied ? '已开启' : '未开启',
        ),
      );
    }
    if (phraseCodes.isNotEmpty) {
      sources.add(
        LookupSource(name: '我的短语', detail: phraseCodes.join('；')),
      );
    }
    final learned = scan.learnedWords.contains(target) ||
        candidates.any((c) => c.text == target && c.learned);
    final result = WordLookupData(
      word: target,
      reading: chosenReading,
      readingGuessed: (reading != null && reading.trim().isNotEmpty) ||
          (scan.readingGuessed && scan.builtInWeight == null),
      sources: sources,
      builtInWeight: scan.builtInWeight,
      inPhrases: phraseCodes.isNotEmpty,
      learned: learned,
      deleted: scan.hidden.contains(target),
      unlisted: sources.isEmpty && !learned,
      ranks: '',
      keyboards: keyboards,
      candidates: [if (keyboards.isNotEmpty) candidates],
    );
    return LookupResponse(word: result, japanese: null, error: false);
  }

  @override
  Future<bool> lookupAddPhrase(String word, String reading) async {
    final cleanWord = word.trim();
    final code = reading.replaceAll(' ', '').replaceAll("'", '').trim().toLowerCase();
    if (cleanWord.isEmpty || !_phraseCodeValid(code)) return false;
    final phrases = _loadPhrasesInternal();
    if (phrases.any((p) => p.text == cleanWord && p.code == code)) return true;
    phrases.add(ZimePhrase(code: code, text: cleanWord, weight: 1));
    final ok = _savePhrasesInternal(phrases);
    if (ok) if (redeploy) await ZimeNativeBridge.redeployRime();
    return ok;
  }

  @override
  Future<bool> lookupLearn(String word, List<LookupKeyboard> keyboards) async {
    // Stock librime has no learn-word API on macOS. A confirmed phrase is the
    // equivalent persistent record that makes the word selectable by this reading.
    if (keyboards.isEmpty) return false;
    return lookupAddPhrase(word, keyboards.first.code);
  }

  @override
  Future<bool> lookupSetPinned(
    LookupKeyboard keyboard,
    String text,
    bool pinned,
  ) async {
    final clean = text.trim();
    if (clean.isEmpty) return false;
    final pins = _loadPins();
    final code = keyboard.code.trim();
    if (pinned) {
      final exists = pins.any((p) =>
          p.code == code && p.word == clean && p.schema == keyboard.schemaId);
      if (!exists) {
        pins.add(
          _PinRecord(
            code: code,
            word: clean,
            pinnedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            place: 0,
            schema: keyboard.schemaId,
          ),
        );
      }
    } else {
      pins.removeWhere((p) =>
          p.code == code && p.word == clean && p.schema == keyboard.schemaId);
    }
    await _savePins(pins);
    if (redeploy) await ZimeNativeBridge.redeployRime();
    return true;
  }

  @override
  Future<void> openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('不支持的链接');
    }
    final res = await Process.run('/usr/bin/open', [uri.toString()]);
    if (res.exitCode != 0) throw const FormatException('无法打开浏览器');
  }
}

class _LookupHit {
  final String word;
  final int weight;
  final bool builtIn;
  final bool imported;
  bool learned;
  _LookupHit(this.word, this.weight, this.builtIn, this.imported)
      : learned = false;
}

class _LookupScan {
  final Map<String, int> targetCodes = {};
  final Set<String> targetDictCodes = {};
  final Map<String, int> builtInWeights = {};
  final Map<String, _Installed> importedHits = {};
  final List<LookupCandidate> candidates = [];
  int? builtInWeight;
  String reading = '';
  bool readingGuessed = true;
  String code = '';
  List<String> phraseCodes = const [];
  Set<String> phraseWordSet = const {};
  Set<String> learnedWords = const {};
  Set<String> hidden = const {};
}
