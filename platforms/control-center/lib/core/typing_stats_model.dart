import 'dart:convert';
import 'dart:io';

import 'zime_paths.dart';

const int kDayChars = 0;
const int kDayPasted = 1;
const int kDayKeys = 2;
const int kDayDeletes = 3;
const int kDayPicks = 4;
const int kDayFirstPicks = 5;
const int kDayAssocChars = 6;
const int kDayCorrections = 7;
const int kDayActiveMs = 8;
const int kDayActiveChars = 9;
const int kDayKeyChars = 10;
const int kDayTypeMs = 11;
const int kDayTypeChars = 12;
const int kDayBulk = 13;
const int kDayFieldCount = 14;

const int kComboChars = 0;
const int kComboKeys = 3;
const int kComboDeletes = 4;
const int kComboKeyChars = 5;
const int kComboPicks = 6;
const int kComboFirstPicks = 7;
const int kComboDays = 8;
const int kComboLastDay = 9;
const int kComboTypeMs = 10;
const int kComboTypeChars = 11;
const int kComboFieldCount = 12;

const List<String> kSourceLabels = ['九键', '全拼', '双拼', '英文', '语音', '手写', '其他'];
const List<String> kFixLabels = ['错键', '漏键', '多键', '颠倒'];

const int kSourceCount = 7;
const int kFixCount = 4;

class ComboStat {
  final String id;
  final String label;
  final List<int> counts;

  const ComboStat({required this.id, required this.label, required this.counts});

  factory ComboStat.fromCounts(String id, String label, List<int> counts) {
    final padded = List<int>.filled(kComboFieldCount, 0);
    for (var i = 0; i < kComboFieldCount && i < counts.length; i++) {
      padded[i] = counts[i];
    }
    return ComboStat(id: id, label: label, counts: padded);
  }

  int _at(int i) => i < counts.length ? counts[i] : 0;
  int get chars => _at(kComboChars);
  int get keys => _at(kComboKeys);
  int get deletes => _at(kComboDeletes);
  int get keyChars => _at(kComboKeyChars);
  int get picks => _at(kComboPicks);
  int get firstPicks => _at(kComboFirstPicks);
  int get days => _at(kComboDays);
  int get lastDay => _at(kComboLastDay);
  int get typeMs => _at(kComboTypeMs);
  int get typeChars => _at(kComboTypeChars);

  double? get speed => typeMs > 0 && typeChars > 0 ? typeChars * 60000 / typeMs : null;
  double? get firstPickRate => picks > 0 ? firstPicks / picks : null;

  double? get keysPerChar {
    if (keyChars < 50) return null;
    final effective = keys - deletes;
    return (effective < 0 ? 0 : effective) / keyChars;
  }

  ComboStat copy() => ComboStat(id: id, label: label, counts: List<int>.from(counts));
}

class WrongPair {
  final String typed;
  final String intended;
  final int count;

  const WrongPair({required this.typed, required this.intended, required this.count});
}

class TypingStatsRecord {
  TypingStatsRecord();

  List<int> total = List<int>.filled(kDayFieldCount, 0);
  List<int> hours = List<int>.filled(24, 0);
  List<int> sources = List<int>.filled(kSourceCount, 0);
  List<int> fixes = List<int>.filled(kFixCount, 0);
  Map<int, int> wrongPairs = {};
  Map<String, ComboStat> combos = {};
  int bestSpeed = 0;
  int bestDayChars = 0;
  int bestDay = 0;
  int legacyBestSpeed = 0;
  Map<int, List<int>> days = {};
  String lineage = '';
  List<String> mergedLineages = [];

  bool get isEmpty => total.every((v) => v == 0);

  int _t(int i) => i < total.length ? total[i] : 0;
  int get chars => _t(kDayChars);
  int get pasted => _t(kDayPasted);
  int get keys => _t(kDayKeys);
  int get deletes => _t(kDayDeletes);
  int get picks => _t(kDayPicks);
  int get firstPicks => _t(kDayFirstPicks);
  int get assocChars => _t(kDayAssocChars);
  int get corrections => _t(kDayCorrections);
  int get activeMs => _t(kDayActiveMs);
  int get keyChars => _t(kDayKeyChars);
  int get typeMs => _t(kDayTypeMs);
  int get typeChars => _t(kDayTypeChars);
  int get bulk => _t(kDayBulk);

  double? get firstPickRate => picks > 0 ? firstPicks / picks : null;

  double? get typingSpeed => typeMs > 0 && typeChars > 0 ? typeChars * 60000 / typeMs : null;

  double? get keysPerChar {
    if (keyChars < 50) return null;
    final effective = keys - deletes;
    return (effective < 0 ? 0 : effective) / keyChars;
  }

  double? get deleteRate => keys > 0 ? deletes / keys : null;

  int get durationMs => typeMs > 0 ? typeMs : activeMs;

  int get todayChars {
    final day = days[currentDayIndex()];
    return day != null && day.isNotEmpty ? day[kDayChars] : 0;
  }

  List<MapEntry<int, List<int>>> get sortedDays {
    final entries = days.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return entries;
  }

  List<ComboStat> get comboList {
    final list = combos.values.where((c) => c.chars > 0).toList()
      ..sort((a, b) => b.chars.compareTo(a.chars));
    return list;
  }

  List<ComboStat> get allCombos {
    final list = combos.values.toList()..sort((a, b) => b.chars.compareTo(a.chars));
    return list;
  }

  List<WrongPair> topWrongPairs([int limit = 8]) {
    final list = wrongPairs.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final out = <WrongPair>[];
    for (final e in list.take(limit)) {
      final typedIdx = e.key ~/ 26;
      final intendedIdx = e.key % 26;
      out.add(WrongPair(
        typed: _letterName(typedIdx),
        intended: _letterName(intendedIdx),
        count: e.value,
      ));
    }
    return out;
  }

  static String _letterName(int idx) {
    if (idx < 0 || idx >= 26) return '?';
    return String.fromCharCode('a'.codeUnitAt(0) + idx);
  }

  factory TypingStatsRecord.decode(String text) {
    final out = TypingStatsRecord();
    for (final rawLine in const LineSplitter().convert(text)) {
      final eq = rawLine.indexOf('=');
      if (eq <= 0) continue;
      final key = rawLine.substring(0, eq).trim();
      final value = rawLine.substring(eq + 1);
      if (key == 'total') {
        _fill(out.total, value);
      } else if (key == 'hours') {
        _fill(out.hours, value);
      } else if (key == 'sources') {
        _fill(out.sources, value);
      } else if (key == 'fixes') {
        _fill(out.fixes, value);
      } else if (key == 'pairs') {
        for (final token in value.split(',')) {
          final t = token.trim();
          if (t.isEmpty) continue;
          final c = t.indexOf(':');
          if (c <= 0) continue;
          final idx = int.tryParse(t.substring(0, c).trim());
          final cnt = int.tryParse(t.substring(c + 1).trim());
          if (idx != null && cnt != null && cnt > 0) {
            out.wrongPairs[idx] = cnt;
          }
        }
      } else if (key == 'best') {
        final parts = value.split(',');
        int? at(int i) => i < parts.length ? int.tryParse(parts[i].trim()) : null;
        out.legacyBestSpeed = at(0) ?? 0;
        out.bestDayChars = at(1) ?? 0;
        out.bestDay = at(2) ?? 0;
      } else if (key == 'best2') {
        out.bestSpeed = int.tryParse(value.trim()) ?? 0;
      } else if (key == 'id') {
        out.lineage = value.trim();
      } else if (key == 'merged') {
        for (final token in value.split(',')) {
          final t = token.trim();
          if (t.isNotEmpty && !out.mergedLineages.contains(t)) {
            out.mergedLineages.add(t);
          }
        }
      } else if (key.startsWith('c/')) {
        final id = key.substring(2).trim();
        if (id.isEmpty) continue;
        final semi = value.indexOf(';');
        if (semi < 0) continue;
        final counts = List<int>.filled(kComboFieldCount, 0);
        _fill(counts, value.substring(0, semi));
        out.combos[id] = ComboStat.fromCounts(id, value.substring(semi + 1), counts);
      } else if (key.startsWith('d')) {
        final dayIdx = int.tryParse(key.substring(1));
        if (dayIdx != null) {
          final arr = List<int>.filled(kDayFieldCount, 0);
          _fill(arr, value);
          out.days[dayIdx] = arr;
        }
      }
    }
    return out;
  }

  String encode() {
    final lines = <String>[];
    lines.add('v=1');
    lines.add('total=${total.join(',')}');
    lines.add('hours=${hours.join(',')}');
    lines.add('sources=${sources.join(',')}');
    lines.add('fixes=${fixes.join(',')}');
    final pairTokens = wrongPairs.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    lines.add('pairs=${pairTokens.map((e) => '${e.key}:${e.value}').join(',')}');
    lines.add('best=$legacyBestSpeed,$bestDayChars,$bestDay');
    lines.add('best2=$bestSpeed');
    if (lineage.isNotEmpty) lines.add('id=$lineage');
    if (mergedLineages.isNotEmpty) lines.add('merged=${mergedLineages.join(',')}');
    final comboIds = combos.keys.toList()..sort();
    for (final id in comboIds) {
      final c = combos[id]!;
      final cleanLabel = c.label.replaceAll(RegExp(r'[\r\n]'), ' ');
      lines.add('c/$id=${c.counts.join(',')};$cleanLabel');
    }
    final dayKeys = days.keys.toList()..sort();
    for (final dayIdx in dayKeys) {
      final d = days[dayIdx]!;
      lines.add('d$dayIdx=${d.join(',')}');
    }
    return '${lines.join('\n')}\n';
  }

  TypingStatsRecord plus(TypingStatsRecord other) {
    final out = TypingStatsRecord();
    for (var i = 0; i < kDayFieldCount; i++) {
      out.total[i] = _t(i) + (i < other.total.length ? other.total[i] : 0);
    }
    for (var i = 0; i < 24; i++) {
      out.hours[i] = hours[i] + other.hours[i];
    }
    for (var i = 0; i < kSourceCount; i++) {
      out.sources[i] = sources[i] + other.sources[i];
    }
    for (var i = 0; i < kFixCount; i++) {
      out.fixes[i] = fixes[i] + other.fixes[i];
    }
    out.bestSpeed = bestSpeed > other.bestSpeed ? bestSpeed : other.bestSpeed;
    out.legacyBestSpeed =
        legacyBestSpeed > other.legacyBestSpeed ? legacyBestSpeed : other.legacyBestSpeed;
    if (bestDayChars >= other.bestDayChars) {
      out.bestDayChars = bestDayChars;
      out.bestDay = bestDay;
    } else {
      out.bestDayChars = other.bestDayChars;
      out.bestDay = other.bestDay;
    }
    for (final e in wrongPairs.entries) {
      out.wrongPairs[e.key] = (out.wrongPairs[e.key] ?? 0) + e.value;
    }
    for (final e in other.wrongPairs.entries) {
      out.wrongPairs[e.key] = (out.wrongPairs[e.key] ?? 0) + e.value;
    }
    for (final c in combos.values) {
      out.combos[c.id] = c.copy();
    }
    for (final c in other.combos.values) {
      final existing = out.combos[c.id];
      if (existing == null) {
        out.combos[c.id] = c.copy();
      } else {
        for (var i = 0; i < kComboFieldCount; i++) {
          existing.counts[i] += c.counts[i];
        }
        if (existing.label.isEmpty) {
          out.combos[c.id] = ComboStat(id: c.id, label: c.label, counts: existing.counts);
        }
      }
    }
    for (final e in days.entries) {
      out.days[e.key] = List<int>.from(e.value);
    }
    for (final e in other.days.entries) {
      final existing = out.days[e.key];
      if (existing == null) {
        out.days[e.key] = List<int>.from(e.value);
      } else {
        for (var i = 0; i < kDayFieldCount; i++) {
          existing[i] += e.value[i];
        }
      }
      final entry = out.days[e.key]!;
      if (entry[kDayChars] > out.bestDayChars) {
        out.bestDayChars = entry[kDayChars];
        out.bestDay = e.key;
      }
    }
    for (final lineage in [...mergedLineages, ...other.mergedLineages, lineage, other.lineage]) {
      if (lineage.isNotEmpty && !out.mergedLineages.contains(lineage)) {
        out.mergedLineages.add(lineage);
      }
    }
    return out;
  }

  static void _fill(List<int> target, String value) {
    final parts = value.split(',');
    for (var i = 0; i < target.length && i < parts.length; i++) {
      target[i] = int.tryParse(parts[i].trim()) ?? 0;
    }
  }
}

int currentDayIndex([DateTime? now]) {
  final n = now ?? DateTime.now();
  return DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(1970, 1, 1)).inDays;
}

DateTime dayIndexToDate(int dayIndex) => DateTime.utc(1970, 1, 1).add(Duration(days: dayIndex));

String _two(int n) => n.toString().padLeft(2, '0');

String dayIndexToDateString(int dayIndex) {
  final d = dayIndexToDate(dayIndex);
  return '${d.year}-${_two(d.month)}-${_two(d.day)}';
}

String dayIndexToShortDate(int dayIndex) {
  final d = dayIndexToDate(dayIndex);
  return '${_two(d.month)}-${_two(d.day)}';
}

String formatDuration(int ms) {
  if (ms <= 0) return '0 分钟';
  final totalMinutes = ms ~/ 60000;
  if (totalMinutes < 60) return '$totalMinutes 分钟';
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours < 24) return '$hours 小时 $minutes 分';
  final days = hours ~/ 24;
  final remHours = hours % 24;
  return '$days 天 $remHours 小时';
}

class StatsSnapshot {
  final String id;
  final String path;
  final bool isLocal;
  final bool isLegacy;
  final TypingStatsRecord record;

  const StatsSnapshot({
    required this.id,
    required this.path,
    required this.isLocal,
    required this.isLegacy,
    required this.record,
  });

  String get label {
    if (isLocal) return '本机 · $id';
    if (isLegacy) return '对端（旧文件）· $id';
    return '对端 · $id';
  }
}

class StatsBundle {
  final List<StatsSnapshot> snapshots;
  final TypingStatsRecord merged;
  final bool usedRust;
  final String? warning;

  const StatsBundle({
    required this.snapshots,
    required this.merged,
    required this.usedRust,
    this.warning,
  });
}

/// Loads local + peer typing statistics snapshots and merges them via the Rust G-Counter
/// (`zime_typing_stats_merge_json`) when available, falling back to the Dart merger.
StatsBundle loadStatsBundle(
  String userDir, {
  bool preferRust = true,
  String? Function(List<String> snapshots)? rustMerge,
}) {
  final snapshots = <StatsSnapshot>[];
  final localFile = File('$userDir/typing_stats_mac.txt');
  if (localFile.existsSync()) {
    final text = _safeRead(localFile);
    if (text != null) {
      snapshots.add(StatsSnapshot(
        id: 'typing_stats_mac.txt',
        path: localFile.path,
        isLocal: true,
        isLegacy: false,
        record: TypingStatsRecord.decode(text),
      ));
    }
  }

  final peersDir = Directory('$userDir/typing_stats_peers');
  final peerFiles = <File>[];
  if (peersDir.existsSync()) {
    for (final entity in peersDir.listSync()) {
      if (entity is File && entity.path.endsWith('.txt')) {
        peerFiles.add(entity);
      }
    }
    peerFiles.sort((a, b) => a.path.compareTo(b.path));
  }
  for (final f in peerFiles) {
    final text = _safeRead(f);
    if (text == null) continue;
    final name = f.uri.pathSegments.last.replaceAll(RegExp(r'\.txt$'), '');
    snapshots.add(StatsSnapshot(
      id: name,
      path: f.path,
      isLocal: false,
      isLegacy: false,
      record: TypingStatsRecord.decode(text),
    ));
  }

  if (peerFiles.isEmpty) {
    final legacy = File('$userDir/typing_stats_phone.txt');
    if (legacy.existsSync()) {
      final text = _safeRead(legacy);
      if (text != null && text.trim().isNotEmpty) {
        snapshots.add(StatsSnapshot(
          id: 'android-default',
          path: legacy.path,
          isLocal: false,
          isLegacy: true,
          record: TypingStatsRecord.decode(text),
        ));
      }
    }
  }

  if (snapshots.isEmpty) {
    return StatsBundle(snapshots: const [], merged: TypingStatsRecord(), usedRust: false);
  }

  if (preferRust && rustMerge != null) {
    final texts = snapshots.map((s) => s.record.encode()).toList();
    final mergedText = rustMerge(texts);
    if (mergedText != null && mergedText.trim().isNotEmpty) {
      return StatsBundle(
        snapshots: snapshots,
        merged: TypingStatsRecord.decode(mergedText),
        usedRust: true,
      );
    }
  }

  var merged = TypingStatsRecord();
  for (final s in snapshots) {
    merged = merged.plus(s.record);
  }
  return StatsBundle(
    snapshots: snapshots,
    merged: merged,
    usedRust: false,
    warning: preferRust ? 'Rust 核心未加载，已使用 Dart 兜底合并' : null,
  );
}

String? _safeRead(File f) {
  try {
    return f.readAsStringSync();
  } catch (_) {
    return null;
  }
}

/// Convenience for callers that only need the resolved shared support dir.
String resolveSharedSupportDir() => ZimePaths.resolveSharedDataDir();
