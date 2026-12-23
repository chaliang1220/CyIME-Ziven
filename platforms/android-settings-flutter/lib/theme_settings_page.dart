import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/theme_settings.dart';

class ThemeSettingsPage extends StatefulWidget {
  const ThemeSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<ThemeSettingsPage> createState() => _ThemeSettingsPageState();
}

class _ThemeSettingsPageState extends State<ThemeSettingsPage> {
  ThemeSettingsData? _data;
  Object? _loadError;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getThemeSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('保存失败，请重试'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _setDarkMode(int mode) async {
    final previous = _data;
    if (previous == null || previous.darkMode == mode) return;
    setState(() => _data = previous.copyWith(darkMode: mode));
    try {
      await widget.host.setThemeDarkMode(mode);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = previous);
      _showError();
    }
  }

  Future<void> _applyTheme(ThemeOption option) async {
    final previous = _data;
    if (previous == null) return;
    if (previous.currentThemeId != option.id) {
      setState(() => _data = previous.copyWith(currentThemeId: option.id));
      try {
        await widget.host.setThemeColorTheme(option.id);
      } catch (_) {
        if (!mounted) return;
        setState(() => _data = previous);
        _showError();
        return;
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _previewTheme(ThemeOption option) async {
    final data = _data;
    if (data == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text(option.name),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: AspectRatio(
                    aspectRatio: 1.75,
                    child: Row(
                      children: [
                        Expanded(
                          child: CustomPaint(
                            painter: _KeyboardPreviewPainter(
                              palette: option.light,
                              dark: false,
                            ),
                          ),
                        ),
                        Expanded(
                          child: CustomPaint(
                            painter: _KeyboardPreviewPainter(
                              palette: option.dark,
                              dark: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  option.isDynamic
                      ? '跟随系统壁纸取色，浅色与深色各一套键盘配色。'
                      : '左侧为浅色键盘，右侧为深色键盘；应用后键盘立即使用该主题。',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
            FilledButton(
              onPressed: () => _applyTheme(option),
              child: const Text('应用主题'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '主题与外观',
      code: 'ZIME // THEME & APPEARANCE',
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null || data.themes.isEmpty) {
      return RheinmetallLoadError(message: '加载主题设置失败', onRetry: _load);
    }
    final selectedTheme = data.themes.firstWhere(
      (theme) => theme.id == data.currentThemeId,
      orElse: () => data.themes.first,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '显示模式',
          code: 'MODULE // APPEARANCE',
          children: [
            RheinmetallSettingRow(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              title: const Text('深浅跟随'),
              subtitle: const Text('设置界面与键盘共用同一套深浅模式'),
            ),
            const SizedBox(height: 8),
            RheinmetallSegmented<int>(
              values: const [2, 0, 1],
              selected: data.darkMode,
              labelOf: (value) => switch (value) {
                0 => '浅色',
                1 => '深色',
                _ => '跟随系统',
              },
              onSelected: _setDarkMode,
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '精选主题',
          code: 'MODULE // THEMES',
          subtitle: '点击预览主题效果，应用后键盘与按键立即换色。',
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 560 ? 4 : 2;
                const spacing = 10.0;
                final width =
                    (constraints.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 12,
                  children: [
                    for (final option in data.themes)
                      SizedBox(
                        width: width,
                        child: _ThemeCard(
                          option: option,
                          selected: option.id == selectedTheme.id,
                          onTap: () => _previewTheme(option),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '当前主题',
          code: 'MODULE // ACTIVE',
          children: [
            RheinmetallSettingRow(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              title: Text(selectedTheme.name),
              subtitle: Text(
                '${switch (data.darkMode) {
                  0 => '浅色模式',
                  1 => '深色模式',
                  _ => '跟随系统',
                }} · 键盘配色与设置页预览同源',
              ),
              trailing: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: cs.brightness == Brightness.dark
                      ? selectedTheme.dark.accent
                      : selectedTheme.light.accent,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ThemeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final swatch = dark ? option.dark.accent : option.light.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.7),
            width: selected ? 1.5 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(1.5),
              child: AspectRatio(
                aspectRatio: 1.75,
                child: Row(
                  children: [
                    Expanded(
                      child: CustomPaint(
                        painter: _KeyboardPreviewPainter(
                          palette: option.light,
                          dark: false,
                        ),
                      ),
                    ),
                    Expanded(
                      child: CustomPaint(
                        painter: _KeyboardPreviewPainter(
                          palette: option.dark,
                          dark: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: swatch,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    option.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? cs.primary : cs.onSurface,
                    ),
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 15, color: cs.primary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyboardPreviewPainter extends CustomPainter {
  const _KeyboardPreviewPainter({required this.palette, required this.dark});

  final ThemePalette palette;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = palette.background);

    final candidateHeight = size.height * 0.22;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, candidateHeight),
      Paint()..color = palette.candidateBg,
    );
    canvas.drawLine(
      Offset(0, candidateHeight),
      Offset(size.width, candidateHeight),
      Paint()
        ..color = palette.divider
        ..strokeWidth = 0.7,
    );

    final bar = Paint()..color = palette.candidateText.withValues(alpha: 0.8);
    final selected = Paint()..color = palette.selectedText;
    final candidateY = candidateHeight / 2 - 2;
    var x = size.width * 0.10;
    final widths = [0.20, 0.16, 0.13];
    for (var i = 0; i < widths.length; i++) {
      final w = size.width * widths[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, candidateY, w, 4),
          const Radius.circular(1),
        ),
        i == 0 ? selected : bar,
      );
      x += w + size.width * 0.08;
    }

    final keyboardTop = candidateHeight + size.height * 0.07;
    final keyboardHeight = size.height - keyboardTop - size.height * 0.08;
    final rowHeight = keyboardHeight / 2.2;
    final gap = size.width * 0.025;
    final keyPaint = Paint()..color = palette.key;
    final specialPaint = Paint()..color = palette.special;
    final enterPaint = Paint()..color = palette.enter;
    final textPaint = Paint()
      ..color = palette.keyText.withValues(alpha: dark ? 0.9 : 0.75);

    void drawRow(
      double top,
      int keys, {
      bool specialFirst = false,
      bool enterLast = false,
    }) {
      final left = size.width * 0.07;
      final usable = size.width - left * 2;
      final totalGap = gap * (keys - 1);
      final keyWidth = (usable - totalGap) / keys;
      for (var i = 0; i < keys; i++) {
        final isSpecial = specialFirst && i == 0;
        final isEnter = enterLast && i == keys - 1;
        final keyRect = Rect.fromLTWH(
          left + i * (keyWidth + gap),
          top,
          keyWidth,
          rowHeight,
        );
        final rrect = RRect.fromRectAndRadius(
          keyRect,
          Radius.circular(size.width * 0.018),
        );
        canvas.drawRRect(
          rrect,
          isEnter ? enterPaint : (isSpecial ? specialPaint : keyPaint),
        );
        if (!isEnter) {
          final barWidth = keyWidth * 0.42;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                keyRect.center.dx - barWidth / 2,
                keyRect.center.dy - 1.2,
                barWidth,
                2.4,
              ),
              const Radius.circular(1),
            ),
            textPaint,
          );
        }
      }
    }

    drawRow(keyboardTop, 8);
    drawRow(
      keyboardTop + rowHeight + gap,
      8,
      specialFirst: true,
      enterLast: true,
    );
  }

  @override
  bool shouldRepaint(covariant _KeyboardPreviewPainter oldDelegate) {
    return oldDelegate.palette != palette || oldDelegate.dark != dark;
  }
}
