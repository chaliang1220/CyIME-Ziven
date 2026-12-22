import 'dart:io';

class LearnedWordEntry {
  final String code;
  final String word;
  final int commits;
  final int tick;

  const LearnedWordEntry({
    required this.code,
    required this.word,
    required this.commits,
    required this.tick,
  });

  String get id => '$code\t$word';
}

List<LearnedWordEntry> loadLearnedWords(String userDir, {int limit = 150}) {
  final syncRoot = Directory('$userDir/sync');
  if (!syncRoot.existsSync()) return const [];
  final byKey = <String, LearnedWordEntry>{};
  List<FileSystemEntity> subdirs;
  try {
    subdirs = syncRoot.listSync();
  } catch (_) {
    return const [];
  }
  for (final sub in subdirs) {
    if (sub is! Directory) continue;
    final subName = sub.path.split(Platform.pathSeparator).last;
    if (subName == 'zime_cleanup') continue;
    List<FileSystemEntity> files;
    try {
      files = sub.listSync();
    } catch (_) {
      continue;
    }
    for (final entity in files) {
      if (entity is! File || !entity.path.endsWith('.userdb.txt')) continue;
      String text;
      try {
        text = entity.readAsStringSync();
      } catch (_) {
        continue;
      }
      for (final rawLine in text.split(RegExp(r'\r?\n'))) {
        final line = rawLine.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final cols = line.split('\t');
        if (cols.length < 2) continue;
        final code = cols[0].trim();
        final word = cols[1].trim();
        if (code.isEmpty || word.isEmpty) continue;
        var commits = 0;
        var tick = 0;
        if (cols.length >= 3) {
          for (final tok in cols[2].split(' ')) {
            if (tok.startsWith('c=')) {
              commits = int.tryParse(tok.substring(2)) ?? commits;
            } else if (tok.startsWith('t=')) {
              tick = int.tryParse(tok.substring(2)) ?? tick;
            }
          }
        }
        if (commits <= 0) continue;
        final key = '$code\t$word';
        final old = byKey[key];
        if (old == null) {
          byKey[key] = LearnedWordEntry(
            code: code,
            word: word,
            commits: commits,
            tick: tick,
          );
        } else if (commits > old.commits || tick > old.tick) {
          byKey[key] = LearnedWordEntry(
            code: code,
            word: word,
            commits: commits > old.commits ? commits : old.commits,
            tick: tick > old.tick ? tick : old.tick,
          );
        }
      }
    }
  }
  final list = byKey.values.toList()
    ..sort((a, b) {
      if (a.commits != b.commits) return b.commits.compareTo(a.commits);
      return b.tick.compareTo(a.tick);
    });
  return limit > 0 && list.length > limit ? list.sublist(0, limit) : list;
}

bool deleteLearnedWord(String userDir, String code, String word) {
  if (userDir.trim().isEmpty || code.trim().isEmpty || word.trim().isEmpty) {
    return false;
  }
  try {
    final cleanupDir = Directory('$userDir/sync/zime_cleanup');
    cleanupDir.createSync(recursive: true);
    final tick = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final tombstone =
        '# Rime user dictionary\n'
        '#@/db_name\trime_ice\n'
        '#@/db_type\tuserdb\n'
        '#@/rime_version\t1.11.2\n'
        '#@/tick\t$tick\n'
        '#@/user_id\tzime_cleanup\n'
        '${code.trim()} \t${word.trim()}\tc=-1 d=0 t=$tick\n';
    File('${cleanupDir.path}/rime_ice.userdb.txt').writeAsStringSync(tombstone);
    return true;
  } catch (_) {
    return false;
  }
}
