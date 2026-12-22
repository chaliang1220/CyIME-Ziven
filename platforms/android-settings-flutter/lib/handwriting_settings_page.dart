import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/settings_overview.dart';

const _formulaDelimiters = <(String, String)>[
  ('NONE', '不加'),
  ('DOLLAR', r'$…$'),
  ('DISPLAY', r'\[ … \]'),
];

class HandwritingSettingsPage extends StatefulWidget {
  const HandwritingSettingsPage({
    super.key,
    required this.host,
    required this.initial,
  });

  final SettingsHost host;
  final HandwritingSettings initial;

  @override
  State<HandwritingSettingsPage> createState() =>
      _HandwritingSettingsPageState();
}

class _HandwritingSettingsPageState extends State<HandwritingSettingsPage> {
  late HandwritingSettings _settings = widget.initial;

  @override
  void initState() {
    super.initState();
    _settings = widget.initial;
  }

  Future<void> _persist(
    HandwritingSettings previous,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      setState(() => _settings = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('保存失败，请重试'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _setPause(double value) {
    final normalized = ((value.clamp(0.1, 2.5)) * 10).round() / 10;
    final previous = _settings;
    setState(() => _settings = previous.copyWith(pauseSeconds: normalized));
    _persist(previous, () => widget.host.setHandwritingPauseSeconds(normalized));
  }

  void _setToggle(
    String name,
    bool enabled,
    HandwritingSettings Function(HandwritingSettings, bool) update,
  ) {
    final previous = _settings;
    setState(() => _settings = update(previous, enabled));
    _persist(previous, () => widget.host.setHandwritingToggle(name, enabled));
  }

  void _setDelimiter(String delimiter) {
    final previous = _settings;
    setState(() => _settings = previous.copyWith(formulaDelimiter: delimiter));
    _persist(previous, () => widget.host.setFormulaDelimiter(delimiter));
  }

  Future<void> _openNative(String route) async {
    try {
      await widget.host.openNativeRoute(route);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('打开设置页失败'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final settings = _settings;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RheinmetallBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      tooltip: '返回',
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '手写',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // HANDWRITING',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      children: [
                        RheinmetallCard(
                          title: '识别与用笔',
                          code: 'MODULE // INPUT',
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '手写停顿识别：${settings.pauseSeconds.toStringAsFixed(1)} 秒',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '停笔这么久后开始识别',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  Slider(
                                    value: settings.pauseSeconds.clamp(0.1, 2.5),
                                    min: 0.1,
                                    max: 2.5,
                                    divisions: 24,
                                    onChanged: (value) {
                                      final normalized =
                                          (value.clamp(0.1, 2.5) * 10)
                                              .round() /
                                          10;
                                      setState(
                                        () => _settings = settings.copyWith(
                                          pauseSeconds: normalized,
                                        ),
                                      );
                                    },
                                    onChangeEnd: _setPause,
                                  ),
                                ],
                              ),
                            ),
                            _divider(cs),
                            _HandwritingSwitchRow(
                              title: '手写边写边识别',
                              subtitle: '每写一笔就识别，不用等停顿',
                              value: settings.recognizeWhileWriting,
                              onChanged: (value) => _setToggle(
                                'recognizeWhileWriting',
                                value,
                                (s, v) =>
                                    s.copyWith(recognizeWhileWriting: v),
                              ),
                            ),
                            _divider(cs),
                            _HandwritingSwitchRow(
                              title: '拔出笔自动手写',
                              subtitle:
                                  '拔出 S Pen、或用笔点输入框时打开手写板；插回笔、或用手指点输入框时回到原来的键盘（小鹤、九键、14 键、自建布局照原样）。号码、密码框不切',
                              value: settings.penAutoHandwriting,
                              onChanged: (value) => _setToggle(
                                'penAutoHandwriting',
                                value,
                                (s, v) => s.copyWith(penAutoHandwriting: v),
                              ),
                            ),
                            _divider(cs),
                            _HandwritingSwitchRow(
                              title: '输入框上直接用笔写',
                              subtitle:
                                  '不弹键盘，用笔在输入框上写字，停笔后直接上屏；支持横划或涂抹删字、竖线分词合词、∨ 插入空格或补字、⌒ 合词、圈选。'
                                  '${settings.stylusFieldStatus}',
                              value: settings.stylusFieldHandwriting,
                              onChanged: (value) => _setToggle(
                                'stylusFieldHandwriting',
                                value,
                                (s, v) =>
                                    s.copyWith(stylusFieldHandwriting: v),
                              ),
                            ),
                            _divider(cs),
                            _HandwritingSwitchRow(
                              title: '键盘上用笔写字',
                              subtitle:
                                  '任何中文键盘上，笔划过就是写字，笔点键照常打字；手指照常打字和滑动，笔不会滑行。笔在屏幕上时手掌碰到键不算',
                              value: settings.penKeyboardInk,
                              onChanged: (value) => _setToggle(
                                'penKeyboardInk',
                                value,
                                (s, v) => s.copyWith(penKeyboardInk: v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '手写公式两边的标记',
                          code: 'MODULE // FORMULA',
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 6),
                              child: Text(
                                '公式上屏时两边加的标记',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (!settings.formulaReady)
                              InkWell(
                                onTap: () => _openNative('model_local'),
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    '下载公式手写模型后可用，见「手写 › 已安装的手写模型」。',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                              ),
                            for (final option in _formulaDelimiters)
                              InkWell(
                                onTap: () => _setDelimiter(option.$1),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        settings.formulaDelimiter == option.$1
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        size: 20,
                                        color: cs.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        option.$2,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: cs.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '手写模型',
                          code: 'MODULE // MODELS',
                          children: [
                            _NativeEntryRow(
                              icon: Icons.inventory_2_outlined,
                              title: '已安装的手写模型',
                              subtitle: '切换或删除手写模型',
                              onTap: () => _openNative('model_local'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '改进手写',
                          code: 'MODULE // IMPROVE',
                          children: [
                            if (settings.devTools)
                              _NativeEntryRow(
                                icon: Icons.model_training,
                                title: '手写训练',
                                subtitle: '按题写字，导出训练或贡献给作者',
                                onTap: () =>
                                    _openNative('handwriting_training'),
                              )
                            else
                              _NativeEntryRow(
                                icon: Icons.volunteer_activism_outlined,
                                title: '贡献手写样本',
                                subtitle: '按题写字，分享或上传给作者训练手写模型',
                                onTap: () =>
                                    _openNative('handwriting_contribute'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Divider(
        height: 1,
        thickness: 0.6,
        color: cs.outlineVariant.withValues(alpha: 0.45),
      ),
    );
  }
}

class _HandwritingSwitchRow extends StatelessWidget {
  const _HandwritingSwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RheinmetallSwitch(
            value: value,
            onChanged: onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _NativeEntryRow extends StatelessWidget {
  const _NativeEntryRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tokens.panelWell,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.65),
                  width: 0.8,
                ),
              ),
              child: Icon(icon, size: 19, color: cs.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: cs.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ],
        ),
      ),
    );
  }
}
