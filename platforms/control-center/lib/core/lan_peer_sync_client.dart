import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'windows_memory.dart';

import 'clipboard_sync_server.dart';
import 'native_bridge.dart';
import 'native_preferences.dart';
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
  final NativePreferences? nativePrefs;
  final bool autoSyncUserDbOnConnect;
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
  bool _didAutoUserDbSync = false;
  String _statusText = '未连接';
  String _lastClipHash = '';
  HttpClient? _sseHttp;
  Timer? _localPollTimer;
  Timer? _reconnectTimer;

  final WindowsMemory? memory;
  Map<String, dynamic> mesh = {};
  bool get managed => pairingCode.startsWith('zm2-');
  bool get paused => (mesh['paused'] as List? ?? []).any(
    (id) => id == myDeviceId || id == peerDeviceId,
  );
  bool get muted => (mesh['muted'] as List? ?? []).contains(myDeviceId);
  Timer? _heartbeat;
  bool _checking = false;
  bool _exchanging = false;

  Future<void> _verify(HttpClient http, String url) async {
    if (!managed) return;
    final uri = Uri.parse('$url/api/lan/verify');
    final random = Random.secure();
    final nonce = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final request = await http.getUrl(uri);
    request.followRedirects = false;
    request.headers.set('X-ZIME-Grant', pairingCode.substring(0, 13));
    request.headers.set('X-ZIME-Nonce', nonce);
    final response = await request.close().timeout(const Duration(seconds: 4));
    final expected = Hmac(
      sha256,
      utf8.encode(pairingCode),
    ).convert(utf8.encode('zime-lan-v1\n$nonce\n${uri.authority}'));
    if (response.statusCode == 401) throw StateError('授权已失效，请重新配对');
    if (response.headers.value('X-ZIME-Proof') !=
        base64Encode(expected.bytes)) {
      throw StateError('主机验证失败');
    }
    await response.drain<void>().timeout(const Duration(seconds: 4));
    if (url != peerUrl || !_running) throw StateError('连接已更改');
  }

  // The native LAN receivers frame request bodies by Content-Length.
  void _body(HttpClientRequest request, String body) {
    final bytes = utf8.encode(body);
    request.contentLength = bytes.length;
    request.add(bytes);
  }

  Future<String> _post(String path, String body) async {
    final http = _directHttpClient(const Duration(seconds: 4));
    final url = peerUrl;
    try {
      await _verify(http, url);
      final req = await http.postUrl(Uri.parse('$url/api/$path'));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      req.headers.contentType = ContentType.json;
      _body(req, body);
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) {
        throw StateError('请求失败 (HTTP ${resp.statusCode})');
      }
      final data = await resp
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 6));
      if (!_running || url != peerUrl) throw StateError('连接已更改');
      return data;
    } finally {
      http.close(force: true);
    }
  }

  Future<void> meshAction(String action, String id) async {
    final data = await _post('mesh', jsonEncode({'action': action, 'id': id}));
    mesh = jsonDecode(data) as Map<String, dynamic>;
    onStatusChanged?.call();
  }

  Future<void> _checkMesh() async {
    if (_checking || !_running) return;
    _checking = true;
    try {
      final initial = mesh.isEmpty;
      await meshAction('status', '');
      if (initial && !paused) {
        unawaited(exchangeMemory().catchError((Object _) {}));
      }
      _setStatus(
        !paused,
        paused
            ? '组网已暂停'
            : muted
            ? '在线 · 本机暂停分享'
            : '在线 · 已独立授权',
      );
    } catch (e) {
      if (_running) {
        _setStatus(false, e is StateError ? e.message : '对方离线，正在重连');
      }
    } finally {
      _checking = false;
    }
  }

  Future<void> exchangeMemory() async {
    final store = memory;
    if (!managed ||
        mesh.isEmpty ||
        store == null ||
        paused ||
        !_running ||
        _exchanging) {
      return;
    }
    _exchanging = true;
    try {
      final view = await store.request({'op': 'status'});
      if (view['enabled'] != true) return;
      final wire = await _post(
        'voice-memory',
        muted ? '' : view['wire'] as String,
      );
      if (wire.isNotEmpty) await store.request({'op': 'merge', 'wire': wire});
    } finally {
      _exchanging = false;
    }
  }

  LanPeerSyncClient({
    this.memory,
    required this.clipboard,
    required this.userDir,
    required this.myDeviceId,
    required this.myDeviceName,
    required this.myPlatform,
    required this.isHubProvider,
    this.nativePrefs,
    this.autoSyncUserDbOnConnect = false,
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
    if (managed) {
      unawaited(_checkMesh());
      _heartbeat = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(_checkMesh()),
      );
    }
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
    _didAutoUserDbSync = false;
    _heartbeat?.cancel();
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
      await _verify(client, peerUrl);
      final req = await client.getUrl(Uri.parse('$peerUrl/api/clipboard'));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      final resp = await req.close().timeout(const Duration(seconds: 4));
      await resp.drain<void>();
      if (resp.statusCode == 200 ||
          resp.statusCode == 204 ||
          resp.statusCode == 304) {
        _setStatus(true, '在线 · 实时剪贴板双向同步中');
        return true;
      }
      if (resp.statusCode == 401) {
        _setStatus(false, '配对码已失效，请重新一键配对');
        return false;
      }
      _setStatus(false, '连接异常 (HTTP ${resp.statusCode})');
      return false;
    } catch (e) {
      _setStatus(false, e is StateError ? e.message : '对方离线（等待局域网自动重连）');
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
      await _verify(sse, peerUrl);
      final req = await sse.getUrl(Uri.parse('$peerUrl/api/clipboard/events'));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      req.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      final resp = await req.close();
      if (resp.statusCode != 200) {
        _setStatus(
          false,
          resp.statusCode == 401 ? '配对码已失效' : '事件流连接失败 (${resp.statusCode})',
        );
        _scheduleReconnect();
        return;
      }
      _setStatus(true, '在线 · 实时剪贴板双向同步中');
      if (autoSyncUserDbOnConnect && !_didAutoUserDbSync && !_syncing) {
        _didAutoUserDbSync = true;
        unawaited(syncUserDataNow().catchError((Object _) => ''));
      }
      await for (final line
          in resp.transform(utf8.decoder).transform(const LineSplitter())) {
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
      await _verify(client, peerUrl);
      final req = await client.getUrl(Uri.parse('$peerUrl/api/clipboard'));
      req.followRedirects = false;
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
    if (!_running || !_online || (managed && mesh.isEmpty) || muted || paused) {
      return;
    }
    try {
      final text = await clipboard.readText();
      if (text == null || text.trim().isEmpty) return;
      if (text.contains('\u0000') ||
          utf8.encode(text).length > ClipboardSyncServer.maxTextBytes) {
        return;
      }
      final hash = _hashOf(text);
      if (hash == _lastClipHash) return;
      _lastClipHash = hash;
      final profileJson = rust.createClipboardProfile(
        text,
        source: 'ZIME-$myPlatform',
      );
      if (profileJson == null) return;

      final client = _directHttpClient(const Duration(seconds: 4));
      try {
        await _verify(client, peerUrl);
        final req = await client.putUrl(Uri.parse('$peerUrl/api/clipboard'));
        req.followRedirects = false;
        req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
        req.headers.contentType = ContentType.json;
        _body(req, profileJson);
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
      if (managed) {
        await meshAction('status', '');
        if (paused) throw StateError('组网已暂停');
        await exchangeMemory();
        if (muted) return '已暂停分享，仅拉取语音记忆';
      }
      final localIsHub = managed
          ? mesh['owner'] == myDeviceId
          : isHubProvider();
      final payload = buildLocalUserDbPayload(
        userDir: userDir,
        rust: rust,
        deviceId: myDeviceId,
        deviceName: myDeviceName,
        platform: myPlatform,
        isHub: localIsHub,
        nativePrefs: nativePrefs,
      );
      await _verify(client, peerUrl);
      final req = await client.postUrl(Uri.parse('$peerUrl/api/userdb/sync'));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, _basicAuth);
      req.headers.contentType = ContentType.json;
      _body(req, jsonEncode(payload));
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
        nativePrefs: nativePrefs,
        localIsHub: localIsHub,
      );
      _setStatus(true, '在线 · 最近同步成功');
      onDataMerged?.call();
      if (merged.phrasesAdded > 0) {
        unawaited(ZimeNativeBridge.redeployRime());
      }
      final aiNote = merged.aiConfigUpdated ? '，已同步在线语音/AI润色配置' : '';
      return '局域网双向同步完成：新增短语 ${merged.phrasesAdded} 条，合并设备统计 ${merged.statsPeersMerged} 份$aiNote';
    } finally {
      client.close(force: true);
      _syncing = false;
      onStatusChanged?.call();
    }
  }

  static const _aiPrefKeys = [
    'zime.ai.onlineAsrEnabled',
    'zime.ai.onlineAsrBaseURL',
    'zime.ai.onlineAsrApiKey',
    'zime.ai.onlineAsrModel',
    'zime.ai.polishEnabled',
    'zime.ai.apiBaseURL',
    'zime.ai.apiKey',
    'zime.ai.model',
    'zime.ai.polishStyle',
    'zime.multimodal.voiceOnDeviceOnly',
  ];

  /// Shared helper used by BOTH `LanPeerSyncClient` (client) and `ClipboardSyncServer` (`POST /api/userdb/sync` server).
  static Map<String, dynamic> buildLocalUserDbPayload({
    required String userDir,
    required ZimeRustCore rust,
    required String deviceId,
    required String deviceName,
    required String platform,
    required bool isHub,
    NativePreferences? nativePrefs,
  }) {
    final phrases = rust.loadPhrases(userDir);
    final wirePhrases = [
      for (final p in phrases)
        {'Code': p.code, 'Text': p.text, 'Weight': p.weight},
    ];
    String? ownStats;
    final peerStats = <String, String>{};
    final peersDir = Directory(
      '$userDir${Platform.pathSeparator}typing_stats_peers',
    );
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
    Map<String, dynamic>? aiConfig;
    if (nativePrefs != null && nativePrefs.isSupported) {
      final prefs = nativePrefs.readAllSync(_aiPrefKeys);
      String readStr(String k, String fallback) {
        final v = prefs[k];
        return v is String ? v : fallback;
      }

      bool readBool(String k, bool fallback) {
        final v = prefs[k];
        if (v is bool) return v;
        if (v is num) return v != 0;
        return fallback;
      }

      final asrKey = readStr('zime.ai.onlineAsrApiKey', '').trim();
      final aiKey = readStr('zime.ai.apiKey', '').trim();
      if (asrKey.isNotEmpty || aiKey.isNotEmpty) {
        aiConfig = {
          'asr_enabled': readBool('zime.ai.onlineAsrEnabled', false),
          'asr_base_url': readStr(
            'zime.ai.onlineAsrBaseURL',
            'https://api.siliconflow.cn/v1',
          ),
          'asr_api_key': asrKey,
          'asr_model': readStr(
            'zime.ai.onlineAsrModel',
            'FunAudioLLM/SenseVoiceSmall',
          ),
          'ai_enabled': readBool('zime.ai.polishEnabled', false),
          'ai_base_url': readStr(
            'zime.ai.apiBaseURL',
            'https://api.deepseek.com/v1',
          ),
          'ai_api_key': aiKey,
          'ai_model': readStr('zime.ai.model', 'deepseek-chat'),
          'ai_style': readStr('zime.ai.polishStyle', 'smooth'),
        };
      }
    }
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'platform': platform,
      'is_hub': isHub,
      if (isHub) 'hub_device_id': deviceId,
      'databases': const <Object>[],
      'phrases': wirePhrases,
      'typing_stats': ?ownStats,
      if (peerStats.isNotEmpty) 'peer_typing_stats': peerStats,
      'ai_config': ?aiConfig,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  static ({int phrasesAdded, int statsPeersMerged, bool aiConfigUpdated})
  mergeRemoteUserDbPayload({
    required String userDir,
    required ZimeRustCore rust,
    required String myDeviceId,
    required Map<String, dynamic> incoming,
    NativePreferences? nativePrefs,
    bool localIsHub = false,
  }) {
    var phrasesAdded = 0;
    final rawPhrases = incoming['phrases'];
    if (rawPhrases is List && rawPhrases.isNotEmpty) {
      final existing = rust.loadPhrases(userDir);
      final seen = <String>{for (final p in existing) '${p.code}\t${p.text}'};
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
    final peersDir = Directory(
      '$userDir${Platform.pathSeparator}typing_stats_peers',
    );
    void writePeerStat(String id, String content) {
      final cleanId = id.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '');
      if (cleanId.isEmpty ||
          cleanId == myDeviceId ||
          !content.startsWith('v=')) {
        return;
      }
      peersDir.createSync(recursive: true);
      File('${peersDir.path}${Platform.pathSeparator}$cleanId.txt')
          .writeAsStringSync(content, flush: true);
      statsMerged++;
    }

    final remoteId = (incoming['device_id'] ?? '').toString();
    final remoteStats = incoming['typing_stats'];
    if (remoteId.isNotEmpty &&
        remoteStats is String &&
        remoteStats.isNotEmpty) {
      writePeerStat(remoteId, remoteStats);
    }
    final remotePeerMap = incoming['peer_typing_stats'];
    if (remotePeerMap is Map) {
      remotePeerMap.forEach((k, v) {
        if (v is String && v.isNotEmpty) writePeerStat(k.toString(), v);
      });
    }

    var aiConfigUpdated = false;
    final rawAi = incoming['ai_config'];
    if (rawAi is Map && nativePrefs != null && nativePrefs.isSupported) {
      final ai = rawAi.cast<String, dynamic>();
      final existing = nativePrefs.readAllSync(_aiPrefKeys);
      String curStr(String k) {
        final v = existing[k];
        return v is String ? v : '';
      }

      bool curBool(String k, bool fallback) {
        final v = existing[k];
        if (v is bool) return v;
        if (v is num) return v != 0;
        return fallback;
      }

      final remoteIsHub = incoming['is_hub'] == true;
      final overwriteExisting = remoteIsHub && !localIsHub;

      final asrKey = (ai['asr_api_key'] ?? '').toString().trim();
      final asrUrl = (ai['asr_base_url'] ?? '').toString().trim();
      final asrModel = (ai['asr_model'] ?? '').toString().trim();
      final asrEnabled = ai['asr_enabled'] == true;
      final localAsrKey = curStr('zime.ai.onlineAsrApiKey').trim();
      if (asrKey.isNotEmpty && (overwriteExisting || localAsrKey.isEmpty)) {
        final needsUnlockOffline =
            asrEnabled && curBool('zime.multimodal.voiceOnDeviceOnly', true);
        final changed =
            (asrUrl.isNotEmpty && curStr('zime.ai.onlineAsrBaseURL') != asrUrl) ||
            localAsrKey != asrKey ||
            (asrModel.isNotEmpty && curStr('zime.ai.onlineAsrModel') != asrModel) ||
            curBool('zime.ai.onlineAsrEnabled', false) != asrEnabled ||
            needsUnlockOffline;
        if (asrUrl.isNotEmpty) {
          nativePrefs.writeString('zime.ai.onlineAsrBaseURL', asrUrl);
        }
        nativePrefs.writeString('zime.ai.onlineAsrApiKey', asrKey);
        if (asrModel.isNotEmpty) {
          nativePrefs.writeString('zime.ai.onlineAsrModel', asrModel);
        }
        nativePrefs.writeBool('zime.ai.onlineAsrEnabled', asrEnabled);
        if (needsUnlockOffline) {
          nativePrefs.writeBool('zime.multimodal.voiceOnDeviceOnly', false);
        }
        if (changed) aiConfigUpdated = true;
      } else if (overwriteExisting &&
          localAsrKey.isNotEmpty &&
          curBool('zime.ai.onlineAsrEnabled', false) != asrEnabled) {
        nativePrefs.writeBool('zime.ai.onlineAsrEnabled', asrEnabled);
        aiConfigUpdated = true;
      }

      final aiKey = (ai['ai_api_key'] ?? '').toString().trim();
      final aiUrl = (ai['ai_base_url'] ?? '').toString().trim();
      final aiModel = (ai['ai_model'] ?? '').toString().trim();
      final aiStyle = (ai['ai_style'] ?? '').toString().trim();
      final aiEnabled = ai['ai_enabled'] == true;
      final localAiKey = curStr('zime.ai.apiKey').trim();
      if (aiKey.isNotEmpty && (overwriteExisting || localAiKey.isEmpty)) {
        final changed =
            (aiUrl.isNotEmpty && curStr('zime.ai.apiBaseURL') != aiUrl) ||
            localAiKey != aiKey ||
            (aiModel.isNotEmpty && curStr('zime.ai.model') != aiModel) ||
            (aiStyle.isNotEmpty && curStr('zime.ai.polishStyle') != aiStyle) ||
            curBool('zime.ai.polishEnabled', false) != aiEnabled;
        if (aiUrl.isNotEmpty) {
          nativePrefs.writeString('zime.ai.apiBaseURL', aiUrl);
        }
        nativePrefs.writeString('zime.ai.apiKey', aiKey);
        if (aiModel.isNotEmpty) {
          nativePrefs.writeString('zime.ai.model', aiModel);
        }
        if (aiStyle.isNotEmpty) {
          nativePrefs.writeString('zime.ai.polishStyle', aiStyle);
        }
        nativePrefs.writeBool('zime.ai.polishEnabled', aiEnabled);
        if (changed) aiConfigUpdated = true;
      } else if (overwriteExisting &&
          localAiKey.isNotEmpty &&
          curBool('zime.ai.polishEnabled', false) != aiEnabled) {
        nativePrefs.writeBool('zime.ai.polishEnabled', aiEnabled);
        aiConfigUpdated = true;
      }
    }

    return (
      phrasesAdded: phrasesAdded,
      statsPeersMerged: statsMerged,
      aiConfigUpdated: aiConfigUpdated,
    );
  }
}
