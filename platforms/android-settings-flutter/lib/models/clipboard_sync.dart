import 'dart:convert';

class ClipboardHistoryInfo {
  const ClipboardHistoryInfo({
    required this.enabled,
    required this.maxCount,
    required this.keepDays,
    required this.countOptions,
    required this.dayOptions,
    required this.unpinnedTextCount,
  });

  final bool enabled;
  final int maxCount;
  final int keepDays;
  final List<int> countOptions;
  final List<int> dayOptions;
  final int unpinnedTextCount;

  static ClipboardHistoryInfo fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    List<int> options(String key) {
      final value = map[key];
      if (value is! List) return const [];
      return value.whereType<num>().map((e) => e.toInt()).toList();
    }

    final maxCount = map['maxCount'];
    final keepDays = map['keepDays'];
    final count = map['unpinnedTextCount'];
    return ClipboardHistoryInfo(
      enabled: map['enabled'] == true,
      maxCount: maxCount is num ? maxCount.toInt() : 300,
      keepDays: keepDays is num ? keepDays.toInt() : 30,
      countOptions: options('countOptions'),
      dayOptions: options('dayOptions'),
      unpinnedTextCount: count is num ? count.toInt() : 0,
    );
  }
}

class SyncPeer {
  const SyncPeer({required this.id, required this.name, required this.origin});

  final String id;
  final String name;
  final String origin;

  static SyncPeer? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    final name = map['name'];
    if (id is! String || id.isEmpty || name is! String) return null;
    return SyncPeer(
      id: id,
      name: name,
      origin: map['origin'] is String ? map['origin'] as String : '',
    );
  }

  static List<SyncPeer> listFrom(Object? raw) {
    final result = <SyncPeer>[];
    if (raw is List) {
      for (final item in raw) {
        final peer = fromMap(item);
        if (peer != null) result.add(peer);
      }
    }
    return result;
  }
}

class SyncFollowerData {
  const SyncFollowerData({
    required this.id,
    required this.name,
    required this.platform,
    required this.lastSeen,
  });

  final String id;
  final String name;
  final String platform;
  final int lastSeen;

  static SyncFollowerData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    final name = map['name'];
    final lastSeen = map['lastSeen'];
    return SyncFollowerData(
      id: id,
      name: name is String && name.isNotEmpty ? name : id,
      platform: map['platform'] is String ? map['platform'] as String : '',
      lastSeen: lastSeen is num ? lastSeen.toInt() : 0,
    );
  }

  static List<SyncFollowerData> listFrom(Object? raw) {
    final result = <SyncFollowerData>[];
    if (raw is List) {
      for (final item in raw) {
        final follower = fromMap(item);
        if (follower != null) result.add(follower);
      }
    }
    return result;
  }
}

class PairingConfirmationInfo {
  const PairingConfirmationInfo({
    required this.requestId,
    required this.computerName,
    required this.code,
    required this.ready,
  });

  final int requestId;
  final String computerName;
  final String code;
  final bool ready;

  static PairingConfirmationInfo? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final requestId = map['requestId'];
    if (requestId is! num) return null;
    return PairingConfirmationInfo(
      requestId: requestId.toInt(),
      computerName: map['computerName'] is String
          ? map['computerName'] as String
          : '',
      code: map['code'] is String ? map['code'] as String : '',
      ready: map['ready'] == true,
    );
  }
}

class ClipboardSyncPluginInfo {
  const ClipboardSyncPluginInfo({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;

  static ClipboardSyncPluginInfo? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final id = map['id'];
    if (id is! String || id.isEmpty) return null;
    return ClipboardSyncPluginInfo(
      id: id,
      name: map['name'] is String ? map['name'] as String : id,
      description: map['description'] is String
          ? map['description'] as String
          : '',
    );
  }
}

class LocalSendPeerData {
  const LocalSendPeerData({
    required this.fingerprint,
    required this.alias,
    required this.ip,
    required this.port,
    required this.protocolName,
    required this.deviceModel,
    required this.deviceType,
    this.zimeSyncDeviceId = '',
    this.zimeSyncPort = 0,
    this.zimeSyncEnabled = false,
    this.zimeSyncRole = '',
    this.zimeSyncMeshId = '',
  });

  final String fingerprint;
  final String alias;
  final String ip;
  final int port;
  final String protocolName;
  final String deviceModel;
  final String deviceType;
  final String zimeSyncDeviceId;
  final int zimeSyncPort;
  final bool zimeSyncEnabled;
  final String zimeSyncRole;
  final String zimeSyncMeshId;

  bool get isZimeSyncHost => zimeSyncDeviceId.isNotEmpty && zimeSyncPort > 0;

  static LocalSendPeerData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final fingerprint = map['fingerprint'];
    final ip = map['ip'];
    if (fingerprint is! String || fingerprint.isEmpty || ip is! String) {
      return null;
    }
    final port = map['port'];
    final zsRaw = map['zimeSync'];
    final zs = zsRaw is Map ? Map<Object?, Object?>.from(zsRaw) : const {};
    return LocalSendPeerData(
      fingerprint: fingerprint,
      alias: map['alias'] is String ? map['alias'] as String : ip,
      ip: ip,
      port: port is num ? port.toInt() : 0,
      protocolName: map['protocolName'] is String
          ? map['protocolName'] as String
          : 'http',
      deviceModel: map['deviceModel'] is String
          ? map['deviceModel'] as String
          : '',
      deviceType: map['deviceType'] is String
          ? map['deviceType'] as String
          : '',
      zimeSyncDeviceId: zs['deviceId'] is String
          ? zs['deviceId'] as String
          : '',
      zimeSyncPort: zs['syncPort'] is num ? (zs['syncPort'] as num).toInt() : 0,
      zimeSyncEnabled: zs['syncEnabled'] == true,
      zimeSyncRole: zs['role'] is String ? zs['role'] as String : '',
      zimeSyncMeshId: zs['meshId'] is String ? zs['meshId'] as String : '',
    );
  }
}

class LanPairingStatusData {
  const LanPairingStatusData({
    required this.requestId,
    required this.peerAlias,
    required this.code,
    required this.status,
    required this.message,
  });

  final String requestId;
  final String peerAlias;
  final String code;
  final String status;
  final String message;

  static LanPairingStatusData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final reqId = map['requestId'];
    if (reqId is! String || reqId.isEmpty) return null;
    return LanPairingStatusData(
      requestId: reqId,
      peerAlias: map['peerAlias'] is String ? map['peerAlias'] as String : '',
      code: map['code'] is String ? map['code'] as String : '',
      status: map['status'] is String ? map['status'] as String : 'pending',
      message: map['message'] is String ? map['message'] as String : '',
    );
  }
}

class DeviceHostDeviceData {
  const DeviceHostDeviceData({required this.deviceId, required this.name});

  final String deviceId;
  final String name;

  static DeviceHostDeviceData? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<Object?, Object?>.from(raw);
    final deviceId = map['deviceId'];
    if (deviceId is! String || deviceId.isEmpty) return null;
    return DeviceHostDeviceData(
      deviceId: deviceId,
      name: map['name'] is String ? map['name'] as String : deviceId,
    );
  }
}

class ClipboardSyncData {
  const ClipboardSyncData({
    required this.history,
    required this.connectionState,
    required this.endpoint,
    required this.syncing,
    required this.status,
    required this.lastSyncOk,
    required this.isHub,
    required this.lastHubName,
    required this.roleChangedAt,
    required this.followers,
    this.managed = false,
    this.mesh = const {},
    required this.kickedDevices,
    required this.kicked,
    required this.peerCount,
    required this.deviceId,
    required this.syncEnabled,
    required this.windowsEnabled,
    required this.windowsStatus,
    required this.nearbyDevices,
    required this.paired,
    required this.saved,
    required this.reachable,
    required this.failureHint,
    required this.confirmation,
    required this.localSendRunning,
    required this.localSendStatus,
    required this.localSendPeers,
    required this.localSendEvent,
    required this.localSendAlias,
    this.localSendMeshId = '',
    this.localSendLanPairing,
    required this.hostEnabled,
    required this.hostDevices,
    required this.hostOffer,
    required this.hostStatus,
    required this.deviceName,
    required this.relayEnabled,
    required this.relayConfigured,
    required this.relayStatus,
    required this.relayFailed,
    required this.accountReady,
    required this.accountUser,
    required this.accountHost,
    required this.plugins,
    required this.selectedPluginId,
    required this.activePluginId,
    required this.pullIntervalSeconds,
    required this.pullIntervalChoices,
    required this.keepPulling,
    required this.webdavConfigured,
  });

  final ClipboardHistoryInfo history;
  final String connectionState;
  final String? endpoint;
  final bool syncing;
  final String? status;
  final bool? lastSyncOk;
  final bool isHub;
  final String lastHubName;
  final int roleChangedAt;
  final List<SyncFollowerData> followers;
  final bool managed;
  final Map<String, dynamic> mesh;
  bool get blocked => mesh['blocked'] == true;
  bool get muted => mesh['sharingPaused'] == true;
  bool pausedMember(String id) =>
      (mesh['paused'] as List?)?.contains(id) ?? false;
  bool mutedMember(String id) =>
      (mesh['muted'] as List?)?.contains(id) ?? false;
  final List<String> kickedDevices;
  final bool kicked;
  final int peerCount;
  final String deviceId;
  final bool syncEnabled;
  final bool windowsEnabled;
  final String windowsStatus;
  final List<SyncPeer> nearbyDevices;
  final SyncPeer? paired;
  final List<SyncPeer> saved;
  final Map<String, bool> reachable;
  final String? failureHint;
  final PairingConfirmationInfo? confirmation;
  final bool localSendRunning;
  final String localSendStatus;
  final List<LocalSendPeerData> localSendPeers;
  final String? localSendEvent;
  final String localSendAlias;
  final String localSendMeshId;
  final LanPairingStatusData? localSendLanPairing;
  final bool hostEnabled;
  final List<DeviceHostDeviceData> hostDevices;
  final String? hostOffer;
  final String hostStatus;
  final String deviceName;
  final bool relayEnabled;
  final bool relayConfigured;
  final String relayStatus;
  final bool relayFailed;
  final bool accountReady;
  final String accountUser;
  final String accountHost;
  final List<ClipboardSyncPluginInfo> plugins;
  final String selectedPluginId;
  final String activePluginId;
  final int pullIntervalSeconds;
  final List<int> pullIntervalChoices;
  final bool keepPulling;
  final bool webdavConfigured;

  static ClipboardSyncData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    Map<Object?, Object?> section(String key) {
      final value = map[key];
      return value is Map ? Map<Object?, Object?>.from(value) : const {};
    }

    final lan = section('lan');
    final relay = section('relay');
    final localSend = section('localSend');
    final host = section('deviceHost');
    final advanced = section('advanced');
    final history = ClipboardHistoryInfo.fromMap(map['history']);

    final reachableRaw = lan['reachable'];
    final reachable = <String, bool>{};
    if (reachableRaw is Map) {
      reachableRaw.forEach((key, value) {
        if (key is String) reachable[key] = value == true;
      });
    }
    final lastSyncOk = lan['lastSyncOk'];
    final endpoint = lan['endpoint'];
    final failureHint = lan['failureHint'];
    final hostOffer = host['offer'];
    final lastEvent = localSend['lastEvent'];

    final plugins = <ClipboardSyncPluginInfo>[];
    final pluginsRaw = advanced['plugins'];
    if (pluginsRaw is List) {
      for (final item in pluginsRaw) {
        final plugin = ClipboardSyncPluginInfo.fromMap(item);
        if (plugin != null) plugins.add(plugin);
      }
    }
    final pullChoices = <int>[];
    final choicesRaw = advanced['pullIntervalChoices'];
    if (choicesRaw is List) {
      pullChoices.addAll(choicesRaw.whereType<num>().map((e) => e.toInt()));
    }
    final localPeers = <LocalSendPeerData>[];
    final peersRaw = localSend['peers'];
    if (peersRaw is List) {
      for (final item in peersRaw) {
        final peer = LocalSendPeerData.fromMap(item);
        if (peer != null) localPeers.add(peer);
      }
    }
    final hostDevices = <DeviceHostDeviceData>[];
    final hostDevicesRaw = host['devices'];
    if (hostDevicesRaw is List) {
      for (final item in hostDevicesRaw) {
        final device = DeviceHostDeviceData.fromMap(item);
        if (device != null) hostDevices.add(device);
      }
    }
    final kickedDevices = <String>[];
    final kickedRaw = lan['kickedDevices'];
    if (kickedRaw is List) {
      for (final item in kickedRaw) {
        if (item is String && item.isNotEmpty) kickedDevices.add(item);
      }
    }
    final managed = lan['managed'] == true;
    final mesh = managed
        ? jsonDecode(lan['meshState'] as String? ?? '{}')
              as Map<String, dynamic>
        : <String, dynamic>{};
    final roleChangedAt = lan['roleChangedAt'];

    return ClipboardSyncData(
      history: history,
      connectionState: lan['connectionState'] is String
          ? lan['connectionState'] as String
          : 'UNCONFIGURED',
      endpoint: endpoint is String && endpoint.isNotEmpty ? endpoint : null,
      syncing: lan['syncing'] == true,
      status: lan['status'] is String ? lan['status'] as String : null,
      lastSyncOk: lastSyncOk is bool ? lastSyncOk : null,
      isHub: lan['isHub'] == true,
      lastHubName: lan['lastHubName'] is String
          ? lan['lastHubName'] as String
          : '',
      roleChangedAt: roleChangedAt is num ? roleChangedAt.toInt() : 0,
      managed: managed,
      mesh: mesh,
      followers: SyncFollowerData.listFrom(
        managed ? mesh['members'] : lan['followers'],
      ),
      kickedDevices: kickedDevices,
      kicked: lan['kicked'] == true,
      peerCount: lan['peerCount'] is num
          ? (lan['peerCount'] as num).toInt()
          : 0,
      deviceId: lan['deviceId'] is String ? lan['deviceId'] as String : '',
      syncEnabled: advanced['syncEnabled'] == true,
      windowsEnabled: lan['windowsEnabled'] == true,
      windowsStatus: lan['windowsStatus'] is String
          ? lan['windowsStatus'] as String
          : '',
      nearbyDevices: SyncPeer.listFrom(lan['nearbyDevices']),
      paired: SyncPeer.fromMap(lan['paired']),
      saved: SyncPeer.listFrom(lan['saved']),
      reachable: reachable,
      failureHint: failureHint is String && failureHint.isNotEmpty
          ? failureHint
          : null,
      confirmation: PairingConfirmationInfo.fromMap(lan['confirmation']),
      localSendRunning: localSend['running'] == true,
      localSendStatus: localSend['status'] is String
          ? localSend['status'] as String
          : '',
      localSendPeers: localPeers,
      localSendEvent: lastEvent is String && lastEvent.isNotEmpty
          ? lastEvent
          : null,
      localSendAlias: localSend['alias'] is String
          ? localSend['alias'] as String
          : '',
      localSendMeshId: localSend['meshId'] is String
          ? localSend['meshId'] as String
          : '',
      localSendLanPairing: LanPairingStatusData.fromMap(
        localSend['lanPairing'],
      ),
      hostEnabled: host['enabled'] == true,
      hostDevices: hostDevices,
      hostOffer: hostOffer is String && hostOffer.isNotEmpty ? hostOffer : null,
      hostStatus: host['status'] is String ? host['status'] as String : '',
      deviceName: host['deviceName'] is String
          ? host['deviceName'] as String
          : '',
      relayEnabled: relay['enabled'] == true,
      relayConfigured: relay['configured'] == true,
      relayStatus: relay['status'] is String
          ? relay['status'] as String
          : '未开启',
      relayFailed: relay['failed'] == true,
      accountReady: relay['accountReady'] == true,
      accountUser: relay['accountUser'] is String
          ? relay['accountUser'] as String
          : '',
      accountHost: relay['accountHost'] is String
          ? relay['accountHost'] as String
          : '',
      plugins: plugins,
      selectedPluginId: advanced['selectedPluginId'] is String
          ? advanced['selectedPluginId'] as String
          : '',
      activePluginId: advanced['activePluginId'] is String
          ? advanced['activePluginId'] as String
          : '',
      pullIntervalSeconds: advanced['pullIntervalSeconds'] is num
          ? (advanced['pullIntervalSeconds'] as num).toInt()
          : 30,
      pullIntervalChoices: pullChoices,
      keepPulling: advanced['keepPulling'] == true,
      webdavConfigured: advanced['webdavConfigured'] == true,
    );
  }
}
