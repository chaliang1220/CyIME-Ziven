import 'dart:io';

class RimeSchemaOption {
  final String id;
  final String name;

  const RimeSchemaOption({required this.id, required this.name});
}

String _unquoteYamlScalar(String raw) {
  var v = raw.trim();
  if (v.length >= 2 &&
      ((v.startsWith('"') && v.endsWith('"')) ||
          (v.startsWith("'") && v.endsWith("'")))) {
    v = v.substring(1, v.length - 1);
  }
  return v.trim();
}

RimeSchemaOption? parseRimeSchemaYaml(String content) {
  var inSchema = false;
  String? id;
  String? name;
  for (final rawLine in content.split(RegExp(r'\r?\n'))) {
    final line = rawLine.replaceFirst(RegExp(r'\s+#.*$'), '');
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final indent = line.length - line.trimLeft().length;
    if (!inSchema) {
      if (indent == 0 && line.trim() == 'schema:') {
        inSchema = true;
      }
      continue;
    }
    if (indent == 0) break;
    if (indent > 2) continue;
    final match = RegExp(r'^\s{2}(schema_id|name):\s*(.+?)\s*$').firstMatch(line);
    if (match == null) continue;
    final key = match.group(1);
    final value = _unquoteYamlScalar(match.group(2)!);
    if (key == 'schema_id') {
      id = value;
    } else if (key == 'name') {
      name = value;
    }
  }
  if (id == null || id.isEmpty || name == null || name.isEmpty) return null;
  return RimeSchemaOption(id: id, name: name);
}

List<RimeSchemaOption> loadRimeSchemas({
  required String sharedDataDir,
  String? userDataDir,
}) {
  final byId = <String, RimeSchemaOption>{};
  void scan(String dir) {
    final directory = Directory(dir);
    if (!directory.existsSync()) return;
    List<FileSystemEntity> entries;
    try {
      entries = directory.listSync();
    } catch (_) {
      return;
    }
    for (final entry in entries) {
      if (entry is! File) continue;
      final path = entry.path;
      if (!path.endsWith('.schema.yaml')) continue;
      try {
        final parsed = parseRimeSchemaYaml(entry.readAsStringSync());
        if (parsed != null) byId[parsed.id] = parsed;
      } catch (_) {}
    }
  }

  scan(sharedDataDir);
  if (userDataDir != null && userDataDir.trim().isNotEmpty) {
    scan(userDataDir);
  }
  final list = byId.values.toList()
    ..sort((a, b) {
      if (a.id == 'rime_ice') return -1;
      if (b.id == 'rime_ice') return 1;
      return a.name.compareTo(b.name);
    });
  return list;
}
