import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/app_auto_switch.dart';
import 'package:zime_control_center/core/desktop_shell.dart';
import 'package:zime_control_center/main.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';
import 'package:zime_control_center/widgets/app_switch_picker_dialog.dart';
import 'package:zime_control_center/widgets/rheinmetall_action_menu.dart';
import 'package:zime_control_center/widgets/rheinmetall_dropdown.dart';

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

  testWidgets('Hub switches between the menu bar and Dock', (tester) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final changes = <bool>[];
    final messenger = TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DesktopShell.channel, (call) async {
      switch (call.method) {
        case 'getMenuBarOnly':
          return true;
        case 'setMenuBarOnly':
          changes.add(call.arguments as bool);
          return null;
      }
      throw MissingPluginException();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(DesktopShell.channel, null));

    await tester.pumpWidget(
      const ZimeControlCenterApp(autoStartLocalSend: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('控制台设置'));
    await tester.pumpAndSettle();

    final mode = find.byKey(const ValueKey('hub-menu-bar-only-switch'));
    final settingsScroll = find.descendant(
      of: find.byKey(const ValueKey('hub-settings-list')),
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(mode, 220, scrollable: settingsScroll);
    await tester.pumpAndSettle();
    expect(tester.widget<RheinmetallSwitchTile>(mode).value, isTrue);
    await tester.tap(find.descendant(of: mode, matching: find.byType(RheinmetallSwitch)));
    await tester.pumpAndSettle();
    expect(tester.widget<RheinmetallSwitchTile>(mode).value, isFalse);
    await tester.tap(find.descendant(of: mode, matching: find.byType(RheinmetallSwitch)));
    await tester.pumpAndSettle();
    expect(tester.widget<RheinmetallSwitchTile>(mode).value, isTrue);
    expect(changes, [false, true]);
  }, skip: !Platform.isMacOS);

  testWidgets('sync tab renders unique root authority card', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ZimeControlCenterApp(autoStartLocalSend: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('跨端同步').last);
    await tester.pumpAndSettle();
    expect(find.text('根服务器与从节点'), findsOneWidget);
    expect(find.text('MODULE // AUTHORITY'), findsOneWidget);
    expect(find.textContaining('根服务器全局唯一'), findsWidgets);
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
    expect(find.text('请输入不含空格的 Bundle ID / 进程名'), findsOneWidget);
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

  testWidgets('RheinmetallActionMenu renders styled actions and selects value', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(420, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildRheinmetallTheme(Brightness.light),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: RheinmetallActionMenu(
                title: '生物词汇大全',
                tooltip: '生物词汇大全的更多操作',
                items: const [
                  RheinmetallActionMenuItem(
                    value: 'source',
                    label: '查看来源',
                    icon: Icons.open_in_new_rounded,
                  ),
                  RheinmetallActionMenuItem(
                    value: 'remove',
                    label: '删除词库',
                    icon: Icons.delete_outline_rounded,
                    enabled: false,
                    destructive: true,
                  ),
                ],
                onSelected: (value) => picked = value,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('ACTIONS // 生物词汇大全'), findsOneWidget);
    expect(find.text('02 OPT'), findsOneWidget);
    expect(find.text('查看来源'), findsOneWidget);
    expect(find.text('删除词库'), findsOneWidget);

    final menuRect = tester.getRect(
      find.byKey(const ValueKey('rheinmetall-action-source')),
    );
    expect(menuRect.right, lessThanOrEqualTo(420));

    await tester.tap(find.byKey(const ValueKey('rheinmetall-action-remove')));
    await tester.pump();
    expect(picked, isNull);

    await tester.tap(find.byKey(const ValueKey('rheinmetall-action-source')));
    await tester.pumpAndSettle();
    expect(picked, 'source');
    expect(find.text('ACTIONS // 生物词汇大全'), findsNothing);
  });
}
