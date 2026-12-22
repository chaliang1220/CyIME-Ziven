import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/localsend_client.dart';
import 'core/zime_rust_ffi.dart';
import 'theme/rheinmetall_theme.dart';

void main() {
  runApp(const ZimeControlCenterApp());
}

class ZimeControlCenterApp extends StatefulWidget {
  const ZimeControlCenterApp({super.key});

  @override
  State<ZimeControlCenterApp> createState() => _ZimeControlCenterAppState();
}

class _ZimeControlCenterAppState extends State<ZimeControlCenterApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZIME 跨端控制中心',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: buildRheinmetallTheme(Brightness.light),
      darkTheme: buildRheinmetallTheme(Brightness.dark),
      home: ControlCenterShell(
        themeMode: _themeMode,
        onCycleTheme: () {
          setState(() {
            _themeMode = switch (_themeMode) {
              ThemeMode.system => ThemeMode.dark,
              ThemeMode.dark => ThemeMode.light,
              ThemeMode.light => ThemeMode.system,
            };
          });
        },
      ),
    );
  }
}

class ControlCenterShell extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onCycleTheme;

  const ControlCenterShell({
    super.key,
    required this.themeMode,
    required this.onCycleTheme,
  });

  @override
  State<ControlCenterShell> createState() => _ControlCenterShellState();
}

class _ControlCenterShellState extends State<ControlCenterShell> {
  int _selectedIndex = 0;
  final _rust = ZimeRustCore.instance;
  final _localSend = LocalSendHubClient();
  late final String _userDir = ZimeRustCore.defaultUserDataDir();

  late MergedStatsSummary _stats;
  List<ZimePhrase> _phrases = [];
  List<DiscoveredLocalSendPeer> _peers = [];
  String _localSendFeedback = '';
  String _generatedPairingCode = '';
  String _aiPreviewStyle = 'smooth';

  final _codeCtrl = TextEditingController();
  final _textCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _reloadData();
    _localSend.peersStream.listen((list) {
      if (mounted) setState(() => _peers = list);
    });
    _localSend.startAndScan();
  }

  void _reloadData() {
    setState(() {
      _stats = _rust.loadMergedTypingStats(_userDir);
      _phrases = _rust.loadPhrases(_userDir);
      _generatedPairingCode = _rust.generatePairingCode(length: 24);
    });
  }

  @override
  void dispose() {
    _localSend.dispose();
    _codeCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  static const _destinations = [
    (label: '输入统计', icon: Icons.bar_chart_rounded),
    (label: '短语与词库', icon: Icons.menu_book_rounded),
    (label: 'LocalSend 快传', icon: Icons.send_rounded),
    (label: '跨端同步', icon: Icons.sync_rounded),
    (label: 'Rust 核心与关于', icon: Icons.memory_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wide = MediaQuery.of(context).size.width >= 680;

    final body = IndexedStack(
      index: _selectedIndex,
      children: [
        _buildStatsTab(cs),
        _buildPhrasesTab(cs),
        _buildLocalSendTab(cs),
        _buildSyncTab(cs),
        _buildAboutTab(cs),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            Container(
              width: 196,
              color: cs.surfaceContainerLowest,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ZIME HUB',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'RHEINMETALL // FLUTTER',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (int i = 0; i < _destinations.length; i++)
                    _buildRailItem(cs, i, _destinations[i].label, _destinations[i].icon),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: OutlinedButton.icon(
                      onPressed: widget.onCycleTheme,
                      icon: Icon(
                        widget.themeMode == ThemeMode.dark ? Icons.dark_mode : Icons.brightness_auto,
                        size: 15,
                      ),
                      label: Text(
                        switch (widget.themeMode) {
                          ThemeMode.system => '外观：跟随系统',
                          ThemeMode.dark => '外观：暗色枪灰',
                          ThemeMode.light => '外观：亮色钛银',
                        },
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: cs.outlineVariant.withValues(alpha: 0.6)),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_destinations[_selectedIndex].label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        backgroundColor: cs.surface,
        actions: [
          IconButton(onPressed: widget.onCycleTheme, icon: const Icon(Icons.contrast_rounded, size: 20)),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: [
          for (final d in _destinations) NavigationDestination(icon: Icon(d.icon), label: d.label),
        ],
      ),
    );
  }

  Widget _buildRailItem(ColorScheme cs, int index, String label, IconData icon) {
    final active = _selectedIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => setState(() => _selectedIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: active ? cs.surfaceContainerHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: active ? cs.outlineVariant : Colors.transparent, width: 0.75),
          ),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 14,
                decoration: BoxDecoration(
                  color: active ? cs.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, size: 16, color: active ? cs.primary : cs.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    color: active ? cs.onSurface : cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsTab(ColorScheme cs) {
    final maxHour = _stats.hours.fold<int>(1, (a, b) => a > b ? a : b);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        RheinmetallCard(
          title: 'N 端合并输入统计（由 Rust zime-core 实时聚合）',
          trailing: OutlinedButton(onPressed: _reloadData, child: const Text('刷新', style: TextStyle(fontSize: 12))),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _metricTile(cs, '累计字数', '${_stats.totalChars}'),
                _metricTile(cs, '累计按键', '${_stats.totalKeys}'),
                _metricTile(cs, '最快速度', '${_stats.bestSpeed} 字/分'),
                _metricTile(cs, '关联节点', '${_stats.peerFileCount} 台'),
              ],
            ),
            const SizedBox(height: 16),
            Text('24 小时输入分布', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 8),
            SizedBox(
              height: 84,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int h = 0; h < 24; h++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Container(
                          height: (_stats.hours[h] / maxHour * 76).clamp(3.0, 76.0),
                          decoration: BoxDecoration(
                            color: _stats.hours[h] > 0 ? cs.primary : cs.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricTile(ColorScheme cs, String label, String value) {
    return Container(
      width: 148,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6), width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhrasesTab(ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        RheinmetallCard(
          title: '自定义短语（Rust zime-core 直连读写 · 共 ${_phrases.length} 条）',
          children: [
            Row(
              children: [
                SizedBox(
                  width: 110,
                  child: TextField(controller: _codeCtrl, decoration: const InputDecoration(hintText: '编码如 dz')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(controller: _textCtrl, decoration: const InputDecoration(hintText: '短语内容')),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final c = _codeCtrl.text.trim().toLowerCase();
                    final t = _textCtrl.text.trim();
                    if (c.isEmpty || t.isEmpty) return;
                    final next = [..._phrases, ZimePhrase(code: c, text: t, weight: 1)];
                    if (_rust.savePhrases(_userDir, next)) {
                      _codeCtrl.clear();
                      _textCtrl.clear();
                      setState(() => _phrases = next);
                    }
                  },
                  child: const Text('添加'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_phrases.isEmpty)
              Text('暂无短语（数据目录：$_userDir）', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))
            else
              for (int i = 0; i < _phrases.length && i < 30; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 76,
                          child: Text(
                            _phrases[i].code,
                            style: TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w600, color: cs.primary),
                          ),
                        ),
                        Expanded(child: Text(_phrases[i].text, style: const TextStyle(fontSize: 13))),
                        IconButton(
                          icon: Icon(Icons.delete_outline, size: 16, color: cs.error),
                          onPressed: () {
                            final next = [..._phrases]..removeAt(i);
                            if (_rust.savePhrases(_userDir, next)) {
                              setState(() => _phrases = next);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Widget _buildLocalSendTab(ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        RheinmetallCard(
          title: 'LocalSend v2.1 局域网快传（四端统一扫描发送）',
          trailing: FilledButton.icon(
            onPressed: () {
              setState(() => _localSendFeedback = '已广播 224.0.0.167:53317 发现包…');
              _localSend.startAndScan();
            },
            icon: const Icon(Icons.radar_rounded, size: 15),
            label: const Text('扫描附近设备', style: TextStyle(fontSize: 12)),
          ),
          children: [
            if (_localSendFeedback.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_localSendFeedback, style: TextStyle(fontSize: 12, color: cs.primary)),
              ),
            if (_peers.isEmpty)
              Text(
                '暂未发现附近设备，请确认局域网内其他设备已打开 ZIME 或官方 LocalSend。',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              )
            else
              for (final p in _peers)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
                  ),
                  child: Row(
                    children: [
                      Icon(p.deviceType == 'desktop' ? Icons.computer : Icons.smartphone, size: 18, color: cs.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.alias, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            Text(
                              '${p.ip}:${p.port} · ${p.protocol.toUpperCase()}',
                              style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: () async {
                          final clip = await Clipboard.getData(Clipboard.kTextPlain);
                          final text = clip?.text?.trim() ?? '';
                          if (text.isEmpty) {
                            setState(() => _localSendFeedback = '当前剪贴板没有文本内容');
                            return;
                          }
                          try {
                            final msg = await _localSend.sendText(p, text);
                            setState(() => _localSendFeedback = '✅ $msg');
                          } catch (e) {
                            setState(() => _localSendFeedback = '❌ $e');
                          }
                        },
                        child: const Text('发剪贴板', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ],
    );
  }

  Widget _buildSyncTab(ColorScheme cs) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        RheinmetallCard(
          title: '多端同步协议 v2（根服务器 / 跟随节点 + WebDAV E2EE）',
          children: [
            _kvRow(cs, '协议结构', 'sync/hub_config.json + sync/devices/<id>.json'),
            _kvRow(cs, '传输安全', 'AES-256-GCM (ZIMEENC1) + RFC 1952 Gzip + ETag 304'),
            _kvRow(cs, '本机数据目录', _userDir),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      '安全配对码（Rust 生成）：$_generatedPairingCode',
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setState(() => _generatedPairingCode = _rust.generatePairingCode(length: 24)),
                  child: const Text('重新生成'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAboutTab(ColorScheme cs) {
    final promptPreview = _rust.aiPolishPrompt(_aiPreviewStyle, const ['ZIME', '莱茵金属', 'LocalSend']);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        RheinmetallCard(
          title: 'ZIME 跨端架构诊断（薄原生输入壳 + Flutter 控制中心 + Rust 核心）',
          children: [
            _kvRow(cs, '运行平台', '${Platform.operatingSystem} (${Platform.operatingSystemVersion})'),
            _kvRow(cs, 'Rust zime-core', _rust.isLoaded ? '已直连 FFI · v${_rust.coreVersion()}' : '未加载（Dart 兜底）'),
            _kvRow(cs, '动态库路径', _rust.loadedLibraryPath),
            const SizedBox(height: 12),
            Text('Rust 统一 AI 润色 Prompt 实时验证', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurface)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final s in const ['smooth', 'formal', 'concise', 'casual', 'translate'])
                  ChoiceChip(
                    label: Text(s, style: const TextStyle(fontSize: 11.5)),
                    selected: _aiPreviewStyle == s,
                    onSelected: (_) => setState(() => _aiPreviewStyle = s),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(6)),
              child: Text(promptPreview, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _kvRow(ColorScheme cs, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(k, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: cs.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
