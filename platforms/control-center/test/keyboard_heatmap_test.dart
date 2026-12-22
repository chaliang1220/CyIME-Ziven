import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/typing_stats_model.dart';
import 'package:zime_control_center/theme/rheinmetall_theme.dart';
import 'package:zime_control_center/widgets/rheinmetall_keyboard_heatmap.dart';

const _heatStatsText =
    'v=1\n'
    'total=0,0,155,0,0,0,0,0,0,0,0,0,0,0\n'
    'hours=0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0\n'
    'sources=0,0,0,0,0,0,0\n'
    'fixes=0,0,0,0\n'
    'pairs=\n'
    'best=0,0,20809\n'
    'best2=0\n'
    'id=heat-test\n'
    'd20808=0,0,18,0,0,0,0,0,0,0,0,0,0,0\n'
    'd20809=0,0,142,0,0,0,0,0,0,0,0,0,0,0\n'
    'k20808=space:8,a:5\n'
    'k20809=space:99,a:31,backspace:12\n';

void main() {
  test('keyboard layout presets have expected key counts and row widths', () {
    const expected = {
      '108': 108,
      '104': 104,
      '97': 97,
      '87': 87,
      '84': 84,
      '68': 68,
      '61': 61,
    };
    expect(kKeyboardLayoutPresets.map((p) => p.id), expected.keys);
    for (final preset in kKeyboardLayoutPresets) {
      final keys = preset.rows
          .expand((row) => row)
          .where((spec) => !spec.spacer)
          .toList();
      expect(keys.length, expected[preset.id], reason: preset.id);
      expect(keys.length, preset.keyCount, reason: preset.id);
      expect(
        keys.map((k) => k.id).toSet().length,
        keys.length,
        reason: '${preset.id} has duplicate key ids',
      );
      for (final row in preset.rows) {
        final width = row.fold<double>(0, (sum, spec) => sum + spec.width);
        expect(width, closeTo(preset.widthUnits, 0.001), reason: preset.id);
      }
    }
  });

  test('keyboard periods resolve day week month and year ranges', () {
    final now = DateTime(2026, 12, 22, 12);
    final day = resolveKeyboardPeriod(
      KeyboardHeatPeriod.day,
      0,
      now: now,
    );
    expect(day.startDay, 20809);
    expect(day.endDay, 20809);
    expect(day.label, '2026-12-22');

    final week = resolveKeyboardPeriod(
      KeyboardHeatPeriod.week,
      0,
      now: now,
    );
    expect(week.startDay, 20808);
    expect(week.endDay, 20814);
    expect(week.label, '12-21 → 12-27');

    final month = resolveKeyboardPeriod(
      KeyboardHeatPeriod.month,
      0,
      now: now,
    );
    expect(month.label, '2026.12');
    expect(month.startDay, dayIndex(2026, 12, 1));
    expect(month.endDay, dayIndex(2026, 12, 31));

    final prevMonth = resolveKeyboardPeriod(
      KeyboardHeatPeriod.month,
      -1,
      now: now,
    );
    expect(prevMonth.label, '2026.11');

    final year = resolveKeyboardPeriod(
      KeyboardHeatPeriod.year,
      0,
      now: now,
    );
    expect(year.label, '2026');
    expect(year.startDay, dayIndex(2026, 1, 1));
    expect(year.endDay, dayIndex(2026, 12, 31));

    final prevYear = resolveKeyboardPeriod(
      KeyboardHeatPeriod.year,
      -1,
      now: now,
    );
    expect(prevYear.label, '2025');
    expect(prevYear.startDay, dayIndex(2025, 1, 1));
  });

  testWidgets('heatmap aggregates periods and switches layout preset', (
    tester,
  ) async {
    final stats = TypingStatsRecord.decode(_heatStatsText);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RheinmetallKeyboardHeatmap(
              stats: stats,
              now: DateTime(2026, 12, 22, 12),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('KEYMAP // 108 KEYS'), findsOneWidget);
    expect(find.text('12-21 → 12-27'), findsWidgets);
    expect(find.text('155'), findsOneWidget);
    expect(find.text('3 键'), findsOneWidget);
    expect(find.text('SPACE'), findsWidgets);

    await tester.tap(find.text('每月'));
    await tester.pump();
    expect(find.text('2026.12'), findsWidgets);
    expect(find.text('155'), findsOneWidget);

    await tester.tap(find.text('每日'));
    await tester.pump();
    expect(find.text('2026-12-22'), findsWidgets);
    expect(find.text('142'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pump();
    expect(find.text('2026-12-21'), findsWidgets);
    expect(find.text('13'), findsOneWidget);

    await tester.tap(find.text('108 键 · 全尺寸'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('61 键 · 60% 紧凑'));
    await tester.pumpAndSettle();
    expect(find.text('KEYMAP // 61 KEYS'), findsOneWidget);
    expect(find.text('108 键 · 全尺寸'), findsNothing);
    expect(find.text('61 键 · 60% 紧凑'), findsOneWidget);
  });

  testWidgets('heatmap keeps working for legacy stats without key data', (
    tester,
  ) async {
    final legacy = TypingStatsRecord.decode(
      'v=1\n'
      'total=0,0,18,0,0,0,0,0,0,0,0,0,0,0\n'
      'hours=0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0\n'
      'sources=0,0,0,0,0,0,0\n'
      'fixes=0,0,0,0\n'
      'pairs=\n'
      'best=0,0,20808\n'
      'best2=0\n'
      'id=legacy\n'
      'd20808=0,0,18,0,0,0,0,0,0,0,0,0,0,0\n',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RheinmetallKeyboardHeatmap(
              stats: legacy,
              now: DateTime(2026, 12, 22, 12),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('KEYMAP // 108 KEYS'), findsOneWidget);
    expect(find.textContaining('还没有逐键记录'), findsOneWidget);
  });
}

int dayIndex(int year, int month, int day) =>
    DateTime.utc(year, month, day)
        .difference(DateTime.utc(1970, 1, 1))
        .inDays;
