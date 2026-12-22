import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/typing_extras.dart';

void main() {
  test('fuzzy pinyin ids are normalized to canonical order and known ids', () {
    expect(
      decodeFuzzyPinyinGroupIds([
        'in_ing',
        'unknown',
        'z_zh',
        'z_zh',
      ]),
      ['z_zh', 'in_ing'],
    );
    expect(encodeFuzzyPinyinGroupIds(['uan_uang', 'n_l']), [
      'n_l',
      'uan_uang',
    ]);
  });

  test('fuzzy pinyin ids decode from plist arrays and legacy strings', () {
    expect(decodeFuzzyPinyinGroupIds(null), isEmpty);
    expect(decodeFuzzyPinyinGroupIds(''), isEmpty);
    expect(decodeFuzzyPinyinGroupIds('["s_sh","c_ch"]'), ['c_ch', 's_sh']);
    expect(decodeFuzzyPinyinGroupIds('s_sh,c_ch'), ['c_ch', 's_sh']);
  });

  test('typing extras keys match native preference domain keys', () {
    expect(cnEnAutoSpaceKey, 'zime.typing.cnEnAutoSpace');
    expect(datetimeCandidatesKey, 'zime.typing.datetimeCandidates');
    expect(calculatorKey, 'zime.typing.calculator');
    expect(pairedSymbolsKey, 'zime.typing.pairedSymbols');
    expect(fuzzyPinyinKey, 'zime.typing.fuzzyPinyin');
    expect(fuzzyDoublePinyinKey, 'zime.typing.fuzzyDoublePinyin');
    expect(fuzzyPinyinGroups.length, 11);
  });
}
