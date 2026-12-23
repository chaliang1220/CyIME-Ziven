import 'package:material_ui/material_ui.dart';

import 'package:zime_hub_ui/zime_hub_ui.dart';

@immutable
class RheinmetallDropdownItem<T> {
  final T value;
  final String label;
  final String? code;

  const RheinmetallDropdownItem({
    required this.value,
    required this.label,
    this.code,
  });
}

class RheinmetallDropdown<T> extends StatefulWidget {
  final T value;
  final List<RheinmetallDropdownItem<T>> items;
  final ValueChanged<T>? onChanged;
  final String label;
  final double menuMaxHeight;

  const RheinmetallDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.label,
    this.menuMaxHeight = 340,
  });

  @override
  State<RheinmetallDropdown<T>> createState() => _RheinmetallDropdownState<T>();
}

class _RheinmetallDropdownState<T> extends State<RheinmetallDropdown<T>> {
  final MenuController _menuController = MenuController();
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = widget.onChanged != null;

    RheinmetallDropdownItem<T>? current;
    for (final item in widget.items) {
      if (item.value == widget.value) {
        current = item;
        break;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 240.0;
        final borderSide = BorderSide(
          color: cs.outlineVariant.withValues(alpha: 0.95),
          width: 0.9,
        );
        return MenuAnchor(
          controller: _menuController,
          consumeOutsideTap: true,
          crossAxisUnconstrained: false,
          alignmentOffset: const Offset(0, 4),
          onOpen: () {
            if (mounted) setState(() => _open = true);
          },
          onClose: () {
            if (mounted) setState(() => _open = false);
          },
          style: MenuStyle(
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
            minimumSize: WidgetStatePropertyAll(Size(width, 0)),
            maximumSize: WidgetStatePropertyAll(
              Size(width, widget.menuMaxHeight),
            ),
          ),
          menuChildren: [
            _buildMenuHeader(context, width, tokens),
            for (final item in widget.items)
              _buildMenuRow(
                context,
                width,
                cs,
                tokens,
                dark,
                item,
                item.value == widget.value,
              ),
          ],
          builder: (context, controller, child) {
            final focused = _open || controller.isOpen;
            return MouseRegion(
              cursor: enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled
                    ? () {
                        if (controller.isOpen) {
                          controller.close();
                        } else {
                          controller.open();
                        }
                      }
                    : null,
                child: InputDecorator(
                  isEmpty: false,
                  isFocused: focused,
                  decoration: InputDecoration(
                    labelText: widget.label,
                    enabled: enabled,
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 38,
                      minHeight: 36,
                    ),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.only(right: 11),
                      child: AnimatedRotation(
                        turns: focused ? 0.5 : 0,
                        duration: const Duration(milliseconds: 130),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: focused ? cs.primary : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          current?.label ?? '未选择',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: enabled ? cs.onSurface : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (current?.code != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHigh.withValues(
                              alpha: dark ? 0.45 : 0.75,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            current!.code!,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMenuHeader(
    BuildContext context,
    double width,
    RheinmetallTokens tokens,
  ) {
    return Container(
      width: width,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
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
              'SELECT // ${widget.label}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: tokens.chassisInk,
              ),
            ),
          ),
          Text(
            '${widget.items.length.toString().padLeft(2, '0')} OPT',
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

  Widget _buildMenuRow(
    BuildContext context,
    double width,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
    RheinmetallDropdownItem<T> item,
    bool selected,
  ) {
    return MenuItemButton(
      onPressed: () {
        _menuController.close();
        if (!selected) {
          widget.onChanged?.call(item.value);
        }
      },
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        ),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused) ||
              states.contains(WidgetState.pressed)) {
            return cs.primary.withValues(alpha: 0.08);
          }
          return Colors.transparent;
        }),
      ),
      child: Container(
        width: width,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: dark ? 0.18 : 0.09)
              : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? tokens.amber : Colors.transparent,
              width: 2,
            ),
            bottom: BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.28),
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: cs.onSurface,
                ),
              ),
            ),
            if (item.code != null) ...[
              const SizedBox(width: 10),
              Text(
                item.code!,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: cs.onSurfaceVariant.withValues(alpha: 0.85),
                ),
              ),
            ],
            const SizedBox(width: 8),
            SizedBox(
              width: 14,
              child: selected
                  ? Icon(Icons.check_rounded, size: 14, color: cs.primary)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
