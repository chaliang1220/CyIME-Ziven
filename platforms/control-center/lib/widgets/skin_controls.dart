import 'package:material_ui/material_ui.dart';

import '../core/mac_skin.dart';

/// Preview controls draw from the card's palette, independent of the active skin.
class _SkinPlate extends StatelessWidget {
  const _SkinPlate({
    required this.skin,
    required this.active,
    required this.child,
  });
  final MacSkin skin;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = skin.color;
    final edge = c(active ? 'edge' : 'border');
    final top = c(active ? 'selection' : 'panel');
    final bottom = c(active ? 'selectionEnd' : 'well');
    final rim = skin.pixel ? 2.0 : 1.0;
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ),
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(skin.gothic ? 6 : 0),
          side: BorderSide(color: edge, width: rim),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(rim),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: c(active ? 'gold' : 'muted').withValues(alpha: 0.55),
                width: rim,
              ),
              bottom: BorderSide(color: c('canvas'), width: rim),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class SkinChoice extends StatelessWidget {
  const SkinChoice({
    super.key,
    required this.skin,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final MacSkin skin;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = skin.color;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: _SkinPlate(
        skin: skin,
        active: selected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: c('gold').withValues(alpha: 0.13),
            focusColor: c('gold').withValues(alpha: 0.22),
            splashColor: c('accent').withValues(alpha: 0.20),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: selected ? 6 : 14.5,
                vertical: 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(
                      skin.gothic ? Icons.diamond : Icons.check,
                      size: 13,
                      color: c('gold'),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: skin.gothic ? 'Songti SC' : null,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: c(selected ? 'selectedInk' : 'ink'),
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

class SkinToggle extends StatelessWidget {
  const SkinToggle({
    super.key,
    required this.skin,
    required this.value,
    required this.onChanged,
  });
  final MacSkin skin;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = skin.color;
    void toggle() => onChanged(!value);
    return Semantics(
      toggled: value,
      label: '${skin.name} 拼音悬浮栏',
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggle,
        hoverColor: c('gold').withValues(alpha: 0.07),
        focusColor: c('gold').withValues(alpha: 0.14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '拼音悬浮栏',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: c('ink'),
                      ),
                    ),
                    Text(
                      '关闭后跟随预编辑位置设置',
                      style: TextStyle(fontSize: 12, color: c('muted')),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onHorizontalDragUpdate: (event) {
                  if (event.localPosition.dx < 20 && value) onChanged(false);
                  if (event.localPosition.dx > 34 && !value) onChanged(true);
                },
                child: _SkinPlate(
                  skin: skin,
                  active: value,
                  child: SizedBox(
                    width: 52,
                    height: 24,
                    child: Stack(
                      children: [
                        Align(
                          alignment: value
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              value ? Icons.check : Icons.remove,
                              size: 13,
                              color: c(value ? 'selectedInk' : 'muted'),
                            ),
                          ),
                        ),
                        AnimatedAlign(
                          duration: const Duration(milliseconds: 140),
                          curve: Curves.easeOut,
                          alignment: value
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Transform.rotate(
                              angle: skin.gothic ? 0.785398 : 0,
                              child: Container(
                                width: skin.gothic ? 13 : 16,
                                height: skin.gothic ? 13 : 16,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: c(value ? 'gold' : 'muted'),
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    stops: const [0, 0.48, 0.49, 1],
                                    colors: value
                                        ? [
                                            c('selectedInk'),
                                            c('accent'),
                                            c('accent'),
                                            c('selection'),
                                          ]
                                        : [
                                            c('muted'),
                                            c('muted'),
                                            c('border'),
                                            c('well'),
                                          ],
                                  ),
                                ),
                              ),
                            ),
                          ),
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
}
