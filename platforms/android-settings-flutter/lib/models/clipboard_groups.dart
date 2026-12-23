class ClipboardGroupTabData {
  const ClipboardGroupTabData({
    required this.key,
    required this.kind,
    required this.label,
    required this.detail,
    required this.hidden,
    this.filter,
    this.groupId,
    this.count = 0,
  });

  final String key;
  final String kind;
  final String label;
  final String detail;
  final bool hidden;
  final String? filter;
  final String? groupId;
  final int count;

  bool get isGroup => kind == 'group';

  static ClipboardGroupTabData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final key = map['key'];
    final kind = map['kind'];
    final label = map['label'];
    if (key is! String || kind is! String || label is! String) return null;
    final count = map['count'];
    return ClipboardGroupTabData(
      key: key,
      kind: kind,
      label: label,
      detail: map['detail'] is String ? map['detail'] as String : '',
      hidden: map['hidden'] == true,
      filter: map['filter'] is String ? map['filter'] as String : null,
      groupId: map['groupId'] is String ? map['groupId'] as String : null,
      count: count is num ? count.toInt() : 0,
    );
  }
}

class ClipboardGroupsData {
  const ClipboardGroupsData({required this.tabs, required this.builtInNames});

  final List<ClipboardGroupTabData> tabs;
  final List<String> builtInNames;

  static ClipboardGroupsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final tabs = <ClipboardGroupTabData>[];
    final rawTabs = map['tabs'];
    if (rawTabs is List) {
      for (final item in rawTabs) {
        final tab = ClipboardGroupTabData.fromMap(item);
        if (tab != null) tabs.add(tab);
      }
    }
    final names = <String>[];
    final rawNames = map['builtInNames'];
    if (rawNames is List) {
      for (final item in rawNames) {
        if (item is String) names.add(item);
      }
    }
    return ClipboardGroupsData(tabs: tabs, builtInNames: names);
  }

  ClipboardGroupsData copyWithTabs(List<ClipboardGroupTabData> tabs) =>
      ClipboardGroupsData(tabs: tabs, builtInNames: builtInNames);
}

class ClipboardGroupMutationResult {
  const ClipboardGroupMutationResult({required this.data, this.error});

  final ClipboardGroupsData data;
  final String? error;

  static ClipboardGroupMutationResult fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    final error = map['error'];
    return ClipboardGroupMutationResult(
      data: ClipboardGroupsData.fromMap(map['data']),
      error: error is String && error.isNotEmpty ? error : null,
    );
  }
}
