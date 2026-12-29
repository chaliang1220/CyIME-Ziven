import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_control_center/main.dart';
import 'package:zime_control_center/core/console_settings.dart';
import 'package:zime_control_center/core/windows_mesh.dart';

void main() {
  final dir = Platform.environment['ZIME_USER_DIR'];
  testWidgets(
    'Windows node settings manage an approved phone',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1050);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      WindowsMesh read() => WindowsMesh(dir!, 'win-test', () => 'Windows');
      read().issue('test-phone', '安卓测试机', 'android');
      await tester.pumpWidget(
        ZimeControlCenterApp(
          autoStartLocalSend: false,
          initialSettings: ConsoleSettings(
            syncDeviceId: 'win-test',
            syncDeviceName: 'Windows',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('跨端同步').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('node-role-follower')), findsNothing);
      final menu = find.byTooltip('管理 安卓测试机').first;
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('移交主节点'), findsOneWidget);
      expect(find.text('移出 Mesh'), findsOneWidget);
      await tester.tap(find.text('暂停同步'));
      await tester.pumpAndSettle();
      expect(read().paused, contains('test-phone'));
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('恢复同步'));
      await tester.pumpAndSettle();
      expect(read().paused, isEmpty);
    },
    skip:
        !Platform.isWindows ||
        dir == null ||
        !dir.endsWith('zime-isolated-node-test'),
  );
}
