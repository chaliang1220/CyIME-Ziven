import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_control_center/widgets/mac_models.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

void main() {
  testWidgets(
    'system results do not imply on-device use, refresh reads new evidence',
    (tester) async {
      const channel = MethodChannel('com.ziven.zime/desktop_shell');
      final messenger = tester.binding.defaultBinaryMessenger;
      var confirmed = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'modelInventory');
        return {
          'locale': 'zh-CN',
          'supported': confirmed,
          'preferLocal': true,
          'system': 1790000000000,
          if (confirmed) 'speech': 1790000000000,
          'tables': [
            {'id': 'rime_ice', 'bytes': 1048576},
          ],
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildRheinmetallTheme(Brightness.dark),
          home: const Scaffold(body: MacModels()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('可能联网'), findsOneWidget);
      expect(find.text('处理位置未确认'), findsOneWidget);
      expect(find.text('已编译 · 1.0 MB'), findsOneWidget);
      expect(find.textContaining('最近使用'), findsOneWidget);
      confirmed = true;
      await tester.tap(find.byTooltip('刷新'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已请求本机处理'), findsOneWidget);
      expect(find.textContaining('最近使用'), findsNWidgets(2));
    },
  );
}
