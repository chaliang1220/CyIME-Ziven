import 'dart:convert';
import 'dart:io';

import 'zime_paths.dart';

class ConsoleSettings {
  String localSendAlias;
  bool autoAcceptText;
  bool autoCopyReceivedText;
  String downloadDir;
  String themeMode;
  String webdavUrl;
  String webdavUser;
  String webdavPassword;
  String webdavFolder;
  String webdavPassphrase;
  bool webdavEnabled;
  String syncDeviceId;
  String syncDeviceName;
  String syncDeviceRole;
  String syncPairingCode;
  String pairedLanPeerId;
  String pairedLanPeerName;
  String pairedLanPeerUrl;
  String pairedLanPeerCode;
  String pairedLanPeerPlatform;
  List<String> knownNetworkedPeerIds;

  ConsoleSettings({
    this.localSendAlias = 'ZIME Hub',
    this.autoAcceptText = true,
    this.autoCopyReceivedText = true,
    String? downloadDir,
    this.themeMode = 'system',
    this.webdavUrl = 'https://dav.jianguoyun.com/dav/',
    this.webdavUser = '',
    this.webdavPassword = '',
    this.webdavFolder = 'ZIME',
    this.webdavPassphrase = '',
    this.webdavEnabled = false,
    this.syncDeviceId = '',
    this.syncDeviceName = '',
    this.syncDeviceRole = 'hub',
    this.syncPairingCode = '',
    this.pairedLanPeerId = '',
    this.pairedLanPeerName = '',
    this.pairedLanPeerUrl = '',
    this.pairedLanPeerCode = '',
    this.pairedLanPeerPlatform = '',
    List<String>? knownNetworkedPeerIds,
  }) : downloadDir = downloadDir ?? ZimePaths.downloadsDir,
       knownNetworkedPeerIds = List<String>.from(knownNetworkedPeerIds ?? const []);

  static String filePath(String userDir) =>
      '$userDir/control_center_settings.json';

  static ConsoleSettings load(String userDir) {
    final settings = ConsoleSettings();
    final file = File(filePath(userDir));
    if (!file.existsSync()) return settings;
    try {
      final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      if (map['localSendAlias'] is String) {
        final alias = (map['localSendAlias'] as String).trim();
        if (alias.isNotEmpty) settings.localSendAlias = alias;
      }
      if (map['autoAcceptText'] is bool) {
        settings.autoAcceptText = map['autoAcceptText'] as bool;
      }
      if (map['autoCopyReceivedText'] is bool) {
        settings.autoCopyReceivedText = map['autoCopyReceivedText'] as bool;
      }
      if (map['downloadDir'] is String &&
          (map['downloadDir'] as String).trim().isNotEmpty) {
        settings.downloadDir = (map['downloadDir'] as String).trim();
      }
      if (map['themeMode'] is String) {
        final mode = map['themeMode'] as String;
        if (mode == 'system' || mode == 'dark' || mode == 'light') {
          settings.themeMode = mode;
        }
      }
      String str(String key, String fallback) {
        final v = map[key];
        return v is String ? v : fallback;
      }

      settings
        ..webdavUrl = str('webdavUrl', settings.webdavUrl)
        ..webdavUser = str('webdavUser', settings.webdavUser)
        ..webdavPassword = str('webdavPassword', settings.webdavPassword)
        ..webdavFolder = str('webdavFolder', settings.webdavFolder)
        ..webdavPassphrase = str('webdavPassphrase', settings.webdavPassphrase)
        ..syncDeviceId = str('syncDeviceId', settings.syncDeviceId)
        ..syncDeviceName = str('syncDeviceName', settings.syncDeviceName)
        ..syncPairingCode = str('syncPairingCode', settings.syncPairingCode)
        ..pairedLanPeerId = str('pairedLanPeerId', settings.pairedLanPeerId)
        ..pairedLanPeerName = str('pairedLanPeerName', settings.pairedLanPeerName)
        ..pairedLanPeerUrl = str('pairedLanPeerUrl', settings.pairedLanPeerUrl)
        ..pairedLanPeerCode = str('pairedLanPeerCode', settings.pairedLanPeerCode)
        ..pairedLanPeerPlatform = str('pairedLanPeerPlatform', settings.pairedLanPeerPlatform);
      if (map['knownNetworkedPeerIds'] is List) {
        settings.knownNetworkedPeerIds = (map['knownNetworkedPeerIds'] as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList();
      }
      if (map['webdavEnabled'] is bool) {
        settings.webdavEnabled = map['webdavEnabled'] as bool;
      }
      if (map['syncDeviceRole'] == 'hub' ||
          map['syncDeviceRole'] == 'follower') {
        settings.syncDeviceRole = map['syncDeviceRole'] as String;
      }
    } catch (_) {}
    return settings;
  }

  bool save(String userDir) {
    try {
      Directory(userDir).createSync(recursive: true);
      final file = File(filePath(userDir));
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(toJson()),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static const nativeSyncKeys = [
    'zime.webdav.enabled',
    'zime.webdav.url',
    'zime.webdav.user',
    'zime.webdav.password',
    'zime.webdav.folder',
    'zime.webdav.passphrase',
    'zime.sync.deviceId',
    'zime.sync.deviceName',
    'zime.sync.deviceRole',
    'zime.sync.pairingCode',
  ];

  void applyNativePreferences(Map<String, dynamic> prefs) {
    String? readString(String key) {
      final v = prefs[key];
      return v is String ? v.trim() : null;
    }

    bool? readBool(String key) {
      final v = prefs[key];
      if (v is bool) return v;
      if (v is num) return v != 0;
      return null;
    }

    final url = readString('zime.webdav.url');
    if (url != null && url.isNotEmpty) webdavUrl = url;
    final user = prefs['zime.webdav.user'];
    if (user is String) webdavUser = user;
    final pass = prefs['zime.webdav.password'];
    if (pass is String) webdavPassword = pass;
    final folder = readString('zime.webdav.folder');
    if (folder != null && folder.isNotEmpty) webdavFolder = folder;
    final phrase = prefs['zime.webdav.passphrase'];
    if (phrase is String) webdavPassphrase = phrase;
    final enabled = readBool('zime.webdav.enabled');
    if (enabled != null) webdavEnabled = enabled;
    final id = readString('zime.sync.deviceId');
    if (id != null && id.isNotEmpty) syncDeviceId = id;
    final name = readString('zime.sync.deviceName');
    if (name != null && name.isNotEmpty) syncDeviceName = name;
    final role = readString('zime.sync.deviceRole');
    if (role == 'hub' || role == 'follower') syncDeviceRole = role!;
    final pairing = readString('zime.sync.pairingCode');
    if (pairing != null && pairing.length >= 16) syncPairingCode = pairing;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'localSendAlias': localSendAlias,
    'autoAcceptText': autoAcceptText,
    'autoCopyReceivedText': autoCopyReceivedText,
    'downloadDir': downloadDir,
    'themeMode': themeMode,
    'webdavUrl': webdavUrl,
    'webdavUser': webdavUser,
    'webdavPassword': webdavPassword,
    'webdavFolder': webdavFolder,
    'webdavPassphrase': webdavPassphrase,
    'webdavEnabled': webdavEnabled,
    'syncDeviceId': syncDeviceId,
    'syncDeviceName': syncDeviceName,
    'syncDeviceRole': syncDeviceRole,
    'syncPairingCode': syncPairingCode,
    'pairedLanPeerId': pairedLanPeerId,
    'pairedLanPeerName': pairedLanPeerName,
    'pairedLanPeerUrl': pairedLanPeerUrl,
    'pairedLanPeerCode': pairedLanPeerCode,
    'pairedLanPeerPlatform': pairedLanPeerPlatform,
    'knownNetworkedPeerIds': knownNetworkedPeerIds,
  };

  ConsoleSettings copy() => ConsoleSettings(
    localSendAlias: localSendAlias,
    autoAcceptText: autoAcceptText,
    autoCopyReceivedText: autoCopyReceivedText,
    downloadDir: downloadDir,
    themeMode: themeMode,
    webdavUrl: webdavUrl,
    webdavUser: webdavUser,
    webdavPassword: webdavPassword,
    webdavFolder: webdavFolder,
    webdavPassphrase: webdavPassphrase,
    webdavEnabled: webdavEnabled,
    syncDeviceId: syncDeviceId,
    syncDeviceName: syncDeviceName,
    syncDeviceRole: syncDeviceRole,
    syncPairingCode: syncPairingCode,
    pairedLanPeerId: pairedLanPeerId,
    pairedLanPeerName: pairedLanPeerName,
    pairedLanPeerUrl: pairedLanPeerUrl,
    pairedLanPeerCode: pairedLanPeerCode,
    pairedLanPeerPlatform: pairedLanPeerPlatform,
    knownNetworkedPeerIds: knownNetworkedPeerIds,
  );
}
