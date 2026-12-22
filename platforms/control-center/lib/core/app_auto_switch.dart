import 'dart:convert';

const appSwitchEnabledKey = 'zime.appSwitch.enabled';
const appSwitchRulesKey = 'zime.appSwitch.rules';

class AppSwitchRule {
  final String bundleId;
  final String name;
  final String mode;

  const AppSwitchRule({
    required this.bundleId,
    required this.name,
    required this.mode,
  });

  bool get isEnglish => mode == 'english';
  String get modeLabel => isEnglish ? '英文' : '中文';

  AppSwitchRule copyWith({String? bundleId, String? name, String? mode}) {
    return AppSwitchRule(
      bundleId: bundleId ?? this.bundleId,
      name: name ?? this.name,
      mode: mode ?? this.mode,
    );
  }

  Map<String, dynamic> toJson() => {
    'bundleId': bundleId,
    'name': name,
    'mode': mode,
  };

  @override
  bool operator ==(Object other) =>
      other is AppSwitchRule &&
      other.bundleId == bundleId &&
      other.name == name &&
      other.mode == mode;

  @override
  int get hashCode => Object.hash(bundleId, name, mode);

  @override
  String toString() => 'AppSwitchRule($bundleId, $name, $mode)';
}

class AppSwitchApp {
  final String bundleId;
  final String name;
  final bool running;

  const AppSwitchApp({
    required this.bundleId,
    required this.name,
    this.running = false,
  });

  @override
  bool operator ==(Object other) =>
      other is AppSwitchApp &&
      other.bundleId == bundleId &&
      other.name == name &&
      other.running == running;

  @override
  int get hashCode => Object.hash(bundleId, name, running);
}

bool isValidAppSwitchBundleId(String bundleId) {
  final trimmed = bundleId.trim();
  return trimmed.isNotEmpty && !RegExp(r'\s').hasMatch(trimmed);
}

List<AppSwitchRule> decodeAppSwitchRules(Object? raw) {
  var value = raw;
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return const [];
    try {
      value = jsonDecode(trimmed);
    } catch (_) {
      return const [];
    }
  }
  if (value is! List) return const [];
  final seen = <String>{};
  final rules = <AppSwitchRule>[];
  for (final item in value) {
    if (item is! Map) continue;
    final rawBundle = item['bundleId'];
    final rawMode = item['mode'];
    if (rawBundle is! String || rawMode is! String) continue;
    final bundleId = rawBundle.trim();
    if (!isValidAppSwitchBundleId(bundleId)) continue;
    final mode = rawMode.trim();
    if (mode != 'chinese' && mode != 'english') continue;
    if (!seen.add(bundleId)) continue;
    final rawName = item['name'];
    final name = rawName is String ? rawName.trim() : '';
    rules.add(
      AppSwitchRule(
        bundleId: bundleId,
        name: name.isEmpty ? bundleId : name,
        mode: mode,
      ),
    );
  }
  return rules;
}

String encodeAppSwitchRules(List<AppSwitchRule> rules) {
  if (rules.isEmpty) return '';
  return jsonEncode([for (final rule in rules) rule.toJson()]);
}

List<AppSwitchApp> decodeAppSwitchApps(Object? raw) {
  final list = raw is Map ? raw['apps'] : raw;
  if (list is! List) return const [];
  final seen = <String>{};
  final apps = <AppSwitchApp>[];
  for (final item in list) {
    if (item is! Map) continue;
    final bundleId = item['bundleId'];
    if (bundleId is! String) continue;
    final trimmed = bundleId.trim();
    if (trimmed.isEmpty || !seen.add(trimmed)) continue;
    final rawName = item['name'];
    final name = rawName is String ? rawName.trim() : '';
    apps.add(
      AppSwitchApp(
        bundleId: trimmed,
        name: name.isEmpty ? trimmed : name,
        running: item['running'] == true,
      ),
    );
  }
  return apps;
}

List<AppSwitchApp> filterAppSwitchApps(
  List<AppSwitchApp> apps,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return apps;
  return [
    for (final app in apps)
      if (app.name.toLowerCase().contains(q) ||
          app.bundleId.toLowerCase().contains(q))
        app,
  ];
}
