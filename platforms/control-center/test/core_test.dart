import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/app_auto_switch.dart';
import 'package:zime_control_center/core/clipboard_history.dart';
import 'package:zime_control_center/core/clipboard_sync_server.dart';
import 'package:zime_control_center/core/console_settings.dart';
import 'package:zime_control_center/core/desktop_shell.dart';
import 'package:zime_control_center/core/dictionary_repository.dart';
import 'package:zime_control_center/core/learned_words.dart';
import 'package:zime_control_center/core/lan_sync_qr.dart';
import 'package:zime_control_center/core/localsend_client.dart';
import 'package:zime_control_center/core/native_preferences.dart';
import 'package:zime_control_center/core/schema_repository.dart';
import 'package:zime_control_center/core/typing_stats_model.dart';
import 'package:zime_control_center/core/webdav_sync.dart';
import 'package:zime_control_center/core/zime_paths.dart';
import 'package:zime_control_center/core/windows_ocr.dart';
import 'package:zime_control_center/core/zime_rust_ffi.dart';

const _macStats =
    'v=1\n'
    'total=2157,0,6689,764,743,699,0,0,0,0,1815,88608,1815,0\n'
    'hours=0,0,0,0,0,0,0,0,0,15,1031,384,176,367,166,0,0,0,0,0,0,0,0,18\n'
    'sources=0,1793,0,22,342,0,0\n'
    'fixes=0,0,0,0\n'
    'pairs=\n'
    'best=0,2139,20809\n'
    'best2=119\n'
    'id=mac-test\n'
    'c/kb/zh/pinyin/qwerty=203,0,0,787,184,203,80,66,2,20809,313007,200;中文 · 拼音 · 26键\n'
    'd20808=18,0,62,20,4,4,0,0,0,0,18,400,18,0\n'
    'd20809=2139,0,6627,744,739,695,0,0,0,0,1797,88208,1797,0\n'
    'k20808=space:8,a:5\n'
    'k20809=space:99,a:31,backspace:12\n';

const _peerStats =
    'v=1\n'
    'total=354,163,2353,818,147,123,19,15,0,0,354,514282,342,0\n'
    'hours=31,0,0,0,0,0,0,0,0,41,2,46,39,25,0,0,0,0,30,0,8,28,29,75\n'
    'sources=142,203,0,9,0,0,0\n'
    'fixes=17,0,0,1\n'
    'pairs=47:1,163:4\n'
    'best=0,184,20809\n'
    'best2=0\n'
    'id=android-test\n'
    'c/kb/zh/pinyin/qwerty=203,0,0,787,184,203,80,66,2,20809,313007,200;中文 · 拼音 · 26键\n'
    'c/kb/zh/pinyin/t9=142,0,0,473,59,142,63,53,2,20809,201275,142;中文 · 拼音 · 九键\n'
    'd20809=184,159,1114,400,70,64,14,5,0,0,184,226146,178,0\n'
    'k20809=space:120,a:18,b:3\n';

void main() {
  test('per-app auto switch rules encode/decode and app catalog parse', () {
    const rules = [
      AppSwitchRule(bundleId: 'com.apple.Terminal', name: '终端', mode: 'english'),
      AppSwitchRule(bundleId: 'com.apple.Notes', name: '备忘录', mode: 'chinese'),
    ];
    final encoded = encodeAppSwitchRules(rules);
    expect(encoded, contains('com.apple.Terminal'));
    expect(decodeAppSwitchRules(encoded), rules);
    expect(encodeAppSwitchRules(const []), '');
    expect(decodeAppSwitchRules(''), isEmpty);
    expect(decodeAppSwitchRules('not json'), isEmpty);
    expect(decodeAppSwitchRules({'bundleId': 'x'}), isEmpty);

    final dirty = jsonEncode([
      {'bundleId': ' com.apple.Terminal ', 'name': '', 'mode': 'english'},
      {'bundleId': 'com.apple.Terminal', 'name': 'dup', 'mode': 'chinese'},
      {'bundleId': 'bad id', 'name': 'bad', 'mode': 'english'},
      {'bundleId': 'com.example.badmode', 'mode': 'klingon'},
      {'bundleId': 'com.apple.Notes', 'mode': 'chinese'},
    ]);
    final parsed = decodeAppSwitchRules(dirty);
    expect(parsed, [
      const AppSwitchRule(
        bundleId: 'com.apple.Terminal',
        name: 'com.apple.Terminal',
        mode: 'english',
      ),
      const AppSwitchRule(
        bundleId: 'com.apple.Notes',
        name: 'com.apple.Notes',
        mode: 'chinese',
      ),
    ]);
    expect(rules.first.modeLabel, '英文');
    expect(rules.last.modeLabel, '中文');
    expect(isValidAppSwitchBundleId('com.apple.Terminal'), true);
    expect(isValidAppSwitchBundleId('com.apple Terminal'), false);
    expect(isValidAppSwitchBundleId('  '), false);

    final apps = decodeAppSwitchApps({
      'ok': true,
      'apps': [
        {'bundleId': 'com.apple.Terminal', 'name': '终端', 'running': true},
        {'bundleId': 'com.apple.Terminal', 'name': '重复', 'running': false},
        {'bundleId': 'com.apple.Notes', 'name': '', 'running': false},
        {'bundleId': '', 'name': '无效'},
        {'name': '缺少 ID'},
      ],
    });
    expect(apps, [
      const AppSwitchApp(
        bundleId: 'com.apple.Terminal',
        name: '终端',
        running: true,
      ),
      const AppSwitchApp(
        bundleId: 'com.apple.Notes',
        name: 'com.apple.Notes',
        running: false,
      ),
    ]);
    expect(filterAppSwitchApps(apps, ''), apps);
    expect(filterAppSwitchApps(apps, '终端').single.bundleId, 'com.apple.Terminal');
    expect(
      filterAppSwitchApps(apps, 'NOTES').single.bundleId,
      'com.apple.Notes',
    );
    expect(filterAppSwitchApps(apps, 'missing'), isEmpty);
  });

  test('Windows/Linux process lists feed the per-app switch picker', () async {
    final windows = parseWindowsTasklistCsv(
      '"Code.exe","4321","Console","1","80,000 K"\n'
      '"System","4","Services","0","128 K"\n'
      '"explorer.exe","900","Console","1","40,000 K"\n'
      '"code.exe","5555","Console","1","10,000 K"\n'
      '"ZIME Hub.exe","777","Console","1","30,000 K"\r\n'
      '"bad name.exe","888","Console","1","1 K"\n',
    );
    expect(windows.map((a) => a.bundleId), ['Code.exe', 'explorer.exe']);
    expect(windows.first.name, 'Code');
    expect(windows.every((a) => a.running), true);

    final linux = parseLinuxProcessList(
      'firefox\n'
      'kworker/0:1\n'
      'code\n'
      'zime_control_center\n'
      'firefox\n'
      '[rcu_gp]\n'
      'systemd\n'
      '  chrome\n',
    );
    expect(linux.map((a) => a.bundleId), ['chrome', 'code', 'firefox', 'systemd']);

    final commands = <List<String>>[];
    Future<ProcessResult> fakeRun(List<String> command) async {
      commands.add(command);
      return ProcessResult(1, 0, '"Code.exe","1","Console","1","1 K"\n', '');
    }

    final winApps = await loadRunningAppsForPlatform(
      os: 'windows',
      processRunner: fakeRun,
    );
    expect(commands.last, ['tasklist', '/FO', 'CSV', '/NH']);
    expect(winApps.single.name, 'Code');

    await loadRunningAppsForPlatform(
      os: 'linux',
      processRunner: (command) async {
        commands.add(command);
        return ProcessResult(1, 0, 'code\n', '');
      },
    );
    expect(commands.last, ['ps', '-eo', 'comm=']);

    expect(
      await loadRunningAppsForPlatform(
        os: 'macos',
        processRunner: fakeRun,
      ),
      isEmpty,
    );
  });

  test('Windows OCR maps locale, parses markers and cleans its script', () async {
    expect(windowsOcrLanguageTag('zh-CN'), 'zh-Hans-CN');
    expect(windowsOcrLanguageTag('zh-TW'), 'zh-Hant-TW');
    expect(windowsOcrLanguageTag('en-US'), 'en-US');
    expect(windowsOcrLanguageTag('ja-JP'), 'ja-JP');
    expect(windowsOcrLanguageTag('fr-FR'), 'fr-FR');

    const stdout =
        'warning\r\nZIME_OCR_BEGIN\r\n第一行\r\nsecond line\r\nZIME_OCR_END\r\n';
    expect(parseWindowsOcrOutput(stdout), '第一行\nsecond line');
    expect(parseWindowsOcrOutput('ZIME_OCR_BEGIN\n只有开头'), isNull);
    expect(parseWindowsOcrOutput('没有标记'), isNull);

    final tmp = Directory.systemTemp.createTempSync('zime_ocr_test_');
    addTearDown(() {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
    List<String>? commandSeen;
    String? scriptSeen;
    final result = await captureWindowsScreen(
      locale: 'zh-CN',
      tempDir: tmp,
      operatingSystem: 'windows',
      processRunner: (command) async {
        commandSeen = command;
        scriptSeen = File(command[command.length - 2]).readAsStringSync();
        return ProcessResult(1, 0, stdout, '');
      },
    );
    expect(result.ok, true);
    expect(result.text, '第一行\nsecond line');
    expect(commandSeen!.first, 'powershell.exe');
    expect(commandSeen!.last, 'zh-Hans-CN');
    expect(commandSeen, contains('-STA'));
    expect(scriptSeen, contains('Windows.Media.Ocr.OcrEngine'));
    expect(scriptSeen, contains('System.Windows.Forms.SystemInformation'));
    expect(tmp.listSync(), isEmpty);

    final noEngine = await captureWindowsScreen(
      tempDir: tmp,
      operatingSystem: 'windows',
      processRunner: (_) async => ProcessResult(1, 1, '', 'NO_OCR_ENGINE'),
    );
    expect(noEngine.ok, false);
    expect(noEngine.error, contains('OCR 语言包'));
    expect(tmp.listSync(), isEmpty);

    final linux = await captureWindowsScreen(
      tempDir: tmp,
      operatingSystem: 'linux',
      processRunner: (_) async => ProcessResult(1, 0, stdout, ''),
    );
    expect(linux.ok, false);
    expect(linux.error, contains('仅支持 Windows'));
  });

  test('typing stats decode/merge matches v=1 wire schema', () {
    final mac = TypingStatsRecord.decode(_macStats);
    expect(mac.chars, 2157);
    expect(mac.total.length, kDayFieldCount);
    expect(mac.sources.length, kSourceCount);
    expect(mac.fixes.length, kFixCount);
    expect(mac.combos['kb/zh/pinyin/qwerty']!.label, '中文 · 拼音 · 26键');
    expect(mac.combos['kb/zh/pinyin/qwerty']!.counts.length, kComboFieldCount);

    final peer = TypingStatsRecord.decode(_peerStats);
    final merged = mac.plus(peer);
    expect(merged.chars, 2511);
    expect(merged.keys, 9042);
    expect(merged.total[11], 602890);
    expect(merged.sources[1], 1996);
    expect(merged.fixes[0], 17);
    expect(merged.wrongPairs[163], 4);
    expect(merged.wrongPairs[47], 1);
    expect(merged.bestSpeed, 119);
    expect(merged.bestDayChars, 2323);
    expect(merged.bestDay, 20809);
    expect(merged.days[20809]![0], 2323);
    expect(merged.combos['kb/zh/pinyin/qwerty']!.chars, 406);
    expect(merged.combos.containsKey('kb/zh/pinyin/t9'), true);
    expect(merged.topWrongPairs().first.intended, 'h');
    expect(merged.topWrongPairs().first.typed, 'g');
    expect(merged.keyCountsInRange(20809, 20809), {
      'space': 219,
      'a': 49,
      'backspace': 12,
      'b': 3,
    });
    expect(merged.keyCountsInRange(20808, 20809)['a'], 54);
    expect(merged.dayFieldInRange(20808, 20809, kDayKeys), 7803);
    final legacy = TypingStatsRecord.decode(
      'v=1\nd20808=18,0,62,20,4,4,0,0,0,0,18,400,18,0\n',
    );
    expect(legacy.keyDays, isEmpty);

    final roundtrip = TypingStatsRecord.decode(merged.encode());
    expect(roundtrip.chars, merged.chars);
    expect(roundtrip.combos['kb/zh/pinyin/t9']!.chars, 142);
    expect(roundtrip.wrongPairs[163], 4);
    expect(roundtrip.keyCountsInRange(20809, 20809)['space'], 219);
    expect(roundtrip.encode().contains('k20809='), true);
  });

  test('day index converts back to local calendar date', () {
    expect(dayIndexToDateString(20809), '2026-12-22');
    expect(dayIndexToDateString(20808), '2026-12-21');
    expect(currentDayIndex(DateTime(2026, 12, 22, 23, 59)), 20809);
  });

  test('loadStatsBundle discovers local + peer snapshots via Rust core', () {
    final dir = Directory.systemTemp.createTempSync('zime_stats_test');
    try {
      File('${dir.path}/typing_stats_mac.txt').writeAsStringSync(_macStats);
      Directory('${dir.path}/typing_stats_peers').createSync();
      File('${dir.path}/typing_stats_peers/android-01cc836b.txt')
          .writeAsStringSync(_peerStats);
      final bundle = loadStatsBundle(dir.path);
      expect(bundle.snapshots.length, 2);
      expect(bundle.usedRust, true);
      expect(bundle.merged.chars, 2511);
      expect(bundle.merged.combos.length, 2);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test(
    'dictionary catalog reads manifest, rime_ice enabled ids and custom dicts',
    () {
      final root = Directory.systemTemp.createTempSync('zime_dict_test');
      try {
        final shared = Directory('${root.path}/shared')..createSync();
        File('${shared.path}/manifest.json').writeAsStringSync(
          jsonEncode({
            'builtin_cell_dictionaries': [
              {
                'mac_id': 'cell_builtin_programming',
                'name': '编程开发',
                'category': '技术与学术',
              },
              {
                'mac_id': 'cell_builtin_missing',
                'name': '缺失',
                'category': '技术与学术',
              },
            ],
          }),
        );
        File('${shared.path}/cell_builtin_programming.dict.yaml')
            .writeAsStringSync(
              '# ZIME\n---\nname: cell_builtin_programming\n...\n变量\tbian liang\t100\n函数\than shu\t100\n',
            );
        final userDir = '${root.path}/user';
        Directory(userDir).createSync();
        File('$userDir/rime_ice.dict.yaml').writeAsStringSync(
          'import_tables:\n  - cn_dicts/8105\n  - cell_builtin_programming\n  - cell_custom_demo\nother: 1\n',
        );
        File('$userDir/cell_custom_demo.dict.yaml').writeAsStringSync(
          '# ZIME_DISPLAY_NAME: 演示词库\n---\n...\n词条\\(ci tiao\t100\n',
        );
        final catalog = loadDictionaryCatalog(
          userDir,
          sharedDataDir: shared.path,
        );
        expect(catalog.builtins.length, 1);
        expect(catalog.builtins.first.name, '编程开发');
        expect(catalog.builtins.first.entryCount, 2);
        expect(catalog.builtins.first.enabled, true);
        expect(catalog.customs.length, 1);
        expect(catalog.customs.first.name, '演示词库');
        expect(catalog.customs.first.enabled, true);
        expect(catalog.customs.first.entryCount, 1);
      } finally {
        root.deleteSync(recursive: true);
      }
    },
  );

  test('console settings persist as JSON', () {
    final dir = Directory.systemTemp.createTempSync('zime_settings_test');
    try {
      final initial = ConsoleSettings.load(dir.path);
      expect(initial.localSendAlias, 'ZIME Hub');
      initial
        ..localSendAlias = '办公室 Mac'
        ..autoAcceptText = false
        ..autoCopyReceivedText = false
        ..themeMode = 'dark'
        ..webdavUrl = 'https://dav.example.com/dav/'
        ..webdavUser = 'alice'
        ..webdavPassword = 'secret-app-pass'
        ..webdavFolder = 'ZIME-DEV'
        ..webdavPassphrase = 'e2ee-pass'
        ..webdavEnabled = true
        ..syncDeviceId = 'mac-12345678'
        ..syncDeviceName = '办公室 Mac'
        ..syncDeviceRole = 'follower'
        ..syncPairingCode = 'ABCDEFGHIJKLMNOPQRSTUVWX'
        ..save(dir.path);
      final loaded = ConsoleSettings.load(dir.path);
      expect(loaded.localSendAlias, '办公室 Mac');
      expect(loaded.autoAcceptText, false);
      expect(loaded.autoCopyReceivedText, false);
      expect(loaded.themeMode, 'dark');
      expect(loaded.webdavUrl, 'https://dav.example.com/dav/');
      expect(loaded.webdavUser, 'alice');
      expect(loaded.webdavPassword, 'secret-app-pass');
      expect(loaded.webdavFolder, 'ZIME-DEV');
      expect(loaded.webdavPassphrase, 'e2ee-pass');
      expect(loaded.webdavEnabled, true);
      expect(loaded.syncDeviceId, 'mac-12345678');
      expect(loaded.syncDeviceName, '办公室 Mac');
      expect(loaded.syncDeviceRole, 'follower');
      expect(loaded.syncPairingCode, 'ABCDEFGHIJKLMNOPQRSTUVWX');
      final overlay = ConsoleSettings()
        ..applyNativePreferences({
          'zime.webdav.enabled': true,
          'zime.webdav.url': 'https://native.example/dav/',
          'zime.webdav.user': 'bob',
          'zime.webdav.folder': 'NATIVE',
          'zime.sync.deviceId': 'mac-native',
          'zime.sync.deviceRole': 'hub',
          'zime.sync.pairingCode': 'short',
        });
      expect(overlay.webdavEnabled, true);
      expect(overlay.webdavUrl, 'https://native.example/dav/');
      expect(overlay.webdavUser, 'bob');
      expect(overlay.webdavFolder, 'NATIVE');
      expect(overlay.syncDeviceId, 'mac-native');
      expect(overlay.syncDeviceRole, 'hub');
      expect(overlay.syncPairingCode, isEmpty); // 过短的配对码被忽略
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test('LAN sync QR payload matches Android ZIME scanner format', () {
    final payload = buildLanSyncQrPayload(
      url: 'http://192.168.1.20:18740/',
      code: 'ABCDEFGHIJKLMNOPQRSTUVWX',
    );
    expect(payload, isNotNull);
    final uri = Uri.parse(payload!);
    expect(uri.scheme, 'zime');
    expect(uri.host, 'lan-sync');
    expect(uri.queryParameters['v'], '1');
    expect(uri.queryParameters['url'], 'http://192.168.1.20:18740');
    expect(uri.queryParameters['code'], 'ABCDEFGHIJKLMNOPQRSTUVWX');

    expect(buildLanSyncQrPayload(url: 'ftp://192.168.1.2:18740', code: 'ABCDEFGHIJKLMNOPQRSTUVWX'), isNull);
    expect(buildLanSyncQrPayload(url: 'http://192.168.1.2:18740', code: 'too-short'), isNull);
    expect(buildLanSyncQrPayload(url: 'http://192.168.1.2:18740', code: 'ABCDEFGHIJKLMNO PQRSTUVWX'), isNull);
  });

  test(
    'LocalSend client sends text and file over real v2.1 HTTP flow',
    () async {
      final tmp = Directory.systemTemp.createTempSync('zime_localsend_test');
      final receiver = LocalSendHubClient(
        alias: 'Receiver',
        downloadDir: '${tmp.path}/recv',
        autoAcceptText: true,
        acceptIncoming: true,
        enableMulticast: false,
        portCandidates: [0],
        fingerprint: 'receiver-fp',
      );
      final sender = LocalSendHubClient(
        alias: 'Sender',
        downloadDir: '${tmp.path}/send',
        enableMulticast: false,
        portCandidates: [0],
        fingerprint: 'sender-fp',
      );
      try {
        await receiver.start();
        await sender.start();
        expect(receiver.isRunning, true);
        expect(receiver.boundPort, greaterThan(0));

        final peer = DiscoveredLocalSendPeer(
          fingerprint: 'receiver-fp',
          alias: 'Receiver',
          ip: '127.0.0.1',
          port: receiver.boundPort,
          protocol: 'http',
          deviceModel: 'test',
          deviceType: 'desktop',
        );

        final msg = await sender.sendText(peer, '你好 LocalSend');
        expect(msg, contains('已发送'));
        expect(receiver.lastReceivedText, '你好 LocalSend');

        final src = File('${tmp.path}/note.dat')
          ..writeAsStringSync('file body');
        await sender.sendFile(peer, src.path);
        final saved = File('${tmp.path}/recv${Platform.pathSeparator}note.dat');
        expect(saved.existsSync(), true);
        expect(saved.readAsStringSync(), 'file body');
      } finally {
        await sender.dispose();
        await receiver.dispose();
        tmp.deleteSync(recursive: true);
      }
    },
  );

  test('dictionary toggle and custom import mirror native manager', () {
    final root = Directory.systemTemp.createTempSync('zime_dict_toggle_test');
    try {
      final shared = Directory('${root.path}/shared')..createSync();
      final user = Directory('${root.path}/user')..createSync();
      File('${shared.path}/manifest.json').writeAsStringSync(
        jsonEncode({
          'builtin_cell_dictionaries': [
            {'mac_id': 'cell_builtin_a', 'name': '词库A', 'category': '分类'},
            {'mac_id': 'cell_builtin_b', 'name': '词库B', 'category': '分类'},
          ],
        }),
      );
      for (final id in ['cell_builtin_a', 'cell_builtin_b']) {
        File('${shared.path}/$id.dict.yaml')
            .writeAsStringSync('# ZIME\n---\nname: $id\n...\n词条\tci tiao\t1\n');
      }
      expect(
        saveEnabledDictionaryIds(user.path, [
          'cell_builtin_a',
        ], sharedDataDir: shared.path),
        true,
      );
      var rime = File('${user.path}/rime_ice.dict.yaml').readAsStringSync();
      expect(rime.contains('cn_dicts/8105'), true);
      expect(rime.contains('cell_builtin_a'), true);
      expect(rime.contains('cell_builtin_b'), false);
      expect(readEnabledDictionaryIds(user.path), ['cell_builtin_a']);

      expect(
        saveEnabledDictionaryIds(user.path, [], sharedDataDir: shared.path),
        true,
      );
      expect(File('${user.path}/rime_ice.dict.yaml').existsSync(), false);

      final src = File('${root.path}/导入 测试.txt')
        ..writeAsStringSync('你好\tni hao\t100\n世界\\tshi jie\t50\n');
      final imported = importCustomDictionary(user.path, src.path);
      expect(imported.isBuiltin, false);
      expect(imported.name, '导入 测试');
      expect(imported.id.startsWith('cell_custom_'), true);
      expect(imported.entryCount, 2);
      expect(imported.enabled, false);
      final content = File('${user.path}/${imported.id}.dict.yaml')
          .readAsStringSync();
      expect(content.contains('# ZIME_DISPLAY_NAME: 导入 测试'), true);
      expect(content.contains('你好\tni hao\t100'), true);
      expect(content.contains('世界\\tshi jie\t50'), true);

      expect(
        saveEnabledDictionaryIds(user.path, [
          imported.id,
        ], sharedDataDir: shared.path),
        true,
      );
      final catalog = loadDictionaryCatalog(
        user.path,
        sharedDataDir: shared.path,
      );
      expect(catalog.enabledCount, 1);
      expect(catalog.customs.single.enabled, true);
      expect(
        () => importCustomDictionary(
          user.path,
          (File('${root.path}/bad.txt')..writeAsStringSync('没有制表符\n')).path,
        ),
        throwsFormatException,
      );
    } finally {
      root.deleteSync(recursive: true);
    }
  });

  test('NativePreferences writes and reads through defaults/plutil', () {
    if (!Platform.isMacOS) return;
    final domain = 'com.ziven.inputmethod.ZIME.test.$pid';
    final prefs = NativePreferences(domain: domain);
    try {
      expect(prefs.isSupported, true);
      expect(prefs.writeString('zime.candidate.theme', 'dark'), true);
      expect(prefs.writeBool('zime.candidate.showPreedit', false), true);
      expect(prefs.writeDouble('zime.candidate.fontSize', 17.0), true);
      expect(prefs.writeInt('zime.sync.configRevision', 3), true);
      expect(
        prefs.writeStringArray('zime.dictionaries.enabledIds', [
          'cell_builtin_a',
          'cell_custom_demo',
        ]),
        true,
      );
      final all = prefs.readAllSync([
        'zime.candidate.theme',
        'zime.candidate.showPreedit',
        'zime.candidate.fontSize',
        'zime.sync.configRevision',
        'zime.dictionaries.enabledIds',
      ]);
      expect(all['zime.candidate.theme'], 'dark');
      expect(all['zime.candidate.showPreedit'], false);
      expect(all['zime.candidate.fontSize'], 17);
      expect(all['zime.sync.configRevision'], 3);
      expect(all['zime.dictionaries.enabledIds'], [
        'cell_builtin_a',
        'cell_custom_demo',
      ]);
    } finally {
      Process.runSync('defaults', ['delete', domain]);
    }
  });

  test('NativePreferences local JSON backend stores typed values per domain', () {
    final root = Directory.systemTemp.createTempSync('zime_prefs_test_');
    try {
      final file = '${root.path}/native_preferences.json';
      const domain = 'com.ziven.inputmethod.ZIME.test';
      final prefs = NativePreferences(domain: domain, localConfigPath: file);
      expect(prefs.isSupported, true);
      expect(prefs.storagePath, file);
      expect(prefs.readAllSync(['zime.candidate.theme']), isEmpty);
      expect(prefs.writeString('zime.candidate.theme', 'dark'), true);
      expect(prefs.writeBool('zime.candidate.showPreedit', false), true);
      expect(prefs.writeDouble('zime.candidate.fontSize', 17.0), true);
      expect(prefs.writeInt('zime.sync.configRevision', 3), true);
      expect(
        prefs.writeStringArray('zime.dictionaries.enabledIds', [
          'cell_builtin_a',
          'cell_custom_demo',
        ]),
        true,
      );
      final all = prefs.readAllSync([
        'zime.candidate.theme',
        'zime.candidate.showPreedit',
        'zime.candidate.fontSize',
        'zime.sync.configRevision',
        'zime.dictionaries.enabledIds',
        'missing',
      ]);
      expect(all, {
        'zime.candidate.theme': 'dark',
        'zime.candidate.showPreedit': false,
        'zime.candidate.fontSize': 17.0,
        'zime.sync.configRevision': 3,
        'zime.dictionaries.enabledIds': [
          'cell_builtin_a',
          'cell_custom_demo',
        ],
      });

      final other = NativePreferences(
        domain: 'com.ziven.inputmethod.ZIME.other',
        localConfigPath: file,
      );
      expect(other.writeString('zime.candidate.theme', 'light'), true);
      expect(other.readAllSync(['zime.candidate.theme']), {
        'zime.candidate.theme': 'light',
      });
      expect(prefs.readAllSync(['zime.candidate.theme']), {
        'zime.candidate.theme': 'dark',
      });
      final decoded = jsonDecode(File(file).readAsStringSync()) as Map;
      expect(decoded['version'], 1);
      expect((decoded['domains'] as Map).keys, contains(domain));

      File(file).writeAsStringSync('{broken');
      expect(prefs.readAllSync(['zime.candidate.theme']), isEmpty);
      expect(prefs.writeString('zime.candidate.theme', 'fresh'), true);
      expect(prefs.readAllSync(['zime.candidate.theme']), {
        'zime.candidate.theme': 'fresh',
      });
    } finally {
      root.deleteSync(recursive: true);
    }
  });

  test('ClipboardSyncServer speaks clipboard-v1 with Basic auth and ETag', () async {
    final store = _MemoryClipboardStore('first');
    const code = 'PairingCode1234567890';
    final server = ClipboardSyncServer(
      store: store,
      config: const ClipboardSyncConfig(
        port: 0,
        pairingCode: code,
        bindLocalhostOnly: true,
      ),
    );
    final port = await server.start();
    final client = HttpClient();
    final auth = 'Basic ${base64Encode(utf8.encode('zime:$code'))}';

    Future<({int status, String body, HttpHeaders headers})> request(
      String method,
      String path, {
      String? body,
      String? authHeader,
      Map<String, String> extraHeaders = const {},
    }) async {
      final req = await client.openUrl(
        method,
        Uri.parse('http://127.0.0.1:$port$path'),
      );
      if (authHeader != null) {
        req.headers.set(HttpHeaders.authorizationHeader, authHeader);
      }
      extraHeaders.forEach(req.headers.set);
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(body);
      }
      final resp = await req.close();
      final text = await resp.transform(utf8.decoder).join();
      return (status: resp.statusCode, body: text, headers: resp.headers);
    }

    try {
      expect(
        (await request('GET', '/api/clipboard')).status,
        HttpStatus.unauthorized,
      );
      expect(
        (await request('GET', '/api/clipboard', authHeader: 'Basic bad'))
            .status,
        HttpStatus.unauthorized,
      );

      final first = await request(
        'GET',
        '/api/clipboard',
        authHeader: auth,
      );
      expect(first.status, HttpStatus.ok);
      final firstProfile = jsonDecode(first.body) as Map<String, dynamic>;
      expect(firstProfile['text'], 'first');
      expect(firstProfile['type'], 'text');
      final hash = firstProfile['hash'] as String;
      expect(first.headers.value(HttpHeaders.etagHeader), '"$hash"');
      expect(
        (await request(
          'GET',
          '/api/clipboard',
          authHeader: auth,
          extraHeaders: {HttpHeaders.ifNoneMatchHeader: '"$hash"'},
        )).status,
        HttpStatus.notModified,
      );

      final secondProfile = ZimeRustCore.instance.createClipboardProfile(
        'second',
        source: 'peer-phone',
      )!;
      final put = await request(
        'PUT',
        '/api/clipboard',
        authHeader: auth,
        body: secondProfile,
      );
      expect(put.status, HttpStatus.ok);
      expect(store.text, 'second');
      final confirmed = jsonDecode(put.body) as Map<String, dynamic>;
      expect(confirmed['text'], 'second');
      expect(confirmed['source'], 'peer-phone');
      expect(
        (await request(
          'PUT',
          '/api/clipboard',
          authHeader: auth,
          body: '{"type":"text","text":"tampered"}',
        )).status,
        HttpStatus.badRequest,
      );
      expect(store.text, 'second');

      server.updateConfig(
        const ClipboardSyncConfig(
          port: 0,
          pairingCode: code,
          allowSend: false,
          allowReceive: false,
          bindLocalhostOnly: true,
        ),
      );
      expect(
        (await request('GET', '/api/clipboard', authHeader: auth)).status,
        HttpStatus.forbidden,
      );
      expect(
        (await request(
          'PUT',
          '/api/clipboard',
          authHeader: auth,
          body: secondProfile,
        )).status,
        HttpStatus.forbidden,
      );

      store.text = '   ';
      server.updateConfig(
        const ClipboardSyncConfig(
          port: 0,
          pairingCode: code,
          bindLocalhostOnly: true,
        ),
      );
      expect(
        (await request('GET', '/api/clipboard', authHeader: auth)).status,
        HttpStatus.noContent,
      );
    } finally {
      client.close(force: true);
      await server.stop();
    }
  });

  test('DesktopShell writes per-platform startup items', () async {
    final root = Directory.systemTemp.createTempSync('zime_startup_test_');
    try {
      final mac = DesktopShell(
        homeDir: root.path,
        executablePath: '/Applications/ZIME Hub.app/Contents/MacOS/ZIME Hub',
        operatingSystem: 'macos',
        environment: const {},
      );
      expect(await mac.isStartupEnabled(), false);
      expect(await mac.setStartupEnabled(true), true);
      expect(File(mac.macStartupFile).existsSync(), true);
      expect(mac.macPlistContent, contains('<string>${mac.executablePath}</string>'));
      expect(mac.macPlistContent, contains('<string>com.ziven.zime.hub</string>'));
      expect(await mac.isStartupEnabled(), true);
      expect(await mac.setStartupEnabled(false), true);
      expect(File(mac.macStartupFile).existsSync(), false);

      final configDir = Directory('${root.path}/xdg')..createSync();
      final linux = DesktopShell(
        homeDir: root.path,
        executablePath: '/opt/zime/zime_hub',
        operatingSystem: 'linux',
        environment: {'XDG_CONFIG_HOME': configDir.path},
      );
      expect(await linux.setStartupEnabled(true), true);
      expect(File(linux.linuxStartupFile).existsSync(), true);
      expect(linux.linuxDesktopEntry, contains('Exec="/opt/zime/zime_hub"'));
      expect(await linux.isStartupEnabled(), true);
      expect(await linux.setStartupEnabled(false), true);
      expect(File(linux.linuxStartupFile).existsSync(), false);

      final commands = <List<String>>[];
      final windows = DesktopShell(
        homeDir: r'C:\Users\zime',
        executablePath: r'C:\Program Files\ZIME\zime_hub.exe',
        operatingSystem: 'windows',
        environment: const {},
        processRunner: (command) async {
          commands.add(command);
          return ProcessResult(1, 0, '', '');
        },
      );
      expect(await windows.isStartupEnabled(), true);
      expect(await windows.setStartupEnabled(true), true);
      expect(await windows.setStartupEnabled(false), true);
      expect(commands[0], contains('query'));
      expect(commands[1], containsAll(['add', '"C:\\Program Files\\ZIME\\zime_hub.exe"']));
      expect(commands[2], contains('delete'));
    } finally {
      root.deleteSync(recursive: true);
    }
  });

  test('downloads directory follows platform conventions', () {
    final root = Directory.systemTemp.createTempSync('zime_downloads_test_');
    try {
      expect(
        ZimePaths.resolveDownloadsDir(
          os: 'macos',
          home: '/Users/zime',
          environment: const {},
        ),
        '/Users/zime/Downloads/ZIME-LocalSend',
      );
      expect(
        ZimePaths.resolveDownloadsDir(
          os: 'windows',
          home: r'C:\Users\zime',
          environment: const {'USERPROFILE': r'D:\Profile'},
        ),
        r'D:\Profile\Downloads\ZIME-LocalSend',
      );
      final configDir = Directory('${root.path}/.config')..createSync();
      File('${configDir.path}/user-dirs.dirs')
          .writeAsStringSync('XDG_DOWNLOAD_DIR="\$HOME/下载"\n');
      expect(
        ZimePaths.resolveDownloadsDir(
          os: 'linux',
          home: root.path,
          environment: const {},
        ),
        '${root.path}/下载/ZIME-LocalSend',
      );
      expect(
        ZimePaths.resolveDownloadsDir(
          os: 'linux',
          home: root.path,
          environment: const {'ZIME_DOWNLOAD_DIR': '/data/zime'},
        ),
        '/data/zime',
      );
    } finally {
      root.deleteSync(recursive: true);
    }
  });

  test('Rust FFI sync envelope roundtrip and wrong passphrase', () {
    final rust = ZimeRustCore.instance;
    expect(rust.isLoaded, true, reason: rust.loadError ?? '');
    expect(rust.supportsSyncEnvelope, true);
    final plain = jsonEncode({'a': 1, 'msg': '你好 ZIME ' * 60});
    final encoded = rust.encodeSyncEnvelope(plain, 'pass-123');
    expect(encoded, isNotNull);
    expect(encoded!, isNotEmpty);
    final decoded = rust.decodeSyncEnvelope(encoded, 'pass-123');
    expect(decoded.ok, true, reason: decoded.error ?? '');
    expect(decoded.data, plain);

    final wrong = rust.decodeSyncEnvelope(encoded, 'wrong-pass');
    expect(wrong.ok, false);
    expect(wrong.error ?? '', contains('口令'));

    final plainNoPass = rust.encodeSyncEnvelope('{"x":1}', '');
    expect(plainNoPass, isNotNull);
    final decodedNoPass = rust.decodeSyncEnvelope(plainNoPass!, '');
    expect(decodedNoPass.ok, true);
    expect(decodedNoPass.data, '{"x":1}');
  });

  test('SyncFollowerInfo parses native followers list', () {
    final list = SyncFollowerInfo.listFrom([
      {
        'id': 'android-1',
        'name': '手机',
        'platform': 'android',
        'lastSeen': 1700000000000,
      },
      {'id': 'android-2', 'lastSeen': 12},
      {'name': 'missing-id'},
    ]);
    expect(list.length, 2);
    expect(list.first.id, 'android-1');
    expect(list.first.name, '手机');
    expect(list.first.platform, 'android');
    expect(list.first.lastSeen, 1700000000000);
    expect(list.last.name, 'android-2');
    expect(list.last.platform, '');
  });

  test('WebDAV sync end-to-end against local fake DAV server', () async {
    final fake = _FakeWebDav();
    await fake.start();
    final root = Directory.systemTemp.createTempSync('zime_webdav_test');
    final hubDir = Directory('${root.path}/hub')..createSync();
    final phoneDir = Directory('${root.path}/phone')..createSync();
    final sharedDir = Directory('${root.path}/shared')..createSync();
    final rust = ZimeRustCore.instance;
    try {
      expect(
        rust.savePhrases(hubDir.path, const [
          ZimePhrase(code: 'dz', text: '大家好', weight: 9),
        ]),
        true,
      );
      File('${hubDir.path}/typing_stats_mac.txt').writeAsStringSync(_macStats);
      final hubCfg = WebDavConfig(
        url: 'http://127.0.0.1:${fake.port}/dav/',
        user: 'alice',
        password: 'app-pass',
        folder: 'ZIME',
        passphrase: 'e2ee-secret',
        deviceId: 'mac-hub-0001',
        deviceName: '书房 Mac',
        deviceRole: 'hub',
        configRevision: 0,
      );
      final hubService = WebDavSyncService(
        userDir: hubDir.path,
        sharedDataDir: sharedDir.path,
        rust: rust,
      );
      final testRes = await hubService.testConnection(hubCfg);
      expect(testRes.ok, true, reason: testRes.message);

      final hubRes = await hubService.syncNow(hubCfg);
      expect(hubRes.ok, true, reason: hubRes.message);
      expect(hubRes.configRevision, 1);
      expect(fake.files.containsKey('/dav/ZIME/sync/hub_config.json'), true);
      expect(
        fake.files.containsKey('/dav/ZIME/sync/devices/mac-hub-0001.json'),
        true,
      );
      expect(hubRes.message, contains('E2EE+Gzip'));

      final phoneService = WebDavSyncService(
        userDir: phoneDir.path,
        sharedDataDir: sharedDir.path,
        rust: rust,
      );
      final phoneCfg = WebDavConfig(
        url: 'http://127.0.0.1:${fake.port}/dav/',
        user: 'alice',
        password: 'app-pass',
        folder: 'ZIME',
        passphrase: 'e2ee-secret',
        deviceId: 'android-phone-01',
        deviceName: '手机',
        deviceRole: 'follower',
      );
      final phoneRes = await phoneService.syncNow(phoneCfg);
      expect(phoneRes.ok, true, reason: phoneRes.message);
      expect(phoneRes.mergedPeers, 1);
      expect(phoneRes.hubName, '书房 Mac');
      expect(phoneRes.message, contains('书房 Mac'));
      final mergedPhrases = rust.loadPhrases(phoneDir.path);
      expect(mergedPhrases.any((p) => p.code == 'dz' && p.text == '大家好'), true);
      expect(
        File('${phoneDir.path}/typing_stats_peers/webdav_mac-hub-0001.txt')
            .existsSync(),
        true,
      );
      expect(
        fake.files.containsKey('/dav/ZIME/sync/devices/android-phone-01.json'),
        true,
      );

      // Second phone sync hits ETag 304 for unchanged hub snapshot.
      final phoneRes2 = await phoneService.syncNow(phoneCfg);
      expect(phoneRes2.ok, true, reason: phoneRes2.message);
      expect(phoneRes2.skippedUnchanged, 1);

      // Wrong passphrase reports decryption error.
      final badService = WebDavSyncService(
        userDir: phoneDir.path,
        sharedDataDir: sharedDir.path,
        rust: rust,
      );
      final badRes = await badService.syncNow(
        WebDavConfig(
          url: 'http://127.0.0.1:${fake.port}/dav/',
          user: 'alice',
          password: 'app-pass',
          folder: 'ZIME',
          passphrase: 'wrong-pass',
          deviceId: 'android-phone-02',
          deviceName: '另一台',
          deviceRole: 'follower',
        ),
      );
      expect(badRes.ok, false);
      expect(badRes.message, contains('口令'));
    } finally {
      await fake.close();
      root.deleteSync(recursive: true);
    }
  });

  test('schema repository parses rime schema metadata and orders rime_ice first', () {
    final dir = Directory.systemTemp.createTempSync('zime_schema_test_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/double.schema.yaml').writeAsStringSync(
      'schema:\n'
      '  schema_id: double_pinyin\n'
      '  name: "小鹤双拼"\n',
    );
    File('${dir.path}/ice.schema.yaml').writeAsStringSync(
      'schema:\n'
      '  schema_id: rime_ice\n'
      '  name: 雾凇拼音\n'
      '  version: 2026-03-08\n',
    );
    File('${dir.path}/broken.schema.yaml').writeAsStringSync('schema:\n  name: x\n');
    final schemas = loadRimeSchemas(sharedDataDir: dir.path);
    expect(schemas.length, 2);
    expect(schemas.first.id, 'rime_ice');
    expect(schemas.first.name, '雾凇拼音');
    expect(schemas.last.id, 'double_pinyin');
    expect(schemas.last.name, '小鹤双拼');
  });

  test('learned words parse userdb snapshots and delete writes cleanup tombstone', () {
    final dir = Directory.systemTemp.createTempSync('zime_learned_test_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final peerDir = Directory('${dir.path}/sync/peer_demo')
      ..createSync(recursive: true);
    File('${peerDir.path}/rime_ice.userdb.txt').writeAsStringSync(
      '# header\n'
      'zhongguo\t中国\tc=3 d=1 t=100\n'
      'beijing\t北京\tc=1 d=1 t=200\n',
    );
    final words = loadLearnedWords(dir.path);
    expect(words.length, 2);
    expect(words.first.word, '中国');
    expect(words.first.commits, 3);
    expect(deleteLearnedWord(dir.path, 'beijing', '北京'), true);
    final tombstone = File('${dir.path}/sync/zime_cleanup/rime_ice.userdb.txt');
    expect(tombstone.existsSync(), true);
    expect(tombstone.readAsStringSync(), contains('beijing \t北京\tc=-1'));
  });

  test('Rust FFI portable backup exports and imports phrases', () {
    final rust = ZimeRustCore.instance;
    if (!rust.supportsPortableBackup) return;
    final src = Directory.systemTemp.createTempSync('zime_backup_src_');
    final dst = Directory.systemTemp.createTempSync('zime_backup_dst_');
    addTearDown(() {
      src.deleteSync(recursive: true);
      dst.deleteSync(recursive: true);
    });
    expect(
      rust.savePhrases(src.path, const [
        ZimePhrase(code: 'dz', text: '北京市朝阳区', weight: 100),
      ]),
      true,
    );
    final exported = rust.exportPortableBackup(
      '{"source":"macos","shared":{"Theme":"dark","FontSize":16}}',
      src.path,
    );
    expect(exported, isNotNull);
    final result = rust.importPortableBackup(exported!, dst.path);
    expect(result, isNotNull);
    expect(result!['ok'], true);
    final summary = result['summary'] as Map<String, dynamic>;
    expect(summary['imported_phrases'], 1);
    final imported = rust.loadPhrases(dst.path);
    expect(imported.length, 1);
    expect(imported.first.text, '北京市朝阳区');
    expect(imported.first.weight, 100);
  });

  test('clipboard history dedupes, pins, expires and enforces count', () {
    final root = Directory.systemTemp.createTempSync('zime_clip_history_');
    try {
      final file = '${root.path}/clipboard_history.json';
      final store = ClipboardHistoryStore(filePath: file, maxEntries: 2, keepDays: 7);
      store.load();
      expect(store.addText('first', nowMs: 1000), true);
      expect(store.addText('second', nowMs: 2000), true);
      expect(store.addText('first', nowMs: 3000), true);
      expect(store.entries.map((e) => e.text), ['first', 'second']);
      // Pinned entry survives count pruning and reorders to the top.
      final second = store.entries.firstWhere((e) => e.text == 'second');
      expect(store.togglePin(second.id), true);
      expect(store.addText('third', nowMs: 4000), true);
      expect(store.entries.map((e) => e.text), ['second', 'third', 'first']);
      expect(store.addText('fourth', nowMs: 5000), true);
      expect(store.entries.map((e) => e.text), ['second', 'fourth', 'third']);
      // Expired unpinned entries are pruned; pinned entries never expire.
      expect(
        store.addText('fifth', nowMs: 6000 + 8 * 24 * 60 * 60 * 1000),
        true,
      );
      expect(store.entries.map((e) => e.text), ['second', 'fifth']);
      expect(store.clearUnpinned(), true);
      expect(store.entries.map((e) => e.text), ['second']);

      final reloaded = ClipboardHistoryStore(filePath: file, maxEntries: 1000);
      reloaded.load();
      expect(reloaded.entries.single.text, 'second');
      expect(reloaded.entries.single.pinned, true);
    } finally {
      root.deleteSync(recursive: true);
    }
  });

  test('clipboard history monitor seeds baseline then records changes', () async {
    final root = Directory.systemTemp.createTempSync('zime_clip_monitor_');
    try {
      final store = ClipboardHistoryStore(filePath: '${root.path}/history.json');
      var current = 'before-launch';
      var notifications = 0;
      final monitor = ClipboardHistoryMonitor(
        readClipboard: () async => current,
        store: store,
        interval: const Duration(milliseconds: 5),
        onChanged: () => notifications++,
      );
      await monitor.pollOnce();
      expect(store.entries, isEmpty);
      current = 'copied while running';
      await monitor.pollOnce();
      expect(store.entries.single.text, 'copied while running');
      expect(notifications, 1);
      await monitor.pollOnce();
      expect(store.entries.length, 1);
      expect(notifications, 1);
      current = 'second copy';
      await monitor.pollOnce();
      expect(store.entries.map((e) => e.text), ['second copy', 'copied while running']);

      monitor.start();
      expect(monitor.isRunning, true);
      monitor.stop();
      expect(monitor.isRunning, false);
    } finally {
      root.deleteSync(recursive: true);
    }
  });
}

class _FakeWebDav {
  final Map<String, List<int>> files = {};
  final Map<String, String> etags = {};
  late HttpServer _server;
  int _etagSeq = 0;

  int get port => _server.port;

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_handle);
  }

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    final path = req.uri.path;
    final method = req.method.toUpperCase();
    final res = req.response;
    if (method == 'MKCOL') {
      res.statusCode = 201;
      await res.close();
      return;
    }
    if (method == 'PROPFIND') {
      final dir = path.endsWith('/') ? path : '$path/';
      final xml = StringBuffer(
        '<?xml version="1.0" encoding="utf-8"?>'
        '<d:multistatus xmlns:d="DAV:">',
      );
      final names =
          files.keys
              .where(
                (p) =>
                    p.startsWith(dir) && !p.substring(dir.length).contains('/'),
              )
              .toList()
            ..sort();
      for (final p in names) {
        xml.write('<d:response><d:href>$p</d:href></d:response>');
      }
      xml.write('</d:multistatus>');
      res.statusCode = 207;
      res.headers.contentType = ContentType(
        'application',
        'xml',
        charset: 'utf-8',
      );
      res.write(xml.toString());
      await res.close();
      return;
    }
    if (method == 'GET') {
      final data = files[path];
      if (data == null) {
        res.statusCode = 404;
        await res.close();
        return;
      }
      final etag = etags[path] ?? '';
      if (req.headers.value('if-none-match') == etag) {
        res.statusCode = 304;
        await res.close();
        return;
      }
      res.statusCode = 200;
      res.headers.set('etag', etag);
      res.add(data);
      await res.close();
      return;
    }
    if (method == 'PUT') {
      final bytes = <int>[];
      await for (final chunk in req) {
        bytes.addAll(chunk);
      }
      files[path] = bytes;
      final etag = '"v${++_etagSeq}"';
      etags[path] = etag;
      res.statusCode = 201;
      res.headers.set('etag', etag);
      await res.close();
      return;
    }
    res.statusCode = 405;
    await res.close();
  }
}


class _MemoryClipboardStore extends ClipboardTextStore {
  String? text;
  _MemoryClipboardStore(this.text);

  @override
  Future<String?> readText() async => text;

  @override
  Future<bool> writeText(String value) async {
    text = value;
    return true;
  }
}
