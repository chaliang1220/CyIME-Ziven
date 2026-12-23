import 'package:material_ui/material_ui.dart';

import 'rheinmetall_theme.dart';

class RheinmetallSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  const RheinmetallSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onChanged != null;
    final trackColor = value
        ? cs.primary
        : Color.lerp(
            tokens.panelWell,
            cs.surfaceContainerHigh,
            dark ? 0.3 : 0.5,
          )!;
    final borderColor = value
        ? Color.lerp(cs.primary, Colors.white, dark ? 0.16 : 0.06)!
        : cs.outlineVariant.withValues(alpha: dark ? 0.85 : 0.95);
    final thumbColor = value
        ? Colors.white
        : cs.onSurfaceVariant.withValues(alpha: dark ? 0.85 : 0.72);

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => onChanged!(!value) : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: Container(
              width: 44,
              height: 24,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: borderColor, width: 1),
                boxShadow: value
                    ? [
                        BoxShadow(
                          color: cs.primary.withValues(
                            alpha: dark ? 0.24 : 0.16,
                          ),
                          blurRadius: 7,
                        ),
                      ]
                    : null,
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: 4,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: value
                              ? tokens.amber
                              : cs.onSurfaceVariant.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(0.5),
                        ),
                      ),
                    ),
                  ),
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 130),
                    curve: Curves.easeOutCubic,
                    alignment: value
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: thumbColor,
                        borderRadius: BorderRadius.circular(1.5),
                        border: Border.all(
                          color: value
                              ? Colors.white.withValues(alpha: 0.45)
                              : borderColor.withValues(alpha: 0.55),
                          width: 0.7,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RheinmetallSwitchTile extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry? contentPadding;
  final bool dense;

  const RheinmetallSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    this.secondary,
    required this.value,
    required this.onChanged,
    this.contentPadding,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onChanged != null;
    final padding =
        contentPadding ??
        EdgeInsets.symmetric(
          horizontal: dense ? 6 : 10,
          vertical: dense ? 6 : 10,
        );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: subtitle == null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              if (secondary != null) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: secondary,
                ),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DefaultTextStyle.merge(
                      style: TextStyle(
                        color: enabled
                            ? cs.onSurface
                            : cs.onSurface.withValues(alpha: 0.5),
                      ),
                      child: title,
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            height: 1.35,
                          ),
                          child: subtitle!,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Padding(
                padding: EdgeInsets.only(top: subtitle == null ? 0 : 4),
                child: RheinmetallSwitch(
                  value: value,
                  onChanged: onChanged,
                  semanticLabel: null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
