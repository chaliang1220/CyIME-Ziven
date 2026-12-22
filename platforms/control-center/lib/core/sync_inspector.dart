import 'dart:io';

class SyncNodeSummary {
  final String name;
  final String path;
  final bool isPeer;
  final int fileCount;
  final int totalBytes;
  final DateTime? latestModified;
  final List<String> files;

  const SyncNodeSummary({
    required this.name,
    required this.path,
    required this.isPeer,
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

/// Scans the real on-disk `sync/` workspace shared by macOS and Android devices.
SyncOverview inspectSyncWorkspace(String userDir) {
  final syncDir = '$userDir/sync';
  final dir = Directory(syncDir);
  if (!dir.existsSync()) {
    return SyncOverview(syncDir: syncDir, exists: false, nodes: const []);
  }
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
