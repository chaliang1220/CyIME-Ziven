class AppUpdateInfo {
  const AppUpdateInfo({
    required this.state,
    required this.autoCheck,
    required this.currentVersion,
    this.latest,
    this.releaseVersion,
    this.downloaded = 0,
    this.total = 0,
    this.hasAsset = false,
    this.pageUrl,
    this.message,
  });

  final String state;
  final bool autoCheck;
  final String currentVersion;
  final String? latest;
  final String? releaseVersion;
  final int downloaded;
  final int total;
  final bool hasAsset;
  final String? pageUrl;
  final String? message;

  AppUpdateInfo copyWith({
    String? state,
    bool? autoCheck,
    String? latest,
    String? releaseVersion,
    int? downloaded,
    int? total,
    bool? hasAsset,
    String? pageUrl,
    String? message,
  }) {
    return AppUpdateInfo(
      state: state ?? this.state,
      autoCheck: autoCheck ?? this.autoCheck,
      currentVersion: currentVersion,
      latest: latest ?? this.latest,
      releaseVersion: releaseVersion ?? this.releaseVersion,
      downloaded: downloaded ?? this.downloaded,
      total: total ?? this.total,
      hasAsset: hasAsset ?? this.hasAsset,
      pageUrl: pageUrl ?? this.pageUrl,
      message: message ?? this.message,
    );
  }

  static AppUpdateInfo? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    return AppUpdateInfo(
      state: map['state'] is String ? map['state'] as String : 'idle',
      autoCheck: map['autoCheck'] != false,
      currentVersion: map['currentVersion'] is String
          ? map['currentVersion'] as String
          : '',
      latest: map['latest'] is String ? map['latest'] as String : null,
      releaseVersion: map['releaseVersion'] is String
          ? map['releaseVersion'] as String
          : null,
      downloaded: (map['downloaded'] as num?)?.toInt() ?? 0,
      total: (map['total'] as num?)?.toInt() ?? 0,
      hasAsset: map['hasAsset'] == true,
      pageUrl: map['pageUrl'] is String ? map['pageUrl'] as String : null,
      message: map['message'] is String ? map['message'] as String : null,
    );
  }
}

class AboutSettingsData {
  const AboutSettingsData({
    required this.versionName,
    required this.versionCode,
    required this.gitHash,
    required this.deviceId,
    required this.androidVersion,
    required this.deviceModel,
    this.update,
  });

  final String versionName;
  final int versionCode;
  final String gitHash;
  final String deviceId;
  final String androidVersion;
  final String deviceModel;
  final AppUpdateInfo? update;

  AboutSettingsData copyWith({AppUpdateInfo? update}) {
    return AboutSettingsData(
      versionName: versionName,
      versionCode: versionCode,
      gitHash: gitHash,
      deviceId: deviceId,
      androidVersion: androidVersion,
      deviceModel: deviceModel,
      update: update ?? this.update,
    );
  }

  static AboutSettingsData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    String text(String key) => map[key] is String ? map[key] as String : '';
    return AboutSettingsData(
      versionName: text('versionName'),
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
      gitHash: text('gitHash'),
      deviceId: text('deviceId'),
      androidVersion: text('androidVersion'),
      deviceModel: text('deviceModel'),
      update: AppUpdateInfo.fromMap(map['update']),
    );
  }
}
