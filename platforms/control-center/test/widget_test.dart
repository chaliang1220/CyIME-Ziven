import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/main.dart';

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
}
