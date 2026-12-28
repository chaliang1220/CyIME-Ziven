import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import '../core/native_preferences.dart';
import '../core/zime_control_client.dart';
import '../core/zime_paths.dart';

class MacModels extends StatefulWidget {
  const MacModels({super.key});

  @override
  State<MacModels> createState() => _MacModelsState();
}

class _MacModelsState extends State<MacModels> {
  static const channel = MethodChannel('com.ziven.zime/desktop_shell');

  Future<Map<String, dynamic>?> _read() async {
    if (Platform.isMacOS) {
      return channel.invokeMapMethod<String, dynamic>('modelInventory');
    }
    return _readWindowsInventory();
  }

  Future<Map<String, dynamic>> _readWindowsInventory() async {
    final userDir = ZimePaths.userDataDir;
    final prefs = NativePreferences().readAllSync(const [
      'zime.ai.onlineAsrEnabled',
      'zime.ai.onlineAsrApiKey',
      'zime.ai.onlineAsrModel',
      'zime.ai.polishEnabled',
      'zime.ai.apiKey',
      'zime.ai.model',
      'zime.multimodal.voiceLocale',
    ]);

    // Scan compiled Rime table binaries (*.table.bin) in user build/ and shared build/.
    final seen = <String, int>{};
    for (final dirPath in [
      '$userDir${Platform.pathSeparator}build',
      '${ZimePaths.resolveSharedDataDir()}${Platform.pathSeparator}build',
    ]) {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) continue;
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? ''
            : entity.uri.pathSegments.last;
        if (!name.endsWith('.table.bin')) continue;
        final id = name.substring(0, name.length - '.table.bin'.length);
        seen.putIfAbsent(id, () => entity.lengthSync());
      }
    }
    final tables = [
      for (final e in seen.entries) {'id': e.key, 'bytes': e.value},
    ]..sort((a, b) => (b['bytes'] as int).compareTo(a['bytes'] as int));

    // Latest Windows Rime usage timestamp from typing_stats_peers/win-*.txt.
    int rimeLastMs = 0;
    final statsDir = Directory('$userDir${Platform.pathSeparator}typing_stats_peers');
    if (statsDir.existsSync()) {
      for (final entity in statsDir.listSync()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? ''
            : entity.uri.pathSegments.last;
        if (!name.startsWith('win-')) continue;
        final ms = entity.lastModifiedSync().millisecondsSinceEpoch;
        if (ms > rimeLastMs) rimeLastMs = ms;
      }
    }

    // Query live zime_server.exe status if running.
    bool serverRunning = false;
    String librimeVersion = '';
    String activeSchema = '';
    try {
      final client = ZimeControlClient(userDir: userDir);
      if (client.isAvailable) {
        final status = await client.request(
          'server.status',
          timeout: const Duration(seconds: 2),
        );
        serverRunning = status['ready'] == true || status['ok'] == true;
        librimeVersion = (status['librimeVersion'] ?? '').toString();
        activeSchema = (status['schemaName'] ?? status['schemaId'] ?? '').toString();
      }
    } catch (_) {}

    final asrEnabled = prefs['zime.ai.onlineAsrEnabled'] == true;
    final asrKey = (prefs['zime.ai.onlineAsrApiKey'] ?? '').toString().trim();
    final asrModel = (prefs['zime.ai.onlineAsrModel'] ?? '').toString().trim();
    final polishEnabled = prefs['zime.ai.polishEnabled'] == true;
    final aiKey = (prefs['zime.ai.apiKey'] ?? '').toString().trim();
    final aiModel = (prefs['zime.ai.model'] ?? '').toString().trim();

    return {
      'platform': 'windows',
      'serverRunning': serverRunning,
      'librimeVersion': librimeVersion,
      'activeSchema': activeSchema,
      'locale': (prefs['zime.multimodal.voiceLocale'] ?? 'zh-CN').toString(),
      'rime': rimeLastMs,
      'tables': tables,
      'online': asrEnabled && asrKey.isNotEmpty,
      'asr': asrModel.isEmpty ? '已配置' : asrModel,
      'polish': polishEnabled && aiKey.isNotEmpty,
      'ai': aiModel.isEmpty ? '已配置' : aiModel,
    };
  }

  late Future<Map<String, dynamic>?> snapshot = _read();

  String _last(Object? value) {
    if (value is! int || value <= 0) return '尚无使用记录';
    return '最近使用 · ${DateTime.fromMillisecondsSinceEpoch(value).toString().substring(0, 16)}';
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(30, 22, 30, 40),
    children: [
      Row(
        children: [
          const Expanded(child: Text('只记录调用时间，不保存语音和输入内容。')),
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              snapshot = _read();
            }),
          ),
        ],
      ),
      const SizedBox(height: 10),
      FutureBuilder<Map<String, dynamic>?>(
        future: snapshot,
        builder: (context, state) {
          if (state.hasError) return const Text('读取失败，请刷新后重试。');
          final data = state.data;
          if (data == null) return const LinearProgressIndicator();
          final cs = Theme.of(context).colorScheme;
          final isWin = data['platform'] == 'windows';
          final local = data['supported'] == true;
          final requested = data['preferLocal'] == true;
          final online = data['online'] == true;
          final tables = (data['tables'] as List? ?? []).cast<Map>();
          const titles = {
            'rime_ice': '雾凇拼音 · 中文组词',
            'melt_eng': '英文单词补全',
            'radical_pinyin': '部件拆字反查',
          };
          Widget item(String title, String description, String status) =>
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 5),
                    Text(status, style: TextStyle(color: cs.primary)),
                  ],
                ),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWin)
                RheinmetallCard(
                  title: 'Windows 本地输入与识别能力',
                  trailing: RheinmetallStatusTag(
                    label: data['serverRunning'] == true ? '服务在线' : '等待启动',
                  ),
                  children: [
                    item(
                      '常驻输入法服务（zime_server.exe）',
                      '独立进程托管 librime 引擎、候选窗渲染与配置热重载，与 TSF 外壳隔离防卡死。',
                      data['serverRunning'] == true
                          ? '运行中 · librime ${data['librimeVersion']}${(data['activeSchema'] as String).isNotEmpty ? ' · ${data['activeSchema']}' : ''}'
                          : '未检测到运行中的 zime_server.exe（切换至 ZIME 时会自动拉起）',
                    ),
                    const RheinmetallRuleDivider(),
                    item(
                      'Windows 本地截屏识字（WinRT OCR）',
                      '使用系统内置 OCR 引擎在本机离线识别屏幕文字，无需上传云端。',
                      '就绪 · 语言 ${data['locale']}',
                    ),
                  ],
                )
              else
                RheinmetallCard(
                  title: 'Apple 系统听写',
                  trailing: const RheinmetallStatusTag(label: '系统管理'),
                  children: [
                    item(
                      '语音转文字 · ${data['locale']}',
                      online
                          ? '已配置在线识别。系统听写也可参与实时预览，音频可能发送至在线服务。'
                          : '由 macOS 管理语音资源，ZIME 无法读取模型文件大小。',
                      !local
                          ? '当前语言未报告本机识别支持，可能联网'
                          : requested
                          ? '支持本机识别 · 已请求本机处理'
                          : '支持本机识别 · 允许系统联网',
                    ),
                    const RheinmetallRuleDivider(),
                    item(
                      '已确认的本机识别',
                      '仅统计要求在本机执行且返回文字的系统请求。',
                      _last(data['speech']),
                    ),
                    if (data['system'] != null)
                      item(
                        '处理位置未确认',
                        '系统返回了文字，但未限定在本机执行。',
                        _last(data['system']),
                      ),
                  ],
                ),
              const SizedBox(height: 16),
              RheinmetallCard(
                title: 'Rime 本地词库',
                children: [
                  item(
                    '输入引擎',
                    '以下是已编译的词库。引擎处理过按键，不代表每个词库都被查询过。',
                    _last(data['rime']),
                  ),
                  if (tables.isEmpty) const Text('暂未发现已编译词库。'),
                  for (final t in tables) ...[
                    const RheinmetallRuleDivider(),
                    item(
                      titles[t['id']] ?? '其他词库',
                      '${t['id']}.table.bin',
                      '已编译 · ${((t['bytes'] as num) / 1048576).toStringAsFixed(1)} MB',
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              RheinmetallCard(
                title: '在线服务',
                children: [
                  item(
                    '在线语音识别',
                    '使用服务商的模型，不占用本地模型空间。',
                    online ? '已配置 · ${data['asr']}' : '未启用或未配置密钥',
                  ),
                  const RheinmetallRuleDivider(),
                  item(
                    'AI 润色',
                    '通过在线服务处理文字。配置状态不代表调用成功。',
                    data['polish'] == true
                        ? '已配置 · ${data['ai']}'
                        : '未启用或未配置密钥',
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
}
