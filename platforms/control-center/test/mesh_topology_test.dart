import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

void main() {
  testWidgets('Member menu targets the correct device and confirms removal', (
    tester,
  ) async {
    final actions = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 260,
            child: MeshTopology(
              nodes: const [
                (name: 'Phone', mobile: true, link: MeshLink.direct),
              ],
              actionFor: (_) => MeshMemberMenu(
                id: 'a',
                name: 'Phone',
                paused: false,
                command: (action, id) async {
                  actions.add('$action/$id');
                },
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> select(String label) async {
      await tester.tap(find.byTooltip('管理 Phone'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await select('暂停同步');
    expect(actions, ['pause/a']);
    await select('移出 Mesh');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(actions, ['pause/a']);
    await select('移出 Mesh');
    await tester.tap(find.widgetWithText(FilledButton, '移出 Mesh'));
    await tester.pumpAndSettle();
    expect(actions, ['pause/a', 'kick/a']);
  });

  testWidgets('A blocked follower cannot override the hub pause', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MeshSelfActions(
            paused: true,
            muted: true,
            command: (_, _) async {
              fail('blocked');
            },
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '恢复分享'))
          .onPressed,
      isNull,
    );
    expect(find.text('退出 Mesh'), findsOneWidget);
  });

  for (final reduced in [false, true]) {
    testWidgets('Mesh on narrow screen, reduced motion $reduced', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(
                disableAnimations: reduced,
                textScaler: TextScaler.linear(1.6),
              ),
              child: SizedBox(
                width: 260,
                child: MeshTopology(
                  mobile: true,
                  nodes: [
                    for (final link in MeshLink.values)
                      (
                        name: '超长设备名 ZIME Windows Desktop',
                        mobile: false,
                        link: link,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));
      for (final link in MeshLink.values) {
        expect(find.text(link.label), findsOneWidget);
      }
      expect(tester.hasRunningAnimations, !reduced);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
