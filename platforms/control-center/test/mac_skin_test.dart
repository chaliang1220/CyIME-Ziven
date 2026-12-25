import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zime_control_center/core/mac_skin.dart';
import 'package:zime_control_center/widgets/mac_skin_picker.dart';
import 'package:zime_control_center/widgets/skin_controls.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

void main() {
  final source = File('assets/skins/ember.json').readAsStringSync();
  late Directory temp;
  late SkinLibrary library;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('zime-skins');
    library = SkinLibrary(temp.path);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('Skin publishes a complete snapshot and restores default', () {
    final skin = MacSkin.parse(source);
    final theme = skin.theme();
    expect(theme.colorScheme.primary, const Color(0xffedc583));
    expect(theme.extension<RheinmetallTokens>()!.gothic, isTrue);
    library.apply(skin);
    expect(library.restore()?.id, skin.id);
    library.apply(
      MacSkin.parse(source.replaceFirst('zime.ember', 'sample.test')),
    );
    expect(library.restore()?.id, 'sample.test');
    library.apply(null);
    expect(library.restore(), isNull);
    library.active.writeAsStringSync('{');
    expect(library.restore(), isNull);
  });
  test('V1, V2 packages and persistence', () {
    final old = jsonDecode(source) as Map<String, dynamic>;
    old.remove('shell');
    old['version'] = 2;
    expect(MacSkin.parse(jsonEncode(old)).floating, isTrue);
    old['version'] = 1;
    old.remove('candidate');
    expect(MacSkin.parse(jsonEncode(old)).floating, isFalse);
    final dir = Directory('${temp.path}/sample.zimeskin')..createSync();
    File('${dir.path}/skin.json').writeAsStringSync(source);
    final png = File('${dir.path}/selection.png')
      ..writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
    final pack = library.readPackage(dir);
    expect(pack.floating, isTrue);
    library.apply(pack.withFloating(false));
    dir.deleteSync(recursive: true);
    expect(library.restore()?.floating, isFalse);
    expect(library.restore()?.image('selection'), pack.image('selection'));
    dir.createSync();
    File('${dir.path}/skin.json').writeAsStringSync(source);
    png.writeAsStringSync('bad');
    expect(() => library.readPackage(dir), throwsFormatException);
    expect(
      () => MacSkin.parse(source.replaceFirst('97', '150')),
      throwsFormatException,
    );
  });
  test('V3 shapes, custom vertices and cap images', () {
    final skin = MacSkin.parse(source);
    expect(skin.form, 'inferno');
    library.apply(skin.withForm('rounded'));
    expect(library.restore()?.form, 'rounded');
    final json = jsonDecode(source);
    final shell = json['shell'];
    shell['form'] = 'polygon';
    expect(() => MacSkin.parse(jsonEncode(json)), throwsFormatException);
    shell['points'] = [
      [0, 0],
      [100, 0],
      [50, 100],
    ];
    expect(MacSkin.parse(jsonEncode(json)).form, 'polygon');
    shell['points'][0][0] = -1;
    expect(() => MacSkin.parse(jsonEncode(json)), throwsFormatException);
    final folder = Directory('${temp.path}/horn.zimeskin')..createSync();
    File('${folder.path}/skin.json').writeAsStringSync(source);
    for (final slot in MacSkin.shellSlots) {
      File('${folder.path}/$slot.png').writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
    }
    library.apply(library.readPackage(folder));
    for (final slot in MacSkin.shellSlots) {
      expect(library.restore()?.image(slot), isNotNull);
    }
  });
  test('Wildblocks includes the pixel ornaments on both surfaces', () {
    final pack = MacSkin.parse(
      File('assets/skins/wildblocks.json').readAsStringSync(),
    );
    library.apply(pack);
    final skin = library.restore()!;
    expect(skin.theme().extension<RheinmetallTokens>()!.pixel, isTrue);
    expect(skin.form, 'polygon');
    expect(skin.orientation, isNull);
    for (final key in [
      'frame',
      'selection',
      'previous',
      'next',
      'left',
      'right',
    ]) {
      expect(skin.image(key), isNotEmpty);
    }
    final locked = jsonDecode(source) as Map<String, dynamic>;
    locked['candidate']['orientation'] = 'vertical';
    expect(MacSkin.parse(jsonEncode(locked)).orientation, 'vertical');
  });
  test('Voice colors are optional and validated', () {
    final json = jsonDecode(source);
    json['voice'] = {'error': 'EE7788', 'accent': 'ABCD01'};
    library.apply(MacSkin.parse(jsonEncode(json)));
    expect(
      jsonDecode(library.active.readAsStringSync())['voice'],
      json['voice'],
    );
    json['voice']['accent'] = 'invalid';
    expect(() => MacSkin.parse(jsonEncode(json)), throwsFormatException);
  });
  test('Reject malformed and incompatible packs', () {
    for (final bad in [
      '{',
      source.replaceFirst('EDC583', 'ggffff'),
      source.replaceFirst('": 3,', '": 4,'),
      source.replaceFirst('": 9,', '": 11,'),
      source.replaceFirst('gothic', 'other'),
      source.replaceFirst('zime.ember', '../a'),
    ]) {
      expect(() => MacSkin.parse(bad), throwsFormatException);
    }
  });
  testWidgets('Picker isolates broken packs and activates a local skin', (
    tester,
  ) async {
    library.folder.createSync();
    File('${library.folder.path}/broken.json').writeAsStringSync('{}');
    File('${library.folder.path}/sample.json').writeAsStringSync(
      source.replaceFirst('zime.ember', 'sample').replaceFirst('烬火圣殿', '新皮肤'),
    );
    MacSkin? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => MacSkinPicker(
                  library: library,
                  active: null,
                  onApply: (s) => selected = s,
                  cycle: () {},
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('烬火圣殿'), findsOneWidget);
    expect(find.textContaining('方块旷野'), findsOneWidget);
    expect(find.textContaining('broken.json'), findsOneWidget);
    final toggles = find.byType(SkinToggle);
    expect(tester.widget<SkinToggle>(toggles.at(0)).skin.gothic, isTrue);
    expect(tester.widget<SkinToggle>(toggles.at(1)).skin.pixel, isTrue);
    await tester.tap(toggles.first);
    await tester.pumpAndSettle();
    expect(tester.widget<SkinToggle>(toggles.first).value, isFalse);
    await tester.tap(find.text('圆角').first);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SkinChoice>(find.widgetWithText(SkinChoice, '圆角').first)
          .selected,
      isTrue,
    );
    expect(
      tester.widget<SkinChoice>(find.widgetWithText(SkinChoice, '方块')).selected,
      isTrue,
    );
    expect(selected, isNull);
    expect(library.restore(), isNull);
    await tester.ensureVisible(find.textContaining('新皮肤'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('新皮肤'));
    await tester.pumpAndSettle();
    expect(selected?.id, 'sample');
    expect(library.restore()?.id, 'sample');
  });
}
