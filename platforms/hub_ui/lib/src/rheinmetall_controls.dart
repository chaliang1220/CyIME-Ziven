import 'package:material_ui/material_ui.dart';

import 'rheinmetall_theme.dart';

class RheinmetallPageScaffold extends StatelessWidget {
  final String title;
  final String code;
  final VoidCallback? onBack;
  final Widget? trailing;
  final Widget child;
  final double maxWidth;

  const RheinmetallPageScaffold({
    super.key,
    required this.title,
    required this.code,
    this.onBack,
    this.trailing,
    required this.child,
    this.maxWidth = 720,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RheinmetallBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(onBack == null ? 18 : 4, 6, 12, 6),
                child: Row(
                  children: [
                    if (onBack != null)
                      IconButton(
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back),
                        tooltip: '返回',
                      ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          code,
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
                    const Spacer(),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RheinmetallLoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const RheinmetallLoadError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}

class RheinmetallSettingRow extends StatelessWidget {
  final Widget title;
  final Widget? subtitle;
  final String? note;
  final Widget? secondary;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? contentPadding;
  final bool dense;
  final bool enabled;

  const RheinmetallSettingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.note,
    this.secondary,
    this.trailing,
    this.onTap,
    this.contentPadding,
    this.dense = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final padding =
        contentPadding ??
        EdgeInsets.symmetric(
          horizontal: dense ? 6 : 10,
          vertical: dense ? 6 : 10,
        );
    final hasDescription = subtitle != null || note != null;

    return MouseRegion(
      cursor: onTap != null && enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: hasDescription
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (secondary != null) ...[secondary!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: enabled
                            ? cs.onSurface
                            : cs.onSurface.withValues(alpha: 0.5),
                      ),
                      child: title,
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: cs.onSurfaceVariant,
                          ),
                          child: subtitle!,
                        ),
                      ),
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          note!,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 14),
                Padding(
                  padding: EdgeInsets.only(top: hasDescription ? 4 : 0),
                  child: trailing!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class RheinmetallSegmented<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;
  final bool enabled;

  const RheinmetallSegmented({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Builder(
                builder: (context) {
                  final value = values[i];
                  final active = value == selected;
                  return InkWell(
                    onTap: enabled ? () => onSelected(value) : null,
                    borderRadius: BorderRadius.circular(2),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? cs.primary.withValues(alpha: 0.12)
                            : tokens.panelWell,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(
                          color: active
                              ? cs.primary
                              : cs.outlineVariant.withValues(alpha: 0.65),
                          width: active ? 1.4 : 0.8,
                        ),
                      ),
                      child: Text(
                        labelOf(value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: active ? cs.primary : cs.onSurface,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class RheinmetallInfoNote extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;

  const RheinmetallInfoNote({
    super.key,
    required this.text,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: cs.onSurfaceVariant.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RheinmetallRuleDivider extends StatelessWidget {
  const RheinmetallRuleDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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

class RheinmetallStatusTag extends StatelessWidget {
  final String label;

  const RheinmetallStatusTag({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    Color color;
    if (label.contains('未') ||
        label.contains('失败') ||
        label.contains('重试') ||
        label.contains('等 Wi-Fi')) {
      color = tokens.amber;
    } else if (label.contains('已') ||
        label.contains('在线') ||
        label.contains('下载')) {
      color = tokens.success;
    } else {
      color = cs.primary;
    }
    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.7),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
