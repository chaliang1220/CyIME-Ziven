import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/typing_stats_model.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';
import 'rheinmetall_dropdown.dart';

@immutable
class KeyboardKeySpec {
  final String id;
  final String label;
  final String? shifted;
  final double width;
  final bool spacer;

  const KeyboardKeySpec.key(
    this.id,
    this.label, {
    this.shifted,
    this.width = 1,
  }) : spacer = false;

  const KeyboardKeySpec.gap([this.width = 1])
    : id = '',
      label = '',
      shifted = null,
      spacer = true;
}

@immutable
class KeyboardLayoutPreset {
  final String id;
  final String code;
  final String subtitle;
  final int keyCount;
  final double widthUnits;
  final List<List<KeyboardKeySpec>> rows;

  const KeyboardLayoutPreset({
    required this.id,
    required this.code,
    required this.subtitle,
    required this.keyCount,
    required this.widthUnits,
    required this.rows,
  });

  String get displayName => '$keyCount 键 · $subtitle';
}

const _k = KeyboardKeySpec.key;
const _g = KeyboardKeySpec.gap;

List<KeyboardKeySpec> _mainNumberRow() => [
  _k('grave', '`', shifted: '~'),
  _k('1', '1', shifted: '!'),
  _k('2', '2', shifted: '@'),
  _k('3', '3', shifted: '#'),
  _k('4', '4', shifted: '\$'),
  _k('5', '5', shifted: '%'),
  _k('6', '6', shifted: '^'),
  _k('7', '7', shifted: '&'),
  _k('8', '8', shifted: '*'),
  _k('9', '9', shifted: '('),
  _k('0', '0', shifted: ')'),
  _k('minus', '-', shifted: '_'),
  _k('equal', '=', shifted: '+'),
  _k('backspace', 'BKSP', width: 2),
];

List<KeyboardKeySpec> _mainQRow() => [
  _k('tab', 'TAB', width: 1.5),
  _k('q', 'Q'),
  _k('w', 'W'),
  _k('e', 'E'),
  _k('r', 'R'),
  _k('t', 'T'),
  _k('y', 'Y'),
  _k('u', 'U'),
  _k('i', 'I'),
  _k('o', 'O'),
  _k('p', 'P'),
  _k('lbracket', '[', shifted: '{'),
  _k('rbracket', ']', shifted: '}'),
  _k('backslash', '\\', shifted: '|', width: 1.5),
];

List<KeyboardKeySpec> _mainARow() => [
  _k('caps', 'CAPS', width: 1.75),
  _k('a', 'A'),
  _k('s', 'S'),
  _k('d', 'D'),
  _k('f', 'F'),
  _k('g', 'G'),
  _k('h', 'H'),
  _k('j', 'J'),
  _k('k', 'K'),
  _k('l', 'L'),
  _k('semicolon', ';', shifted: ':'),
  _k('quote', "'", shifted: '"'),
  _k('enter', 'ENT', width: 2.25),
];

List<KeyboardKeySpec> _mainZRow() => [
  _k('shift_l', 'SHIFT', width: 2.25),
  _k('z', 'Z'),
  _k('x', 'X'),
  _k('c', 'C'),
  _k('v', 'V'),
  _k('b', 'B'),
  _k('n', 'N'),
  _k('m', 'M'),
  _k('comma', ',', shifted: '<'),
  _k('period', '.', shifted: '>'),
  _k('slash', '/', shifted: '?'),
  _k('shift_r', 'SHIFT', width: 2.75),
];

List<KeyboardKeySpec> _mainBottomRow() => [
  _k('ctrl', 'CTRL', width: 1.25),
  _k('meta', 'META', width: 1.25),
  _k('alt', 'ALT', width: 1.25),
  _k('space', 'SPACE', width: 6.25),
  _k('alt_r', 'ALT', width: 1.25),
  _k('meta_r', 'META', width: 1.25),
  _k('menu', 'MENU', width: 1.25),
  _k('ctrl_r', 'CTRL', width: 1.25),
];

List<KeyboardKeySpec> _functionRowMain() => [
  _k('esc', 'ESC'),
  _g(0.5),
  _k('f1', 'F1'),
  _k('f2', 'F2'),
  _k('f3', 'F3'),
  _k('f4', 'F4'),
  _g(0.5),
  _k('f5', 'F5'),
  _k('f6', 'F6'),
  _k('f7', 'F7'),
  _k('f8', 'F8'),
  _g(0.5),
  _k('f9', 'F9'),
  _k('f10', 'F10'),
  _k('f11', 'F11'),
  _k('f12', 'F12'),
  _g(0.5),
];

List<KeyboardKeySpec> _navTopRow() => [
  _k('printscreen', 'PRT'),
  _k('scrolllock', 'SCR'),
  _k('pause', 'PAU'),
];

List<KeyboardKeySpec> _navRow1() => [
  _k('insert', 'INS'),
  _k('home', 'HOME'),
  _k('pageup', 'PGUP'),
];

List<KeyboardKeySpec> _navRow2() => [
  _k('del', 'DEL'),
  _k('end', 'END'),
  _k('pagedown', 'PGDN'),
];

List<KeyboardKeySpec> _navRow3() => [
  _g(1),
  _k('up', '↑'),
  _g(1),
];

List<KeyboardKeySpec> _navRow4() => [
  _k('left', '←'),
  _k('down', '↓'),
  _k('right', '→'),
];

List<KeyboardKeySpec> _numRow1() => [
  _k('numlock', 'NUM'),
  _k('numdiv', '/'),
  _k('nummul', '*'),
  _k('numminus', '-'),
];

List<KeyboardKeySpec> _numRow2() => [
  _k('num7', '7'),
  _k('num8', '8'),
  _k('num9', '9'),
  _k('numplus', '+'),
];

List<KeyboardKeySpec> _numRow3() => [
  _k('num4', '4'),
  _k('num5', '5'),
  _k('num6', '6'),
  _g(1),
];

List<KeyboardKeySpec> _numRow4() => [
  _k('num1', '1'),
  _k('num2', '2'),
  _k('num3', '3'),
  _k('numenter', 'ENT'),
];

List<KeyboardKeySpec> _numBottomRow() => [
  _k('num0', '0', width: 2),
  _k('numdot', '.'),
  _g(1),
];

List<KeyboardKeySpec> _mediaRow() => [
  _k('mute', 'MUTE'),
  _k('volumedown', 'VOL-'),
  _k('volumeup', 'VOL+'),
  _k('calc', 'CALC'),
];

final List<KeyboardLayoutPreset> kKeyboardLayoutPresets = [
  KeyboardLayoutPreset(
    id: '108',
    code: '108-KEY // FULL',
    subtitle: '全尺寸',
    keyCount: 108,
    widthUnits: 22.5,
    rows: [
      [..._functionRowMain(), _g(0.25), ..._navTopRow(), _g(0.25), ..._mediaRow()],
      [..._mainNumberRow(), _g(0.25), ..._navRow1(), _g(0.25), ..._numRow1()],
      [..._mainQRow(), _g(0.25), ..._navRow2(), _g(0.25), ..._numRow2()],
      [..._mainARow(), _g(0.25), ..._navRow3(), _g(0.25), ..._numRow3()],
      [..._mainZRow(), _g(0.25), ..._navRow4(), _g(0.25), ..._numRow4()],
      [..._mainBottomRow(), _g(0.25), _g(3), _g(0.25), ..._numBottomRow()],
    ],
  ),
  KeyboardLayoutPreset(
    id: '104',
    code: '104-KEY // ANSI',
    subtitle: '标准全尺寸',
    keyCount: 104,
    widthUnits: 22.5,
    rows: [
      [..._functionRowMain(), _g(0.25), ..._navTopRow(), _g(0.25), _g(4)],
      [..._mainNumberRow(), _g(0.25), ..._navRow1(), _g(0.25), ..._numRow1()],
      [..._mainQRow(), _g(0.25), ..._navRow2(), _g(0.25), ..._numRow2()],
      [..._mainARow(), _g(0.25), ..._navRow3(), _g(0.25), ..._numRow3()],
      [..._mainZRow(), _g(0.25), ..._navRow4(), _g(0.25), ..._numRow4()],
      [..._mainBottomRow(), _g(0.25), _g(3), _g(0.25), ..._numBottomRow()],
    ],
  ),
  KeyboardLayoutPreset(
    id: '97',
    code: '97-KEY // 1800',
    subtitle: '1800 紧凑',
    keyCount: 97,
    widthUnits: 20.25,
    rows: [
      [..._functionRowMain(), _g(0.25), _g(5)],
      [
        ..._mainNumberRow(),
        _g(0.25),
        _k('numlock', 'NUM'),
        _k('numdiv', '/'),
        _k('nummul', '*'),
        _k('numminus', '-'),
        _k('del', 'DEL'),
      ],
      [
        ..._mainQRow(),
        _g(0.25),
        _k('num7', '7'),
        _k('num8', '8'),
        _k('num9', '9'),
        _k('numplus', '+'),
        _k('pageup', 'PGUP'),
      ],
      [
        ..._mainARow(),
        _g(0.25),
        ..._numRow3(),
        _k('up', '↑'),
      ],
      [
        ..._mainZRow(),
        _g(0.25),
        ..._numRow4(),
        _g(1),
      ],
      [
        ..._mainBottomRow(),
        _g(0.25),
        _k('num0', '0'),
        _k('numdot', '.'),
        _k('left', '←'),
        _k('down', '↓'),
        _k('right', '→'),
      ],
    ],
  ),
  KeyboardLayoutPreset(
    id: '87',
    code: '87-KEY // TKL',
    subtitle: 'TKL 87',
    keyCount: 87,
    widthUnits: 18.25,
    rows: [
      [..._functionRowMain(), _g(0.25), ..._navTopRow()],
      [..._mainNumberRow(), _g(0.25), ..._navRow1()],
      [..._mainQRow(), _g(0.25), ..._navRow2()],
      [..._mainARow(), _g(0.25), ..._navRow3()],
      [..._mainZRow(), _g(0.25), ..._navRow4()],
      [..._mainBottomRow(), _g(0.25), _g(3)],
    ],
  ),
  KeyboardLayoutPreset(
    id: '84',
    code: '84-KEY // 75%',
    subtitle: '75% 紧凑',
    keyCount: 84,
    widthUnits: 16,
    rows: [
      [
        _k('esc', 'ESC'),
        _k('f1', 'F1'),
        _k('f2', 'F2'),
        _k('f3', 'F3'),
        _k('f4', 'F4'),
        _k('f5', 'F5'),
        _k('f6', 'F6'),
        _k('f7', 'F7'),
        _k('f8', 'F8'),
        _k('f9', 'F9'),
        _k('f10', 'F10'),
        _k('f11', 'F11'),
        _k('f12', 'F12'),
        _k('printscreen', 'PRT'),
        _k('insert', 'INS'),
        _k('del', 'DEL'),
      ],
      [
        ..._mainNumberRow(),
        _k('home', 'HOME'),
      ],
      [
        ..._mainQRow(),
        _k('pageup', 'PGUP'),
      ],
      [
        ..._mainARow(),
        _k('pagedown', 'PGDN'),
      ],
      [
        _k('shift_l', 'SHIFT', width: 2.25),
        _k('z', 'Z'),
        _k('x', 'X'),
        _k('c', 'C'),
        _k('v', 'V'),
        _k('b', 'B'),
        _k('n', 'N'),
        _k('m', 'M'),
        _k('comma', ',', shifted: '<'),
        _k('period', '.', shifted: '>'),
        _k('slash', '/', shifted: '?'),
        _k('shift_r', 'SHIFT', width: 1.75),
        _k('up', '↑'),
        _k('end', 'END'),
      ],
      [
        _k('ctrl', 'CTRL', width: 1.25),
        _k('meta', 'META', width: 1.25),
        _k('alt', 'ALT', width: 1.25),
        _k('space', 'SPACE', width: 5.5),
        _k('alt_r', 'ALT', width: 1.25),
        _k('fn', 'FN', width: 1.25),
        _k('left', '←'),
        _k('down', '↓'),
        _k('right', '→'),
        _k('ctrl_r', 'CTRL', width: 1.25),
      ],
    ],
  ),
  KeyboardLayoutPreset(
    id: '68',
    code: '68-KEY // 65%',
    subtitle: '65% 紧凑',
    keyCount: 68,
    widthUnits: 16,
    rows: [
      [..._mainNumberRow(), _k('del', 'DEL')],
      [..._mainQRow(), _k('pageup', 'PGUP')],
      [..._mainARow(), _k('pagedown', 'PGDN')],
      [
        _k('shift_l', 'SHIFT', width: 2.25),
        _k('z', 'Z'),
        _k('x', 'X'),
        _k('c', 'C'),
        _k('v', 'V'),
        _k('b', 'B'),
        _k('n', 'N'),
        _k('m', 'M'),
        _k('comma', ',', shifted: '<'),
        _k('period', '.', shifted: '>'),
        _k('slash', '/', shifted: '?'),
        _k('shift_r', 'SHIFT', width: 1.75),
        _k('up', '↑'),
        _k('end', 'END'),
      ],
      [
        _k('ctrl', 'CTRL', width: 1.25),
        _k('meta', 'META', width: 1.25),
        _k('alt', 'ALT', width: 1.25),
        _k('space', 'SPACE', width: 5.5),
        _k('alt_r', 'ALT', width: 1.25),
        _k('fn', 'FN', width: 1.25),
        _k('left', '←'),
        _k('down', '↓'),
        _k('right', '→'),
        _k('ctrl_r', 'CTRL', width: 1.25),
      ],
    ],
  ),
  KeyboardLayoutPreset(
    id: '61',
    code: '61-KEY // 60%',
    subtitle: '60% 紧凑',
    keyCount: 61,
    widthUnits: 15,
    rows: [
      _mainNumberRow(),
      _mainQRow(),
      _mainARow(),
      _mainZRow(),
      _mainBottomRow(),
    ],
  ),
];

String keyboardKeyDisplayName(String id) {
  switch (id) {
    case 'space':
      return 'SPACE';
    case 'backspace':
      return 'BACKSPACE';
    case 'enter':
      return 'ENTER';
    case 'tab':
      return 'TAB';
    case 'esc':
      return 'ESC';
    case 'caps':
      return 'CAPS LOCK';
    case 'shift_l':
    case 'shift_r':
      return 'SHIFT';
    case 'ctrl':
    case 'ctrl_r':
      return 'CTRL';
    case 'meta':
    case 'meta_r':
      return 'META';
    case 'alt':
    case 'alt_r':
      return 'ALT';
    case 'fn':
      return 'FN';
    case 'menu':
      return 'MENU';
    case 'del':
      return 'DELETE';
    case 'insert':
      return 'INSERT';
    case 'home':
      return 'HOME';
    case 'end':
      return 'END';
    case 'pageup':
      return 'PAGE UP';
    case 'pagedown':
      return 'PAGE DOWN';
    case 'left':
      return '←';
    case 'right':
      return '→';
    case 'up':
      return '↑';
    case 'down':
      return '↓';
    case 'grave':
      return '`';
    case 'minus':
      return '-';
    case 'equal':
      return '=';
    case 'lbracket':
      return '[';
    case 'rbracket':
      return ']';
    case 'backslash':
      return '\\';
    case 'semicolon':
      return ';';
    case 'quote':
      return "'";
    case 'comma':
      return ',';
    case 'period':
      return '.';
    case 'slash':
      return '/';
    case 'printscreen':
      return 'PRINT SCREEN';
    case 'scrolllock':
      return 'SCROLL LOCK';
    case 'pause':
      return 'PAUSE';
    case 'numlock':
      return 'NUM LOCK';
    case 'numdiv':
      return 'NUM /';
    case 'nummul':
      return 'NUM *';
    case 'numminus':
      return 'NUM -';
    case 'numplus':
      return 'NUM +';
    case 'numenter':
      return 'NUM ENTER';
    case 'numdot':
      return 'NUM .';
    case 'num0':
    case 'num1':
    case 'num2':
    case 'num3':
    case 'num4':
    case 'num5':
    case 'num6':
    case 'num7':
    case 'num8':
    case 'num9':
      return 'NUM ${id.substring(3)}';
    case 'mute':
      return 'MUTE';
    case 'volumedown':
      return 'VOLUME -';
    case 'volumeup':
      return 'VOLUME +';
    case 'calc':
      return 'CALC';
  }
  if (id.length == 1) return id.toUpperCase();
  if (id.startsWith('f') && int.tryParse(id.substring(1)) != null) {
    return id.toUpperCase();
  }
  return id.toUpperCase();
}

enum KeyboardHeatPeriod { day, week, month, year }

extension KeyboardHeatPeriodX on KeyboardHeatPeriod {
  String get label {
    switch (this) {
      case KeyboardHeatPeriod.day:
        return '每日';
      case KeyboardHeatPeriod.week:
        return '每周';
      case KeyboardHeatPeriod.month:
        return '每月';
      case KeyboardHeatPeriod.year:
        return '每年';
    }
  }

  int get minOffset {
    switch (this) {
      case KeyboardHeatPeriod.day:
        return -399;
      case KeyboardHeatPeriod.week:
        return -57;
      case KeyboardHeatPeriod.month:
        return -13;
      case KeyboardHeatPeriod.year:
        return -2;
    }
  }
}

@immutable
class KeyboardPeriodRange {
  final KeyboardHeatPeriod period;
  final int offset;
  final int startDay;
  final int endDay;
  final String label;

  const KeyboardPeriodRange({
    required this.period,
    required this.offset,
    required this.startDay,
    required this.endDay,
    required this.label,
  });
}

int _dayIndexForDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day)
        .difference(DateTime.utc(1970, 1, 1))
        .inDays;

String _monthDayLabel(int dayIndex) {
  final d = dayIndexToDate(dayIndex);
  return '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

KeyboardPeriodRange resolveKeyboardPeriod(
  KeyboardHeatPeriod period,
  int offset, {
  DateTime? now,
}) {
  final today = currentDayIndex(now ?? DateTime.now());
  final todayDate = dayIndexToDate(today);
  switch (period) {
    case KeyboardHeatPeriod.day:
      final day = today + offset;
      return KeyboardPeriodRange(
        period: period,
        offset: offset,
        startDay: day,
        endDay: day,
        label: dayIndexToDateString(day),
      );
    case KeyboardHeatPeriod.week:
      final start = today - (todayDate.weekday - 1) + offset * 7;
      final end = start + 6;
      return KeyboardPeriodRange(
        period: period,
        offset: offset,
        startDay: start,
        endDay: end,
        label: '${_monthDayLabel(start)} → ${_monthDayLabel(end)}',
      );
    case KeyboardHeatPeriod.month:
      final totalMonths =
          todayDate.year * 12 + (todayDate.month - 1) + offset;
      final year = (totalMonths / 12).floor();
      final month = totalMonths - year * 12 + 1;
      final start = _dayIndexForDate(DateTime.utc(year, month, 1));
      final end = _dayIndexForDate(DateTime.utc(year, month + 1, 1)) - 1;
      return KeyboardPeriodRange(
        period: period,
        offset: offset,
        startDay: start,
        endDay: end,
        label: '$year.${month.toString().padLeft(2, '0')}',
      );
    case KeyboardHeatPeriod.year:
      final year = todayDate.year + offset;
      final start = _dayIndexForDate(DateTime.utc(year, 1, 1));
      final end = _dayIndexForDate(DateTime.utc(year + 1, 1, 1)) - 1;
      return KeyboardPeriodRange(
        period: period,
        offset: offset,
        startDay: start,
        endDay: end,
        label: '$year',
      );
  }
}

String _groupInt(int value) {
  final raw = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) buffer.write(',');
    buffer.write(raw[i]);
  }
  return value < 0 ? '-${buffer.toString()}' : buffer.toString();
}

Color keyboardHeatColor({
  required double intensity,
  required ColorScheme cs,
  required RheinmetallTokens tokens,
  required bool dark,
}) {
  if (intensity <= 0) {
    return Color.lerp(
      tokens.panelWell,
      cs.surfaceContainerHighest,
      dark ? 0.22 : 0.45,
    )!.withValues(alpha: dark ? 0.92 : 0.78);
  }
  final t = intensity.clamp(0.0, 1.0);
  if (dark) {
    const cold = Color(0xFF142B40);
    const mid = Color(0xFF2D6FB2);
    if (t < 0.62) {
      return Color.lerp(cold, mid, Curves.easeOut.transform(t / 0.62))!;
    }
    return Color.lerp(
      mid,
      tokens.amber,
      Curves.easeInOut.transform((t - 0.62) / 0.38),
    )!;
  }
  const cold = Color(0xFFDCE8F7);
  const mid = Color(0xFF6A96CE);
  if (t < 0.62) {
    return Color.lerp(cold, mid, Curves.easeOut.transform(t / 0.62))!;
  }
  return Color.lerp(
    mid,
    tokens.amber,
    Curves.easeInOut.transform((t - 0.62) / 0.38),
  )!;
}

class RheinmetallKeyboardHeatmap extends StatefulWidget {
  final TypingStatsRecord stats;
  final DateTime? now;

  const RheinmetallKeyboardHeatmap({
    super.key,
    required this.stats,
    this.now,
  });

  @override
  State<RheinmetallKeyboardHeatmap> createState() =>
      _RheinmetallKeyboardHeatmapState();
}

class _RheinmetallKeyboardHeatmapState
    extends State<RheinmetallKeyboardHeatmap> {
  KeyboardHeatPeriod _period = KeyboardHeatPeriod.week;
  int _offset = 0;
  String _layoutId = kKeyboardLayoutPresets.first.id;

  KeyboardLayoutPreset get _layout => kKeyboardLayoutPresets.firstWhere(
    (p) => p.id == _layoutId,
    orElse: () => kKeyboardLayoutPresets.first,
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final period = _period;
    final range = resolveKeyboardPeriod(
      period,
      _offset,
      now: widget.now,
    );
    final counts = widget.stats.keyCountsInRange(
      range.startDay,
      range.endDay,
    );
    final totalEvents = counts.values.fold<int>(0, (a, b) => a + b);
    final uniqueKeys = counts.values.where((v) => v > 0).length;
    final maxCount = counts.values.fold<int>(0, (a, b) => math.max(a, b));
    final totalDayKeys = widget.stats.dayFieldInRange(
      range.startDay,
      range.endDay,
      kDayKeys,
    );
    final coverage = totalDayKeys > 0
        ? (totalEvents / totalDayKeys).clamp(0.0, 1.0)
        : 0.0;
    final layout = _layout;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildControlBar(
          period,
          range,
          layout,
          cs,
          tokens,
          dark,
          totalEvents,
          uniqueKeys,
          maxCount,
          totalDayKeys,
          coverage,
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 11),
          decoration: BoxDecoration(
            color: tokens.panelWell.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.55),
              width: 0.75,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(width: 3, height: 10, color: tokens.amber),
                  const SizedBox(width: 7),
                  Text(
                    'KEYMAP // ${layout.keyCount} KEYS',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      layout.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    '${period.label} · ${range.label}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildKeyboardBoard(
                layout,
                counts,
                totalEvents,
                maxCount,
                cs,
                tokens,
                dark,
              ),
              const SizedBox(height: 9),
              _buildLegend(cs, tokens, dark, maxCount),
              if (totalEvents == 0 || totalEvents < totalDayKeys) ...[
                const SizedBox(height: 7),
                Text(
                  totalEvents == 0 && totalDayKeys == 0
                      ? '该时段暂无输入记录。'
                      : totalEvents == 0
                      ? '该时段已有 ${_groupInt(totalDayKeys)} 次历史按键，但还没有逐键记录；逐键热力从现在开始累计。'
                      : '逐键热力覆盖 ${_groupInt(totalEvents)} / ${_groupInt(totalDayKeys)} 次按键（旧统计只保留总数，新按键已逐键记录）。',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
              if (maxCount > 0) ...[
                const SizedBox(height: 9),
                _buildTopKeys(
                  counts,
                  totalEvents,
                  maxCount,
                  cs,
                  tokens,
                  dark,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildControlBar(
    KeyboardHeatPeriod period,
    KeyboardPeriodRange range,
    KeyboardLayoutPreset layout,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
    int totalEvents,
    int uniqueKeys,
    int maxCount,
    int totalDayKeys,
    double coverage,
  ) {
    final periodBar = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _periodGroup(cs, tokens, dark),
        const SizedBox(width: 8),
        _rangeNavigator(period, range, cs, tokens, dark),
      ],
    );
    final picker = SizedBox(
      width: 252,
      child: RheinmetallDropdown<String>(
        value: layout.id,
        label: '键盘配列',
        items: [
          for (final p in kKeyboardLayoutPresets)
            RheinmetallDropdownItem(
              value: p.id,
              label: p.displayName,
              code: p.id,
            ),
        ],
        onChanged: (v) => setState(() => _layoutId = v),
      ),
    );
    final summary = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _summaryPill(cs, tokens, dark, '本期按键', _groupInt(totalEvents)),
        _summaryPill(cs, tokens, dark, '覆盖键数', '$uniqueKeys 键'),
        _summaryPill(
          cs,
          tokens,
          dark,
          '最高频',
          maxCount > 0 ? '${_groupInt(maxCount)} 次' : '—',
        ),
        _summaryPill(
          cs,
          tokens,
          dark,
          '逐键覆盖',
          totalDayKeys > 0 ? '${(coverage * 100).toStringAsFixed(0)}%' : '—',
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  periodBar,
                  const Spacer(),
                  picker,
                ],
              ),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: summary),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            periodBar,
            const SizedBox(height: 8),
            picker,
            const SizedBox(height: 8),
            summary,
          ],
        );
      },
    );
  }

  Widget _periodGroup(
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    final periods = KeyboardHeatPeriod.values;
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: tokens.panelWell.withValues(alpha: dark ? 0.9 : 0.72),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.55),
          width: 0.75,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < periods.length; i++) ...[
            if (i > 0)
              Container(
                width: 0.7,
                height: 32,
                color: cs.outlineVariant.withValues(alpha: 0.5),
              ),
            _periodSegment(periods[i], cs, tokens, dark),
          ],
        ],
      ),
    );
  }

  Widget _periodSegment(
    KeyboardHeatPeriod p,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    final selected = _period == p;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _period = p;
          _offset = 0;
        }),
        child: SizedBox(
          width: 52,
          height: 32,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                color: selected
                    ? cs.primary.withValues(alpha: dark ? 0.24 : 0.13)
                    : Colors.transparent,
                child: Center(
                  child: Text(
                    p.label,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: 0.5,
                      color: selected ? cs.onSurface : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(height: 2, color: tokens.amber),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rangeNavigator(
    KeyboardHeatPeriod period,
    KeyboardPeriodRange range,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _navButton(
          icon: Icons.chevron_left_rounded,
          cs: cs,
          tokens: tokens,
          dark: dark,
          enabled: _offset > period.minOffset,
          onTap: () => setState(() => _offset--),
        ),
        const SizedBox(width: 4),
        Container(
          height: 32,
          constraints: const BoxConstraints(minWidth: 96),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: tokens.panelWell.withValues(alpha: dark ? 0.9 : 0.72),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.55),
              width: 0.75,
            ),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              range.label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        _navButton(
          icon: Icons.chevron_right_rounded,
          cs: cs,
          tokens: tokens,
          dark: dark,
          enabled: _offset < 0,
          onTap: () => setState(() => _offset++),
        ),
      ],
    );
  }

  Widget _navButton({
    required IconData icon,
    required ColorScheme cs,
    required RheinmetallTokens tokens,
    required bool dark,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: tokens.panelWell.withValues(alpha: dark ? 0.9 : 0.72),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.55),
              width: 0.75,
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? cs.onSurface
                : cs.onSurfaceVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }

  Widget _summaryPill(
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
    String label,
    String value,
  ) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: tokens.panelWell.withValues(alpha: dark ? 0.9 : 0.72),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyboardBoard(
    KeyboardLayoutPreset layout,
    Map<String, int> counts,
    int totalEvents,
    int maxCount,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        const minimumWidth = 620.0;
        final targetWidth = available < minimumWidth ? minimumWidth : available;
        final unit = math.min(targetWidth / layout.widthUnits, 54.0);
        final diagramWidth = unit * layout.widthUnits;
        final keyHeight = (unit * 0.72).clamp(20.0, 38.0);
        final board = Center(
          child: SizedBox(
            width: diagramWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in layout.rows)
                  SizedBox(
                    height: keyHeight + 2.6,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final spec in row)
                          Expanded(
                            flex: (spec.width * 100).round(),
                            child: spec.spacer
                                ? const SizedBox.shrink()
                                : _buildKeySpec(
                                    spec,
                                    counts,
                                    totalEvents,
                                    maxCount,
                                    keyHeight,
                                    cs,
                                    tokens,
                                    dark,
                                  ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
        if (available >= minimumWidth) return board;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minimumWidth, child: board),
        );
      },
    );
  }

  Widget _buildKeySpec(
    KeyboardKeySpec spec,
    Map<String, int> counts,
    int totalEvents,
    int maxCount,
    double keyHeight,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    final count = counts[spec.id] ?? 0;
    final ratio = maxCount > 0 ? count / maxCount : 0.0;
    final intensity = ratio <= 0
        ? 0.0
        : math.pow(ratio, 0.6).toDouble();
    final color = keyboardHeatColor(
      intensity: intensity,
      cs: cs,
      tokens: tokens,
      dark: dark,
    );
    final borderColor = count > 0
        ? Color.lerp(color, Colors.white, dark ? 0.22 : 0.08)!
            .withValues(alpha: dark ? 0.7 : 0.5)
        : cs.outlineVariant.withValues(alpha: dark ? 0.55 : 0.72);
    final textColor = count > 0
        ? (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
              ? Colors.white
              : const Color(0xFF0B1117))
        : cs.onSurfaceVariant.withValues(alpha: 0.68);
    final displayName = keyboardKeyDisplayName(spec.id);
    final share = totalEvents > 0 ? count / totalEvents * 100 : 0.0;
    final labelSize = spec.label.length >= 4
        ? keyHeight * 0.25
        : spec.label.length == 3
        ? keyHeight * 0.29
        : keyHeight * 0.35;
    return Padding(
      padding: const EdgeInsets.all(1.3),
      child: Tooltip(
        message: count > 0
            ? '$displayName · ${_groupInt(count)} 次 · ${share.toStringAsFixed(1)}%'
            : '$displayName · 未记录',
        waitDuration: const Duration(milliseconds: 240),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: borderColor, width: 0.65),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (spec.shifted != null)
                Positioned(
                  top: 1.2,
                  right: 3,
                  child: Text(
                    spec.shifted!,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: math.max(5.5, keyHeight * 0.2),
                      fontWeight: FontWeight.w600,
                      height: 1.0,
                      color: textColor.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: spec.width >= 1.5 ? 3 : 1.5,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      spec.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: math.max(6.5, labelSize),
                        fontWeight: FontWeight.w700,
                        height: 1.0,
                        letterSpacing: spec.label.length == 1 ? 0 : 0.1,
                        color: textColor,
                      ),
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

  Widget _buildLegend(
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
    int maxCount,
  ) {
    final stops = [0.0, 0.35, 0.62, 0.85, 1.0];
    return Row(
      children: [
        Text(
          '频率热度',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 148,
          height: 8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(1),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.55),
              width: 0.6,
            ),
            gradient: LinearGradient(
              colors: [
                for (final t in stops)
                  keyboardHeatColor(
                    intensity: t,
                    cs: cs,
                    tokens: tokens,
                    dark: dark,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '0',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 9,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '→ ${_groupInt(maxCount)}',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          '频率越高颜色越深',
          style: TextStyle(
            fontSize: 9.5,
            color: cs.onSurfaceVariant.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }

  Widget _buildTopKeys(
    Map<String, int> counts,
    int totalEvents,
    int maxCount,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    final top = counts.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topKeys = top.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 2, height: 10, color: cs.primary),
            const SizedBox(width: 6),
            Text(
              'TOP KEYS // 高频按键',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in topKeys)
              _topKeyChip(
                entry.key,
                entry.value,
                totalEvents,
                maxCount,
                cs,
                tokens,
                dark,
              ),
          ],
        ),
      ],
    );
  }

  Widget _topKeyChip(
    String keyId,
    int count,
    int totalEvents,
    int maxCount,
    ColorScheme cs,
    RheinmetallTokens tokens,
    bool dark,
  ) {
    final ratio = maxCount > 0 ? count / maxCount : 0.0;
    final intensity = ratio <= 0 ? 0.0 : math.pow(ratio, 0.6).toDouble();
    final color = keyboardHeatColor(
      intensity: intensity,
      cs: cs,
      tokens: tokens,
      dark: dark,
    );
    final share = totalEvents > 0 ? count / totalEvents * 100 : 0.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: tokens.panelWell.withValues(alpha: dark ? 0.85 : 0.72),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.45),
          width: 0.65,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1.5),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.5),
                width: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            keyboardKeyDisplayName(keyId),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            _groupInt(count),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${share.toStringAsFixed(1)}%',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8.5,
              color: cs.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
