import 'dart:convert';

const cnEnAutoSpaceKey = 'zime.typing.cnEnAutoSpace';
const datetimeCandidatesKey = 'zime.typing.datetimeCandidates';
const calculatorKey = 'zime.typing.calculator';
const pairedSymbolsKey = 'zime.typing.pairedSymbols';
const fuzzyPinyinKey = 'zime.typing.fuzzyPinyin';
const fuzzyDoublePinyinKey = 'zime.typing.fuzzyDoublePinyin';

class FuzzyPinyinGroup {
  final String id;
  final String title;
  final String example;

  const FuzzyPinyinGroup({
    required this.id,
    required this.title,
    required this.example,
  });
}

const fuzzyPinyinGroups = <FuzzyPinyinGroup>[
  FuzzyPinyinGroup(
    id: 'z_zh',
    title: 'z 和 zh',
    example: 'zi 也出“知”，zhi 也出“字”',
  ),
  FuzzyPinyinGroup(
    id: 'c_ch',
    title: 'c 和 ch',
    example: 'ci 也出“吃”，chi 也出“次”',
  ),
  FuzzyPinyinGroup(
    id: 's_sh',
    title: 's 和 sh',
    example: 'si 也出“是”，shi 也出“四”',
  ),
  FuzzyPinyinGroup(
    id: 'n_l',
    title: 'n 和 l',
    example: 'nan 也出“蓝”，lan 也出“南”',
  ),
  FuzzyPinyinGroup(
    id: 'f_h',
    title: 'f 和 h',
    example: 'fu 也出“湖”，hu 也出“福”',
  ),
  FuzzyPinyinGroup(
    id: 'r_l',
    title: 'r 和 l',
    example: 'ruo 也出“落”，luo 也出“弱”',
  ),
  FuzzyPinyinGroup(
    id: 'an_ang',
    title: 'an 和 ang',
    example: 'fan 也出“方”，fang 也出“饭”',
  ),
  FuzzyPinyinGroup(
    id: 'en_eng',
    title: 'en 和 eng',
    example: 'chen 也出“成”，cheng 也出“陈”',
  ),
  FuzzyPinyinGroup(
    id: 'in_ing',
    title: 'in 和 ing',
    example: 'xin 也出“星”，xing 也出“新”',
  ),
  FuzzyPinyinGroup(
    id: 'ian_iang',
    title: 'ian 和 iang',
    example: 'xian 也出“想”，xiang 也出“先”',
  ),
  FuzzyPinyinGroup(
    id: 'uan_uang',
    title: 'uan 和 uang',
    example: 'zhuan 也出“装”，zhuang 也出“专”',
  ),
];

List<String> encodeFuzzyPinyinGroupIds(Iterable<String> ids) {
  final selected = ids.toSet();
  return [
    for (final group in fuzzyPinyinGroups)
      if (selected.contains(group.id)) group.id,
  ];
}

List<String> decodeFuzzyPinyinGroupIds(Object? raw) {
  Object? value = raw;
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return const [];
    try {
      value = jsonDecode(trimmed);
    } catch (_) {
      value = trimmed.split(',');
    }
  }
  if (value is! List) return const [];
  return encodeFuzzyPinyinGroupIds(value.whereType<String>());
}
