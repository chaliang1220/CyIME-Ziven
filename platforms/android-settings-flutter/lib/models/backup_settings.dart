class BackupSettingsData {
  const BackupSettingsData({
    required this.includePersonal,
    required this.includeClipboardHistory,
    required this.webdavConfigured,
  });

  final bool includePersonal;
  final bool includeClipboardHistory;
  final bool webdavConfigured;

  factory BackupSettingsData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return BackupSettingsData(
      includePersonal: map['includePersonal'] == true,
      includeClipboardHistory: map['includeClipboardHistory'] == true,
      webdavConfigured: map['webdavConfigured'] == true,
    );
  }
}

class BackupPortablePlan {
  const BackupPortablePlan({
    required this.token,
    required this.hasInput,
    required this.hasDisplay,
    required this.hasPersonal,
    required this.cellCount,
    required this.phraseCount,
    required this.databaseCount,
    required this.hasLearning,
    required this.skipped,
  });

  final String token;
  final bool hasInput;
  final bool hasDisplay;
  final bool hasPersonal;
  final int cellCount;
  final int phraseCount;
  final int databaseCount;
  final bool hasLearning;
  final int skipped;

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  factory BackupPortablePlan.fromMap(Object? raw, {String? token}) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final rawToken = map['token'];
    return BackupPortablePlan(
      token: token ?? (rawToken is String ? rawToken : ''),
      hasInput: map['hasInput'] == true,
      hasDisplay: map['hasDisplay'] == true,
      hasPersonal: map['hasPersonal'] == true,
      cellCount: _int(map['cellCount']),
      phraseCount: _int(map['phraseCount']),
      databaseCount: _int(map['databaseCount']),
      hasLearning: map['hasLearning'] == true,
      skipped: _int(map['skipped']),
    );
  }
}

class BackupImportResult {
  const BackupImportResult({
    required this.kind,
    required this.token,
    required this.message,
    required this.plan,
  });

  final String kind;
  final String? token;
  final String? message;
  final BackupPortablePlan? plan;

  bool get isZip => kind == 'zip' && token != null;
  bool get isKeys => kind == 'keys' && token != null;
  bool get isPortable => kind == 'portable' && token != null && plan != null;

  factory BackupImportResult.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final kind = map['kind'] is String ? map['kind']! as String : 'none';
    final rawToken = map['token'];
    final token = rawToken is String && rawToken.isNotEmpty ? rawToken : null;
    final message =
        map['message'] is String && (map['message']! as String).isNotEmpty
        ? map['message']! as String
        : null;
    return BackupImportResult(
      kind: kind,
      token: token,
      message: message,
      plan: kind == 'portable'
          ? BackupPortablePlan.fromMap(map, token: token)
          : null,
    );
  }
}
