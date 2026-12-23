import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

bool isDictionaryHan(int cp) =>
    (cp >= 0x4E00 && cp <= 0x9FFF) ||
    (cp >= 0x3400 && cp <= 0x4DBF) ||
    (cp >= 0xF900 && cp <= 0xFAFF) ||
    (cp >= 0x20000 && cp <= 0x323AF);

bool isDictionaryHanWord(String text, {int min = 2, int max = 32}) {
  final runes = text.runes.toList();
  if (runes.length < min || runes.length > max) return false;
  return runes.every(isDictionaryHan);
}

const _syllableListText =
    'a ai an ang ao ba bai ban bang bao bei ben beng bi bian biang biao bie bin bing bo bu ca cai can '
    'cang cao ce cei cen ceng cha chai chan chang chao che chen cheng chi chong chou chu chua chuai chuan chuang chui '
    'chun chuo ci cong cou cu cuan cui cun cuo da dai dan dang dao de dei den deng di dia dian diao die ding diu '
    'dong dou du duan dui dun duo e ei en eng er fa fan fang fei fen feng fiao fo fou fu ga gai gan gang gao ge gei '
    'gen geng gong gou gu gua guai guan guang gui gun guo ha hai han hang hao he hei hen heng hong hou hu hua huai '
    'huan huang hui hun huo ji jia jian jiang jiao jie jin jing jiong jiu ju juan jue jun ka kai kan kang kao ke kei '
    'ken keng kong kou ku kua kuai kuan kuang kui kun kuo la lai lan lang lao le lei leng li lia lian liang liao lie '
    'lin ling liu lo long lou lu luan lun luo lv lve ma mai man mang mao me mei men meng mi mian miao mie min ming '
    'miu mo mou mu na nai nan nang nao ne nei nen neng ni nian niang niao nie nin ning niu nong nou nu nuan nun nuo '
    'nv nve o ou pa pai pan pang pao pei pen peng pi pian piao pie pin ping po pou pu qi qia qian qiang qiao qie qin '
    'qing qiong qiu qu quan que qun ran rang rao re ren reng ri rong rou ru rua ruan rui run ruo sa sai san sang sao '
    'se sen seng sha shai shan shang shao she shei shen sheng shi shou shu shua shuai shuan shuang shui shun shuo si '
    'song sou su suan sui sun suo ta tai tan tang tao te tei teng ti tian tiao tie ting tong tou tu tuan tui tun tuo '
    'wa wai wan wang wei wen weng wo wu xi xia xian xiang xiao xie xin xing xiong xiu xu xuan xue xun ya yan yang '
    'yao ye yi yin ying yo yong you yu yuan yue yun za zai zan zang zao ze zei zen zeng zha zhai zhan zhang zhao '
    'zhe zhei zhen zheng zhi zhong zhou zhu zhua zhuai zhuan zhuang zhui zhun zhuo zi zong zou zu zuan zui zun zuo'
;
final _syllableList = _syllableListText.split(' ');
final _syllables = _syllableList.toSet();

String? syllablesFor(String pinyin, int count) {
  final given = pinyin
      .toLowerCase()
      .replaceAll('ü', 'v')
      .replaceAll('u:', 'v')
      .split(RegExp(r"[\s']+"))
      .where((s) => s.isNotEmpty)
      .map((s) => (s == 'lue' || s == 'nue') ? '${s[0]}ve' : s)
      .toList();
  if (given.length == count && given.every(_syllables.contains)) {
    return given.join(' ');
  }
  final run = given.join();
  final split = List.generate(
    count + 1,
    (_) => List<List<String>?>.filled(run.length + 1, null),
  );
  split[0][0] = const [];
  for (var n = 0; n < count; n++) {
    for (var start = 0; start < run.length; start++) {
      final head = split[n][start];
      if (head == null) continue;
      for (var end = start + 1; end <= run.length && end <= start + 6; end++) {
        final syllable = run.substring(start, end);
        if (_syllables.contains(syllable) && split[n + 1][end] == null) {
          split[n + 1][end] = [...head, syllable];
        }
      }
    }
  }
  return split[count][run.length]?.join(' ');
}

class DictEntry {
  final String word;
  final String code;
  final int weight;
  const DictEntry(this.word, this.code, this.weight);
}

class ParsedDictionary {
  final String name;
  final List<DictEntry> entries;
  final int skipped;
  final List<String> english;
  final List<String> strokeWords;
  final int annotated;
  final int known;
  const ParsedDictionary({
    required this.name,
    required this.entries,
    required this.skipped,
    this.english = const [],
    this.strokeWords = const [],
    this.annotated = 0,
    this.known = 0,
  });
}

String decodeTextBytes(List<int> bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes.sublist(2), little: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes.sublist(2), little: false);
  }
  final start = bytes.length >= 3 &&
          bytes[0] == 0xEF &&
          bytes[1] == 0xBB &&
          bytes[2] == 0xBF
      ? 3
      : 0;
  try {
    return utf8.decode(bytes.sublist(start));
  } catch (_) {
    final tmpIn = File(
      '${Directory.systemTemp.path}/zime_import_${pid}_${DateTime.now().microsecondsSinceEpoch}.txt',
    );
    try {
      tmpIn.writeAsBytesSync(bytes.sublist(start));
      final res = Process.runSync('/usr/bin/iconv', [
        '-f',
        'GB18030',
        '-t',
        'UTF-8',
        tmpIn.path,
      ], stdoutEncoding: null);
      if (res.exitCode == 0) {
        return utf8.decode(res.stdout as List<int>, allowMalformed: true);
      }
    } catch (_) {
      // fallthrough
    } finally {
      try {
        tmpIn.deleteSync();
      } catch (_) {}
    }
    return utf8.decode(bytes.sublist(start), allowMalformed: true);
  }
}

String _utf16(List<int> bytes, {required bool little}) {
  final units = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    units.add(little
        ? bytes[i] | (bytes[i + 1] << 8)
        : (bytes[i] << 8) | bytes[i + 1]);
  }
  return String.fromCharCodes(units);
}

String _cleanSpaces(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

const _notPinyin = r'[a-z]{2,3}[_-][A-Za-z]{2,4}|[a-z]=.*|[+-]?[0-9]+(?:\.[0-9]+)?[eE][+-]?[0-9]+';
final _notPinyinRe = RegExp('^($_notPinyin)\$');
final _lettersRe = RegExp(r"^[a-zv' ]+$");
final _latinWordRe = RegExp(r"^[A-Za-z0-9][A-Za-z0-9 '._&+-]{0,62}$");
final _strokeRe = RegExp(r"^[hspnz']+$");

String toneless(String pinyin) {
  final buf = StringBuffer();
  const map = {
    'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
    'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e',
    'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
    'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
    'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
    'ǖ': 'v', 'ǘ': 'v', 'ǚ': 'v', 'ǜ': 'v', 'ü': 'v',
    'ń': 'n', 'ň': 'n', 'ǹ': 'n', 'ḿ': 'm',
    'Ā': 'a', 'Á': 'a', 'Ǎ': 'a', 'À': 'a',
    'Ō': 'o', 'Ó': 'o', 'Ǒ': 'o', 'Ò': 'o',
    'Ū': 'u', 'Ú': 'u', 'Ǔ': 'u', 'Ù': 'u',
    'Ē': 'e', 'É': 'e', 'Ě': 'e', 'È': 'e',
    'Ī': 'i', 'Í': 'i', 'Ǐ': 'i', 'Ì': 'i',
  };
  for (final r in pinyin.runes) {
    final ch = String.fromCharCode(r);
    buf.write(map[ch] ?? ch);
  }
  return buf.toString().replaceAll('u:', 'v');
}

DictEntry? parseDictLine(String line, {int weight = 100, int minChars = 2}) {
  final fields = line
      .split(RegExp(r'[\t ,，()|]'))
      .map((f) => f.trim())
      .where((f) => f.isNotEmpty && !_notPinyinRe.hasMatch(f))
      .toList();
  String? text;
  for (final f in fields) {
    if (isDictionaryHanWord(f, min: minChars, max: 32)) {
      text = f;
      break;
    }
  }
  if (text == null) return null;
  final pyRaw = fields
      .where((f) => f != text && RegExp(r'[A-Za-zāáǎàēéěèīíǐìōóǒòūúǔùüǖǘǚǜńňǹḿ]').hasMatch(f))
      .join(' ');
  final pinyin = toneless(pyRaw.toLowerCase()).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (pinyin.isEmpty || !_lettersRe.hasMatch(pinyin)) return null;
  final code = syllablesFor(pinyin, text.runes.length);
  if (code == null) return null;
  return DictEntry(text, code, weight);
}

({String? name, List<String> lines, int bodyStart}) _prepareLines(
  String text,
) {
  final lines = const LineSplitter().convert(text.replaceAll('\r\n', '\n'));
  var bodyStart = 0;
  var name = '';
  for (var i = 0; i < lines.length; i++) {
    final l = lines[i].trim();
    if (l == '...') {
      bodyStart = i + 1;
      break;
    }
    if (l.startsWith('name:')) {
      name = l.substring(5).trim().replaceAll(RegExp(r'''^["']|["']$'''), '');
    }
  }
  return (name: name, lines: lines, bodyStart: bodyStart);
}

class _RimeColumns {
  final int text, code, weight;
  const _RimeColumns(this.text, this.code, this.weight);
}

_RimeColumns _rimeColumns(List<String> header) {
  List<String>? names;
  for (var i = 0; i < header.length; i++) {
    final line = header[i].split('#').first.trimRight();
    if (!line.startsWith('columns:')) continue;
    final inline = line.substring(8).trim();
    if (inline.startsWith('[')) {
      names = inline
          .replaceAll(RegExp(r'^\[|\]$'), '')
          .split(',')
          .map((s) => s.trim().replaceAll(RegExp(r'''^["']|["']$'''), ''))
          .toList();
    } else {
      names = [];
      for (var j = i + 1; j < header.length; j++) {
        final l = header[j].split('#').first.trim();
        if (l.isEmpty) continue;
        if (!l.startsWith('-')) break;
        names.add(l.substring(1).trim().replaceAll(RegExp(r'''^["']|["']$'''), ''));
      }
    }
    break;
  }
  final list = names;
  if (list == null || !list.contains('text')) {
    return const _RimeColumns(0, 1, 2);
  }
  return _RimeColumns(
    list.indexOf('text'),
    list.indexOf('code'),
    list.indexOf('weight'),
  );
}

ParsedDictionary parseTextDictionary(
  List<int> bytes, {
  String fallbackName = '',
  bool allowStroke = false,
}) {
  if (bytes.length > 128 * 1024 * 1024) {
    throw const FormatException('词库超过 128 MB，请拆分后导入');
  }
  final text = decodeTextBytes(bytes);
  final prepared = _prepareLines(text);
  final lines = prepared.lines;
  final hasRimeHeader = prepared.bodyStart > 0;
  final columns = hasRimeHeader
      ? _rimeColumns(lines.sublist(0, prepared.bodyStart))
      : const _RimeColumns(0, 1, 2);
  final entries = <DictEntry>[];
  final english = <String>[];
  final strokes = <String>[];
  final seen = <String>{};
  final seenEnglish = <String>{};
  final seenStroke = <String>{};
  var skipped = 0;
  final start = hasRimeHeader ? prepared.bodyStart : 0;
  for (var i = start; i < lines.length; i++) {
    final raw = lines[i];
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    // English word without Chinese
    final noHan = !trimmed.runes.any(isDictionaryHan);
    if (noHan && !trimmed.runes.any((r) => r > 0x7F)) {
      final w = trimmed.split('\t').first.trim().replaceAll(RegExp(r' +'), ' ');
      final letters = w.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      if (_latinWordRe.hasMatch(w) &&
          RegExp(r'[A-Za-z]').hasMatch(w) &&
          letters.length >= 2) {
        if (seenEnglish.add(w)) english.add(w);
      }
      continue;
    }
    String line = trimmed;
    var weight = 100;
    var minChars = 2;
    if (hasRimeHeader) {
      final fields = raw.split('\t');
      if (fields.length <= columns.text) continue;
      final w = fields[columns.text].trim();
      if (w.isEmpty) continue;
      final code = columns.code >= 0 && columns.code < fields.length
          ? fields[columns.code].trim()
          : '';
      line = code.isEmpty ? w : '$w\t$code';
      if (columns.weight >= 0 && columns.weight < fields.length) {
        final rawW = fields[columns.weight].trim();
        final m = RegExp(r'^\d{1,18}(?:\.\d+)?$').firstMatch(rawW);
        if (m != null) {
          final d = double.tryParse(rawW);
          weight = d == null ? 100 : d.round();
          if (weight <= 0) weight = 100;
        }
      }
      final explicitSingle = columns.code >= 0 && isDictionaryHanWord(line.split('\t').first, min: 1, max: 1);
      if (explicitSingle) minChars = 1;
    }
    final entry = parseDictLine(line, weight: weight, minChars: minChars);
    if (entry != null) {
      final key = '${entry.word}\t${entry.code}';
      if (seen.add(key)) entries.add(entry);
      if (entries.length > 2000000) {
        throw const FormatException('词库超过 200 万条词语，请拆分后导入');
      }
      continue;
    }
    if (allowStroke) {
      final sf = trimmed
          .split(RegExp(r'[\t ,，]'))
          .where((s) => s.isNotEmpty)
          .toList();
      String? sw;
      for (final f in sf) {
        if (isDictionaryHanWord(f, min: 2, max: 32)) {
          sw = f;
          break;
        }
      }
      if (sw != null) {
        final codes =
            sf.where((f) => f != sw && f.runes.any(_isLetter)).toList();
        if (codes.isNotEmpty &&
            codes.every((c) => _strokeRe.hasMatch(c.toLowerCase()))) {
          if (seenStroke.add(sw)) strokes.add(sw);
          continue;
        }
      }
    }
    skipped++;
  }
  return ParsedDictionary(
    name: fallbackName.isNotEmpty ? fallbackName : (prepared.name ?? ''),
    entries: entries,
    skipped: skipped,
    english: english,
    strokeWords: strokes,
  );
}

bool _isLetter(int r) =>
    (r >= 65 && r <= 90) || (r >= 97 && r <= 122);

ParsedDictionary parseZimeJsonDictionary(List<int> bytes) {
  if (bytes.length > 16 * 1024 * 1024) {
    throw const FormatException('SCEL 和 JSON 词库最大 16 MB');
  }
  final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  if (map['format'] != 'zime.dictionary.v1' ||
      map['language'] != 'zh' ||
      map['scheme'] != 'pinyin') {
    throw const FormatException('不是 ZIME 词库格式');
  }
  final name = (map['name'] ?? '').toString().trim();
  if (name.isEmpty || name.length > 100) {
    throw const FormatException('词库名称无效');
  }
  final rawEntries = map['entries'];
  if (rawEntries is! List || rawEntries.isEmpty || rawEntries.length > 250000) {
    throw const FormatException('词库条目数无效');
  }
  final out = <DictEntry>[];
  final seen = <String>{};
  var skipped = 0;
  for (final raw in rawEntries) {
    if (raw is! Map) {
      skipped++;
      continue;
    }
    final word = (raw['word'] ?? '').toString().trim();
    final code = _cleanSpaces((raw['code'] ?? '').toString());
    if (!isDictionaryHanWord(word) ||
        !RegExp(r'^[a-z]{1,8}( [a-z]{1,8})*$').hasMatch(code) ||
        code.split(' ').length != word.runes.length) {
      skipped++;
      continue;
    }
    final w = raw['weight'];
    final weight = w is num && w > 0 ? w.toInt() : 100;
    if (seen.add('$word\t$code')) out.add(DictEntry(word, code, weight));
  }
  if (out.isEmpty) throw const FormatException('词库没有有效词条');
  return ParsedDictionary(
    name: name,
    entries: out,
    skipped: skipped,
  );
}

String? _decodeUtf16LeStrict(List<int> bytes, int start, int length) {
  if (length % 2 != 0 || start < 0 || start + length > bytes.length) {
    throw const FormatException('词库数据不完整');
  }
  final units = <int>[];
  for (var i = start; i < start + length; i += 2) {
    units.add(bytes[i] | (bytes[i + 1] << 8));
  }
  for (var i = 0; i < units.length; i++) {
    final u = units[i];
    if (u >= 0xD800 && u <= 0xDBFF) {
      if (i + 1 >= units.length) return null;
      final lo = units[i + 1];
      if (lo < 0xDC00 || lo > 0xDFFF) return null;
      i++;
    } else if (u >= 0xDC00 && u <= 0xDFFF) {
      return null;
    }
  }
  return String.fromCharCodes(units);
}

ParsedDictionary parseScelDictionary(List<int> bytes) {
  const pinyinTable = 0x1540;
  const maxBytes = 16 * 1024 * 1024;
  const maxEntries = 250000;
  final isScel = bytes.length >= pinyinTable + 4 &&
      bytes.length <= maxBytes &&
      bytes[0] == 0x40 &&
      bytes[1] == 0x15 &&
      bytes[2] == 0 &&
      bytes[3] == 0 &&
      bytes[6] == 0x53 &&
      bytes[7] == 1;
  if (!isScel) {
    throw const FormatException('文件不是支持的搜狗 SCEL 词库，可能是下载失败或网页内容');
  }
  int u16(int at) {
    if (at < 0 || at + 2 > bytes.length) {
      throw const FormatException('词库数据不完整');
    }
    return bytes[at] | (bytes[at + 1] << 8);
  }

  int u32(int at) => u16(at) | (u16(at + 2) << 16);

  var nameEnd = 0x338;
  for (var at = 0x130; at < 0x338; at += 2) {
    if (u16(at) == 0) {
      nameEnd = at;
      break;
    }
  }
  final name = (_decodeUtf16LeStrict(bytes, 0x130, nameEnd - 0x130) ?? '')
      .trim();
  final shortName = name.runes.take(100);
  final boundedName = String.fromCharCodes(shortName);

  final listed = u32(pinyinTable);
  if (listed > 1000) throw const FormatException('词库拼音表损坏');
  final syllables = <int, String?>{};
  var at = pinyinTable + 4;
  for (var i = 0; i < listed; i++) {
    final index = u16(at);
    final length = u16(at + 2);
    if (length < 2 || length > 32 || syllables.containsKey(index)) {
      throw const FormatException('词库拼音表损坏');
    }
    final raw = _decodeUtf16LeStrict(bytes, at + 4, length);
    var syllable = raw?.toLowerCase().replaceAll('ü', 'v');
    if (syllable == 'lue') {
      syllable = 'lve';
    } else if (syllable == 'nue') {
      syllable = 'nve';
    }
    if (syllable == null || !RegExp(r'^[a-z]{1,8}$').hasMatch(syllable)) {
      syllables[index] = null;
    } else {
      syllables[index] = syllable;
    }
    at += 4 + length;
  }
  if (syllables.isEmpty) {
    final fallback = [
      ..._syllableList,
      for (var c = 0x61; c <= 0x7A; c++) String.fromCharCode(c),
    ];
    for (var i = 0; i < fallback.length; i++) {
      syllables[i] = fallback[i];
    }
  }
  String? codeAt(int start, int codeBytes) {
    final parts = <String>[];
    for (var off = 0; off < codeBytes; off += 2) {
      final s = syllables[u16(start + off)];
      if (s == null) return null;
      parts.add(s);
    }
    return parts.join(' ');
  }

  final entries = <String, DictEntry>{};
  var total = 0;
  var skipped = 0;
  void add(String? word, String? code, {bool needsHan = false}) {
    total++;
    if (total > maxEntries) {
      throw const FormatException('词库超过 25 万条，请拆分后导入');
    }
    final bad = word == null ||
        code == null ||
        word.trim().isEmpty ||
        word.length > 128 ||
        word.startsWith('#') ||
        word.runes.any((r) => r < 0x20 || r == 0x7F) ||
        word.contains('\uFFFD') ||
        (needsHan && !word.runes.any(isDictionaryHan));
    if (bad) {
      skipped++;
      return;
    }
    entries.putIfAbsent('$word\t$code', () => DictEntry(word, code, 100));
  }

  final phraseCount = u32(0x5C);
  final phraseStart = u32(0x60);
  final phraseEnd = phraseStart + u32(0x64);
  final hasPhrases =
      phraseCount > 0 && phraseStart >= at && phraseEnd <= bytes.length;
  final deletedStart = u32(0x78);
  final wordEndCandidates = <int>[];
  if (hasPhrases) wordEndCandidates.add(phraseStart);
  if (u32(0x74) > 0 && deletedStart >= at && deletedStart <= bytes.length) {
    wordEndCandidates.add(deletedStart);
  }
  final wordEnd = wordEndCandidates.isEmpty
      ? bytes.length
      : wordEndCandidates.reduce((a, b) => a < b ? a : b);
  final groups = u32(0x120);
  var group = 0;
  while (at < wordEnd && (groups == 0 || group < groups)) {
    group++;
    final count = u16(at);
    final codeBytes = u16(at + 2);
    at += 4;
    if (count <= 0 ||
        codeBytes <= 0 ||
        codeBytes % 2 != 0 ||
        codeBytes > 256) {
      throw const FormatException('词库词条结构损坏');
    }
    if (codeBytes > bytes.length - at) {
      throw const FormatException('词库数据不完整');
    }
    final code = codeAt(at, codeBytes);
    at += codeBytes;
    for (var i = 0; i < count; i++) {
      final length = u16(at);
      final word = _decodeUtf16LeStrict(bytes, at + 2, length);
      at += 2 + length;
      final extraLength = u16(at);
      at += 2;
      if (extraLength < 2 || extraLength > bytes.length - at) {
        throw const FormatException('词库数据不完整');
      }
      at += extraLength;
      add(word, code);
    }
  }

  if (hasPhrases) {
    at = phraseStart;
    final end = phraseEnd;
    final limit = phraseCount < maxEntries + 1 ? phraseCount : maxEntries + 1;
    for (var i = 0; i < limit; i++) {
      if (end - at < 21) break;
      final pinyin = bytes[at + 2] == 1;
      at += 17;
      final codeBytes = u16(at);
      at += 2;
      if (codeBytes > end - at - 2) {
        throw const FormatException('词库数据不完整');
      }
      final code = (pinyin && codeBytes % 2 == 0 && codeBytes >= 2 && codeBytes <= 256)
          ? codeAt(at, codeBytes)
          : null;
      at += codeBytes;
      final length = u16(at);
      at += 2;
      if (length > end - at) {
        throw const FormatException('词库数据不完整');
      }
      final word = length % 2 == 0
          ? _decodeUtf16LeStrict(bytes, at, length)
          : null;
      at += length;
      add(word, code, needsHan: true);
    }
  }
  if (entries.isEmpty) {
    throw const FormatException('SCEL 词库中没有可用的中文词条');
  }
  return ParsedDictionary(
    name: boundedName.isEmpty ? '搜狗词库' : boundedName,
    entries: entries.values.toList(),
    skipped: skipped,
    english: const [],
    strokeWords: const [],
  );
}

String rimeDictionaryText(String rimeName, List<DictEntry> entries) {
  final buf = StringBuffer()
    ..writeln('# Imported SCEL dictionary; managed by ZIME')
    ..writeln('---')
    ..writeln('name: $rimeName')
    ..writeln('version: "1"')
    ..writeln('sort: by_weight')
    ..writeln('use_preset_vocabulary: false')
    ..writeln('...');
  for (final e in entries) {
    buf.writeln('${e.word}\t${e.code}\t${e.weight}');
  }
  return buf.toString();
}

String zipStoredSingle(String fileName, List<int> data) {
  final name = utf8.encode(fileName);
  final crc = _crc32(data);
  final out = BytesBuilder();
  void u16(int v) => out.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(int v) => out.add([
    v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF,
  ]);
  u32(0x04034b50);
  u16(20);
  u16(0x0800);
  u16(0);
  u16(0);
  u16(0);
  u32(crc);
  u32(data.length);
  u32(data.length);
  u16(name.length);
  u16(0);
  out.add(name);
  out.add(data);
  final centralOffset = out.length;
  u32(0x02014b50);
  u16(20);
  u16(20);
  u16(0x0800);
  u16(0);
  u16(0);
  u16(0);
  u32(crc);
  u32(data.length);
  u32(data.length);
  u16(name.length);
  u16(0);
  u16(0);
  u16(0);
  u16(0);
  u32(0);
  u32(0);
  out.add(name);
  final centralSize = out.length - centralOffset;
  u32(0x06054b50);
  u16(0);
  u16(0);
  u16(1);
  u16(1);
  u32(centralSize);
  u32(centralOffset);
  u16(0);
  return latin1.decode(out.toBytes());
}

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return (~crc) & 0xFFFFFFFF;
}

String? extractZipText(String path) {
  try {
    final list = Process.runSync('/usr/bin/unzip', ['-Z1', path]);
    if (list.exitCode != 0) return null;
    final names = (list.stdout as String)
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final pick = names.firstWhere(
      (n) => n.toLowerCase().endsWith('dictionary.txt'),
      orElse: () => names.firstWhere(
        (n) => n.toLowerCase().endsWith('.txt'),
        orElse: () => '',
      ),
    );
    if (pick.isEmpty) return null;
    final res = Process.runSync('/usr/bin/unzip', ['-p', path, pick]);
    if (res.exitCode != 0) return null;
    final bytes = res.stdout is List<int>
        ? (res.stdout as List<int>)
        : utf8.encode(res.stdout.toString());
    return decodeTextBytes(bytes);
  } catch (_) {
    return null;
  }
}

String? extractDctxText(String path) {
  try {
    final raw = utf8.decode(
      File(path).readAsBytesSync(),
      allowMalformed: true,
    );
    final input = RegExp(r'<InputString>(.*?)</InputString>', dotAll: true);
    final output = RegExp(r'<OutputString>(.*?)</OutputString>', dotAll: true);
    final inputs = input.allMatches(raw).map((m) => m.group(1) ?? '').toList();
    final outputs = output.allMatches(raw).map((m) => m.group(1) ?? '').toList();
    if (inputs.isEmpty || inputs.length != outputs.length) return null;
    final buf = StringBuffer();
    for (var i = 0; i < inputs.length; i++) {
      final py = inputs[i].replaceAll(RegExp(r'\d'), '');
      final word = outputs[i];
      buf.writeln('$word\t$py');
    }
    return buf.toString();
  } catch (_) {
    return null;
  }
}

class ExportWord {
  final String word;
  final String code;
  final int weight;
  const ExportWord(this.word, this.code, this.weight);
}

class ExportResult {
  final List<int> bytes;
  final int written;
  final int skipped;
  const ExportResult(this.bytes, this.written, this.skipped);
}

class ExportFormatOption {
  final String name;
  final String label;
  final String note;
  final String extension;
  const ExportFormatOption(this.name, this.label, this.note, this.extension);
}

const macExportFormats = <ExportFormatOption>[
  ExportFormatOption('ZIME', 'ZIME 词库', '手机版、电脑版都能直接导入', 'json'),
  ExportFormatOption('TEXT', '文本', '每行 词、拼音、次数，Tab 隔开，UTF-8', 'txt'),
  ExportFormatOption('RIME', 'Rime 词典', '小狼毫、鼠须管、同文等 Rime 输入法', 'dict.yaml'),
  ExportFormatOption('QQ', 'QQ 拼音', 'QQ 输入法 › 词库 › 导入', 'txt'),
  ExportFormatOption('BAIDU', '百度电脑版', '百度输入法电脑版 › 词库 › 导入', 'txt'),
  ExportFormatOption('BAIDU_MOBILE', '百度手机版', '百度输入法手机版 › 词库 › 导入', 'txt'),
  ExportFormatOption('GBOARD', 'Gboard', 'Gboard › 词典 › 个人词典 › 导入', 'zip'),
];

ExportResult exportDictionaryWords(
  String format,
  String name,
  List<ExportWord> words,
) {
  if (format != 'TEXT' && format != 'RIME') {
    words = words.where((w) => w.code.isNotEmpty).toList();
  }
  final kept = <String, ExportWord>{};
  final english = <String>{};
  var skipped = 0;
  final pinyinRe = RegExp(r'^[a-z]{1,8}( [a-z]{1,8})*$');
  for (final e in words) {
    if (e.code.trim().isEmpty) {
      final letters = e.word.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
      if ((format == 'TEXT' || format == 'RIME') &&
          _latinWordRe.hasMatch(e.word) &&
          letters.length >= 2) {
        english.add(e.word);
      } else {
        skipped++;
      }
      continue;
    }
    final code = _cleanSpaces(e.code);
    final ok = isDictionaryHanWord(e.word) &&
        pinyinRe.hasMatch(code) &&
        code.split(' ').length == e.word.runes.length;
    if (!ok) {
      skipped++;
      continue;
    }
    final key = '${e.word}\t$code';
    final old = kept[key];
    if (old == null || e.weight > old.weight) {
      kept[key] = ExportWord(e.word, code, e.weight <= 0 ? 1 : e.weight);
    }
  }
  var rows = kept.values.toList();
  if (rows.length > 250000 && format != 'TEXT' && format != 'RIME') {
    final extra = rows.length - 250000;
    rows = rows.sublist(0, 250000);
    skipped += extra;
  }
  String lineJoin(String sep, String Function(ExportWord) f) =>
      rows.map((e) => f(e)).join(sep);
  List<int> out;
  switch (format) {
    case 'ZIME':
      out = utf8.encode(jsonEncode({
        'format': 'zime.dictionary.v1',
        'language': 'zh',
        'scheme': 'pinyin',
        'name': name.isEmpty ? 'zime_export' : name,
        'entries': [
          for (final e in rows)
            {'word': e.word, 'code': e.code, 'weight': e.weight},
        ],
      }));
      break;
    case 'TEXT':
      out = utf8.encode([
        ...rows.map((e) => '${e.word}\t${e.code}\t${e.weight}'),
        ...english.map((w) => '$w\t\t1'),
      ].join('\n'));
      if (rows.isNotEmpty || english.isNotEmpty) out = [...out, 10];
      break;
    case 'RIME':
      final buf = StringBuffer()
        ..writeln('# ZIME 导出的词库')
        ..writeln('---')
        ..writeln('name: zime_export')
        ..writeln('version: "1"')
        ..writeln('sort: by_weight')
        ..writeln('...')
        ..writeln(lineJoin('\n', (e) => '${e.word}\t${e.code}\t${e.weight}'));
      for (final w in english) {
        buf.writeln('$w\t\t1');
      }
      out = utf8.encode(buf.toString());
      break;
    case 'QQ':
      out = _utf16le(
        '${lineJoin('\r\n', (e) => "${e.code.replaceAll(' ', "'")} ${e.word} ${e.weight}")}\r\n',
      );
      break;
    case 'BAIDU':
      out = _utf16le(
        '${lineJoin('\r\n', (e) => "${e.word}\t${e.code.replaceAll(' ', "'")}'\t${e.weight}")}\r\n',
      );
      break;
    case 'BAIDU_MOBILE':
      out = _utf16le(
        '${lineJoin('\r\n', (e) => "${e.word}(${e.code.replaceAll(' ', '|')}) ${e.weight}")}\r\n',
      );
      break;
    case 'GBOARD':
      final text =
          '# Gboard Dictionary version:1\n${lineJoin('\n', (e) => "${e.code.replaceAll(' ', '')}\t${e.word}\tzh-CN")}\n';
      out = latin1.encode(zipStoredSingle('dictionary.txt', utf8.encode(text)));
      break;
    default:
      throw FormatException('不支持的导出格式：$format');
  }
  return ExportResult(out, rows.length + english.length, skipped);
}

List<int> _utf16le(String s) {
  final out = <int>[0xFF, 0xFE];
  for (final u in s.codeUnits) {
    out.add(u & 0xFF);
    out.add((u >> 8) & 0xFF);
  }
  return out;
}
