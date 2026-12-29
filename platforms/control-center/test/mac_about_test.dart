import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_control_center/widgets/mac_about.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

void main() {
  test('Latest release notes match the desktop app version on macOS and Windows', () {
    final plist = File('../macos/Resources/Info.plist').readAsStringSync();
    final version = RegExp(
      r'<key>CFBundleShortVersionString</key>\s*<string>([^<]+)</string>',
    ).firstMatch(plist)!.group(1);
    expect(
      macReleases.first.version,
      version,
      reason: '升级版本时请同步更新 mac_about.dart 中 macReleases 的首条记录',
    );
    expect(
      winReleases.first.version,
      version,
      reason: '升级版本时请同步更新 mac_about.dart 中 winReleases 的首条记录',
    );
    expect(macReleases.first.notes, isNotEmpty);
    expect(winReleases.first.notes, isNotEmpty);
  });

  testWidgets(
    'Desktop history renders platform release log and marks one current release',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildRheinmetallTheme(Brightness.light),
          home: const Scaffold(body: MacAbout()),
        ),
      );
      expect(find.text('当前版本'), findsOneWidget);
      if (Platform.isWindows) {
        expect(find.text('Windows 版更新记录'), findsOneWidget);
        expect(winReleases.last.version, '1.20.0');
        expect(find.text('本地模型与跨端控制中心'), findsOneWidget);
      } else {
        expect(find.text('Mac 版更新记录'), findsOneWidget);
        expect(macReleases.last.version, '1.17.0');
        expect(find.text('Mac 版首次发布'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
