import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/localsend_client.dart';
import 'package:zime_control_center/widgets/peer_radar.dart';

void main() {
  testWidgets('radar reflects discovery, rescan and stopped service', (
    tester,
  ) async {
    const phone = DiscoveredLocalSendPeer(
      fingerprint: 'a',
      alias: '小米手机',
      ip: '192.168.1.7',
      port: 53317,
      protocol: 'http',
      deviceModel: 'Phone',
      deviceType: 'mobile',
    );
    Future<void> show(
      List<DiscoveredLocalSendPeer> peers, {
      bool running = true,
      int scan = 0,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: PeerRadar(peers: peers, running: running, scan: scan),
          ),
        ),
      ),
    );
    await show([]);
    expect(find.text('暂未发现附近设备'), findsOneWidget);
    await show([phone]);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('小米手机'), findsOneWidget);
    expect(find.text('发现 1 台附近设备'), findsOneWidget);
    await show([], scan: 1);
    expect(find.text('小米手机'), findsNothing);
    await tester.pumpAndSettle();
    await show([phone], running: false);
    expect(find.text('发现服务未启动'), findsOneWidget);
    expect(find.text('小米手机'), findsNothing);
  });
}
