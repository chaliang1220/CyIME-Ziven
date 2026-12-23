class SchemaApplyStatusData {
  const SchemaApplyStatusData({required this.text, required this.isError});

  final String text;
  final bool isError;
}

class SchemaEntryData {
  const SchemaEntryData({
    required this.id,
    required this.name,
    required this.version,
    required this.author,
    required this.resourceLabel,
    required this.languageId,
    required this.languageName,
    required this.profileSummary,
    required this.languageAssignable,
    required this.languageChosen,
    required this.languageActionLabel,
    required this.description,
    required this.isCompiled,
    required this.listedWhenOff,
    required this.isBuiltIn,
    required this.enabled,
    required this.isCurrent,
    required this.status,
  });

  final String id;
  final String name;
  final String version;
  final String author;
  final String resourceLabel;
  final String languageId;
  final String languageName;
  final String profileSummary;
  final bool languageAssignable;
  final bool languageChosen;
  final String languageActionLabel;
  final String? description;
  final bool isCompiled;
  final bool listedWhenOff;
  final bool isBuiltIn;
  final bool enabled;
  final bool isCurrent;
  final SchemaApplyStatusData? status;

  static String _string(Object? value, [String fallback = '']) =>
      value is String ? value : fallback;

  static String? _optionalString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static SchemaApplyStatusData? _status(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String || text.isEmpty) return null;
    return SchemaApplyStatusData(text: text, isError: raw['isError'] == true);
  }

  static SchemaEntryData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return SchemaEntryData(
      id: id,
      name: _string(map['name'], id),
      version: _string(map['version']),
      author: _string(map['author']),
      resourceLabel: _string(map['resourceLabel'], id),
      languageId: _string(map['languageId']),
      languageName: _string(map['languageName']),
      profileSummary: _string(map['profileSummary']),
      languageAssignable: map['languageAssignable'] == true,
      languageChosen: map['languageChosen'] == true,
      languageActionLabel: _string(map['languageActionLabel'], '选择语言'),
      description: _optionalString(map['description']),
      isCompiled: map['isCompiled'] == true,
      listedWhenOff: map['listedWhenOff'] == true,
      isBuiltIn: map['isBuiltIn'] == true,
      enabled: map['enabled'] == true,
      isCurrent: map['isCurrent'] == true,
      status: _status(map['status']),
    );
  }

  static List<SchemaEntryData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <SchemaEntryData>[];
    for (final item in raw) {
      final entry = fromMap(item);
      if (entry != null) result.add(entry);
    }
    return result;
  }
}

class SchemaMissingProblemData {
  const SchemaMissingProblemData({required this.id, required this.reason});

  final String id;
  final String reason;

  static SchemaMissingProblemData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    return SchemaMissingProblemData(
      id: id,
      reason: raw['reason'] is String ? raw['reason'] as String : '',
    );
  }

  static List<SchemaMissingProblemData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <SchemaMissingProblemData>[];
    for (final item in raw) {
      final problem = fromMap(item);
      if (problem != null) result.add(problem);
    }
    return result;
  }
}

class SchemaPackageData {
  const SchemaPackageData({
    required this.packageId,
    required this.displayName,
    required this.version,
    required this.installed,
    required this.downloaded,
    required this.schemaCount,
    required this.fileCount,
    required this.missingPunctuation,
  });

  final String packageId;
  final String displayName;
  final String version;
  final bool installed;
  final bool downloaded;
  final int schemaCount;
  final int fileCount;
  final bool missingPunctuation;

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static SchemaPackageData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['packageId'];
    if (id is! String || id.isEmpty) return null;
    return SchemaPackageData(
      packageId: id,
      displayName: map['displayName'] is String
          ? map['displayName'] as String
          : id,
      version: map['version'] is String ? map['version'] as String : '',
      installed: map['installed'] == true,
      downloaded: map['downloaded'] == true,
      schemaCount: _int(map['schemaCount']),
      fileCount: _int(map['fileCount']),
      missingPunctuation: map['missingPunctuation'] == true,
    );
  }

  static List<SchemaPackageData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <SchemaPackageData>[];
    for (final item in raw) {
      final pkg = fromMap(item);
      if (pkg != null) result.add(pkg);
    }
    return result;
  }
}

class SchemaConflictFileData {
  const SchemaConflictFileData({
    required this.fileName,
    required this.userConfig,
  });

  final String fileName;
  final bool userConfig;

  static SchemaConflictFileData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final fileName = raw['fileName'];
    if (fileName is! String || fileName.isEmpty) return null;
    return SchemaConflictFileData(
      fileName: fileName,
      userConfig: raw['userConfig'] == true,
    );
  }
}

class SchemaConflictData {
  const SchemaConflictData({
    required this.packageId,
    required this.files,
    required this.schemeIds,
    required this.canKeepUserConfig,
  });

  final String packageId;
  final List<SchemaConflictFileData> files;
  final List<String> schemeIds;
  final bool canKeepUserConfig;

  static List<SchemaConflictFileData> _files(Object? raw) {
    if (raw is! List) return const [];
    final result = <SchemaConflictFileData>[];
    for (final item in raw) {
      final file = SchemaConflictFileData.fromMap(item);
      if (file != null) result.add(file);
    }
    return result;
  }

  static SchemaConflictData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final packageId = raw['packageId'];
    if (packageId is! String || packageId.isEmpty) return null;
    final rawSchemeIds = raw['schemeIds'];
    return SchemaConflictData(
      packageId: packageId,
      files: _files(raw['files']),
      schemeIds: rawSchemeIds is List
          ? rawSchemeIds.whereType<String>().toList()
          : const [],
      canKeepUserConfig: raw['canKeepUserConfig'] == true,
    );
  }
}

class SchemaLanguageChoiceData {
  const SchemaLanguageChoiceData({required this.id, required this.name});

  final String id;
  final String name;

  static SchemaLanguageChoiceData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    return SchemaLanguageChoiceData(
      id: id,
      name: raw['name'] is String ? raw['name'] as String : id,
    );
  }

  static List<SchemaLanguageChoiceData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <SchemaLanguageChoiceData>[];
    for (final item in raw) {
      final choice = fromMap(item);
      if (choice != null) result.add(choice);
    }
    return result;
  }
}

class SchemaSettingsData {
  const SchemaSettingsData({
    required this.enabledRows,
    required this.disabledSchemas,
    required this.currentSchema,
    required this.enabledIds,
    required this.installedSchemaIds,
    required this.problems,
    required this.missingProblems,
    required this.deployReport,
    required this.isApplying,
    required this.isDeploying,
    required this.packages,
    required this.packagesLoading,
    required this.installingId,
    required this.conflict,
    required this.importReport,
    required this.importWarningDismissed,
    required this.languageChoices,
    required this.unspecifiedLanguageId,
    required this.unspecifiedLanguageName,
    required this.toast,
  });

  final List<SchemaEntryData> enabledRows;
  final List<SchemaEntryData> disabledSchemas;
  final String currentSchema;
  final List<String> enabledIds;
  final List<String> installedSchemaIds;
  final Map<String, String> problems;
  final List<SchemaMissingProblemData> missingProblems;
  final String? deployReport;
  final bool isApplying;
  final bool isDeploying;
  final List<SchemaPackageData> packages;
  final bool packagesLoading;
  final String? installingId;
  final SchemaConflictData? conflict;
  final String? importReport;
  final bool importWarningDismissed;
  final List<SchemaLanguageChoiceData> languageChoices;
  final String unspecifiedLanguageId;
  final String unspecifiedLanguageName;
  final String? toast;

  static String? _optionalString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const {};
    final result = <String, String>{};
    for (final entry in raw.entries) {
      if (entry.key is String && entry.value is String) {
        result[entry.key as String] = entry.value as String;
      }
    }
    return result;
  }

  factory SchemaSettingsData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final rawEnabled = map['enabledIds'];
    final rawInstalled = map['installedSchemaIds'];
    return SchemaSettingsData(
      enabledRows: SchemaEntryData.listFrom(map['enabledRows']),
      disabledSchemas: SchemaEntryData.listFrom(map['disabledSchemas']),
      currentSchema: map['currentSchema'] is String
          ? map['currentSchema'] as String
          : '',
      enabledIds: rawEnabled is List
          ? rawEnabled.whereType<String>().toList()
          : const [],
      installedSchemaIds: rawInstalled is List
          ? rawInstalled.whereType<String>().toList()
          : const [],
      problems: _stringMap(map['problems']),
      missingProblems: SchemaMissingProblemData.listFrom(
        map['missingProblems'],
      ),
      deployReport: _optionalString(map['deployReport']),
      isApplying: map['isApplying'] == true,
      isDeploying: map['isDeploying'] == true,
      packages: SchemaPackageData.listFrom(map['packages']),
      packagesLoading: map['packagesLoading'] == true,
      installingId: _optionalString(map['installingId']),
      conflict: SchemaConflictData.fromMap(map['conflict']),
      importReport: _optionalString(map['importReport']),
      importWarningDismissed: map['importWarningDismissed'] == true,
      languageChoices: SchemaLanguageChoiceData.listFrom(
        map['languageChoices'],
      ),
      unspecifiedLanguageId: map['unspecifiedLanguageId'] is String
          ? map['unspecifiedLanguageId'] as String
          : 'unspecified',
      unspecifiedLanguageName: map['unspecifiedLanguageName'] is String
          ? map['unspecifiedLanguageName'] as String
          : '未指定',
      toast: _optionalString(map['toast']),
    );
  }
}
