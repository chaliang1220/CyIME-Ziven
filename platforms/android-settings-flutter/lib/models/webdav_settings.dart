class WebDavSettingsData {
  const WebDavSettingsData({
    required this.url,
    required this.user,
    required this.password,
    required this.folder,
    required this.passphrase,
    required this.configured,
    required this.includePersonal,
    required this.includeClipboardHistory,
  });

  final String url;
  final String user;
  final String password;
  final String folder;
  final String passphrase;
  final bool configured;
  final bool includePersonal;
  final bool includeClipboardHistory;

  factory WebDavSettingsData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    String text(String key) => map[key] is String ? map[key]! as String : '';
    final folder = text('folder');
    return WebDavSettingsData(
      url: text('url'),
      user: text('user'),
      password: text('password'),
      folder: folder.isEmpty ? 'ZIME' : folder,
      passphrase: text('passphrase'),
      configured: map['configured'] == true,
      includePersonal: map['includePersonal'] == true,
      includeClipboardHistory: map['includeClipboardHistory'] == true,
    );
  }
}

class WebDavBackupEntry {
  const WebDavBackupEntry({
    required this.name,
    required this.size,
    required this.modifiedAt,
  });

  final String name;
  final int size;
  final int modifiedAt;

  bool get isPortableJson => name.toLowerCase().endsWith('.json');

  factory WebDavBackupEntry.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return WebDavBackupEntry(
      name: map['name'] is String ? map['name']! as String : '',
      size: (map['size'] as num?)?.toInt() ?? -1,
      modifiedAt: (map['modifiedAt'] as num?)?.toInt() ?? 0,
    );
  }

  static List<WebDavBackupEntry> listFrom(Object? raw) {
    if (raw is! List) return const [];
    return raw.map(WebDavBackupEntry.fromMap).toList();
  }
}

class WebDavPortablePlan {
  const WebDavPortablePlan({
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

  factory WebDavPortablePlan.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return WebDavPortablePlan(
      token: map['token'] is String ? map['token']! as String : '',
      hasInput: map['hasInput'] == true,
      hasDisplay: map['hasDisplay'] == true,
      hasPersonal: map['hasPersonal'] == true,
      cellCount: (map['cellCount'] as num?)?.toInt() ?? 0,
      phraseCount: (map['phraseCount'] as num?)?.toInt() ?? 0,
      databaseCount: (map['databaseCount'] as num?)?.toInt() ?? 0,
      hasLearning: map['hasLearning'] == true,
      skipped: (map['skipped'] as num?)?.toInt() ?? 0,
    );
  }
}
