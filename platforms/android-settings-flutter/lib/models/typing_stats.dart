Map<Object?, Object?> _asMap(Object? raw) =>
    raw is Map ? Map<Object?, Object?>.from(raw) : const {};

String _string(Object? raw, [String fallback = '']) =>
    raw is String ? raw : fallback;

bool _bool(Object? raw, [bool fallback = false]) =>
    raw is bool ? raw : fallback;

int _int(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : fallback;

int _at(List<int> values, int index, [int fallback = 0]) =>
    index >= 0 && index < values.length ? values[index] : fallback;

List<int> _intList(Object? raw, [int fallbackSize = 0]) {
  final out = List<int>.filled(fallbackSize, 0);
  if (raw is List) {
    for (var i = 0; i < raw.length; i++) {
      final value = raw[i];
      if (i < out.length) {
        out[i] = value is num ? value.toInt() : 0;
      } else {
        out.add(value is num ? value.toInt() : 0);
      }
    }
  }
  return out;
}

class TypingStatsWrongPair {
  const TypingStatsWrongPair({
    required this.typed,
    required this.intended,
    required this.count,
  });

  final String typed;
  final String intended;
  final int count;

  static TypingStatsWrongPair fromMap(Object? raw) {
    final map = _asMap(raw);
    return TypingStatsWrongPair(
      typed: _string(map['typed']),
      intended: _string(map['intended']),
      count: _int(map['count']),
    );
  }
}

class TypingStatsCombo {
  const TypingStatsCombo({
    required this.id,
    required this.label,
    required this.chars,
    required this.speedText,
    required this.detail,
  });

  final String id;
  final String label;
  final int chars;
  final String? speedText;
  final String detail;

  static TypingStatsCombo fromMap(Object? raw) {
    final map = _asMap(raw);
    return TypingStatsCombo(
      id: _string(map['id']),
      label: _string(map['label']),
      chars: _int(map['chars']),
      speedText: map['speedText'] is String ? map['speedText'] as String : null,
      detail: _string(map['detail']),
    );
  }
}

class TypingStatsData {
  const TypingStatsData({
    required this.enabled,
    required this.todayIndex,
    required this.todayCounts,
    required this.dayChars,
    required this.total,
    required this.bestSpeed,
    required this.bestDayChars,
    required this.hours,
    required this.sources,
    required this.fixes,
    required this.wrongKeyCounts,
    required this.topWrongPairs,
    required this.combos,
    required this.version,
    this.perfNote,
  });

  static const int dayCharField = 0;
  static const int dayPastedField = 1;
  static const int dayKeysField = 2;
  static const int dayDeletesField = 3;
  static const int dayPicksField = 4;
  static const int dayFirstPicksField = 5;
  static const int dayAssocCharsField = 6;
  static const int dayCorrectionsField = 7;
  static const int dayActiveMsField = 8;
  static const int dayKeyCharsField = 10;
  static const int dayTypeMsField = 11;
  static const int dayTypeCharsField = 12;
  static const int dayBulkField = 13;

  final bool enabled;
  final int todayIndex;
  final List<int> todayCounts;
  final Map<int, int> dayChars;
  final List<int> total;
  final int bestSpeed;
  final int bestDayChars;
  final List<int> hours;
  final List<int> sources;
  final List<int> fixes;
  final List<int> wrongKeyCounts;
  final List<TypingStatsWrongPair> topWrongPairs;
  final List<TypingStatsCombo> combos;
  final String version;
  final String? perfNote;

  int get todayChars => _at(todayCounts, dayCharField);
  int get totalChars => _at(total, dayCharField);
  int get totalPasted => _at(total, dayPastedField);
  int get totalKeys => _at(total, dayKeysField);
  int get totalDeletes => _at(total, dayDeletesField);
  int get totalPicks => _at(total, dayPicksField);
  int get totalFirstPicks => _at(total, dayFirstPicksField);
  int get totalAssocChars => _at(total, dayAssocCharsField);
  int get totalCorrections => _at(total, dayCorrectionsField);
  int get totalKeyChars => _at(total, dayKeyCharsField);
  int get totalBulk => _at(total, dayBulkField);

  int charsOn(int day) => dayChars[day] ?? 0;

  int? get todaySpeed {
    final chars = _at(todayCounts, dayTypeCharsField);
    final ms = _at(todayCounts, dayTypeMsField);
    return speedOf(chars, ms);
  }

  int streak(int today) {
    var day = charsOn(today) > 0 ? today : today - 1;
    var count = 0;
    while (charsOn(day) > 0) {
      count++;
      day--;
    }
    return count;
  }

  int get typingMs => _at(total, dayActiveMsField) + _at(total, dayTypeMsField);

  double? get keysPerChar {
    if (totalKeyChars < 50) return null;
    final presses = (totalKeys - totalDeletes).clamp(0, 1 << 62);
    return presses / totalKeyChars;
  }

  double? get firstPickRate {
    if (totalPicks < 20) return null;
    return totalFirstPicks / totalPicks;
  }

  double? get deleteRate {
    if (totalKeys < 100) return null;
    return totalDeletes / totalKeys;
  }

  static int? speedOf(int chars, int ms) {
    if (ms < 30000 || chars <= 0) return null;
    return chars * 60000 ~/ ms;
  }

  TypingStatsData copyWith({bool? enabled}) {
    return TypingStatsData(
      enabled: enabled ?? this.enabled,
      todayIndex: todayIndex,
      todayCounts: todayCounts,
      dayChars: dayChars,
      total: total,
      bestSpeed: bestSpeed,
      bestDayChars: bestDayChars,
      hours: hours,
      sources: sources,
      fixes: fixes,
      wrongKeyCounts: wrongKeyCounts,
      topWrongPairs: topWrongPairs,
      combos: combos,
      version: version,
      perfNote: perfNote,
    );
  }

  static TypingStatsData fromMap(Object? raw) {
    final map = _asMap(raw);
    final dayCharsRaw = map['dayChars'];
    final dayChars = <int, int>{};
    if (dayCharsRaw is Map) {
      for (final entry in dayCharsRaw.entries) {
        final day = int.tryParse(entry.key.toString());
        final value = entry.value;
        if (day != null && value is num) {
          dayChars[day] = value.toInt();
        }
      }
    }
    final pairsRaw = map['topWrongPairs'];
    final combosRaw = map['combos'];
    return TypingStatsData(
      enabled: _bool(map['enabled'], true),
      todayIndex: _int(map['todayIndex']),
      todayCounts: _intList(map['todayCounts'], 14),
      dayChars: dayChars,
      total: _intList(map['total'], 14),
      bestSpeed: _int(map['bestSpeed']),
      bestDayChars: _int(map['bestDayChars']),
      hours: _intList(map['hours'], 24),
      sources: _intList(map['sources'], 7),
      fixes: _intList(map['fixes'], 4),
      wrongKeyCounts: _intList(map['wrongKeyCounts'], 26),
      topWrongPairs: pairsRaw is List
          ? pairsRaw.map(TypingStatsWrongPair.fromMap).toList()
          : const <TypingStatsWrongPair>[],
      combos: combosRaw is List
          ? combosRaw.map(TypingStatsCombo.fromMap).toList()
          : const <TypingStatsCombo>[],
      version: _string(map['version']),
      perfNote: map['perfNote'] is String ? map['perfNote'] as String : null,
    );
  }
}
