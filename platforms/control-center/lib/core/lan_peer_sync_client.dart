import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'clipboard_sync_server.dart';
import 'native_bridge.dart';
import 'zime_rust_ffi.dart';

/// Desktop-to-Desktop LAN Sync Client (Mac <-> Windows, zero phone required).
/// Speaks the exact same `protocol/clipboard-v1` + `POST /api/userdb/sync`
/// protocol as macOS `ClipboardSyncManager` and Android `LanUserDbSync`.
class LanPeerSyncClient {
  final ClipboardTextStore clipboard;
  final ZimeRustCore rust;
  final String userDir;
  final String myDeviceId;
  final String myDeviceName;
  final String myPlatform;
  final bool Function() isHubProvider;
  final void Function()? onStatusChanged;
  final void Function()? onDataMerged;

  String peerDeviceId;
  String peerName;
  String peerUrl;
  String pairingCode;
  String peerPlatform;

  bool _running = false;
  bool _online = false;
  bool _syncing = false;
  String _statusText = '未连接';
  String _lastClipHash = '';
  HttpClient? _sseHttp;
  Timer? _localPollTimer;
  Timer? _reconnectTimer;

  LanPeerSyncClient({
    required this.clipboard,
    required this.userDir,
    required this.myDeviceId,
    required this.myDeviceName,
    required this.myPlatform,
    required this.isHubProvider,
    required this.peerDeviceId,
    required this.peerName,
    required this.peerUrl,
    required this.pairingCode,
    required this.peerPlatform,
    this.onStatusChanged,
    this.onDataMerged,
    ZimeRustCore? rust,
  }) : rust = rust ?? ZimeRustCore.instance;

  bool get isRunning => _running;
  bool get isOnline => _online;
  bool get isSyncing => _syncing;
  String get statusText => _statusText;

  String get _basicAuth {
    final raw = 'zime:$pairingCode';
    return 'Basic ${base64Encode(utf8.encode(raw))}';
  }

  void _setStatus(bool online, String text) {
    if (_online == online && _statusText == text) return;
    _online = online;
    _statusText = text;
    onStatusChanged?.call();
  }

  void updateEndpoint(String newUrl, {String? newName}) {
    final trimmed = newUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return;
    if (newName != null && newName.trim().isNotEmpty) {
      peerName = newName.trim();
    }
    if (trimmed == peerUrl) return;
    peerUrl = trimmed;
    if (_running) {
      _closeSse();
      unawaited(_connectAndLoop());
    }
  }

  void start() {
    if (_running) return;
    _running = true;
    _setStatus(false, '正在连接 $peerName…');
    unawaited(_initLocalHash());
    unawaited(_connectAndLoop());
    _localPollTimer = Timer.periodic(
      const Duration(milliseconds: 1400),
      (_) => unawaited(_checkLocalClipboardAndPush()),
    );
  }

  void stop({bool notify = true}) {
    _running = false;
    _localPollTimer?.cancel();
    _localPollTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _closeSse();
    if (notify) {
      _setStatus(false, '已断开');
    } else {
      _online = false;
      _statusText = '已断开';
    }
  }

  void _closeSse() {
    try {
      _sseHttp?.close(force: true);
    } catch (_) {}
    _sseHttp = null;
  }

  Future<void> _initLocalHash() async {
    try {
      final text = await clipboard.readText();
      if (text != null && text.trim().isNotEmpty) {
        _lastClipHash = _hashOf(text);
      }
    } catch (_) {}
  }

  String _hashOf(String text) {
    final profileJson = rust.createClipboardProfile(text, source: 'ZIME-Hub');
    if (profileJson != null) {
      try {
        final map = jsonDecode(profileJson) as Map<String, dynamic>;
        final h = (map['hash'] ?? '').toString();
        if (h.isNotEmpty) return h;
      } catch (_) {}
    }
    return text.hashCode.toRadixString(16);
  }

  static HttpClient _directHttpClient(Duration timeout) {
    final c = HttpClient()
      ..connectionTimeout = timeout
      ..findProxy = (_) => 'DIRECT';
    return c;
  }

  Future<bool> probe() async {
    final client = _directHttpClient(const Duration(seconds: 4));
    try {
      final req = await client.getUrl(Uri.parse('$peerUrl/api/clipboard'));
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      final resp = await req.close().timeout(const Duration(seconds: 4));
      await resp.drain<void>();
      if (resp.statusCode == 200 || resp.statusCode == 204 || resp.statusCode == 304) {
        _setStatus(true, '在线 · 实时剪贴板双向同步中');
        return true;
      }
      if (resp.statusCode == 401) {
        _setStatus(false, '配对码已失效，请重新一键配对');
        return false;
      }
      _setStatus(false, '连接异常 (HTTP ${resp.statusCode})');
      return false;
    } catch (_) {
      _setStatus(false, '对方离线（等待局域网自动重连）');
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _connectAndLoop() async {
    if (!_running) return;
    final ok = await probe();
    if (!_running) return;
    if (!ok) {
      _scheduleReconnect();
      return;
    }
    unawaited(_pullRemoteClipboard());
    final sse = _directHttpClient(const Duration(seconds: 6));
    _sseHttp = sse;
    try {
      final req = await sse.getUrl(Uri.parse('$peerUrl/api/clipboard/events'));
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      req.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      final resp = await req.close();
      if (resp.statusCode != 200) {
        _setStatus(false, resp.statusCode == 401 ? '配对码已失效' : '事件流连接失败 (${resp.statusCode})');
        _scheduleReconnect();
        return;
      }
      _setStatus(true, '在线 · 实时剪贴板双向同步中');
      await for (final line in resp.transform(utf8.decoder).transform(const LineSplitter())) {
        if (!_running) break;
        if (line.startsWith('data:')) {
          unawaited(_pullRemoteClipboard());
        }
      }
    } catch (_) {
      if (_running) _setStatus(false, '连接中断，正在重连…');
    } finally {
      _closeSse();
      if (_running) _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (!_running || _reconnectTimer != null) return;
    _reconnectTimer = Timer(const Duration(seconds: 6), () {
      _reconnectTimer = null;
      if (_running) unawaited(_connectAndLoop());
    });
  }

  Future<void> _pullRemoteClipboard() async {
    if (!_running) return;
    final client = _directHttpClient(const Duration(seconds: 4));
    try {
      final req = await client.getUrl(Uri.parse('$peerUrl/api/clipboard'));
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      if (_lastClipHash.isNotEmpty) {
        req.headers.set(HttpHeaders.ifNoneMatchHeader, '"$_lastClipHash"');
      }
      final resp = await req.close().timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return;
      }
      final body = await resp.transform(utf8.decoder).join();
      final map = jsonDecode(body) as Map<String, dynamic>;
      final text = map['text'];
      final hash = (map['hash'] ?? '').toString();
      if (text is String && text.isNotEmpty && hash != _lastClipHash) {
        _lastClipHash = hash.isNotEmpty ? hash : _hashOf(text);
        await clipboard.writeText(text);
      }
    } catch (_) {
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _checkLocalClipboardAndPush() async {
    if (!_running || !_online) return;
    try {
      final text = await clipboard.readText();
      if (text == null || text.trim().isEmpty) return;
      if (text.contains('\u0000') || utf8.encode(text).length > ClipboardSyncServer.maxTextBytes) {
        return;
      }
      final hash = _hashOf(text);
      if (hash == _lastClipHash) return;
      _lastClipHash = hash;
      final profileJson = rust.createClipboardProfile(text, source: 'ZIME-$myPlatform');
      if (profileJson == null) return;

      final client = _directHttpClient(const Duration(seconds: 4));
      try {
        final req = await client.putUrl(Uri.parse('$peerUrl/api/clipboard'));
        req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(profileJson));
        final resp = await req.close().timeout(const Duration(seconds: 4));
        await resp.drain<void>();
      } finally {
        client.close(force: true);
      }
    } catch (_) {}
  }

  /// Syncs custom phrases & typing stats with the paired peer over `POST /api/userdb/sync`.
  Future<String> syncUserDataNow() async {
    if (_syncing) return '同步进行中…';
    _syncing = true;
    onStatusChanged?.call();
    final client = _directHttpClient(const Duration(seconds: 10));
    try {
      final payload = buildLocalUserDbPayload(
        userDir: userDir,
        rust: rust,
        deviceId: myDeviceId,
        deviceName: myDeviceName,
        platform: myPlatform,
        isHub: isHubProvider(),
      );
      final req = await client.postUrl(Uri.parse('$peerUrl/api/userdb/sync'));
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(payload)));
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode == 401) {
        _setStatus(false, '配对码已失效，请重新配对');
        throw Exception('配对码已失效');
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('同步失败 (HTTP ${resp.statusCode})');
      }
      final incoming = jsonDecode(body) as Map<String, dynamic>;
      final merged = mergeRemoteUserDbPayload(
        userDir: userDir,
        rust: rust,
        myDeviceId: myDeviceId,
        incoming: incoming,
      );
      _setStatus(true, '在线 · 最近同步成功');
      onDataMerged?.call();
      if (merged.phrasesAdded > 0) {
        unawaited(ZimeNativeBridge.redeployRime());
      }
      return '局域网双向同步完成：新增短语 ${merged.phrasesAdded} 条，合并设备统计 ${merged.statsPeersMerged} 份';
    } finally {
      client.close(force: true);
      _syncing = false;
      onStatusChanged?.call();
    }
  }

  /// Shared helper used by BOTH `LanPeerSyncClient` (client) and `ClipboardSyncServer` (`POST /api/userdb/sync` server).
  static Map<String, dynamic> buildLocalUserDbPayload({
    required String userDir,
    required ZimeRustCore rust,
    required String deviceId,
    required String deviceName,
    required String platform,
    required bool isHub,
  }) {
    final phrases = rust.loadPhrases(userDir);
    final wirePhrases = [
      for (final p in phrases)
        {'Code': p.code, 'Text': p.text, 'Weight': p.weight},
    ];
    String? ownStats;
    final peerStats = <String, String>{};
    final peersDir = Directory('$userDir${Platform.pathSeparator}typing_stats_peers');
    if (peersDir.existsSync()) {
      for (final f in peersDir.listSync().whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (!name.endsWith('.txt')) continue;
        final id = name.substring(0, name.length - 4);
        final content = f.readAsStringSync();
        if (id == deviceId) {
          ownStats = content;
        } else {
          peerStats[id] = content;
        }
      }
    }
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'platform': platform,
      'is_hub': isHub,
      'databases': const <Object>[],
      'phrases': wirePhrases,
      'typing_stats': ?ownStats,
      if (peerStats.isNotEmpty) 'peer_typing_stats': peerStats,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  static ({int phrasesAdded, int statsPeersMerged}) mergeRemoteUserDbPayload({
    required String userDir,
    required ZimeRustCore rust,
    required String myDeviceId,
    required Map<String, dynamic> incoming,
  }) {
    var phrasesAdded = 0;
    final rawPhrases = incoming['phrases'];
    if (rawPhrases is List && rawPhrases.isNotEmpty) {
      final existing = rust.loadPhrases(userDir);
      final seen = <String>{
        for (final p in existing) '${p.code}\t${p.text}',
      };
      final merged = List<ZimePhrase>.from(existing);
      for (final item in rawPhrases) {
        if (item is! Map) continue;
        final code = (item['Code'] ?? item['code'] ?? '').toString().trim();
        final text = (item['Text'] ?? item['text'] ?? '').toString().trim();
        final weight = item['Weight'] is num
            ? (item['Weight'] as num).toInt()
            : (item['weight'] is num ? (item['weight'] as num).toInt() : 100);
        if (code.isEmpty || text.isEmpty) continue;
        final key = '$code\t$text';
        if (seen.add(key)) {
          merged.add(ZimePhrase(code: code, text: text, weight: weight));
          phrasesAdded++;
        }
      }
      if (phrasesAdded > 0) {
        rust.savePhrases(userDir, merged);
      }
    }

    var statsMerged = 0;
    final peersDir = Directory('$userDir${Platform.pathSeparator}typing_stats_peers');
    void writePeerStat(String id, String content) {
      final cleanId = id.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '');
      if (cleanId.isEmpty || cleanId == myDeviceId || !content.startsWith('v=')) return;
      peersDir.createSync(recursive: true);
      File('${peersDir.path}${Platform.pathSeparator}$cleanId.txt')
          .writeAsStringSync(content, flush: true);
      statsMerged++;
    }

    final remoteId = (incoming['device_id'] ?? '').toString();
    final remoteStats = incoming['typing_stats'];
    if (remoteId.isNotEmpty && remoteStats is String && remoteStats.isNotEmpty) {
      writePeerStat(remoteId, remoteStats);
    }
    final remotePeerMap = incoming['peer_typing_stats'];
    if (remotePeerMap is Map) {
      remotePeerMap.forEach((k, v) {
        if (v is String && v.isNotEmpty) writePeerStat(k.toString(), v);
      });
    }

    return (phrasesAdded: phrasesAdded, statsPeersMerged: statsMerged);
  }
}
