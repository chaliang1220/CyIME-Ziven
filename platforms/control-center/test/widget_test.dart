import 'dart:ui' show Size;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/app_auto_switch.dart';
import 'package:zime_control_center/main.dart';
import 'package:zime_control_center/theme/rheinmetall_theme.dart';
import 'package:zime_control_center/widgets/app_switch_picker_dialog.dart';
import 'package:zime_control_center/widgets/rheinmetall_dropdown.dart';
import 'package:zime_control_center/widgets/rheinmetall_switch.dart';

void main() {
  testWidgets('ZIME Control Center renders Rheinmetall navigation shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ZimeControlCenterApp(autoStartLocalSend: false),
    );
    await tester.pump();
    expect(find.text('ZIME HUB'), findsOneWidget);
    expect(find.text('MODULE 01 // TELEMETRY'), findsOneWidget);
    expect(find.text('输入统计'), findsWidgets);
    expect(find.text('控制台设置'), findsOneWidget);
  });

  testWidgets('desktop shell fits compact desktop window without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(920, 620);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ZimeControlCenterApp(autoStartLocalSend: false),
    );
    await tester.pump();
    expect(find.text('MODULE 01 // TELEMETRY'), findsOneWidget);
    expect(find.text('SYSTEM LINK'), findsOneWidget);
  });

  testWidgets('RheinmetallDropdown opens compact panel and selects value', (
    WidgetTester tester,
  ) async {
    String selected = 'rime_ice';
    const items = [
      RheinmetallDropdownItem(
        value: 'rime_ice',
        label: '雾凇拼音',
        code: 'rime_ice',
      ),
      RheinmetallDropdownItem(
        value: 'melt_eng',
        label: 'Easy English Nano',
        code: 'melt_eng',
      ),
      RheinmetallDropdownItem(value: 't9', label: '中文九键', code: 't9'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: StatefulBuilder(
                builder: (context, setState) => RheinmetallDropdown<String>(
                  value: selected,
                  label: '当前输入方案',
                  items: items,
                  onChanged: (v) => setState(() => selected = v),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('雾凇拼音'), findsOneWidget);
    expect(find.text('rime_ice'), findsOneWidget);

    await tester.tap(find.byType(RheinmetallDropdown<String>));
    await tester.pumpAndSettle();
    expect(find.text('SELECT // 当前输入方案'), findsOneWidget);
    expect(find.text('03 OPT'), findsOneWidget);

    await tester.tap(find.text('中文九键'));
    await tester.pumpAndSettle();
    expect(find.text('SELECT // 当前输入方案'), findsNothing);
    expect(find.text('中文九键'), findsOneWidget);
    expect(find.text('t9'), findsOneWidget);
  });

  testWidgets('AppSwitchPickerDialog searches apps and returns selected rule', (
    WidgetTester tester,
  ) async {
    AppSwitchRule? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showDialog<AppSwitchRule>(
                    context: context,
                    builder: (_) => AppSwitchPickerDialog(
                      loadApps: (_) async => const [
                        AppSwitchApp(
                          bundleId: 'com.apple.Terminal',
                          name: '终端',
                          running: true,
                        ),
                        AppSwitchApp(
                          bundleId: 'com.apple.Notes',
                          name: '备忘录',
                        ),
                      ],
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('APP SWITCH // 添加应用规则'), findsOneWidget);
    expect(find.text('终端'), findsOneWidget);
    expect(find.text('运行中'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('appswitch-mode-english')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('appswitch-search')),
      'notes',
    );
    await tester.pump();
    expect(find.text('终端'), findsNothing);
    expect(find.text('备忘录'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('appswitch-app-com.apple.Notes')));
    await tester.pumpAndSettle();
    expect(
      picked,
      const AppSwitchRule(
        bundleId: 'com.apple.Notes',
        name: '备忘录',
        mode: 'english',
      ),
    );
  });

  testWidgets('AppSwitchPickerDialog supports manual bundle id fallback', (
    WidgetTester tester,
  ) async {
    AppSwitchRule? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showDialog<AppSwitchRule>(
                    context: context,
                    builder: (_) => AppSwitchPickerDialog(
                      loadApps: (_) async => throw Exception('ZIME 主进程未运行'),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('无法读取本机应用列表'), findsOneWidget);
    expect(find.text('ZIME 主进程未运行'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('appswitch-manual-bundle')),
      'bad id',
    );
    await tester.tap(find.byKey(const ValueKey('appswitch-manual-add')));
    await tester.pump();
    expect(find.text('请输入不含空格的 Bundle ID'), findsOneWidget);
    expect(picked, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('appswitch-manual-bundle')),
      'com.example.Tool',
    );
    await tester.tap(find.byKey(const ValueKey('appswitch-manual-add')));
    await tester.pumpAndSettle();
    expect(
      picked,
      const AppSwitchRule(
        bundleId: 'com.example.Tool',
        name: 'com.example.Tool',
        mode: 'chinese',
      ),
    );
  });

  testWidgets('RheinmetallSwitch toggles from switch and tile taps', (
    WidgetTester tester,
  ) async {
    bool value = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                RheinmetallSwitch(
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                ),
                RheinmetallSwitchTile(
                  title: const Text('测试开关'),
                  subtitle: const Text('副标题'),
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(value, false);
    await tester.tap(find.byType(RheinmetallSwitch).first);
    await tester.pumpAndSettle();
    expect(value, true);
    await tester.tap(find.text('测试开关'));
    await tester.pumpAndSettle();
    expect(value, false);
  });
}
