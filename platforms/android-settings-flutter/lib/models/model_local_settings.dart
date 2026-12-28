class ModelLocalModelData {
  const ModelLocalModelData({
    required this.id,
    required this.name,
    required this.categoryLabel,
    required this.detail,
    required this.canDelete,
    required this.deleteNote,
    this.installed = true,
    this.role = '',
    this.purpose = '',
    this.tracked = false,
    this.lastResult = 0,
  });

  final String id;
  final String name;
  final String categoryLabel;
  final String detail;
  final bool canDelete;
  final String? deleteNote;
  final bool installed;
  final String role;
  final String purpose;
  final bool tracked;
  final int lastResult;

  static ModelLocalModelData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    final deleteNote = raw['deleteNote'];
    return ModelLocalModelData(
      id: id,
      name: raw['name'] is String ? raw['name'] as String : id,
      categoryLabel: raw['categoryLabel'] is String
          ? raw['categoryLabel'] as String
          : '',
      detail: raw['detail'] is String ? raw['detail'] as String : '',
      installed: raw['installed'] != false,
      role: raw['role'] as String? ?? '',
      purpose: raw['purpose'] as String? ?? '',
      tracked: raw['tracked'] == true,
      lastResult: (raw['lastResult'] as num?)?.toInt() ?? 0,
      canDelete: raw['installed'] != false && raw['canDelete'] == true,
      deleteNote: deleteNote is String && deleteNote.isNotEmpty
          ? deleteNote
          : null,
    );
  }

  static List<ModelLocalModelData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <ModelLocalModelData>[];
    for (final item in raw) {
      final model = fromMap(item);
      if (model != null) result.add(model);
    }
    return result;
  }
}

class ModelLocalUnknownData {
  const ModelLocalUnknownData({
    required this.modelId,
    required this.name,
    required this.tag,
    required this.detail,
    required this.files,
  });

  final String modelId;
  final String name;
  final String tag;
  final String detail;
  final List<String> files;

  static List<String> _files(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<String>().toList();
  }

  static ModelLocalUnknownData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final modelId = raw['modelId'];
    if (modelId is! String || modelId.isEmpty) return null;
    final files = _files(raw['files']);
    return ModelLocalUnknownData(
      modelId: modelId,
      name: raw['name'] is String ? raw['name'] as String : files.join('、'),
      tag: raw['tag'] is String ? raw['tag'] as String : '认不出版本',
      detail: raw['detail'] is String ? raw['detail'] as String : '',
      files: files,
    );
  }

  static List<ModelLocalUnknownData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <ModelLocalUnknownData>[];
    for (final item in raw) {
      final unknown = fromMap(item);
      if (unknown != null) result.add(unknown);
    }
    return result;
  }
}

class ModelDownloadRegionOptionData {
  const ModelDownloadRegionOptionData({
    required this.name,
    required this.label,
    required this.description,
    required this.selected,
  });

  final String name;
  final String label;
  final String description;
  final bool selected;

  static ModelDownloadRegionOptionData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    if (name is! String || name.isEmpty) return null;
    return ModelDownloadRegionOptionData(
      name: name,
      label: raw['label'] is String ? raw['label'] as String : name,
      description: raw['description'] is String
          ? raw['description'] as String
          : '',
      selected: raw['selected'] == true,
    );
  }

  static List<ModelDownloadRegionOptionData> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final result = <ModelDownloadRegionOptionData>[];
    for (final item in raw) {
      final option = fromMap(item);
      if (option != null) result.add(option);
    }
    return result;
  }
}

class ModelLocalSettingsData {
  const ModelLocalSettingsData({
    required this.models,
    required this.unknownItems,
    required this.autoUpdate,
    required this.downloadRegion,
    required this.detectedChina,
    required this.downloadRegions,
    required this.refreshing,
    required this.isImporting,
    required this.toast,
  });

  final List<ModelLocalModelData> models;
  final List<ModelLocalUnknownData> unknownItems;
  final bool autoUpdate;
  final String downloadRegion;
  final bool detectedChina;
  final List<ModelDownloadRegionOptionData> downloadRegions;
  final bool refreshing;
  final bool isImporting;
  final String? toast;

  factory ModelLocalSettingsData.fromMap(Object? raw) {
    final map = raw is Map
        ? Map<Object?, Object?>.from(raw)
        : const <Object?, Object?>{};
    final toast = map['toast'];
    return ModelLocalSettingsData(
      models: ModelLocalModelData.listFrom(map['models']),
      unknownItems: ModelLocalUnknownData.listFrom(map['unknownItems']),
      autoUpdate: map['autoUpdate'] == true,
      downloadRegion: map['downloadRegion'] is String
          ? map['downloadRegion'] as String
          : 'AUTO',
      detectedChina: map['detectedChina'] == true,
      downloadRegions: ModelDownloadRegionOptionData.listFrom(
        map['downloadRegions'],
      ),
      refreshing: map['refreshing'] == true,
      isImporting: map['isImporting'] == true,
      toast: toast is String && toast.isNotEmpty ? toast : null,
    );
  }
}
