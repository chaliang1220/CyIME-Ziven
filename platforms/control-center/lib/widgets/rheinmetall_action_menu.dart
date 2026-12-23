import 'package:material_ui/material_ui.dart';

import 'package:zime_hub_ui/zime_hub_ui.dart';

@immutable
class RheinmetallActionMenuItem {
  final String value;
  final String label;
  final IconData icon;
  final bool enabled;
  final bool destructive;

  const RheinmetallActionMenuItem({
    required this.value,
    required this.label,
    required this.icon,
    this.enabled = true,
    this.destructive = false,
  });
}

class RheinmetallActionMenu extends StatefulWidget {
  final String title;
  final String tooltip;
  final List<RheinmetallActionMenuItem> items;
  final ValueChanged<String> onSelected;
  final double menuWidth;

  const RheinmetallActionMenu({
    super.key,
    required this.title,
    required this.tooltip,
    required this.items,
    required this.onSelected,
    this.menuWidth = 228,
  });

  @override
  State<RheinmetallActionMenu> createState() => _RheinmetallActionMenuState();
}

class _RheinmetallActionMenuState extends State<RheinmetallActionMenu> {
  final MenuController _menuController = MenuController();
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final borderSide = BorderSide(
      color: cs.outlineVariant.withValues(alpha: 0.95),
      width: 0.9,
    );
    if (widget.items.isEmpty) {
      return const SizedBox(width: 36, height: 36);
    }
    return MenuAnchor(
      controller: _menuController,
      consumeOutsideTap: true,
      crossAxisUnconstrained: false,
      alignmentOffset: const Offset(0, 6),
      onOpen: () {
        if (mounted) setState(() => _open = true);
      },
      onClose: () {
        if (mounted) setState(() => _open = false);
      },
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        backgroundColor: WidgetStatePropertyAll(tokens.panelTop),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: const WidgetStatePropertyAll(Color(0x99000000)),
        elevation: const WidgetStatePropertyAll(14),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        side: WidgetStatePropertyAll(borderSide),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(2),
            side: borderSide,
          ),
        ),
        minimumSize: WidgetStatePropertyAll(Size(widget.menuWidth, 0)),
        maximumSize: WidgetStatePropertyAll(
          Size(widget.menuWidth, 320),
        ),
      ),
      menuChildren: [
        _buildHeader(context, tokens),
        for (var i = 0; i < widget.items.length; i++)
          _buildRow(
            context,
            cs,
            tokens,
            widget.items[i],
            isLast: i == widget.items.length - 1,
          ),
      ],
      builder: (context, controller, child) {
        final focused = _open || controller.isOpen;
        return Tooltip(
          message: widget.tooltip,
          child: IconButton(
            onPressed: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            icon: Icon(Icons.more_vert_rounded, size: 19),
            color: focused ? cs.primary : cs.onSurfaceVariant,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(2),
              ),
              backgroundColor: focused
                  ? cs.primary.withValues(alpha: 0.09)
                  : Colors.transparent,
              overlayColor: cs.primary.withValues(alpha: 0.08),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, RheinmetallTokens tokens) {
    final count = widget.items.length.toString().padLeft(2, '0');
    return Container(
      width: widget.menuWidth,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: tokens.chassis,
        border: Border(
          bottom: BorderSide(color: tokens.chassisBorder, width: 0.8),
        ),
      ),
      child: Row(
        children: [
          Container(width: 3, height: 10, color: tokens.amber),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              'ACTIONS // ${widget.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: tokens.chassisInk,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count OPT',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: tokens.chassisMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    ColorScheme cs,
    RheinmetallTokens tokens,
    RheinmetallActionMenuItem item, {
    required bool isLast,
  }) {
    final enabled = item.enabled;
    final foreground = !enabled
        ? cs.onSurfaceVariant.withValues(alpha: 0.45)
        : item.destructive
        ? cs.error
        : cs.onSurface;
    final iconColor = !enabled
        ? cs.onSurfaceVariant.withValues(alpha: 0.4)
        : item.destructive
        ? cs.error
        : item.value == 'source'
        ? cs.primary
        : cs.onSurfaceVariant;
    return MenuItemButton(
      key: ValueKey('rheinmetall-action-${item.value}'),
      onPressed: enabled
          ? () {
              _menuController.close();
              widget.onSelected(item.value);
            }
          : null,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        ),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused) ||
              states.contains(WidgetState.pressed)) {
            return (item.destructive ? cs.error : cs.primary).withValues(
              alpha: 0.08,
            );
          }
          return Colors.transparent;
        }),
      ),
      child: Container(
        width: widget.menuWidth,
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.fromLTRB(11, 8, 10, 8),
        decoration: BoxDecoration(
          border: isLast
              ? null
              : Border(
                  bottom: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.28),
                    width: 0.5,
                  ),
                ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              child: Icon(item.icon, size: 15, color: iconColor),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: item.destructive
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: foreground,
                ),
              ),
            ),
            if (enabled && item.value == 'source') ...[
              const SizedBox(width: 8),
              Icon(
                Icons.north_east_rounded,
                size: 12,
                color: tokens.amber,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
