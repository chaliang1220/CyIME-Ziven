import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/typing_stats.dart';

const _sourceLabels = <String>['九键', '全拼', '双拼', '英文', '语音', '手写', '其他'];
const _fixLabels = <String>['错键', '漏键', '多键', '颠倒'];
const _fixedSourceColors = <Color>[
  Color(0xFF7E57C2),
  Color(0xFF26A69A),
  Color(0xFFFFA726),
  Color(0xFF42A5F5),
  Color(0xFFEC407A),
  Color(0xFF8D6E63),
];

class _Title {
  const _Title(this.min, this.badge, this.name);

  final int min;
  final String badge;
  final String name;
}

const _titles = <_Title>[
  _Title(0, '🌱', '初来乍到'),
  _Title(1000, '✏️', '渐入佳境'),
  _Title(10000, '📝', '笔耕不辍'),
  _Title(100000, '📚', '下笔千言'),
  _Title(500000, '🏆', '著作等身'),
  _Title(1000000, '👑', '百万字作者'),
];

class TypingStatsPage extends StatefulWidget {
  const TypingStatsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<TypingStatsPage> createState() => _TypingStatsPageState();
}

class _TypingStatsPageState extends State<TypingStatsPage> {
  TypingStatsData? _data;
  Object? _loadError;
  bool _showYear = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getTypingStats();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _setEnabled(bool enabled) async {
    final previous = _data;
    if (previous == null) return;
    setState(() => _data = previous.copyWith(enabled: enabled));
    try {
      await widget.host.setTypingStatsEnabled(enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = previous);
      _showMessage('保存失败，请重试');
    }
  }

  Future<void> _shareText() async {
    try {
      await widget.host.shareTypingStatsText();
    } catch (_) {
      _showMessage('无法分享');
    }
  }

  Future<void> _shareCard() async {
    final cs = Theme.of(context).colorScheme;
    try {
      await widget.host.shareTypingStatsCard(
        background: cs.surface.toARGB32(),
        onBackground: cs.onSurface.toARGB32(),
        muted: cs.onSurfaceVariant.toARGB32(),
        accent: cs.primary.toARGB32(),
      );
    } catch (_) {
      _showMessage('无法分享');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return RheinmetallPageScaffold(
      title: '打字统计',
      code: 'ZIME // TYPING STATS',
      onBack: () => Navigator.of(context).pop(),
      child: data == null
          ? Center(
              child: _loadError == null
                  ? const CircularProgressIndicator(strokeWidth: 2.5)
                  : RheinmetallLoadError(message: '加载打字统计失败', onRetry: _load),
            )
          : _buildList(context, data),
    );
  }

  Widget _buildList(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _todayCard(context, data),
        const SizedBox(height: 14),
        _dailyCard(context, data),
        const SizedBox(height: 14),
        _hoursCard(context, data),
        const SizedBox(height: 14),
        _efficiencyCard(context, data),
        const SizedBox(height: 14),
        _comboSpeedCard(context, data),
        const SizedBox(height: 14),
        _correctionCard(context, data),
        const SizedBox(height: 14),
        _funCard(context, data),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '设置',
          code: 'ZIME // SETTINGS',
          children: [
            RheinmetallSwitchTile(
              title: const Text('记录打字统计'),
              subtitle: const Text('关闭后停止计数，已有数据保留'),
              note: data.perfNote,
              semanticLabel: '记录打字统计',
              value: data.enabled,
              onChanged: _setEnabled,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            '只在本机计数，不记录输入内容，不联网。密码框和无痕模式不计数。卸载重装前在「备份与恢复」导出备份，统计会一起带走，恢复时合并。',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _todayCard(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    final totalChars = data.totalChars;
    final title = _titleFor(totalChars);
    final next = _nextTitle(totalChars);
    return RheinmetallCard(
      title: '今天',
      code: 'ZIME // TODAY',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _count(data.todayChars),
              style: TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                height: 1.05,
                color: cs.primary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 4),
              child: Text(
                '字',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: cs.onSurface,
                ),
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Text(
                '${title.badge} ${title.name}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ),
          ],
        ),
        if (next != null) ...[
          const SizedBox(height: 4),
          Text(
            '距「${next.$1.name}」还差 ${_count(next.$2)} 字',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniStat(
                value: data.todaySpeed?.toString() ?? '—',
                label: '速度 字/分',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStat(
                value: data.bestSpeed > 0 ? '${data.bestSpeed}' : '—',
                label: '最快 字/分',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStat(
                value: '${data.streak(data.todayIndex)}',
                label: '连续天数',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStat(value: _count(data.totalChars), label: '累计字数'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _dailyCard(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    final today = data.todayIndex;
    final empty = cs.onSurface.withValues(alpha: 0.07);
    final Widget chart;
    final List<String> axisLabels;
    final String summary;
    if (!_showYear) {
      final values = List<int>.generate(
        30,
        (index) => data.charsOn(today - 29 + index),
      );
      chart = SizedBox(
        height: 80,
        width: double.infinity,
        child: CustomPaint(
          painter: _BarChartPainter(
            values: values,
            accent: cs.primary,
            emptyColor: empty,
            gap: 3,
            radius: 2,
            zeroHeight: 2,
            positiveMinHeight: 3,
          ),
        ),
      );
      axisLabels = const ['30 天前', '今天'];
      summary = '单日最高 ${_count(data.bestDayChars)} 字';
    } else {
      final weekday = (today + 3) % 7;
      final start = today - weekday - 52 * 7;
      final values = List<int>.generate(
        371,
        (index) => data.charsOn(start + index),
      );
      final max = _maxOf(values);
      chart = AspectRatio(
        aspectRatio: 53 / 7,
        child: CustomPaint(
          painter: _YearHeatmapPainter(
            values: values,
            accent: cs.primary,
            emptyColor: empty,
            maxValue: max,
          ),
        ),
      );
      axisLabels = const ['一年前', '本周'];
      final activeDays = values.where((value) => value > 0).length;
      summary = '近一年活跃 $activeDays 天';
    }
    return RheinmetallCard(
      title: '每日字数',
      code: 'ZIME // DAILY',
      children: [
        Row(
          children: [
            _Pill(
              label: '近 30 天',
              selected: !_showYear,
              onTap: () => setState(() => _showYear = false),
            ),
            const SizedBox(width: 6),
            _Pill(
              label: '全年',
              selected: _showYear,
              onTap: () => setState(() => _showYear = true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_showYear)
          SizedBox(width: double.infinity, child: chart)
        else
          chart,
        _AxisLabels(axisLabels),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            summary,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Widget _hoursCard(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    final hours = List<int>.generate(
      24,
      (index) => index < data.hours.length ? data.hours[index] : 0,
    );
    var peak = -1;
    var peakValue = 0;
    for (var i = 0; i < hours.length; i++) {
      if (hours[i] > peakValue) {
        peakValue = hours[i];
        peak = i;
      }
    }
    return RheinmetallCard(
      title: '时段分布',
      code: 'ZIME // HOURS',
      children: [
        SizedBox(
          height: 56,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarChartPainter(
              values: hours,
              accent: cs.tertiary,
              emptyColor: cs.onSurface.withValues(alpha: 0.07),
              gap: 2,
              radius: 2,
              zeroHeight: 2,
              positiveMinHeight: 3,
            ),
          ),
        ),
        const _AxisLabels(['0 点', '6', '12', '18', '23 点']),
        if (peak >= 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '高峰 $peak:00–${peak + 1}:00',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _efficiencyCard(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    final colors = _sourceColors(context);
    final sources = List<int>.generate(
      7,
      (index) => index < data.sources.length ? data.sources[index] : 0,
    );
    final sum = sources.fold<int>(0, (a, b) => a + b);
    final keysPerChar = data.keysPerChar;
    final firstPickRate = data.firstPickRate;
    return RheinmetallCard(
      title: '效率',
      code: 'ZIME // EFFICIENCY',
      children: [
        _StatRow(
          label: '平均码长',
          value: keysPerChar == null ? '—' : keysPerChar.toStringAsFixed(1),
        ),
        _StatRow(
          label: '首选率',
          value: firstPickRate == null ? '—' : _percent(firstPickRate),
        ),
        _StatRow(label: '联想上屏', value: '${_count(data.totalAssocChars)} 字'),
        _StatRow(label: '粘贴', value: '${_count(data.totalPasted)} 字'),
        if (data.totalBulk > 0)
          _StatRow(label: '整段上屏（不算字数）', value: '${_count(data.totalBulk)} 字'),
        if (sum > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  for (var i = 0; i < sources.length; i++)
                    if (sources[i] > 0)
                      Expanded(
                        flex: sources[i],
                        child: ColoredBox(color: colors[i]),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (var i = 0; i < sources.length; i++)
                if (sources[i] > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: colors[i],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_sourceLabels[i]} ${_percent(sources[i] / sum)}',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurface),
                      ),
                    ],
                  ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _comboSpeedCard(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    final rows = data.combos;
    return RheinmetallCard(
      title: '各输入方式速度',
      code: 'ZIME // SPEED',
      children: [
        if (rows.isEmpty)
          Text(
            '暂无数据。按语言、方案、布局分别统计。',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          )
        else ...[
          for (final combo in rows)
            _ComboSpeedRow(
              combo: combo,
              maxChars: rows.first.chars.clamp(1, 1 << 62),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '字数：上屏的字，含标点、语音、手写，删掉的不扣；粘贴和一下出一大段的（插件、翻译、短语、分词）不算。速度：只算按键打出的字，按一下最多算两个，语音不算；停顿超过 5 秒不计时；英文按字母另算。最快：连续打满 1 分钟、30 个字，超过 300 字/分不算。',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: _shareText, child: const Text('分享文字')),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _shareCard,
                  child: const Text('分享图片'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _correctionCard(BuildContext context, TypingStatsData data) {
    final cs = Theme.of(context).colorScheme;
    final wrong = List<int>.generate(
      26,
      (index) =>
          index < data.wrongKeyCounts.length ? data.wrongKeyCounts[index] : 0,
    );
    final hasWrong = wrong.any((value) => value > 0);
    final fixes = List<int>.generate(
      4,
      (index) => index < data.fixes.length ? data.fixes[index] : 0,
    );
    final deleteRate = data.deleteRate;
    return RheinmetallCard(
      title: '纠错',
      code: 'ZIME // CORRECTION',
      children: [
        _StatRow(label: '自动纠错', value: '${_count(data.totalCorrections)} 次'),
        _StatRow(
          label: _fixLabels.join(' · '),
          value: fixes.map(_count).join(' · '),
        ),
        _StatRow(
          label: '删除键占比',
          value: deleteRate == null ? '—' : _percent(deleteRate),
        ),
        if (hasWrong) ...[
          const SizedBox(height: 10),
          _WrongKeyHeatmap(wrong: wrong),
          if (data.topWrongPairs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '常见误触：${data.topWrongPairs.map((pair) => '${pair.intended}→${pair.typed}').join('　')}',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '暂无误触记录。26 键、双拼选用纠错候选后显示。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _funCard(BuildContext context, TypingStatsData data) {
    return RheinmetallCard(
      title: '累计',
      code: 'ZIME // TOTAL',
      children: [
        _StatRow(label: '按键次数', value: _count(data.totalKeys)),
        _StatRow(label: '输入时长', value: _formatDuration(data.typingMs)),
        _StatRow(
          label: '折合 800 字作文',
          value: '${_count(data.totalChars ~/ 800)} 篇',
        ),
      ],
    );
  }
}

List<Color> _sourceColors(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  final dark = cs.surface.computeLuminance() < 0.5;
  return [
    cs.primary,
    for (final color in _fixedSourceColors)
      if (dark)
        Color.alphaBlend(Colors.white.withValues(alpha: 0.15), color)
      else
        color,
  ];
}

int _maxOf(List<int> values) {
  var max = 0;
  for (final value in values) {
    if (value > max) max = value;
  }
  return max < 1 ? 1 : max;
}

String _count(int n) {
  if (n >= 100000000) return '${_trimOneDecimal(n / 100000000)} 亿';
  if (n >= 10000) return '${_trimOneDecimal(n / 10000)} 万';
  return _groupDigits(n);
}

String _trimOneDecimal(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

String _groupDigits(int n) {
  final text = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
    buffer.write(text[i]);
  }
  return buffer.toString();
}

String _percent(double rate) => '${(rate * 100).toInt().clamp(0, 100)}%';

String _formatDuration(int ms) {
  final minutes = ms ~/ 60000;
  if (minutes < 60) return '$minutes 分钟';
  return '${minutes ~/ 60} 小时 ${minutes % 60} 分钟';
}

_Title _titleFor(int totalChars) {
  for (var i = _titles.length - 1; i >= 0; i--) {
    if (totalChars >= _titles[i].min) return _titles[i];
  }
  return _titles.first;
}

(_Title, int)? _nextTitle(int totalChars) {
  for (final title in _titles) {
    if (title.min > totalChars) return (title, title.min - totalChars);
  }
  return null;
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? cs.primary : cs.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(50),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: selected ? cs.onPrimary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}

class _AxisLabels extends StatelessWidget {
  const _AxisLabels(this.labels);

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final label in labels)
            Text(
              label,
              style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13.5, color: cs.onSurface),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComboSpeedRow extends StatelessWidget {
  const _ComboSpeedRow({required this.combo, required this.maxChars});

  final TypingStatsCombo combo;
  final int maxChars;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ratio = (combo.chars / maxChars).clamp(0.02, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  combo.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, color: cs.onSurface),
                ),
              ),
              Text(
                combo.speedText ?? '—',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          Text(
            combo.detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 4,
                width: double.infinity,
                child: LayoutBuilder(
                  builder: (context, constraints) => ColoredBox(
                    color: cs.onSurface.withValues(alpha: 0.07),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: constraints.maxWidth * ratio,
                        height: 4,
                        child: ColoredBox(color: cs.primary),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WrongKeyHeatmap extends StatelessWidget {
  const _WrongKeyHeatmap({required this.wrong});

  final List<int> wrong;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        final keySize = math.min(28.0, (constraints.maxWidth - gap * 9) / 10);
        final width = keySize * 10 + gap * 9;
        final height = keySize * 3 + gap * 2;
        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: CustomPaint(
              painter: _WrongKeyPainter(
                wrong: wrong,
                keySize: keySize,
                keyBase: cs.onSurface.withValues(alpha: 0.06),
                onSurface: cs.onSurface,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WrongKeyPainter extends CustomPainter {
  _WrongKeyPainter({
    required this.wrong,
    required this.keySize,
    required this.keyBase,
    required this.onSurface,
  });

  final List<int> wrong;
  final double keySize;
  final Color keyBase;
  final Color onSurface;

  static const _rows = <String>['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _gap = 4.0;
  static const _red = Color(0xFFE53935);

  @override
  void paint(Canvas canvas, Size size) {
    var max = 1;
    for (final value in wrong) {
      if (value > max) max = value;
    }
    final paint = Paint();
    for (var row = 0; row < _rows.length; row++) {
      final keys = _rows[row];
      final rowWidth = keys.length * keySize + (keys.length - 1) * _gap;
      final startX = (size.width - rowWidth) / 2;
      final top = row * (keySize + _gap);
      for (var col = 0; col < keys.length; col++) {
        final letter = keys[col];
        final index = letter.codeUnitAt(0) - 'a'.codeUnitAt(0);
        final value = index < wrong.length ? wrong[index] : 0;
        final strength = value / max;
        paint.color = value > 0
            ? _red.withValues(alpha: (0.15 + 0.7 * strength).clamp(0.0, 1.0))
            : keyBase;
        final rect = Rect.fromLTWH(
          startX + col * (keySize + _gap),
          top,
          keySize,
          keySize,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(6)),
          paint,
        );
        final textPainter = TextPainter(
          text: TextSpan(
            text: letter,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: strength > 0.5 ? Colors.white : onSurface,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(
          canvas,
          Offset(
            rect.left + (keySize - textPainter.width) / 2,
            rect.top + (keySize - textPainter.height) / 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WrongKeyPainter oldDelegate) {
    return oldDelegate.wrong != wrong ||
        oldDelegate.keySize != keySize ||
        oldDelegate.keyBase != keyBase ||
        oldDelegate.onSurface != onSurface;
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.values,
    required this.accent,
    required this.emptyColor,
    required this.gap,
    required this.radius,
    required this.zeroHeight,
    required this.positiveMinHeight,
  });

  final List<int> values;
  final Color accent;
  final Color emptyColor;
  final double gap;
  final double radius;
  final double zeroHeight;
  final double positiveMinHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final max = _maxOf(values);
    final width = (size.width - gap * (values.length - 1)) / values.length;
    final paint = Paint();
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      final height = value <= 0
          ? zeroHeight
          : math.max(size.height * value / max, positiveMinHeight);
      paint.color = value <= 0 ? emptyColor : accent;
      final rect = Rect.fromLTWH(
        i * (width + gap),
        size.height - height,
        width,
        height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.accent != accent ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.gap != gap ||
        oldDelegate.radius != radius ||
        oldDelegate.zeroHeight != zeroHeight ||
        oldDelegate.positiveMinHeight != positiveMinHeight;
  }
}

class _YearHeatmapPainter extends CustomPainter {
  _YearHeatmapPainter({
    required this.values,
    required this.accent,
    required this.emptyColor,
    required this.maxValue,
  });

  final List<int> values;
  final Color accent;
  final Color emptyColor;
  final int maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 1.5;
    final cell = (size.width - gap * 52) / 53;
    final paint = Paint();
    for (var i = 0; i < values.length; i++) {
      final col = i ~/ 7;
      final row = i % 7;
      final value = values[i];
      paint.color = value <= 0
          ? emptyColor
          : accent.withValues(
              alpha: (0.25 + 0.75 * value / maxValue).clamp(0.0, 1.0),
            );
      final rect = Rect.fromLTWH(
        col * (cell + gap),
        row * (cell + gap),
        cell,
        cell,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _YearHeatmapPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.accent != accent ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.maxValue != maxValue;
  }
}
