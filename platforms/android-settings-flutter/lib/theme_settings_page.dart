import 'dart:math' as math;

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
    final brightness = Theme.of(context).brightness;
    final initialDark = switch (data.darkMode) {
      0 => false,
      1 => true,
      _ => brightness == Brightness.dark,
    };
    await showDialog<void>(
      context: context,
      builder: (_) => _ThemePreviewDialog(
        option: option,
        initialDark: initialDark,
        onApply: () => _applyTheme(option),
      ),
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
                        key: ValueKey('theme-preview-${option.id}-light'),
                        painter: _ThemeCardPreviewPainter(
                          palette: option.light,
                          isLeft: true,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Expanded(
                      child: CustomPaint(
                        key: ValueKey('theme-preview-${option.id}-dark'),
                        painter: _ThemeCardPreviewPainter(
                          palette: option.dark,
                          isLeft: false,
                        ),
                        child: const SizedBox.expand(),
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

class _ThemePreviewDialog extends StatefulWidget {
  const _ThemePreviewDialog({
    required this.option,
    required this.initialDark,
    required this.onApply,
  });

  final ThemeOption option;
  final bool initialDark;
  final VoidCallback onApply;

  @override
  State<_ThemePreviewDialog> createState() => _ThemePreviewDialogState();
}

class _ThemePreviewDialogState extends State<_ThemePreviewDialog> {
  late bool _dark = widget.initialDark;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final option = widget.option;
    final palette = _dark ? option.dark : option.light;
    return AlertDialog(
      title: Text(option.name),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RheinmetallSegmented<bool>(
              key: const ValueKey('theme-preview-mode'),
              values: const [false, true],
              selected: _dark,
              labelOf: (value) => value ? '深色' : '浅色',
              onSelected: (value) => setState(() => _dark = value),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AspectRatio(
                aspectRatio: 1.5,
                child: CustomPaint(
                  key: ValueKey(
                    'theme-preview-dialog-${option.id}-${_dark ? 'dark' : 'light'}',
                  ),
                  painter: _KeyboardPreviewPainter(
                    palette: palette,
                    dark: _dark,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              option.isDynamic
                  ? '跟随系统壁纸取色，浅色与深色各一套键盘配色。'
                  : '${_dark ? '深色' : '浅色'}键盘预览；切换上方可查看另一套配色，应用后键盘立即使用该主题。',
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
        FilledButton(onPressed: widget.onApply, child: const Text('应用主题')),
      ],
    );
  }
}

const _qwertyRow0 = ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'];
const _qwertyRow1 = ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'];
const _qwertyRow2 = ['Z', 'X', 'C', 'V', 'B', 'N', 'M'];

enum _PreviewKeyIcon { shift, backspace, globe }

class _KeyboardPreviewPainter extends CustomPainter {
  const _KeyboardPreviewPainter({required this.palette, required this.dark});

  final ThemePalette palette;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);

    final scale = size.width / 360.0;
    final candidateHeight = size.height * 0.205;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, candidateHeight),
      Paint()..color = palette.candidateBg,
    );
    canvas.drawLine(
      Offset(0, candidateHeight),
      Offset(size.width, candidateHeight),
      Paint()
        ..color = palette.divider
        ..strokeWidth = math.max(0.5, scale),
    );
    _paintCandidates(canvas, size, candidateHeight, scale);

    final hPad = size.width * 0.015;
    final keyboardTop = candidateHeight + size.height * 0.012;
    final keyboardBottom = size.height - size.height * 0.032;
    final gapX = math.max(1.0, size.width * 0.011);
    final gapY = math.max(1.0, size.height * 0.012);
    final rowHeight = (keyboardBottom - keyboardTop - gapY * 3) / 4;
    final contentWidth = size.width - hPad * 2;
    final left = hPad;
    final radius = math.min(size.width * 0.022, rowHeight * 0.32);
    final labelSize = math.max(6.0, 14 * scale);
    final spaceSize = math.max(5.0, 9 * scale);

    void drawKey(
      Rect rect,
      Color color, {
      String? label,
      _PreviewKeyIcon? icon,
      double? fontSize,
    }) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        Paint()..color = color,
      );
      if (icon != null) {
        _paintIcon(canvas, rect, icon, palette.keyText);
      } else if (label != null) {
        _paintCenteredText(
          canvas,
          label,
          rect.center,
          TextStyle(
            color: palette.keyText,
            fontSize: fontSize ?? labelSize,
            fontWeight: FontWeight.w500,
            height: 1,
          ),
        );
      }
    }

    final row0Top = keyboardTop;
    final keyWidth = (contentWidth - gapX * 9) / 10;
    for (var i = 0; i < _qwertyRow0.length; i++) {
      drawKey(
        Rect.fromLTWH(
          left + i * (keyWidth + gapX),
          row0Top,
          keyWidth,
          rowHeight,
        ),
        palette.key,
        label: _qwertyRow0[i],
      );
    }

    final row1Top = row0Top + rowHeight + gapY;
    final row1Left = left + (contentWidth - (keyWidth * 9 + gapX * 8)) / 2;
    for (var i = 0; i < _qwertyRow1.length; i++) {
      drawKey(
        Rect.fromLTWH(
          row1Left + i * (keyWidth + gapX),
          row1Top,
          keyWidth,
          rowHeight,
        ),
        palette.key,
        label: _qwertyRow1[i],
      );
    }

    final row2Top = row1Top + rowHeight + gapY;
    final unit = (contentWidth - gapX * 2) / 9.8;
    final shiftRect = Rect.fromLTWH(left, row2Top, unit * 1.4, rowHeight);
    drawKey(shiftRect, palette.special, icon: _PreviewKeyIcon.shift);
    final midLeft = shiftRect.right + gapX;
    final midWidth = unit * 7;
    final midKeyWidth = (midWidth - gapX * 6) / 7;
    for (var i = 0; i < _qwertyRow2.length; i++) {
      drawKey(
        Rect.fromLTWH(
          midLeft + i * (midKeyWidth + gapX),
          row2Top,
          midKeyWidth,
          rowHeight,
        ),
        palette.key,
        label: _qwertyRow2[i],
      );
    }
    drawKey(
      Rect.fromLTWH(midLeft + midWidth + gapX, row2Top, unit * 1.4, rowHeight),
      palette.special,
      icon: _PreviewKeyIcon.backspace,
    );

    final bottomTop = row2Top + rowHeight + gapY;
    final bottomUnit = (contentWidth - gapX * 6) / 10;
    final bottomSpecs =
        <
          ({
            String? label,
            Color color,
            double weight,
            _PreviewKeyIcon? icon,
            double? fontSize,
          })
        >[
          (
            label: '!@#',
            color: palette.special,
            weight: 1.2,
            icon: null,
            fontSize: null,
          ),
          (
            label: '123',
            color: palette.special,
            weight: 1.2,
            icon: null,
            fontSize: null,
          ),
          (
            label: '，',
            color: palette.key,
            weight: 1.0,
            icon: null,
            fontSize: null,
          ),
          (
            label: '空格',
            color: palette.key,
            weight: 2.9,
            icon: null,
            fontSize: spaceSize,
          ),
          (
            label: '。',
            color: palette.key,
            weight: 1.0,
            icon: null,
            fontSize: null,
          ),
          (
            label: null,
            color: palette.special,
            weight: 1.0,
            icon: _PreviewKeyIcon.globe,
            fontSize: null,
          ),
          (
            label: '确定',
            color: palette.enter,
            weight: 1.7,
            icon: null,
            fontSize: null,
          ),
        ];
    var x = left;
    for (final spec in bottomSpecs) {
      final width = bottomUnit * spec.weight;
      drawKey(
        Rect.fromLTWH(x, bottomTop, width, rowHeight),
        spec.color,
        label: spec.label,
        icon: spec.icon,
        fontSize: spec.fontSize,
      );
      x += width + gapX;
    }
  }

  void _paintCandidates(
    Canvas canvas,
    Size size,
    double candidateHeight,
    double scale,
  ) {
    final fontSize = math.max(7.0, 21 * scale);
    final selected = _layoutText(
      'ZIME',
      TextStyle(
        color: palette.selectedText,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1,
      ),
    );
    final normal = _layoutText(
      '输入法',
      TextStyle(
        color: palette.candidateText,
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        height: 1,
      ),
    );
    final padH = math.max(2.0, 6 * scale);
    final padV = math.max(1.5, 4 * scale);
    final pillWidth = selected.width + padH * 2;
    final pillHeight = selected.height + padV * 2;
    final centerY = candidateHeight / 2;
    final pillRect = Rect.fromLTWH(
      math.max(4.0, size.width * 0.032),
      centerY - pillHeight / 2,
      pillWidth,
      pillHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        pillRect,
        Radius.circular(math.max(2.0, 5 * scale)),
      ),
      Paint()..color = palette.accent.withValues(alpha: 0.2),
    );
    selected.paint(
      canvas,
      Offset(pillRect.left + padH, centerY - selected.height / 2),
    );
    normal.paint(
      canvas,
      Offset(
        pillRect.right + math.max(3.0, 5 * scale),
        centerY - normal.height / 2,
      ),
    );
  }

  TextPainter _layoutText(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    textScaler: TextScaler.noScaling,
  )..layout();

  void _paintCenteredText(
    Canvas canvas,
    String text,
    Offset center,
    TextStyle style,
  ) {
    final painter = _layoutText(text, style);
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  void _paintIcon(Canvas canvas, Rect rect, _PreviewKeyIcon icon, Color color) {
    final center = rect.center;
    final unit = math.min(rect.width, rect.height);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, unit * 0.065)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (icon) {
      case _PreviewKeyIcon.shift:
        final w = unit * 0.36;
        final h = unit * 0.38;
        final path = Path()
          ..moveTo(center.dx, center.dy - h / 2)
          ..lineTo(center.dx + w / 2, center.dy + h * 0.02)
          ..lineTo(center.dx + w * 0.17, center.dy + h * 0.02)
          ..lineTo(center.dx + w * 0.17, center.dy + h / 2)
          ..lineTo(center.dx - w * 0.17, center.dy + h / 2)
          ..lineTo(center.dx - w * 0.17, center.dy + h * 0.02)
          ..lineTo(center.dx - w / 2, center.dy + h * 0.02)
          ..close();
        canvas.drawPath(path, stroke);
      case _PreviewKeyIcon.backspace:
        final w = unit * 0.44;
        final h = unit * 0.30;
        final left = center.dx - w / 2;
        final right = center.dx + w / 2;
        final top = center.dy - h / 2;
        final bottom = center.dy + h / 2;
        final path = Path()
          ..moveTo(left, center.dy)
          ..lineTo(left + w * 0.24, top)
          ..lineTo(right, top)
          ..lineTo(right, bottom)
          ..lineTo(left + w * 0.24, bottom)
          ..close();
        canvas.drawPath(path, stroke);
        final crossCenter = Offset(left + w * 0.66, center.dy);
        final crossW = w * 0.15;
        final crossH = h * 0.26;
        canvas.drawLine(
          Offset(crossCenter.dx - crossW, crossCenter.dy - crossH),
          Offset(crossCenter.dx + crossW, crossCenter.dy + crossH),
          stroke,
        );
        canvas.drawLine(
          Offset(crossCenter.dx + crossW, crossCenter.dy - crossH),
          Offset(crossCenter.dx - crossW, crossCenter.dy + crossH),
          stroke,
        );
      case _PreviewKeyIcon.globe:
        final r = unit * 0.17;
        canvas.drawCircle(center, r, stroke);
        canvas.drawOval(
          Rect.fromCenter(center: center, width: r * 1.1, height: r * 2),
          stroke,
        );
        canvas.drawLine(
          Offset(center.dx - r, center.dy),
          Offset(center.dx + r, center.dy),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _KeyboardPreviewPainter oldDelegate) {
    return oldDelegate.palette != palette || oldDelegate.dark != dark;
  }
}

class _ThemeCardPreviewPainter extends CustomPainter {
  const _ThemeCardPreviewPainter({required this.palette, required this.isLeft});

  final ThemePalette palette;
  final bool isLeft;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);
    final pad = size.width * 0.075;
    final topBar = size.height * 0.19;
    if (isLeft) {
      final barHeight = math.max(1.5, size.height * 0.065);
      final barWidth = size.width * 0.30;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * 0.10, topBar * 0.32, barWidth, barHeight),
          Radius.circular(barHeight / 2),
        ),
        Paint()..color = palette.accent,
      );
    }
    final gap = math.max(1.0, size.width * 0.035);
    final rowGap = math.max(1.0, size.height * 0.035);
    final top = topBar + rowGap;
    final rowsHeight = size.height - top - pad - rowGap * 2;
    final rowHeight = rowsHeight / 3;
    final left = pad;
    final contentWidth = size.width - pad * 2;
    final radius = math.max(1.0, size.width * 0.025);

    void drawBlock(double x, double y, double w, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, rowHeight),
          Radius.circular(radius),
        ),
        Paint()..color = color,
      );
    }

    final keyWidth = (contentWidth - gap * 4) / 5;
    for (var row = 0; row < 2; row++) {
      final y = top + row * (rowHeight + rowGap);
      for (var i = 0; i < 5; i++) {
        drawBlock(left + i * (keyWidth + gap), y, keyWidth, palette.key);
      }
    }
    final y = top + 2 * (rowHeight + rowGap);
    final unit = (contentWidth - gap) / 4;
    if (isLeft) {
      drawBlock(left, y, unit, palette.special);
      drawBlock(left + unit + gap, y, unit * 3, palette.key);
    } else {
      drawBlock(left, y, unit * 3, palette.key);
      drawBlock(left + unit * 3 + gap, y, unit, palette.enter);
    }
  }

  @override
  bool shouldRepaint(covariant _ThemeCardPreviewPainter oldDelegate) {
    return oldDelegate.palette != palette || oldDelegate.isLeft != isLeft;
  }
}
