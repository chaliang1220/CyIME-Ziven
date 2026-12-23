class StorageCategory {
  const StorageCategory({
    required this.id,
    required this.title,
    required this.description,
    required this.sizeBytes,
    required this.clearable,
    required this.navigable,
  });

  final String id;
  final String title;
  final String description;
  final int sizeBytes;
  final bool clearable;
  final bool navigable;

  factory StorageCategory.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return StorageCategory(
      id: map['id'] is String ? map['id']! as String : '',
      title: map['title'] is String ? map['title']! as String : '',
      description: map['description'] is String
          ? map['description']! as String
          : '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      clearable: map['clearable'] == true,
      navigable: map['navigable'] == true,
    );
  }
}

class StorageProcessUse {
  const StorageProcessUse({
    required this.processName,
    required this.title,
    required this.pssBytes,
    required this.isVoice,
  });

  final String processName;
  final String title;
  final int pssBytes;
  final bool isVoice;

  factory StorageProcessUse.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return StorageProcessUse(
      processName: map['processName'] is String
          ? map['processName']! as String
          : '',
      title: map['title'] is String ? map['title']! as String : '',
      pssBytes: (map['pssBytes'] as num?)?.toInt() ?? 0,
      isVoice: map['isVoice'] == true,
    );
  }
}

class StorageMemorySnapshot {
  const StorageMemorySnapshot({
    required this.processes,
    required this.availBytes,
    required this.totalBytes,
    required this.lowMemory,
    required this.apkBytes,
  });

  final List<StorageProcessUse> processes;
  final int? availBytes;
  final int? totalBytes;
  final bool lowMemory;
  final int? apkBytes;

  int get totalPss => processes.fold(0, (sum, item) => sum + item.pssBytes);

  StorageProcessUse? get voice {
    for (final process in processes) {
      if (process.isVoice) return process;
    }
    return null;
  }

  static StorageMemorySnapshot? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final processesRaw = map['processes'];
    return StorageMemorySnapshot(
      processes: processesRaw is List
          ? processesRaw.map(StorageProcessUse.fromMap).toList()
          : const [],
      availBytes: (map['availBytes'] as num?)?.toInt(),
      totalBytes: (map['totalBytes'] as num?)?.toInt(),
      lowMemory: map['lowMemory'] == true,
      apkBytes: (map['apkBytes'] as num?)?.toInt(),
    );
  }
}

class StorageSpaceData {
  const StorageSpaceData({required this.categories, required this.memory});

  final List<StorageCategory> categories;
  final StorageMemorySnapshot? memory;

  factory StorageSpaceData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final categoriesRaw = map['categories'];
    return StorageSpaceData(
      categories: categoriesRaw is List
          ? categoriesRaw.map(StorageCategory.fromMap).toList()
          : const [],
      memory: StorageMemorySnapshot.fromMap(map['memory']),
    );
  }
}

class StorageClearResult {
  const StorageClearResult({
    required this.message,
    required this.categories,
    required this.memory,
  });

  final String message;
  final List<StorageCategory> categories;
  final StorageMemorySnapshot? memory;

  factory StorageClearResult.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final categoriesRaw = map['categories'];
    return StorageClearResult(
      message: map['message'] is String ? map['message']! as String : '',
      categories: categoriesRaw is List
          ? categoriesRaw.map(StorageCategory.fromMap).toList()
          : const [],
      memory: StorageMemorySnapshot.fromMap(map['memory']),
    );
  }
}

class StorageReleaseVoiceResult {
  const StorageReleaseVoiceResult({
    required this.message,
    required this.memory,
  });

  final String message;
  final StorageMemorySnapshot? memory;

  factory StorageReleaseVoiceResult.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    return StorageReleaseVoiceResult(
      message: map['message'] is String ? map['message']! as String : '',
      memory: StorageMemorySnapshot.fromMap(map['memory']),
    );
  }
}
