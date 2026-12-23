String doublePinyinFinalLabel(String finalName) =>
    finalName.replaceAll('v', 'ü');

class DoublePinyinKeyLabel {
  const DoublePinyinKeyLabel({
    required this.special,
    required this.finals,
    required this.moved,
  });

  final String? special;
  final List<String> finals;
  final List<String> moved;

  String? get initial {
    if (special == null && moved.isEmpty) return null;
    return [?special, ...moved].join(' ');
  }

  String get description {
    final parts = <String>[?initial, ...finals.map(doublePinyinFinalLabel)];
    return parts.join('、');
  }
}

class DoublePinyinSchemeData {
  const DoublePinyinSchemeData({
    required this.id,
    required this.name,
    required this.custom,
    required this.ownLayout,
    required this.usesSemicolon,
    required this.preview,
    required this.collisionCount,
    required this.enabled,
    required this.t9Id,
    required this.t9Enabled,
    required this.copyAllowed,
    required this.ownKeyRows,
    required this.initials,
    required this.finals,
    required this.zero,
    required this.plainInitials,
  });

  final String id;
  final String name;
  final bool custom;
  final String? ownLayout;
  final bool usesSemicolon;
  final String preview;
  final int collisionCount;
  final bool enabled;
  final String t9Id;
  final bool t9Enabled;
  final bool copyAllowed;
  final List<String> ownKeyRows;
  final Map<String, String> initials;
  final Map<String, String> finals;
  final Map<String, String> zero;
  final Map<String, String> plainInitials;

  DoublePinyinSchemeData copyWith({
    String? name,
    Map<String, String>? initials,
    Map<String, String>? finals,
    Map<String, String>? zero,
  }) {
    return DoublePinyinSchemeData(
      id: id,
      name: name ?? this.name,
      custom: custom,
      ownLayout: ownLayout,
      usesSemicolon: usesSemicolon,
      preview: preview,
      collisionCount: collisionCount,
      enabled: enabled,
      t9Id: t9Id,
      t9Enabled: t9Enabled,
      copyAllowed: copyAllowed,
      ownKeyRows: ownKeyRows,
      initials: initials ?? this.initials,
      finals: finals ?? this.finals,
      zero: zero ?? this.zero,
      plainInitials: plainInitials,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'custom': custom,
    'ownLayout': ownLayout,
    'usesSemicolon': usesSemicolon,
    'initials': initials,
    'finals': finals,
    'zero': zero,
    'plainInitials': plainInitials,
  };

  static String _stringOr(
    Map<Object?, Object?> map,
    String key,
    String fallback,
  ) => map[key] is String ? map[key] as String : fallback;

  static Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const {};
    final result = <String, String>{};
    for (final entry in raw.entries) {
      if (entry.key is String && entry.value is String) {
        result[entry.key as String] = entry.value as String;
      }
    }
    return result;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<String>().toList();
  }

  static DoublePinyinSchemeData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return DoublePinyinSchemeData(
      id: id,
      name: _stringOr(map, 'name', id),
      custom: map['custom'] == true,
      ownLayout: map['ownLayout'] is String ? map['ownLayout'] as String : null,
      usesSemicolon: map['usesSemicolon'] == true,
      preview: _stringOr(map, 'preview', '?'),
      collisionCount: map['collisionCount'] is num
          ? (map['collisionCount'] as num).toInt()
          : 0,
      enabled: map['enabled'] == true,
      t9Id: _stringOr(map, 't9Id', '${id}_t9'),
      t9Enabled: map['t9Enabled'] == true,
      copyAllowed: map['copyAllowed'] == true,
      ownKeyRows: _stringList(map['ownKeyRows']),
      initials: _stringMap(map['initials']),
      finals: _stringMap(map['finals']),
      zero: _stringMap(map['zero']),
      plainInitials: _stringMap(map['plainInitials']),
    );
  }

  static List<DoublePinyinSchemeData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <DoublePinyinSchemeData>[];
    for (final item in raw) {
      final scheme = fromMap(item);
      if (scheme != null) result.add(scheme);
    }
    return result;
  }
}

class DoublePinyinSettingsData {
  const DoublePinyinSettingsData({
    required this.schemes,
    required this.abbreviation,
    required this.showFullPinyin,
    required this.semicolonOnShift,
    required this.semicolonLockMessage,
    required this.specials,
    required this.plainInitials,
    required this.finalList,
    required this.zeroSyllables,
    required this.syllables,
  });

  final List<DoublePinyinSchemeData> schemes;
  final bool abbreviation;
  final bool showFullPinyin;
  final bool semicolonOnShift;
  final String? semicolonLockMessage;
  final List<String> specials;
  final List<String> plainInitials;
  final List<String> finalList;
  final List<String> zeroSyllables;
  final List<String> syllables;

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<String>().toList();
  }

  factory DoublePinyinSettingsData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    String? optionalString(Object? value) =>
        value is String && value.isNotEmpty ? value : null;
    return DoublePinyinSettingsData(
      schemes: DoublePinyinSchemeData.listFrom(map['schemes']),
      abbreviation: map['abbreviation'] == true,
      showFullPinyin: map['showFullPinyin'] == true,
      semicolonOnShift: map['semicolonOnShift'] == true,
      semicolonLockMessage: optionalString(map['semicolonLockMessage']),
      specials: _stringList(map['specials']),
      plainInitials: _stringList(map['plainInitials']),
      finalList: _stringList(map['finals']),
      zeroSyllables: _stringList(map['zeroSyllables']),
      syllables: _stringList(map['syllables']),
    );
  }

  bool _isPlainInitial(String initial) => plainInitials.contains(initial);

  String? codeFor(DoublePinyinSchemeData scheme, String syllable) {
    final zeroCode = scheme.zero[syllable];
    if (zeroCode != null) return zeroCode;
    String? initial;
    for (final special in specials) {
      if (syllable.startsWith(special)) {
        initial = special;
        break;
      }
    }
    if (initial == null &&
        syllable.isNotEmpty &&
        _isPlainInitial(syllable[0])) {
      initial = syllable[0];
    }
    if (initial == null) return null;
    final key = scheme.finals[syllable.substring(initial.length)];
    if (key == null) return null;
    final String? first;
    if (initial.length == 2) {
      first = scheme.initials[initial];
    } else {
      first = scheme.plainInitials[initial] ?? initial;
    }
    if (first == null) return null;
    return '$first$key';
  }

  Map<String, List<String>> collisionsFor(DoublePinyinSchemeData scheme) {
    final grouped = <String, List<String>>{};
    for (final syllable in syllables) {
      final code = codeFor(scheme, syllable);
      if (code == null) continue;
      grouped.putIfAbsent(code, () => []).add(syllable);
    }
    final result = <String, List<String>>{};
    for (final entry in grouped.entries) {
      if (entry.value.length > 1) result[entry.key] = entry.value;
    }
    return result;
  }

  static final RegExp _schemeIdPattern = RegExp(
    r'^(double_pinyin_shoudao|double_pinyin_ziranma|double_pinyin_znabc|double_pinyin_jiajia|double_pinyin_microsoft|double_pinyin_lxsq17|custom_shuangpin_[a-f0-9]{32})$',
  );
  static final RegExp _letterKey = RegExp(r'^[a-z]$');
  static final RegExp _finalKey = RegExp(r'^[a-z;]$');
  static final RegExp _zeroCode = RegExp(r'^[a-z]{2}$');

  List<String> problemsFor(DoublePinyinSchemeData scheme) {
    final name = scheme.name.trim();
    final result = <String>[];
    if (name.isEmpty || name.length > 32) result.add('方案名称需要 1 至 32 个字');
    if (!_schemeIdPattern.hasMatch(scheme.id)) result.add('方案编号无效');
    final plainKeys = plainInitials
        .map((initial) => scheme.plainInitials[initial] ?? initial)
        .toSet();
    for (final initial in specials) {
      final key = scheme.initials[initial];
      if (key == null || !_letterKey.hasMatch(key)) {
        result.add('$initial 还没有按键');
      } else if (plainKeys.contains(key)) {
        final upper = key.toUpperCase();
        result.add('$initial 不能用 $upper 键：$upper 本身是声母');
      }
    }
    final distinct = specials
        .map((initial) => scheme.initials[initial])
        .whereType<String>()
        .toSet();
    if (distinct.length < specials.length) result.add('zh、ch、sh 需要三个不同的键');
    final missingFinals = finalList.where((finalName) {
      final key = scheme.finals[finalName];
      return key == null || !_finalKey.hasMatch(key);
    }).toList();
    if (missingFinals.isNotEmpty) {
      result.add('这些韵母还没有按键：${missingFinals.join('、')}');
    }
    final missingZero = zeroSyllables.where((syllable) {
      final code = scheme.zero[syllable];
      return code == null || !_zeroCode.hasMatch(code);
    }).toList();
    if (missingZero.isNotEmpty) {
      result.add('这些零声母音节需要两个字母的编码：${missingZero.join('、')}');
    }
    return result;
  }

  Map<String, DoublePinyinKeyLabel> keyLabelsFor(
    DoublePinyinSchemeData scheme,
  ) {
    final labels = <String, DoublePinyinKeyLabel>{};
    for (var code = 97; code <= 122; code++) {
      final key = String.fromCharCode(code);
      labels[key] = _labelFor(scheme, key);
    }
    if (scheme.finals.values.contains(';')) {
      labels[';'] = _labelFor(scheme, ';');
    }
    return labels;
  }

  List<String> keyRowsFor(DoublePinyinSchemeData scheme) {
    if (scheme.ownLayout != null && scheme.ownKeyRows.isNotEmpty) {
      return scheme.ownKeyRows;
    }
    final semicolon = scheme.finals.values.contains(';');
    return ['qwertyuiop', semicolon ? 'asdfghjkl;' : 'asdfghjkl', 'zxcvbnm'];
  }

  DoublePinyinKeyLabel _labelFor(DoublePinyinSchemeData scheme, String key) {
    String? special;
    for (final initial in specials) {
      if (scheme.initials[initial] == key) {
        special = initial;
        break;
      }
    }
    final finals = finalList.where((f) => scheme.finals[f] == key).toList();
    final moved =
        scheme.plainInitials.entries
            .where((entry) => entry.value == key)
            .map((entry) => entry.key)
            .toList()
          ..sort();
    return DoublePinyinKeyLabel(special: special, finals: finals, moved: moved);
  }

  List<List<String>> get defaultKeyRows => [
    'qwertyuiop'.split(''),
    'asdfghjkl'.split(''),
    'zxcvbnm'.split(''),
  ];
}
