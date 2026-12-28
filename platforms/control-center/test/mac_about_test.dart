import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_control_center/widgets/mac_about.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

void main() {
  testWidgets(
    'Mac history starts with the native launch and marks one current release',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildRheinmetallTheme(Brightness.light),
          home: const Scaffold(body: MacAbout()),
        ),
      );
      expect(find.text('当前版本'), findsOneWidget);
      expect(find.text('Mac 版更新记录'), findsOneWidget);
      expect(macReleases.last.version, '1.17.0');
      expect(find.text('Mac 版首次发布'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
