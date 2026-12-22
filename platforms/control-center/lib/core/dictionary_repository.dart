import 'dart:convert';
import 'dart:io';

import 'zime_paths.dart';

class CellDictionaryInfo {
  final String id;
  final String name;
  final String category;
  final bool isBuiltin;
  final int entryCount;
  final bool enabled;

  const CellDictionaryInfo({
    required this.id,
    required this.name,
    required this.category,
    required this.isBuiltin,
    required this.entryCount,
    required this.enabled,
  });
}

class DictionaryCatalog {
  final List<CellDictionaryInfo> items;
  final String? manifestPath;
  final String sharedDataDir;
  final bool fromManifest;

  const DictionaryCatalog({
    required this.items,
    required this.manifestPath,
    required this.sharedDataDir,
    required this.fromManifest,
  });

  List<CellDictionaryInfo> get builtins =>
      items.where((e) => e.isBuiltin).toList();
  List<CellDictionaryInfo> get customs =>
      items.where((e) => !e.isBuiltin).toList();

  int get totalEntries => items.fold<int>(0, (sum, e) => sum + e.entryCount);
  int get enabledCount => items.where((e) => e.enabled).length;

  List<String> get categories {
    final out = <String>[];
    for (final item in items) {
      if (!out.contains(item.category)) out.add(item.category);
    }
    return out;
  }
}

DictionaryCatalog loadDictionaryCatalog(
  String userDir, {
  String? sharedDataDir,
}) {
  final sharedDir = sharedDataDir ?? ZimePaths.resolveSharedDataDir();
  final overrideManifest = '$sharedDir/manifest.json';
  final manifestPath = File(overrideManifest).existsSync()
      ? overrideManifest
      : ZimePaths.resolveManifestPath();
  final manifestEntries = loadBuiltinDictionaryManifest(manifestPath);
  final enabledIds = readEnabledDictionaryIds(userDir);
  final items = <CellDictionaryInfo>[];

  if (manifestEntries.isNotEmpty) {
    for (final entry in manifestEntries) {
      final id = entry.macId;
      final path = '$sharedDir/$id.dict.yaml';
      final file = File(path);
      if (!file.existsSync()) continue;
      items.add(
        CellDictionaryInfo(
          id: id,
          name: entry.name,
          category: entry.category,
          isBuiltin: true,
          entryCount: countDictEntries(path),
          enabled: enabledIds.contains(id),
        ),
      );
    }
  }

  final userDirEntity = Directory(userDir);
  if (userDirEntity.existsSync()) {
    final files = <File>[];
    for (final entity in userDirEntity.listSync()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        if (name.startsWith('cell_custom_') && name.endsWith('.dict.yaml')) {
          files.add(entity);
        }
      }
    }
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      final id = name.substring(0, name.length - '.dict.yaml'.length);
      final displayName =
          extractDisplayName(file) ?? id.replaceFirst('cell_custom_', '');
      items.add(
        CellDictionaryInfo(
          id: id,
          name: displayName,
          category: '自定义与同步词库',
          isBuiltin: false,
          entryCount: countDictEntries(file.path),
          enabled: enabledIds.contains(id),
        ),
      );
    }
  }

  return DictionaryCatalog(
    items: items,
    manifestPath: manifestPath,
    sharedDataDir: sharedDir,
    fromManifest: manifestEntries.isNotEmpty,
  );
}

class BuiltinDictionaryManifestEntry {
  final String macId;
  final String androidId;
  final String name;
  final String category;

  const BuiltinDictionaryManifestEntry({
    required this.macId,
    required this.androidId,
    required this.name,
    required this.category,
  });
}

List<BuiltinDictionaryManifestEntry> loadBuiltinDictionaryManifest(
  String? path,
) {
  if (path == null) return const [];
  try {
    final decoded =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final list =
        decoded['builtin_cell_dictionaries'] as List<dynamic>? ?? const [];
    final out = <BuiltinDictionaryManifestEntry>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final macId = (raw['mac_id'] ?? '').toString();
      if (macId.isEmpty) continue;
      out.add(
        BuiltinDictionaryManifestEntry(
          macId: macId,
          androidId: (raw['android_id'] ?? macId.replaceFirst('cell_', ''))
              .toString(),
          name: (raw['name'] ?? macId).toString(),
          category: (raw['category'] ?? '内置词库').toString(),
        ),
      );
    }
    return out;
  } catch (_) {
    return const [];
  }
}

List<String> readEnabledDictionaryIds(String userDir) {
  final file = File('$userDir/rime_ice.dict.yaml');
  if (!file.existsSync()) return const [];
  final out = <String>[];
  try {
    final lines = const LineSplitter().convert(file.readAsStringSync());
    var inImports = false;
    for (final line in lines) {
      final trimmed = line.trim();
      if (!inImports) {
        if (trimmed == 'import_tables:') inImports = true;
        continue;
      }
      if (trimmed.startsWith('- ')) {
        final id = trimmed.substring(2).trim();
        if (id.contains('/')) continue;
        final normalized = id.startsWith('cell_') ? id : 'cell_builtin_$id';
        if (!out.contains(normalized)) out.add(normalized);
      } else if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      } else {
        break;
      }
    }
  } catch (_) {}
  return out;
}

/// Mirrors macOS `CellDictionaryManager.applyEnabledDictionaries`: rebuilds the managed
/// `rime_ice.dict.yaml` import_tables override, or removes it when nothing is enabled.
bool saveEnabledDictionaryIds(
  String userDir,
  List<String> enabledIds, {
  String? sharedDataDir,
}) {
  try {
    final sharedDir = sharedDataDir ?? ZimePaths.resolveSharedDataDir();
    final valid = <String>[];
    for (final raw in enabledIds) {
      final id = raw.trim();
      if (id.isEmpty || valid.contains(id)) continue;
      final inShared = File('$sharedDir/$id.dict.yaml').existsSync();
      final inUser = File('$userDir/$id.dict.yaml').existsSync();
      if (inShared || inUser) valid.add(id);
    }
    final overrideFile = File('$userDir/rime_ice.dict.yaml');
    if (valid.isEmpty) {
      if (overrideFile.existsSync()) overrideFile.deleteSync();
      return true;
    }
    final lines = <String>[
      '# Rime dictionary (managed by ZIME)',
      '# encoding: utf-8',
      '---',
      'name: rime_ice',
      'version: "zime-cells"',
      'import_tables:',
      '  - cn_dicts/8105',
      '  - cn_dicts/base',
      '  - cn_dicts/ext',
      '  - cn_dicts/tencent',
      '  - cn_dicts/others',
      for (final id in valid) '  - $id',
      '...',
      '',
    ];
    Directory(userDir).createSync(recursive: true);
    overrideFile.writeAsStringSync(lines.join('\n'), flush: true);
    return true;
  } catch (_) {
    return false;
  }
}

/// Imports a `.dict.yaml` or tab-separated `.txt` file as `cell_custom_<slug>.dict.yaml`.
CellDictionaryInfo importCustomDictionary(String userDir, String sourcePath) {
  final source = File(sourcePath);
  if (!source.existsSync()) {
    throw const FormatException('源文件不存在');
  }
  final raw = source.readAsStringSync();
  var baseName = source.uri.pathSegments.isNotEmpty
      ? source.uri.pathSegments.last
      : source.path.split(Platform.pathSeparator).last;
  if (baseName.endsWith('.dict.yaml')) {
    baseName = baseName.substring(0, baseName.length - '.dict.yaml'.length);
  } else if (baseName.endsWith('.yaml')) {
    baseName = baseName.substring(0, baseName.length - '.yaml'.length);
  } else {
    final dot = baseName.lastIndexOf('.');
    if (dot > 0) baseName = baseName.substring(0, dot);
  }
  if (baseName.trim().isEmpty) baseName = 'custom';
  final id = 'cell_custom_${sanitizeDictSlug(baseName)}';
  final normalized = normalizeRimeDictYaml(
    id: id,
    displayName: baseName,
    content: raw,
  );
  final dest = File('$userDir/$id.dict.yaml');
  Directory(userDir).createSync(recursive: true);
  dest.writeAsStringSync(normalized, flush: true);
  return CellDictionaryInfo(
    id: id,
    name: baseName,
    category: '自定义与同步词库',
    isBuiltin: false,
    entryCount: countDictEntries(dest.path),
    enabled: readEnabledDictionaryIds(userDir).contains(id),
  );
}

String sanitizeDictSlug(String raw) {
  final buf = StringBuffer();
  for (final rune in raw.runes) {
    final ch = String.fromCharCode(rune);
    final isAllowed = RegExp(r'[A-Za-z0-9_-]').hasMatch(ch);
    buf.write(isAllowed ? ch : '_');
  }
  final trimmed = buf.toString().replaceAll(RegExp(r'^_+|_+$'), '');
  if (trimmed.isEmpty) {
    final hash = _fnv1a(raw) % 100000;
    return '$hash';
  }
  return trimmed.length > 40 ? trimmed.substring(0, 40) : trimmed;
}

int _fnv1a(String input) {
  var hash = 0x811c9dc5;
  for (final code in input.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

String normalizeRimeDictYaml({
  required String id,
  required String displayName,
  required String content,
}) {
  final lines = const LineSplitter().convert(content.replaceAll('\r\n', '\n'));
  var bodyStart = 0;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].trim() == '...') {
      bodyStart = i + 1;
      break;
    }
  }
  final body = <String>[];
  for (var i = bodyStart; i < lines.length; i++) {
    final trimmed = lines[i].trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    body.add(trimmed);
  }
  if (!body.any((line) => line.contains('\t'))) {
    throw const FormatException(
      '未识别到词条：每行需为「词条<TAB>编码[<TAB>权重]」，或导入完整 Rime 词库',
    );
  }
  final out = <String>[
    '# ZIME_DISPLAY_NAME: $displayName',
    '---',
    'name: $id',
    'version: "1"',
    'sort: by_weight',
    'use_preset_vocabulary: false',
    '...',
    ...body,
    '',
  ];
  return out.join('\n');
}

String? extractDisplayName(File file) {
  try {
    final lines = const LineSplitter().convert(file.readAsStringSync());
    for (final line in lines.take(5)) {
      if (line.startsWith('# ZIME_DISPLAY_NAME: ')) {
        final name = line.substring('# ZIME_DISPLAY_NAME: '.length).trim();
        if (name.isNotEmpty) return name;
      }
    }
  } catch (_) {}
  return null;
}

int countDictEntries(String path) {
  final file = File(path);
  if (!file.existsSync()) return 0;
  var inBody = false;
  var count = 0;
  try {
    final lines = const LineSplitter().convert(file.readAsStringSync());
    for (final line in lines) {
      if (!inBody) {
        if (line.trim() == '...') inBody = true;
        continue;
      }
      final t = line.trim();
      if (t.isNotEmpty && !t.startsWith('#') && line.contains('\t')) {
        count++;
      }
    }
  } catch (_) {}
  return count;
}
