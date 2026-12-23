class LogFileInfo {
  const LogFileInfo({
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  final String name;
  final int sizeBytes;
  final int modifiedAt;

  factory LogFileInfo.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return LogFileInfo(
      name: map['name'] is String ? map['name']! as String : '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      modifiedAt: (map['modifiedAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class LogViewerData {
  const LogViewerData({required this.directory, required this.files});

  final String directory;
  final List<LogFileInfo> files;

  factory LogViewerData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final filesRaw = map['files'];
    return LogViewerData(
      directory: map['directory'] is String ? map['directory']! as String : '',
      files: filesRaw is List
          ? filesRaw.map(LogFileInfo.fromMap).toList()
          : const [],
    );
  }
}

class LogFileContent {
  const LogFileContent({
    required this.name,
    required this.lines,
    required this.truncated,
  });

  final String name;
  final List<String> lines;
  final bool truncated;

  factory LogFileContent.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final linesRaw = map['lines'];
    return LogFileContent(
      name: map['name'] is String ? map['name']! as String : '',
      lines: linesRaw is List
          ? linesRaw.map((line) => line?.toString() ?? '').toList()
          : const [],
      truncated: map['truncated'] == true,
    );
  }
}
