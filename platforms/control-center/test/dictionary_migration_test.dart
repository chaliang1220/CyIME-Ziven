import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/dictionary_formats.dart';
import 'package:zime_control_center/core/mac_dictionary_service.dart';
import 'package:zime_control_center/core/cell_dictionary_catalog.dart';
import 'package:zime_control_center/dictionary/dictionary_host.dart';
import 'package:zime_control_center/dictionary/dictionary_settings_page.dart';
import 'package:zime_control_center/dictionary/models/dictionary_settings.dart';
import 'package:material_ui/material_ui.dart';

List<int> _utf16le(String text) {
  final out = <int>[];
  for (final unit in text.codeUnits) {
    out
      ..add(unit & 0xFF)
      ..add((unit >> 8) & 0xFF);
  }
  return out;
}

List<int> _buildMinimalScel() {
  final bytes = Uint8List(0x1700);
  ByteData view = ByteData.sublistView(bytes);
  bytes[0] = 0x40;
  bytes[1] = 0x15;
  bytes[6] = 0x53;
  bytes[7] = 1;
  final name = _utf16le('测试词库');
  bytes.setRange(0x130, 0x130 + name.length, name);
  // pinyin table
  const table = 0x1540;
  view.setUint32(table, 2, Endian.little);
  var at = table + 4;
  void pinyin(int index, String value) {
    view.setUint16(at, index, Endian.little);
    final raw = _utf16le(value);
    view.setUint16(at + 2, raw.length, Endian.little);
    bytes.setRange(at + 4, at + 4 + raw.length, raw);
    at += 4 + raw.length;
  }

  pinyin(0, 'ni');
  pinyin(1, 'hao');
  // group count header at 0x120
  view.setUint32(0x120, 1, Endian.little);
  // group
  view.setUint16(at, 1, Endian.little); // word count
  view.setUint16(at + 2, 4, Endian.little); // code bytes
  at += 4;
  view.setUint16(at, 0, Endian.little);
  view.setUint16(at + 2, 1, Endian.little);
  at += 4;
  final word = _utf16le('你好');
  view.setUint16(at, word.length, Endian.little);
  at += 2;
  bytes.setRange(at, at + word.length, word);
  at += word.length;
  view.setUint16(at, 2, Endian.little); // extra length
  at += 2;
  view.setUint16(at, 0, Endian.little);
  return bytes.toList();
}

void main() {
  test('SCEL parser reads standard 413 table variant', () {
    final parsed = parseScelDictionary(_buildMinimalScel());
    expect(parsed.name, '测试词库');
    expect(parsed.entries.length, 1);
    expect(parsed.entries.first.word, '你好');
    expect(parsed.entries.first.code, 'ni hao');
  });

  test('ZIME JSON dictionary validates and parses', () {
    final json = utf8.encode(
      jsonEncode({
        'format': 'zime.dictionary.v1',
        'language': 'zh',
        'scheme': 'pinyin',
        'name': '测试',
        'entries': [
          {'word': '你好', 'code': 'ni hao', 'weight': 1200},
        ],
      }),
    );
    final parsed = parseZimeJsonDictionary(json);
    expect(parsed.entries.single.code, 'ni hao');
    expect(parsed.entries.single.weight, 1200);
  });

  test('export formats produce valid payloads', () {
    final result = exportDictionaryWords('ZIME', 'demo', [
      const ExportWord('你好', 'ni hao', 100),
      const ExportWord('hello', '', 1),
    ]);
    expect(result.written, 1);
    final map = jsonDecode(utf8.decode(result.bytes)) as Map<String, dynamic>;
    expect(map['format'], 'zime.dictionary.v1');

    final text = exportDictionaryWords('TEXT', 'demo', [
      const ExportWord('你好', 'ni hao', 100),
      const ExportWord('hello', '', 1),
    ]);
    final content = utf8.decode(text.bytes);
    expect(content, contains('你好\tni hao\t100'));
    expect(content, contains('hello'));

    final gboard = exportDictionaryWords('GBOARD', 'demo', [
      const ExportWord('你好', 'ni hao', 100),
    ]);
    final zipBytes = gboard.bytes;
    expect(zipBytes[0], 0x50);
    expect(zipBytes[1], 0x4B);
    final tmp = File('${Directory.systemTemp.path}/zime_gboard_test_$pid.zip')
      ..writeAsBytesSync(zipBytes);
    addTearDown(() {
      try {
        tmp.deleteSync();
      } catch (_) {}
    });
    final check = Process.runSync('/usr/bin/unzip', ['-p', tmp.path, 'dictionary.txt']);
    expect(check.exitCode, 0);
    expect(check.stdout.toString(), contains('nihao\t你好\tzh-CN'));
  });

  test('MacDictionaryService lookup and cell state work on local dirs', () async {
    final tmp = await Directory.systemTemp.createTemp('zime_dict_test_');
    addTearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });
    final userDir = Directory('${tmp.path}/user')..createSync(recursive: true);
    final sharedDir = Directory('${tmp.path}/shared')
      ..createSync(recursive: true);
    File('${sharedDir.path}/rime_ice.dict.yaml').writeAsStringSync(
      '---\nname: rime_ice\n...\nimport_tables:\n  - cn_dicts/test\n',
    );
    Directory('${sharedDir.path}/cn_dicts').createSync();
    File('${sharedDir.path}/cn_dicts/test.dict.yaml').writeAsStringSync(
      '---\nname: test\n...\n你好\tni hao\t1000\n拟好\tni hao\t500\n',
    );
    File('${sharedDir.path}/rime_ice.schema.yaml').writeAsStringSync(
      'schema:\n  schema_id: rime_ice\nfilters:\n  - lua_filter@*pin_cand_filter\n',
    );
    File('${userDir.path}/custom_phrase.txt').writeAsStringSync(
      '# Rime table\n#@db_name\tcustom_phrase.txt\n\n你好呀\tnihaoya\t1\n',
    );

    final service = MacDictionaryService(
      userDir: userDir.path,
      sharedDir: sharedDir.path,
      redeploy: false,
    );
    final cells = await service.getCellDictionaries();
    expect(cells.builtins.length, 19);
    expect(cells.dictionaries.pending, isFalse);

    final phrases = await service.getDictionaryPhrases();
    expect(phrases.entries.length, 1);
    expect(phrases.entries.first.code, 'nihaoya');

    final lookup = await service.lookupWord('你好');
    expect(lookup.error, isFalse);
    expect(lookup.word!.reading, 'ni hao');
    expect(lookup.word!.readingGuessed, isFalse);
    expect(lookup.word!.builtInWeight, 1000);
    expect(lookup.word!.keyboards.single.code, 'nihao');
    final candidates = lookup.word!.candidates.single;
    expect(candidates.length, 2);
    expect(candidates.first.text, '你好');
    expect(candidates.first.builtIn, isTrue);
    expect(candidates.last.text, '拟好');
  });

  test('MacDictionaryService applies local cell, pins and hidden list', () async {
    final tmp = await Directory.systemTemp.createTemp('zime_dict_apply_');
    addTearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    });
    final userDir = Directory('${tmp.path}/user')..createSync(recursive: true);
    final sharedDir = Directory('${tmp.path}/shared')
      ..createSync(recursive: true);
    File('${sharedDir.path}/rime_ice.schema.yaml').writeAsStringSync(
      'schema:\n  schema_id: rime_ice\nfilters:\n  - lua_filter@*pin_cand_filter\n',
    );
    File('${sharedDir.path}/rime_ice.dict.yaml').writeAsStringSync(
      '---\nname: rime_ice\n...\n',
    );
    Directory('${userDir.path}/cell-dictionaries').createSync(recursive: true);
    File('${userDir.path}/cell-dictionaries/cell_local_test.dict.yaml')
        .writeAsStringSync(
      '---\nname: cell_local_test\nversion: "1"\nsort: by_weight\n...\n你好\tni hao\t1000\n',
    );
    File('${userDir.path}/cell-dictionaries/state.json').writeAsStringSync(
      jsonEncode({
        'installed': [
          {
            'id': 'local_test',
            'name': '本地测试',
            'category': '我导入的',
            'count': 1,
            'sha256': 'x',
          },
        ],
        'selected': ['local_test'],
        'applied': <String>[],
        'seeded': <String>[],
      }),
    );
    final service = MacDictionaryService(
      userDir: userDir.path,
      sharedDir: sharedDir.path,
      redeploy: false,
    );

    // phrase + pin + managed schema patch
    final added = await service.addPhrase(
      word: '你好',
      code: 'nihao',
      weight: 5,
      place: 2,
    );
    expect(added.entries.single.code, 'nihao');
    expect(added.pinRows.single.place, 2);
    expect(added.pinRows.single.group, '我的短语');
    final custom = File('${userDir.path}/rime_ice.custom.yaml').readAsStringSync();
    expect(custom, contains('# BEGIN ZIME DICTIONARY'));
    expect(custom, contains('pin_cand_filter:'));
    expect(custom, contains('nihao'));
    expect(custom, contains('\\t你好'));

    // delete + restore writes and removes hidden list and filter patch
    expect(await service.lookupDelete('你好'), isTrue);
    expect((await service.getDeletedCandidates()).single.word, '你好');
    var patched = File('${userDir.path}/rime_ice.custom.yaml').readAsStringSync();
    expect(patched, contains('lua_filter@*zime_hidden_filter'));
    expect(await service.restoreDeletedCandidate('你好'), isTrue);
    expect(await service.getDeletedCandidates(), isEmpty);
    patched = File('${userDir.path}/rime_ice.custom.yaml').readAsStringSync();
    expect(patched, isNot(contains('zime_hidden_filter')));

    // apply local pack writes rime_ice.dict.yaml and marks applied
    final cells = await service.getCellDictionaries();
    expect(cells.dictionaries.pending, isTrue);
    final applied = await service.cellDictionaryApply();
    expect(applied.dictionaries.pending, isFalse);
    expect(applied.dictionaries.applied, contains('local_test'));
    final rime = File('${userDir.path}/rime_ice.dict.yaml').readAsStringSync();
    expect(rime, contains('  - cell_local_test'));
    expect(File('${userDir.path}/cell_local_test.dict.yaml').existsSync(), isTrue);

    // English words from applied packs get a real rime_ice translator table
    File('${userDir.path}/cell-dictionaries/cell_local_test.en.txt')
        .writeAsStringSync('Hello\nTeam Spirit\n');
    await service.cellDictionarySelectEnglish(true);
    final appliedEnglish = await service.cellDictionaryApply();
    expect(appliedEnglish.dictionaries.appliedEnglish, isTrue);
    final enDict =
        File('${userDir.path}/user_zime_cells_en26.dict.yaml').readAsStringSync();
    expect(enDict, contains('Hello\thello\t100'));
    expect(enDict, contains('Team Spirit\tteamspirit\t100'));
    final enCustom =
        File('${userDir.path}/rime_ice.custom.yaml').readAsStringSync();
    expect(enCustom, contains('user_zime_cells_en26'));
    expect(enCustom, contains('table_translator@zime_cells_en'));
  });

  testWidgets('DictionarySettingsPage renders four tabs plus extra tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: DictionarySettingsPage(
          host: _FakeHost(),
          extraTabs: [
            (title: '记忆与备份', child: const Center(child: Text('备份内容'))),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (final title in ['我的短语', '导入词库', '删掉的候选', '查词', '记忆与备份']) {
      expect(find.text(title), findsWidgets);
    }
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('编程常用'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('旧词'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-3')));
    await tester.pumpAndSettle();
    expect(find.text('查词'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('dictionary-tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('备份内容'), findsOneWidget);
  });
}

class _FakeHost implements DictionaryHost {
  bool deleted = false;

  @override
  Future<DictionaryPhrasesData> getDictionaryPhrases() async =>
      DictionaryPhrasesData(
        entries: [
          DictionaryPhraseEntry(
            word: '你好呀',
            shownWord: '你好呀',
            typedWord: '你好呀',
            code: 'nihaoya',
            weight: 1,
          ),
        ],
        pinRows: [
          DictionaryPinRow(
            word: '你好呀',
            shownWord: '你好呀',
            codes: const ['nihaoya'],
            place: 1,
            group: '我的短语',
            detail: '我的短语 · 编码 nihaoya · 第 1 位',
            pins: const [
              DictionaryPin(code: 'nihaoya', word: '你好呀', place: 1, schema: ''),
            ],
          ),
        ],
        pinGroups: const ['我的短语'],
        currentPinGroup: '我的短语',
      );

  @override
  Future<CellDictionaryData> getCellDictionaries() async => CellDictionaryData(
    dictionaries: CellDictionaryStateData(
      installed: [
        InstalledCellDictionary(
          id: 'builtin_programming',
          name: '编程常用',
          category: '编程与 AI',
          count: 1200,
          skipped: 0,
          sourceUrl: '',
          sha256: 'abc',
          english: 0,
          stroke: 0,
          annotated: 0,
          known: 0,
          readingsChecked: true,
          weightsKept: true,
          weightFormat: 3,
        ),
      ],
      selected: {'builtin_programming'},
      applied: {'builtin_programming'},
      selectedEnglish: false,
      appliedEnglish: false,
      pending: false,
    ),
    autoUpdate: true,
    builtins: const [
      BuiltinCellDictionary(
        id: 'builtin_programming',
        name: '编程常用',
        category: '编程与 AI',
        sourceUrl: '',
        defaultOn: false,
      ),
    ],
    offers: const [
      CellDictionaryOffer(
        id: 'sogou_1',
        sourceId: 1,
        name: '测试词库',
        category: '游戏',
        entryCount: 100,
        downloadBytes: 1024,
        sourceUrl: '',
        aliases: '',
      ),
    ],
    exportFormats: const [
      DictionaryExportFormatOption(
        name: 'ZIME',
        label: 'ZIME 词库',
        note: '手机版、电脑版都能直接导入',
        extension: 'json',
      ),
    ],
    sourceUrl: macDictionaryCatalogSourceUrl,
    costCurve: DictionaryCostCurve.desktop,
  );

  @override
  Future<List<DeletedCandidate>> getDeletedCandidates() async => [
    const DeletedCandidate(word: '旧词', t9: false),
  ];

  @override
  Future<LookupResponse> lookupWord(String word, {String? reading}) async =>
      LookupResponse(
        word: WordLookupData(
          word: word,
          reading: 'ni hao',
          readingGuessed: false,
          sources: const [LookupSource(name: '内置词库', detail: '权重 1000')],
          builtInWeight: 1000,
          inPhrases: false,
          learned: false,
          deleted: false,
          unlisted: false,
          ranks: '',
          keyboards: const [
            LookupKeyboard(label: '全拼', schemaId: 'rime_ice', code: 'nihao'),
          ],
          candidates: const [
            [
              LookupCandidate(
                text: '你好',
                rank: 1,
                weight: 1000,
                single: false,
                builtIn: true,
                imported: false,
                phrase: false,
                learned: false,
                pinned: false,
                deleted: false,
              ),
            ],
          ],
        ),
        japanese: null,
        error: false,
      );

  @override
  Future<DictionaryPhrasesData> addPhrase({
    required String word,
    required String code,
    int? weight,
    int? place,
  }) async => await getDictionaryPhrases();

  @override
  Future<DictionaryPhrasesData> deletePhrase(int index) async =>
      await getDictionaryPhrases();

  @override
  Future<DictionaryPhrasesData> exportPhrases() async =>
      await getDictionaryPhrases();

  @override
  Future<DictionaryPhrasesData> importPhrases() async =>
      await getDictionaryPhrases();

  @override
  Future<DictionaryPhrasesData> unpinPins(List<DictionaryPin> pins) async =>
      await getDictionaryPhrases();

  @override
  Future<DictionaryPhrasesData> updatePhrase({
    required int index,
    required String word,
    required String code,
    int? weight,
    int? place,
  }) async => await getDictionaryPhrases();

  @override
  Future<CellDictionaryData> cellDictionaryApply() async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionaryCheckUpdates() async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionaryDownload(String id) async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionaryExport({
    required String? source,
    required String name,
    required String format,
  }) async => await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionaryImport() async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionaryRemove(String id) async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionarySelect(String id, bool selected) async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionarySelectEnglish(bool enabled) async =>
      await getCellDictionaries();

  @override
  Future<CellDictionaryData> cellDictionarySetAutoUpdate(bool enabled) async =>
      await getCellDictionaries();

  @override
  Future<bool> lookupAddPhrase(String word, String reading) async => true;

  @override
  Future<bool> lookupDelete(String word) async => true;

  @override
  Future<bool> lookupLearn(String word, List<LookupKeyboard> keyboards) async =>
      true;

  @override
  Future<bool> lookupRestore(String word) async => true;

  @override
  Future<bool> lookupSetPinned(
    LookupKeyboard keyboard,
    String text,
    bool pinned,
  ) async => true;

  @override
  Future<void> openExternalUrl(String url) async {}

  @override
  Future<bool> restoreDeletedCandidate(String word) async => true;
}
