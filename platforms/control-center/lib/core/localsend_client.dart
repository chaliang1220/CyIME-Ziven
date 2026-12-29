import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'zime_control_client.dart';
import 'zime_paths.dart';

/// Computes a deterministic 12-hex public Mesh ID from the shared pairing code.
/// Matches Swift (`CryptoKit.SHA256`) and Kotlin (`MessageDigest("SHA-256")`)
/// over UTF-8 `"zime-mesh-v1:<pairingCode>"` so any devices sharing the same
/// mesh key recognize each other automatically without leaking the secret.
String computeZimeMeshId(String pairingCode) {
  final trimmed = pairingCode.trim();
  if (trimmed.length < 16) return '';
  final bytes = utf8.encode('zime-mesh-v1:$trimmed');
  final digest = _sha256Bytes(bytes);
  final sb = StringBuffer();
  for (var i = 0; i < 6; i++) {
    sb.write(digest[i].toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

List<int> _sha256Bytes(List<int> input) {
  const k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  int rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);
  final msg = List<int>.from(input)..add(0x80);
  while (msg.length % 64 != 56) {
    msg.add(0);
  }
  final bitLen = input.length * 8;
  for (var shift = 56; shift >= 0; shift -= 8) {
    msg.add((bitLen >>> shift) & 0xff);
  }
  var h0 = 0x6a09e667;
  var h1 = 0xbb67ae85;
  var h2 = 0x3c6ef372;
  var h3 = 0xa54ff53a;
  var h4 = 0x510e527f;
  var h5 = 0x9b05688c;
  var h6 = 0x1f83d9ab;
  var h7 = 0x5be0cd19;
  final w = List<int>.filled(64, 0);
  for (var off = 0; off < msg.length; off += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = (msg[off + i * 4] << 24) |
          (msg[off + i * 4 + 1] << 16) |
          (msg[off + i * 4 + 2] << 8) |
          msg[off + i * 4 + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }
  final out = <int>[];
  for (final v in [h0, h1, h2, h3, h4, h5, h6, h7]) {
    out.add((v >>> 24) & 0xff);
    out.add((v >>> 16) & 0xff);
    out.add((v >>> 8) & 0xff);
    out.add(v & 0xff);
  }
  return out;
}

/// Optional ZIME LAN sync metadata attached to LocalSend v2.1 announcements.
/// Official LocalSend apps ignore unknown top-level keys cleanly.
class ZimeSyncPeerMeta {
  final int version;
  final String deviceId;
  final int syncPort;
  final bool syncEnabled;
  final String role;
  final String meshId;

  const ZimeSyncPeerMeta({
    this.version = 1,
    required this.deviceId,
    required this.syncPort,
    required this.syncEnabled,
    this.role = 'follower',
    this.meshId = '',
  });

  static ZimeSyncPeerMeta? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final id = (m['deviceId'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    final port = m['syncPort'] is num ? (m['syncPort'] as num).toInt() : 0;
    return ZimeSyncPeerMeta(
      version: m['v'] is num ? (m['v'] as num).toInt() : 1,
      deviceId: id,
      syncPort: port,
      syncEnabled: m['syncEnabled'] == true,
      role: (m['role'] ?? 'follower').toString(),
      meshId: (m['meshId'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'v': version,
        'deviceId': deviceId,
        'syncPort': syncPort,
        'syncEnabled': syncEnabled,
        'role': role,
        if (meshId.isNotEmpty) 'meshId': meshId,
      };
}

/// LocalSend Protocol v2.1 LAN discovery + HTTP server/client implemented in pure Dart.
/// Compatible with ZIME's macOS/Android LocalSend implementations and official LocalSend apps.
class DiscoveredLocalSendPeer {
  final String fingerprint;
  final String alias;
  final String ip;
  final int port;
  final String protocol;
  final String deviceModel;
  final String deviceType;
  final ZimeSyncPeerMeta? zimeSync;

  const DiscoveredLocalSendPeer({
    required this.fingerprint,
    required this.alias,
    required this.ip,
    required this.port,
    required this.protocol,
    required this.deviceModel,
    required this.deviceType,
    this.zimeSync,
  });

  bool get isZimePeer => zimeSync != null;
  bool get isZimeSyncHost => zimeSync != null && zimeSync!.syncPort > 0;
}

class PendingPairRequest {
  final String requestId;
  final String fromDeviceId;
  final String fromAlias;
  final String fromPlatform;
  final String fromIp;
  final int fromSyncPort;
  final String code;
  final DateTime createdAt;

  const PendingPairRequest({
    required this.requestId,
    required this.fromDeviceId,
    required this.fromAlias,
    required this.fromPlatform,
    required this.fromIp,
    required this.fromSyncPort,
    required this.code,
    required this.createdAt,
  });
}

class ZimePairGrant {
  final String serverUrl;
  final int syncPort;
  final String pairingCode;
  final String deviceId;
  final String deviceName;
  final String platform;
  final String role;
  final String ip;
  final String meshId;
  final bool hasMesh;

  const ZimePairGrant({
    required this.serverUrl,
    required this.syncPort,
    required this.pairingCode,
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.role,
    required this.ip,
    this.meshId = '',
    this.hasMesh = false,
  });
}

class ZimeSyncHostInfo {
  final String deviceId;
  final String deviceName;
  final int syncPort;
  final bool syncEnabled;
  final String role;
  final String pairingCode;
  final bool hasMesh;

  const ZimeSyncHostInfo({
    required this.deviceId,
    required this.deviceName,
    required this.syncPort,
    required this.syncEnabled,
    required this.role,
    required this.pairingCode,
    this.hasMesh = false,
  });

  String get meshId => computeZimeMeshId(pairingCode);
}

class LocalSendLogEntry {
  final DateTime time;
  final String message;

  const LocalSendLogEntry({required this.time, required this.message});
}

class _FileMeta {
  final String id;
  final String fileName;
  final int size;
  final String fileType;
  final String? preview;

  const _FileMeta({
    required this.id,
    required this.fileName,
    required this.size,
    required this.fileType,
    this.preview,
  });

  factory _FileMeta.fromJson(Map<String, dynamic> map) => _FileMeta(
        id: (map['id'] ?? '').toString(),
        fileName: (map['fileName'] ?? 'file.bin').toString(),
        size: map['size'] is num ? (map['size'] as num).toInt() : 0,
        fileType: (map['fileType'] ?? 'application/octet-stream').toString(),
        preview: map['preview'] is String ? map['preview'] as String : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'size': size,
        'fileType': fileType,
        if (preview != null) 'preview': preview,
      };
}

class _IncomingSession {
  final String sessionId;
  final String senderAlias;
  final Map<String, _FileMeta> files;
  final Map<String, String> tokens;

  const _IncomingSession({
    required this.sessionId,
    required this.senderAlias,
    required this.files,
    required this.tokens,
  });
}

class _IncomingPairState {
  final PendingPairRequest request;
  String status = 'pending'; // pending | approved | rejected
  Map<String, dynamic>? approvedPayload;

  _IncomingPairState(this.request);
}

class LocalSendHubClient {
  static const multicastAddr = '224.0.0.167';
  static const multicastPort = 53317;
  static const defaultPortCandidates = [53317, 53318, 53319, 53320, 53321];

  final String alias;
  final String downloadDir;
  final bool acceptIncoming;
  final bool autoAcceptText;
  final bool enableMulticast;
  final List<int> portCandidates;
  final String fingerprint;
  final ZimeControlClient? remoteControl;
  final ZimeSyncHostInfo Function()? zimeSyncInfoProvider;
  final String? Function(PendingPairRequest)? issueGrant;
  final Future<void> Function()? onEnsureSyncServerEnabled;
  final Future<void> Function(String newPairingCode)? onAdoptMeshPairingCode;

  RawDatagramSocket? _udp;
  HttpServer? _server;
  int _boundPort = 0;
  bool _running = false;
  bool _disposed = false;
  String _statusText = '未启动';
  String _lastReceivedText = '';
  final List<LocalSendLogEntry> _logs = [];
  Timer? _remoteTimer;
  bool _remotePolling = false;
  bool _outgoingPairCancelled = false;

  final Map<String, DiscoveredLocalSendPeer> _peers = {};
  final Map<String, _IncomingSession> _sessions = {};
  final Map<String, _IncomingPairState> _incomingPairs = {};
  final List<PendingPairRequest> _remotePendingPairs = [];

  final _peersController = StreamController<List<DiscoveredLocalSendPeer>>.broadcast();
  final _changesController = StreamController<void>.broadcast();
  final _receivedController = StreamController<String>.broadcast();

  LocalSendHubClient({
    String? alias,
    String? downloadDir,
    this.acceptIncoming = true,
    this.autoAcceptText = true,
    this.enableMulticast = true,
    this.portCandidates = defaultPortCandidates,
    String? fingerprint,
    this.remoteControl,
    this.zimeSyncInfoProvider,
    this.issueGrant,
    this.onEnsureSyncServerEnabled,
    this.onAdoptMeshPairingCode,
  }) : alias = (alias == null || alias.trim().isEmpty) ? 'ZIME Hub' : alias.trim(),
        downloadDir = (downloadDir == null || downloadDir.trim().isEmpty)
            ? _defaultDownloadDir()
            : downloadDir.trim(),
        fingerprint = fingerprint ?? _defaultFingerprint();

  static String _defaultDownloadDir() => ZimePaths.downloadsDir;

  static String _defaultFingerprint() {
    final home = ZimePaths.homeDir;
    final seed = 'zime-hub:${Platform.localHostname}:$home';
    final a = _fnv1a(seed, 0x811c9dc5);
    final b = _fnv1a(seed, 0x9e3779b9);
    return 'zime-${a.toRadixString(16).padLeft(8, '0')}${b.toRadixString(16).padLeft(8, '0')}';
  }

  static int _fnv1a(String input, int seed) {
    var hash = seed & 0xffffffff;
    for (final code in input.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  bool get isRemoteMode => remoteControl != null;

  Stream<List<DiscoveredLocalSendPeer>> get peersStream => _peersController.stream;
  Stream<void> get changesStream => _changesController.stream;
  Stream<String> get receivedStream => _receivedController.stream;

  List<DiscoveredLocalSendPeer> get peers => _peers.values.toList();
  List<DiscoveredLocalSendPeer> get zimePeers =>
      _peers.values.where((p) => p.isZimePeer).toList();
  List<PendingPairRequest> get pendingPairRequests {
    if (isRemoteMode) return List.unmodifiable(_remotePendingPairs);
    _pruneExpiredPairs();
    return _incomingPairs.values
        .where((e) => e.status == 'pending')
        .map((e) => e.request)
        .toList();
  }

  List<LocalSendLogEntry> get logs => List.unmodifiable(_logs);
  bool get isRunning => _running;
  int get boundPort => _boundPort;
  String get statusText => _statusText;
  String get lastReceivedText => _lastReceivedText;

  Map<String, dynamic> deviceInfo({bool? announce}) {
    final sync = zimeSyncInfoProvider?.call();
    return {
      'alias': alias,
      'version': '2.1',
      'deviceModel': Platform.isMacOS
          ? 'macOS'
          : Platform.isWindows
              ? 'Windows'
              : Platform.isLinux
                  ? 'Linux'
                  : 'Android',
      'deviceType': Platform.isAndroid ? 'mobile' : 'desktop',
      'fingerprint': fingerprint,
      'port': _boundPort > 0 ? _boundPort : multicastPort,
      'protocol': 'http',
      'download': false,
      'announce': ?announce,
      if (sync != null && sync.deviceId.isNotEmpty)
        'zimeSync': ZimeSyncPeerMeta(
          deviceId: sync.deviceId,
          syncPort: sync.syncPort,
          syncEnabled: sync.syncEnabled,
          role: sync.role,
          meshId: sync.meshId,
        ).toJson(),
    };
  }

  void _change() {
    if (!_disposed && !_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  void _log(String message) {
    final now = DateTime.now();
    final stamp = '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    _logs.insert(0, LocalSendLogEntry(time: now, message: message));
    if (_logs.length > 40) _logs.removeLast();
    _logSink('[$stamp] $message');
    _change();
  }

  void _logSink(String line) {}

  void _pruneExpiredPairs() {
    final cutoff = DateTime.now().subtract(const Duration(seconds: 120));
    _incomingPairs.removeWhere((_, v) => v.request.createdAt.isBefore(cutoff));
  }

  Future<void> start() async {
    if (_disposed) return;
    if (remoteControl != null) {
      await _startRemote(forceStart: true);
      return;
    }
    if (_running) {
      await scanNearby();
      return;
    }
    final errors = <String>[];
    for (final port in portCandidates) {
      try {
        final server = await HttpServer.bind(InternetAddress.anyIPv4, port, shared: false);
        _server = server;
        _boundPort = server.port;
        server.listen(_handleRequest, onError: (_) {});
        break;
      } catch (e) {
        errors.add('$port: $e');
      }
    }
    if (_server == null) {
      _statusText = '端口 ${portCandidates.join('/')} 均被占用';
      _log('LocalSend 服务启动失败：${errors.isEmpty ? '无可用端口' : errors.first}');
      _change();
      return;
    }
    _running = true;
    _statusText = '在线 · 端口 $_boundPort（LocalSend v2.1）';
    _log('LocalSend 服务已启动，监听 $_boundPort，指纹 ${fingerprint.substring(0, fingerprint.length.clamp(0, 16))}…');

    if (enableMulticast) {
      await _startMulticast();
      await scanNearby();
    }
    _change();
  }

  Future<void> refreshRemote() async {
    if (_disposed || remoteControl == null) return;
    await _startRemote(forceStart: false);
  }

  Future<void> _startRemote({required bool forceStart}) async {
    _ensureRemotePolling();
    try {
      if (forceStart) {
        final resp = await remoteControl!.request('localsend.start');
        _applyRemoteStatus(resp['status']);
      }
      await _pollRemote();
    } catch (e) {
      _running = false;
      _statusText = 'ZIME 主进程未就绪（$e）';
      _change();
    }
  }

  void _ensureRemotePolling() {
    if (_remoteTimer != null || _disposed) return;
    _remoteTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_pollRemote()),
    );
  }

  Future<void> _pollRemote() async {
    if (_disposed || remoteControl == null || _remotePolling) return;
    _remotePolling = true;
    try {
      final resp = await remoteControl!.request(
        'localsend.status',
        timeout: const Duration(seconds: 4),
      );
      _applyRemoteStatus(resp['status']);
    } catch (e) {
      if (_running || _statusText != 'ZIME 主进程未就绪（$e）') {
        _running = false;
        _boundPort = 0;
        _statusText = 'ZIME 主进程未就绪（$e）';
        _change();
      }
    } finally {
      _remotePolling = false;
    }
  }

  void _applyRemoteStatus(dynamic raw) {
    if (raw is! Map) return;
    final map = Map<String, dynamic>.from(raw);
    final wasRunning = _running;
    final oldStatus = _statusText;
    final oldPort = _boundPort;
    final oldPendingCount = _remotePendingPairs.length;
    final oldLogs = List<String>.from(_logs.map((e) => e.message));
    _running = map['running'] == true;
    final port = map['boundPort'];
    _boundPort = port is num ? port.toInt() : 0;
    _statusText = (map['statusText'] ?? '未启动').toString();

    final nextPeers = <String, DiscoveredLocalSendPeer>{};
    final rawPeers = map['peers'];
    if (rawPeers is List) {
      for (final item in rawPeers) {
        if (item is! Map) continue;
        final p = Map<String, dynamic>.from(item);
        final fp = (p['fingerprint'] ?? '').toString();
        if (fp.isEmpty || fp == fingerprint) continue;
        nextPeers[fp] = DiscoveredLocalSendPeer(
          fingerprint: fp,
          alias: (p['alias'] ?? 'LocalSend').toString(),
          ip: (p['ip'] ?? '').toString(),
          port: p['port'] is num ? (p['port'] as num).toInt() : multicastPort,
          protocol: (p['protocol'] ?? 'http').toString(),
          deviceModel: (p['deviceModel'] ?? '').toString(),
          deviceType: (p['deviceType'] ?? '').toString(),
          zimeSync: ZimeSyncPeerMeta.fromJson(p['zimeSync']),
        );
      }
    }
    var peersChanged = nextPeers.length != _peers.length;
    if (!peersChanged) {
      for (final entry in nextPeers.entries) {
        final old = _peers[entry.key];
        final cur = entry.value;
        if (old == null ||
            old.alias != cur.alias ||
            old.ip != cur.ip ||
            old.port != cur.port ||
            old.zimeSync?.deviceId != cur.zimeSync?.deviceId ||
            old.zimeSync?.syncPort != cur.zimeSync?.syncPort) {
          peersChanged = true;
          break;
        }
      }
    }
    _peers
      ..clear()
      ..addAll(nextPeers);
    if (peersChanged && !_peersController.isClosed) {
      _peersController.add(peers);
    }

    _remotePendingPairs.clear();
    final rawPairs = map['pendingPairs'];
    if (rawPairs is List) {
      for (final item in rawPairs) {
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);
        final rid = (m['requestId'] ?? '').toString();
        if (rid.isEmpty) continue;
        _remotePendingPairs.add(PendingPairRequest(
          requestId: rid,
          fromDeviceId: (m['fromDeviceId'] ?? '').toString(),
          fromAlias: (m['fromAlias'] ?? 'ZIME 设备').toString(),
          fromPlatform: (m['fromPlatform'] ?? '').toString(),
          fromIp: (m['fromIp'] ?? '').toString(),
          fromSyncPort: m['fromSyncPort'] is num ? (m['fromSyncPort'] as num).toInt() : 0,
          code: (m['code'] ?? '').toString(),
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            m['createdAtMs'] is num
                ? (m['createdAtMs'] as num).toInt()
                : DateTime.now().millisecondsSinceEpoch,
          ),
        ));
      }
    }

    final rawLogs = map['logs'];
    var logsChanged = false;
    if (rawLogs is List) {
      final nextMessages = rawLogs.map((line) => line.toString()).toList();
      logsChanged =
          nextMessages.length != oldLogs.length ||
          (nextMessages.isNotEmpty && nextMessages.first != oldLogs.first);
      if (logsChanged) {
        final now = DateTime.now();
        _logs
          ..clear()
          ..addAll(
            nextMessages.reversed.map(
              (line) => LocalSendLogEntry(time: now, message: line),
            ),
          );
      }
    }
    if (wasRunning != _running ||
        oldStatus != _statusText ||
        oldPort != _boundPort ||
        oldPendingCount != _remotePendingPairs.length ||
        peersChanged ||
        logsChanged) {
      _change();
    }
  }

  Future<void> _startMulticast() async {
    try {
      if (_udp != null) return;
      final sock = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        multicastPort,
        reuseAddress: true,
        reusePort: !Platform.isWindows,
      );
      try {
        sock.joinMulticast(InternetAddress(multicastAddr));
      } catch (e) {
        _log('加入组播失败（仍可手动连接）：$e');
      }
      sock.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = sock.receive();
        if (dg == null) return;
        try {
          final map = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          final fp = (map['fingerprint'] ?? '').toString();
          if (fp.isEmpty || fp == fingerprint) return;
          final info = DiscoveredLocalSendPeer(
            fingerprint: fp,
            alias: (map['alias'] ?? 'LocalSend').toString(),
            ip: dg.address.address,
            port: (map['port'] is num) ? (map['port'] as num).toInt() : multicastPort,
            protocol: (map['protocol'] ?? 'http').toString(),
            deviceModel: (map['deviceModel'] ?? '').toString(),
            deviceType: (map['deviceType'] ?? 'desktop').toString(),
            zimeSync: ZimeSyncPeerMeta.fromJson(map['zimeSync']),
          );
          _recordPeer(info);
          if (map['announce'] == true) {
            _sendMulticast(announce: false);
          }
        } catch (_) {}
      });
      _udp = sock;
    } catch (e) {
      _log('UDP 组播不可用：$e');
    }
  }

  Future<void> scanNearby() async {
    if (remoteControl != null) {
      try {
        await remoteControl!.request('localsend.scan');
        await _pollRemote();
      } catch (e) {
        _statusText = 'ZIME 主进程未就绪（$e）';
        _change();
      }
      return;
    }
    if (!_running) {
      await start();
      return;
    }
    if (_peers.isNotEmpty) {
      _peers.clear();
      _peersController.add(peers);
    }
    _sendMulticast(announce: true);
    _log('已广播发现包 $multicastAddr:$multicastPort');
  }

  void _sendMulticast({required bool announce}) {
    final sock = _udp;
    if (sock == null) return;
    try {
      final payload = utf8.encode(jsonEncode(deviceInfo(announce: announce)));
      sock.send(payload, InternetAddress(multicastAddr), multicastPort);
    } catch (_) {}
  }

  void _recordPeer(DiscoveredLocalSendPeer peer) {
    if (peer.fingerprint == fingerprint) return;
    final existing = _peers[peer.fingerprint];
    if (existing != null &&
        existing.alias == peer.alias &&
        existing.ip == peer.ip &&
        existing.port == peer.port &&
        existing.zimeSync?.deviceId == peer.zimeSync?.deviceId &&
        existing.zimeSync?.syncPort == peer.zimeSync?.syncPort &&
        existing.zimeSync?.syncEnabled == peer.zimeSync?.syncEnabled &&
        existing.zimeSync?.meshId == peer.zimeSync?.meshId) {
      return;
    }
    _peers[peer.fingerprint] = peer;
    if (!_peersController.isClosed) _peersController.add(peers);
    _change();
  }

  // MARK: - Zero-QR 6-digit Pairing (Approve / Reject / Request)

  Future<void> approvePairing(String requestId) async {
    if (remoteControl != null) {
      await remoteControl!.request(
        'localsend.pair_approve',
        fields: {'requestId': requestId},
      );
      await _pollRemote();
      return;
    }
    _pruneExpiredPairs();
    final state = _incomingPairs[requestId];
    if (state == null) return;
    if (onEnsureSyncServerEnabled != null) {
      await onEnsureSyncServerEnabled!();
    }
    final host = zimeSyncInfoProvider?.call();
    if (_incomingPairs[requestId]!=state||state.status!='pending')return;
    final token=issueGrant==null?host?.pairingCode:issueGrant!(state.request);
    if (host == null || token==null || token.length < 16) {
      state.status = 'rejected';
      _change();
      return;
    }
    state.status = 'approved';
    state.approvedPayload = {
      'status': 'approved',
      'syncPort': host.syncPort,
      'pairingCode': token,
      'deviceId': host.deviceId,
      'deviceName': host.deviceName.isEmpty ? alias : host.deviceName,
      'platform': Platform.isMacOS
          ? 'macos'
          : Platform.isWindows
              ? 'windows'
              : 'linux',
      'role': host.role,
      'meshId': host.meshId,
      'hasMesh': host.hasMesh,
    };
    _log('已同意「${state.request.fromAlias}」的局域网同步配对（确认码 ${state.request.code}）');
    _change();
  }

  Future<void> rejectPairing(String requestId) async {
    if (remoteControl != null) {
      await remoteControl!.request(
        'localsend.pair_reject',
        fields: {'requestId': requestId},
      );
      await _pollRemote();
      return;
    }
    final state = _incomingPairs[requestId];
    if (state == null) return;
    state.status = 'rejected';
    _log('已拒绝「${state.request.fromAlias}」的同步配对请求');
    _change();
  }

  void cancelOutgoingPairing() {
    _outgoingPairCancelled = true;
  }

  /// Sends a zero-QR pairing request to a discovered ZIME desktop peer over its LocalSend HTTP port,
  /// displays a 6-digit verification code locally, and polls until approved/rejected/timed out.
  Future<ZimePairGrant> requestZimePairing(
    DiscoveredLocalSendPeer peer, {
    required String myDeviceId,
    required String myAlias,
    required String myPlatform,
    required int mySyncPort,
    required void Function(String code) onCodeGenerated,
  }) async {
    _outgoingPairCancelled = false;
    final rng = Random.secure();
    final code = List.generate(6, (_) => rng.nextInt(10)).join();
    final requestId = _uuidLike();
    onCodeGenerated(code);

    final scheme = peer.protocol.toLowerCase() == 'https' ? 'https' : 'http';
    final base = '$scheme://${peer.ip}:${peer.port}';

    final client = HttpClient();
    client.findProxy = (_) => 'DIRECT';
    client.badCertificateCallback = (_, _, _) => true;
    client.connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.postUrl(Uri.parse('$base/api/zime/v1/pair/request'));
      req.headers.contentType = ContentType.json;
      final body = utf8.encode(jsonEncode({
        'requestId': requestId,
        'fromDeviceId': myDeviceId,
        'fromAlias': myAlias,
        'fromPlatform': myPlatform,
        'fromSyncPort': mySyncPort,
        'code': code,
      }));
      req.contentLength = body.length;
      req.add(body);
      final resp = await req.close();
      await resp.drain<void>();
      if (resp.statusCode != 200 && resp.statusCode != 202) {
        throw Exception('对方暂不支持免扫码配对（HTTP ${resp.statusCode}），请确认两端均已更新到最新 ZIME');
      }
      _log('已向「${peer.alias}」发起免扫码配对（确认码 $code）');

      final deadline = DateTime.now().add(const Duration(seconds: 120));
      while (DateTime.now().isBefore(deadline)) {
        if (_outgoingPairCancelled || _disposed) {
          throw Exception('已取消配对');
        }
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        if (_outgoingPairCancelled || _disposed) {
          throw Exception('已取消配对');
        }
        final pollReq = await client.getUrl(
          Uri.parse('$base/api/zime/v1/pair/status?requestId=${Uri.encodeQueryComponent(requestId)}'),
        );
        final pollResp = await pollReq.close();
        final pollBody = await pollResp.transform(utf8.decoder).join();
        if (pollResp.statusCode == 404) {
          throw Exception('配对请求已过期，请重试');
        }
        if (pollResp.statusCode != 200) continue;
        final data = jsonDecode(pollBody) as Map<String, dynamic>;
        final st = (data['status'] ?? '').toString();
        if (st == 'rejected') {
          throw Exception('对方拒绝了配对请求');
        }
        if (st == 'approved') {
          final syncPort = data['syncPort'] is num ? (data['syncPort'] as num).toInt() : 18740;
          final pairingCode = (data['pairingCode'] ?? '').toString();
          if (pairingCode.length < 16) {
            throw Exception('对方返回的配对码无效');
          }
          final grant = ZimePairGrant(
            serverUrl: 'http://${peer.ip}:$syncPort',
            syncPort: syncPort,
            pairingCode: pairingCode,
            deviceId: (data['deviceId'] ?? peer.zimeSync?.deviceId ?? peer.fingerprint).toString(),
            deviceName: (data['deviceName'] ?? peer.alias).toString(),
            platform: (data['platform'] ?? peer.deviceModel).toString(),
            role: (data['role'] ?? 'hub').toString(),
            ip: peer.ip,
            meshId: (data['meshId'] ?? computeZimeMeshId(pairingCode)).toString(),
            hasMesh: data['hasMesh'] == true,
          );
          _log('配对成功：已连接到「${grant.deviceName}」(${grant.serverUrl})');
          return grant;
        }
      }
      throw Exception('等待对方确认超时（120 秒），请在对方弹窗中点击「同意配对」');
    } finally {
      client.close(force: true);
    }
  }

  /// After peer approved pairing and granted [currentPairingCode], asks peer to adopt
  /// our existing mesh key [newPairingCode] so all devices in the mesh share one key.
  Future<bool> adoptPeerMeshKey(
    DiscoveredLocalSendPeer peer, {
    required String currentPairingCode,
    required String newPairingCode,
  }) async {
    if (currentPairingCode.trim().length < 16 || newPairingCode.trim().length < 16) {
      return false;
    }
    final scheme = peer.protocol.toLowerCase() == 'https' ? 'https' : 'http';
    final base = '$scheme://${peer.ip}:${peer.port}';
    final client = HttpClient();
    client.findProxy = (_) => 'DIRECT';
    client.badCertificateCallback = (_, _, _) => true;
    client.connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.postUrl(Uri.parse('$base/api/zime/v1/pair/adopt-mesh'));
      req.headers.contentType = ContentType.json;
      final body = utf8.encode(jsonEncode({
        'currentPairingCode': currentPairingCode.trim(),
        'newPairingCode': newPairingCode.trim(),
      }));
      req.contentLength = body.length;
      req.add(body);
      final resp = await req.close().timeout(const Duration(seconds: 6));
      await resp.drain<void>();
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final path = request.uri.path;
      final method = request.method.toUpperCase();
      final remoteIp = request.connectionInfo?.remoteAddress.address ?? '127.0.0.1';
      final cleanIp = remoteIp.startsWith('::ffff:') ? remoteIp.substring(7) : remoteIp;

      if (method == 'GET' && path == '/api/localsend/v2/info') {
        await _sendJson(request.response, 200, deviceInfo());
        return;
      }
      if (method == 'POST' && path == '/api/localsend/v2/register') {
        final body = await _readBody(request);
        final map = _tryJsonMap(body);
        if (map != null) _recordPeerFromInfo(map, cleanIp);
        await _sendJson(request.response, 200, deviceInfo());
        return;
      }
      if (method == 'POST' && path == '/api/zime/v1/pair/request') {
        _pruneExpiredPairs();
        final body = await _readBody(request);
        final map = _tryJsonMap(body);
        if (map == null) {
          await _sendJson(request.response, 400, {'error': 'invalid json'});
          return;
        }
        final reqId = (map['requestId'] ?? '').toString().trim();
        final code = (map['code'] ?? '').toString().trim();
        if (reqId.isEmpty || code.length < 4 || code.length > 12) {
          await _sendJson(request.response, 400, {'error': 'missing requestId/code'});
          return;
        }
        if(_incomingPairs.containsKey(reqId)){
          await _sendJson(request.response,409,{'error':'duplicate request'});
          return;
        }
        final pending = PendingPairRequest(
          requestId: reqId,
          fromDeviceId: (map['fromDeviceId'] ?? '').toString(),
          fromAlias: (map['fromAlias'] ?? 'ZIME 设备').toString(),
          fromPlatform: (map['fromPlatform'] ?? 'unknown').toString(),
          fromIp: cleanIp,
          fromSyncPort: map['fromSyncPort'] is num ? (map['fromSyncPort'] as num).toInt() : 0,
          code: code,
          createdAt: DateTime.now(),
        );
        _incomingPairs[reqId] = _IncomingPairState(pending);
        _log('收到「${pending.fromAlias}」($cleanIp) 的同步配对请求，确认码 $code');
        _change();
        await _sendJson(request.response, 202, {'status': 'pending', 'requestId': reqId});
        return;
      }
      if (method == 'POST' && path == '/api/zime/v1/pair/adopt-mesh') {
        if(issueGrant!=null){await _sendJson(request.response,403,{'error':'individual grants only'});return;}
        final body = await _readBody(request);
        final map = _tryJsonMap(body);
        final currentCode = (map?['currentPairingCode'] ?? '').toString().trim();
        final newCode = (map?['newPairingCode'] ?? '').toString().trim();
        final host = zimeSyncInfoProvider?.call();
        if (host == null ||
            host.pairingCode.trim().length < 16 ||
            currentCode != host.pairingCode.trim() ||
            newCode.length < 16) {
          await _sendJson(request.response, 403, {'error': 'forbidden'});
          return;
        }
        if (onAdoptMeshPairingCode != null) {
          await onAdoptMeshPairingCode!(newCode);
        }
        _sendMulticast(announce: true);
        _log('已同步加入统一局域网组网（meshId=${computeZimeMeshId(newCode)}）');
        await _sendJson(request.response, 200, {
          'status': 'adopted',
          'meshId': computeZimeMeshId(newCode),
        });
        return;
      }
      if (method == 'GET' && path == '/api/zime/v1/pair/status') {
        _pruneExpiredPairs();
        final reqId = request.uri.queryParameters['requestId'] ?? '';
        final state = _incomingPairs[reqId];
        if (state == null || state.request.fromIp!=cleanIp) {
          await _sendJson(request.response, 404, {'status': 'expired'});
          return;
        }
        if (state.status == 'approved' && state.approvedPayload != null) {
          final payload = state.approvedPayload!;
          _incomingPairs.remove(reqId); // One-time delivery!
          _change();
          await _sendJson(request.response, 200, payload);
          return;
        }
        if (state.status == 'rejected') {
          _incomingPairs.remove(reqId);
          _change();
          await _sendJson(request.response, 200, {'status': 'rejected'});
          return;
        }
        await _sendJson(request.response, 200, {'status': 'pending'});
        return;
      }
      if (method == 'POST' && path == '/api/localsend/v2/prepare-upload') {
        if (!acceptIncoming) {
          await _sendJson(request.response, 403, {'error': '接收已关闭'});
          return;
        }
        final body = await _readBody(request);
        final map = _tryJsonMap(body);
        if (map == null) {
          request.response.statusCode = 400;
          await request.response.close();
          return;
        }
        final info = map['info'];
        String senderAlias = 'LocalSend';
        if (info is Map) {
          final infoMap = info.cast<String, dynamic>();
          senderAlias = (infoMap['alias'] ?? senderAlias).toString();
          _recordPeerFromInfo(infoMap, cleanIp);
        }
        final filesMap = <String, _FileMeta>{};
        final rawFiles = map['files'];
        if (rawFiles is Map) {
          rawFiles.forEach((key, value) {
            if (value is Map) {
              filesMap[key.toString()] = _FileMeta.fromJson(value.cast<String, dynamic>());
            }
          });
        }
        if (filesMap.isEmpty) {
          request.response.statusCode = 400;
          await request.response.close();
          return;
        }
        final sid = _uuidLike();
        final tokens = <String, String>{};
        for (final fid in filesMap.keys) {
          tokens[fid] = _uuidLike().replaceAll('-', '');
        }
        _sessions[sid] = _IncomingSession(
          sessionId: sid,
          senderAlias: senderAlias,
          files: filesMap,
          tokens: tokens,
        );
        _log('收到「$senderAlias」的传输请求（${filesMap.length} 个文件）');
        await _sendJson(request.response, 200, {'sessionId': sid, 'files': tokens});
        return;
      }
      if (method == 'POST' && path == '/api/localsend/v2/upload') {
        final q = request.uri.queryParameters;
        final sid = q['sessionId'] ?? '';
        final fid = q['fileId'] ?? '';
        final token = q['token'] ?? '';
        final session = _sessions[sid];
        if (session == null || session.tokens[fid] != token || !session.files.containsKey(fid)) {
          request.response.statusCode = 403;
          await request.response.close();
          return;
        }
        final meta = session.files[fid]!;
        if (request.contentLength > 256 * 1024 * 1024) {
          request.response.statusCode = 413;
          await request.response.close();
          return;
        }
        final bytes = await _readBody(request);
        _sessions.remove(sid);
        await _handleReceived(session.senderAlias, meta, bytes);
        request.response.statusCode = 200;
        await request.response.close();
        return;
      }
      if (method == 'POST' && path == '/api/localsend/v2/cancel') {
        final sid = request.uri.queryParameters['sessionId'] ?? '';
        if (sid.isNotEmpty) _sessions.remove(sid);
        request.response.statusCode = 200;
        await request.response.close();
        return;
      }
      request.response.statusCode = 404;
      await request.response.close();
    } catch (e) {
      try {
        request.response.statusCode = 500;
        await request.response.close();
      } catch (_) {}
    }
  }

  void _recordPeerFromInfo(Map<String, dynamic> info, String ip) {
    final fp = (info['fingerprint'] ?? '').toString();
    if (fp.isEmpty || fp == fingerprint) return;
    _recordPeer(DiscoveredLocalSendPeer(
      fingerprint: fp,
      alias: (info['alias'] ?? 'LocalSend').toString(),
      ip: ip,
      port: (info['port'] is num) ? (info['port'] as num).toInt() : multicastPort,
      protocol: (info['protocol'] ?? info['protocolName'] ?? 'http').toString(),
      deviceModel: (info['deviceModel'] ?? '').toString(),
      deviceType: (info['deviceType'] ?? 'desktop').toString(),
      zimeSync: ZimeSyncPeerMeta.fromJson(info['zimeSync']),
    ));
  }

  Future<void> _handleReceived(String sender, _FileMeta meta, List<int> bytes) async {
    final lowerType = meta.fileType.toLowerCase();
    final isText = lowerType.startsWith('text/plain') &&
        (meta.preview != null || bytes.length <= 65536);
    if (isText) {
      final text = utf8.decode(bytes, allowMalformed: true);
      if (text.isNotEmpty) {
        if (autoAcceptText) {
          _lastReceivedText = text;
          if (!_receivedController.isClosed) _receivedController.add(text);
          final preview = text.replaceAll('\n', ' ');
          _log('收到来自「$sender」的文本：${preview.length > 40 ? '${preview.substring(0, 40)}…' : preview}');
          _change();
          return;
        }
        _log('收到来自「$sender」的文本，但自动接收已关闭');
        return;
      }
    }

    try {
      final dir = Directory(downloadDir);
      dir.createSync(recursive: true);
      final safeName = meta.fileName.replaceAll(RegExp(r'[/\\]'), '_');
      var dest = File('${dir.path}${Platform.pathSeparator}$safeName');
      if (dest.existsSync()) {
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final dot = safeName.lastIndexOf('.');
        final stamped = dot > 0
            ? '${safeName.substring(0, dot)}-$stamp${safeName.substring(dot)}'
            : '$safeName-$stamp';
        dest = File('${dir.path}${Platform.pathSeparator}$stamped');
      }
      dest.writeAsBytesSync(bytes, flush: true);
      final kb = (bytes.length / 1024).toStringAsFixed(1);
      _log('收到来自「$sender」的文件「${dest.uri.pathSegments.last}」($kb KB) → ${dest.path}');
    } catch (e) {
      _log('保存来自「$sender」的文件失败：$e');
    }
    _change();
  }

  Future<String> sendText(DiscoveredLocalSendPeer peer, String text) {
    if (remoteControl != null) {
      return _sendRemote('localsend.send_text', {
        'fingerprint': peer.fingerprint,
        'text': text,
      });
    }
    final bytes = utf8.encode(text);
    final meta = _FileMeta(
      id: _uuidLike(),
      fileName: 'message.txt',
      size: bytes.length,
      fileType: 'text/plain',
      preview: text,
    );
    return _sendBinary(peer, bytes, meta);
  }

  Future<String> sendFile(DiscoveredLocalSendPeer peer, String filePath) async {
    if (remoteControl != null) {
      return _sendRemote('localsend.send_file', {
        'fingerprint': peer.fingerprint,
        'path': filePath,
      });
    }
    final file = File(filePath);
    if (!file.existsSync()) {
      throw Exception('文件不存在：$filePath');
    }
    final bytes = await file.readAsBytes();
    final name = file.uri.pathSegments.last;
    final meta = _FileMeta(
      id: _uuidLike(),
      fileName: name,
      size: bytes.length,
      fileType: _guessMime(name),
    );
    return _sendBinary(peer, bytes, meta);
  }

  Future<String> _sendRemote(String op, Map<String, dynamic> fields) async {
    final resp = await remoteControl!.request(
      op,
      fields: fields,
      timeout: const Duration(seconds: 40),
    );
    final message = (resp['message'] ?? '').toString();
    if (resp['success'] != true) {
      throw Exception(message.isEmpty ? 'ZIME 主进程发送失败' : message);
    }
    unawaited(_pollRemote());
    return message;
  }

  Future<String> _sendBinary(
    DiscoveredLocalSendPeer peer,
    List<int> bytes,
    _FileMeta meta,
  ) async {
    final client = HttpClient();
    client.findProxy = (_) => 'DIRECT';
    client.badCertificateCallback = (_, _, _) => true;
    client.connectionTimeout = const Duration(seconds: 8);
    try {
      final scheme = peer.protocol.toLowerCase() == 'https' ? 'https' : 'http';
      final base = '$scheme://${peer.ip}:${peer.port}';
      final prepReq = await client.postUrl(Uri.parse('$base/api/localsend/v2/prepare-upload'));
      prepReq.headers.contentType = ContentType.json;
      prepReq.add(utf8.encode(jsonEncode({
        'info': deviceInfo(),
        'files': {meta.id: meta.toJson()},
      })));
      final prepResp = await prepReq.close();
      final prepBody = await prepResp.transform(utf8.decoder).join();
      if (prepResp.statusCode == 403) {
        throw Exception('对方拒绝了接收请求');
      }
      if (prepResp.statusCode != 200) {
        throw Exception('握手失败 (HTTP ${prepResp.statusCode})');
      }
      final prepMap = jsonDecode(prepBody) as Map<String, dynamic>;
      final sid = (prepMap['sessionId'] ?? '').toString();
      final filesResp = prepMap['files'];
      final token = filesResp is Map ? (filesResp[meta.id] ?? '').toString() : '';
      if (sid.isEmpty || token.isEmpty) {
        throw Exception('握手响应缺少 sessionId / token');
      }

      final uploadUri = Uri.parse(
        '$base/api/localsend/v2/upload?sessionId=${Uri.encodeQueryComponent(sid)}'
        '&fileId=${Uri.encodeQueryComponent(meta.id)}'
        '&token=${Uri.encodeQueryComponent(token)}',
      );
      final upReq = await client.postUrl(uploadUri);
      upReq.headers.contentType = ContentType.binary;
      upReq.add(bytes);
      final upResp = await upReq.close();
      await upResp.drain<void>();
      if (upResp.statusCode < 200 || upResp.statusCode >= 300) {
        throw Exception('发送失败 (HTTP ${upResp.statusCode})');
      }
      final msg = '已发送「${meta.fileName}」至 ${peer.alias}';
      _log(msg);
      return msg;
    } finally {
      client.close(force: true);
    }
  }

  static String _guessMime(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final ext = dot >= 0 ? fileName.substring(dot + 1).toLowerCase() : '';
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'pdf':
        return 'application/pdf';
      case 'txt':
      case 'md':
        return 'text/plain';
      case 'zip':
        return 'application/zip';
      case 'mp4':
        return 'video/mp4';
      default:
        return 'application/octet-stream';
    }
  }

  static Future<List<int>> _readBody(HttpRequest request) async {
    final out = <int>[];
    await for (final chunk in request) {
      out.addAll(chunk);
    }
    return out;
  }

  static Map<String, dynamic>? _tryJsonMap(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (_) {}
    return null;
  }

  static Future<void> _sendJson(HttpResponse response, int status, Object body) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.add(utf8.encode(jsonEncode(body)));
    await response.close();
  }

  static String _uuidLike() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    String hex(int i) => bytes[i].toRadixString(16).padLeft(2, '0');
    return '${hex(0)}${hex(1)}${hex(2)}${hex(3)}-'
        '${hex(4)}${hex(5)}-${hex(6)}${hex(7)}-'
        '${hex(8)}${hex(9)}-${hex(10)}${hex(11)}${hex(12)}${hex(13)}${hex(14)}${hex(15)}';
  }

  Future<void> dispose() async {
    _disposed = true;
    _outgoingPairCancelled = true;
    _remoteTimer?.cancel();
    _remoteTimer = null;
    try {
      await _server?.close(force: true);
    } catch (_) {}
    _server = null;
    _udp?.close();
    _udp = null;
    _running = false;
    if (!_peersController.isClosed) await _peersController.close();
    if (!_changesController.isClosed) await _changesController.close();
    if (!_receivedController.isClosed) await _receivedController.close();
  }
}
