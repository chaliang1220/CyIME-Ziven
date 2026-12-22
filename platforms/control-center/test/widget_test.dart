import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/main.dart';

void main() {
  testWidgets('ZIME Control Center renders Rheinmetall navigation shell', (WidgetTester tester) async {
    await tester.pumpWidget(const ZimeControlCenterApp());
    expect(find.text('ZIME HUB'), findsOneWidget);
    expect(find.text('输入统计'), findsOneWidget);
  });
}
