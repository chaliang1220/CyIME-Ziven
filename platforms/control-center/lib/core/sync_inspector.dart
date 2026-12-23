import 'dart:io';

class SyncNodeSummary {
  final String name;
  final String path;
  final bool isPeer;
  final bool isLocal;
  final int fileCount;
  final int totalBytes;
  final DateTime? latestModified;
  final List<String> files;

  const SyncNodeSummary({
    required this.name,
    required this.path,
    required this.isPeer,
    this.isLocal = false,
    required this.fileCount,
    required this.totalBytes,
    required this.latestModified,
    required this.files,
  });
}

class SyncOverview {
  final String syncDir;
  final bool exists;
  final List<SyncNodeSummary> nodes;
  final String? error;

  const SyncOverview({
    required this.syncDir,
    required this.exists,
    required this.nodes,
    this.error,
  });
}

String? _readLocalInstallationId(String userDir) {
  final file = File('$userDir/installation.yaml');
  if (!file.existsSync()) return null;
  try {
    for (final line in file.readAsLinesSync()) {
      final m = RegExp(r'^\s*installation_id\s*:\s*"?([^"#\s]+)"?').firstMatch(line);
      if (m != null) return m.group(1)?.trim();
    }
  } catch (_) {}
  return null;
}

/// Safely deletes a non-local sync node snapshot directory under `<userDir>/sync/`
/// and cascades deletion to its matching peer typing stats file under `<userDir>/typing_stats_peers/`.
String? deleteSyncNodeDirectory(String userDir, String nodeName) {
  final clean = nodeName.trim();
  if (clean.isEmpty || clean.contains('/') || clean.contains('\\') || clean == '.' || clean == '..') {
    return '无效的节点目录名';
  }
  final localId = _readLocalInstallationId(userDir);
  if (localId != null && clean == localId) {
    return '不能删除本机主同步目录';
  }
  final target = Directory('$userDir/sync/$clean');
  try {
    if (target.existsSync()) {
      target.deleteSync(recursive: true);
    }
    // 联动清理输入统计里对应的对端节点文件（如 peer_android-xxx -> typing_stats_peers/android-xxx.txt）
    final peerId = clean.startsWith('peer_') ? clean.substring('peer_'.length) : clean;
    for (final candidate in {clean, peerId}) {
      if (candidate.isEmpty) continue;
      final statsFile = File('$userDir/typing_stats_peers/$candidate.txt');
      if (statsFile.existsSync()) {
        statsFile.deleteSync();
      }
    }
    return null;
  } catch (e) {
    return '删除失败：$e';
  }
}

/// Scans the real on-disk `sync/` workspace shared by macOS and Android devices.
SyncOverview inspectSyncWorkspace(String userDir) {
  final syncDir = '$userDir/sync';
  final dir = Directory(syncDir);
  if (!dir.existsSync()) {
    return SyncOverview(syncDir: syncDir, exists: false, nodes: const []);
  }
  final localId = _readLocalInstallationId(userDir);
  final nodes = <SyncNodeSummary>[];
  try {
    for (final entity in dir.listSync()) {
      if (entity is! Directory) continue;
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      var fileCount = 0;
      var totalBytes = 0;
      DateTime? latest;
      final files = <String>[];
      for (final child in entity.listSync()) {
        if (child is! File) continue;
        fileCount++;
        try {
          final stat = child.statSync();
          totalBytes += stat.size;
          final modified = stat.modified;
          if (latest == null || modified.isAfter(latest)) latest = modified;
          final fname = child.uri.pathSegments.last;
          if (files.length < 6) files.add(fname);
        } catch (_) {}
      }
      nodes.add(SyncNodeSummary(
        name: name,
        path: entity.path,
        isPeer: name.startsWith('peer_'),
        isLocal: localId != null && name == localId,
        fileCount: fileCount,
        totalBytes: totalBytes,
        latestModified: latest,
        files: files,
      ));
    }
  } catch (e) {
    return SyncOverview(syncDir: syncDir, exists: true, nodes: const [], error: '$e');
  }
  nodes.sort((a, b) {
    final at = a.latestModified;
    final bt = b.latestModified;
    if (at == null && bt == null) return a.name.compareTo(b.name);
    if (at == null) return 1;
    if (bt == null) return -1;
    return bt.compareTo(at);
  });
  return SyncOverview(syncDir: syncDir, exists: true, nodes: nodes);
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}
