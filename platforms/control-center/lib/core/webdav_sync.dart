import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'dictionary_repository.dart';
import 'native_preferences.dart';
import 'typing_stats_model.dart';
import 'zime_paths.dart';
import 'zime_rust_ffi.dart';

class WebDavConfig {
  final String url;
  final String user;
  final String password;
  final String folder;
  final String passphrase;
  final String deviceId;
  final String deviceName;
  final String deviceRole;
  final int configRevision;

  const WebDavConfig({
    required this.url,
    required this.user,
    required this.password,
    this.folder = 'ZIME',
    this.passphrase = '',
    required this.deviceId,
    required this.deviceName,
    this.deviceRole = 'hub',
    this.configRevision = 0,
  });

  String get normalizedFolder => folder.trim().isEmpty ? 'ZIME' : folder.trim();

  bool get isValid {
    final u = url.trim();
    return (u.startsWith('http://') || u.startsWith('https://')) &&
        user.trim().isNotEmpty &&
        password.trim().isNotEmpty;
  }

  WebDavConfig copyWith({String? deviceId, int? configRevision}) =>
      WebDavConfig(
        url: url,
        user: user,
        password: password,
        folder: folder,
        passphrase: passphrase,
        deviceId: deviceId ?? this.deviceId,
        deviceName: deviceName,
        deviceRole: deviceRole,
        configRevision: configRevision ?? this.configRevision,
      );
}

class SyncFollowerInfo {
  final String id;
  final String name;
  final String platform;
  final int lastSeen;

  const SyncFollowerInfo({
    required this.id,
    required this.name,
    required this.platform,
    required this.lastSeen,
  });

  static SyncFollowerInfo? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    final name = raw['name'];
    final lastSeen = raw['lastSeen'];
    return SyncFollowerInfo(
      id: id,
      name: name is String && name.isNotEmpty ? name : id,
      platform: raw['platform'] is String ? raw['platform'] as String : '',
      lastSeen: lastSeen is num ? lastSeen.toInt() : 0,
    );
  }

  static List<SyncFollowerInfo> listFrom(Object? raw) {
    final result = <SyncFollowerInfo>[];
    if (raw is List) {
      for (final item in raw) {
        final follower = fromMap(item);
        if (follower != null) result.add(follower);
      }
    }
    return result;
  }
}

class WebDavSyncResult {
  final bool ok;
  final String message;
  final int mergedPeers;
  final int skippedUnchanged;
  final String? hubName;
  final int? configRevision;

  const WebDavSyncResult({
    required this.ok,
    required this.message,
    this.mergedPeers = 0,
    this.skippedUnchanged = 0,
    this.hubName,
    this.configRevision,
  });
}

class _HttpResult {
  final int status;
  final List<int> body;
  final String? etag;

  const _HttpResult(this.status, this.body, this.etag);
}

class _DownloadResult {
  final int kind; // 0 notFound, 1 notModified, 2 ok
  final List<int> bytes;
  final String? etag;

  const _DownloadResult(this.kind, this.bytes, this.etag);

  bool get ok => kind == 2;
}

class _SyncException implements Exception {
  final String message;
  const _SyncException(this.message);

  @override
  String toString() => message;
}

/// Real WebDAV cross-device sync compatible with macOS `WebDAVSyncManager` and Android:
/// - per-device snapshots under `{folder}/sync/devices/<device_id>.json`
/// - hub config under `{folder}/sync/hub_config.json`
/// - `ZIMEENC1` AES-256-GCM + Gzip envelope via Rust `zime-core`
class WebDavSyncService {
  static const allowedDbNames = {
    'rime_ice',
    'wubi86',
    'zime_cangjie',
    'zime_quick',
  };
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
    'zime.sync.configRevision',
  ];

  final String userDir;
  final String sharedDataDir;
  final ZimeRustCore rust;
  final NativePreferences? nativePrefs;
  final Map<String, String> _etagCache = {};

  WebDavSyncService({
    required this.userDir,
    String? sharedDataDir,
    ZimeRustCore? rust,
    this.nativePrefs,
  }) : sharedDataDir = sharedDataDir ?? ZimePaths.resolveSharedDataDir(),
       rust = rust ?? ZimeRustCore.instance;

  String _authHeader(WebDavConfig cfg) =>
      'Basic ${base64Encode(utf8.encode('${cfg.user.trim()}:${cfg.password.trim()}'))}';

  Uri _resolve(WebDavConfig cfg, String relative) {
    final root = cfg.url.trim().replaceAll(RegExp(r'/+$'), '');
    final segments = <String>[
      ...cfg.normalizedFolder.split('/'),
      ...relative.split('/'),
    ].map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final encoded = segments.map(Uri.encodeComponent).join('/');
    final isDir = relative.isEmpty || relative.endsWith('/');
    final path = encoded.isEmpty
        ? '$root/'
        : '$root/$encoded${isDir ? '/' : ''}';
    return Uri.parse(path);
  }

  static String _statusMessage(int status) {
    switch (status) {
      case 401:
        return '账号或应用密码不对（坚果云需使用第三方应用密码，非登录密码）';
      case 403:
        return '无权访问该 WebDAV 目录 (403)';
      case 404:
        return '地址不存在，请检查服务器 URL (404)';
      case 503:
        return '请求过于频繁被限流，请稍后再试 (503)';
      default:
        return '服务器返回 HTTP $status';
    }
  }

  Future<_HttpResult> _request(
    String method,
    Uri uri,
    WebDavConfig cfg, {
    List<int>? body,
    Map<String, String>? headers,
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.openUrl(method, uri);
      req.headers.set(HttpHeaders.authorizationHeader, _authHeader(cfg));
      req.headers.set(HttpHeaders.userAgentHeader, 'ZIME-ControlCenter/1.0');
      headers?.forEach(req.headers.set);
      if (body != null) {
        req.contentLength = body.length;
        req.add(body);
      }
      final resp = await req.close().timeout(const Duration(seconds: 35));
      final bytes = <int>[];
      await for (final chunk in resp) {
        bytes.addAll(chunk);
      }
      return _HttpResult(resp.statusCode, bytes, resp.headers.value('etag'));
    } on SocketException catch (e) {
      throw _SyncException('网络连接失败：${e.message}');
    } on TimeoutException {
      throw const _SyncException('WebDAV 请求超时，请检查网络或服务器地址');
    } on HandshakeException catch (e) {
      throw _SyncException('HTTPS 握手失败：${e.message}');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _ensureDirectory(WebDavConfig cfg, String relativeDir) async {
    final uri = _resolve(cfg, relativeDir);
    final res = await _request(
      'MKCOL',
      uri,
      cfg,
      headers: {HttpHeaders.contentLengthHeader: '0'},
    );
    if (res.status == 200 ||
        res.status == 201 ||
        res.status == 204 ||
        res.status == 301 ||
        res.status == 405) {
      return;
    }
    throw _SyncException(_statusMessage(res.status));
  }

  Future<List<String>> _listJsonFiles(
    WebDavConfig cfg,
    String relativeDir,
  ) async {
    final uri = _resolve(cfg, relativeDir);
    const body =
        '<?xml version="1.0" encoding="utf-8"?>'
        '<d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/></d:prop></d:propfind>';
    final res = await _request(
      'PROPFIND',
      uri,
      cfg,
      body: utf8.encode(body),
      headers: {
        'Depth': '1',
        HttpHeaders.contentTypeHeader: 'application/xml; charset=utf-8',
      },
    );
    if (res.status == 404) return const [];
    if (res.status < 200 || res.status >= 300) {
      throw _SyncException(_statusMessage(res.status));
    }
    final xml = utf8.decode(res.body, allowMalformed: true);
    final regex = RegExp(
      r'<(?:[A-Za-z0-9_]+:)?href[^>]*>([^<]+)</(?:[A-Za-z0-9_]+:)?href>',
      caseSensitive: false,
    );
    final results = <String>[];
    final seen = <String>{};
    for (final match in regex.allMatches(xml)) {
      final rawHref = (match.group(1) ?? '').trim();
      var decoded = rawHref;
      try {
        decoded = Uri.decodeComponent(rawHref);
      } catch (_) {}
      final trimmed = decoded.replaceAll(RegExp(r'^/+|/+$'), '');
      final parts = trimmed.split('/').where((s) => s.isNotEmpty).toList();
      if (parts.isEmpty) continue;
      final name = parts.last;
      if (name.endsWith('.json') && seen.add(name)) results.add(name);
    }
    return results;
  }

  Future<_DownloadResult> _downloadConditional(
    WebDavConfig cfg,
    String relativePath,
  ) async {
    final uri = _resolve(cfg, relativePath);
    final headers = <String, String>{};
    final cached = _etagCache[relativePath];
    if (cached != null && cached.isNotEmpty) {
      headers['If-None-Match'] = cached;
    }
    final res = await _request('GET', uri, cfg, headers: headers);
    if (res.status == 304) return const _DownloadResult(1, [], null);
    if (res.status == 404) return const _DownloadResult(0, [], null);
    if (res.status < 200 || res.status >= 300) {
      throw _SyncException(_statusMessage(res.status));
    }
    if (res.etag != null && res.etag!.isNotEmpty) {
      _etagCache[relativePath] = res.etag!;
    }
    return _DownloadResult(2, res.body, res.etag);
  }

  Future<void> _upload(
    WebDavConfig cfg,
    String relativePath,
    List<int> data,
    String contentType,
  ) async {
    final uri = _resolve(cfg, relativePath);
    final res = await _request(
      'PUT',
      uri,
      cfg,
      body: data,
      headers: {HttpHeaders.contentTypeHeader: contentType},
    );
    if (res.status < 200 || res.status >= 300) {
      throw _SyncException(_statusMessage(res.status));
    }
  }

  List<int> _encodeEnvelope(Map<String, dynamic> payload, String passphrase) {
    if (!rust.supportsSyncEnvelope) {
      throw const _SyncException('当前 Rust 核心未加载同步信封函数（zime_sync_envelope_*）');
    }
    final encoded = rust.encodeSyncEnvelope(jsonEncode(payload), passphrase);
    if (encoded == null) throw const _SyncException('同步信封编码失败');
    try {
      return base64Decode(encoded);
    } catch (_) {
      throw const _SyncException('同步信封编码失败');
    }
  }

  Map<String, dynamic> _decodeEnvelope(List<int> rawBytes, String passphrase) {
    if (!rust.supportsSyncEnvelope) {
      throw const _SyncException('当前 Rust 核心未加载同步信封函数（zime_sync_envelope_*）');
    }
    final decoded = rust.decodeSyncEnvelope(base64Encode(rawBytes), passphrase);
    if (!decoded.ok) {
      throw _SyncException(decoded.error ?? '同步信封解码失败');
    }
    final parsed = jsonDecode(decoded.data!);
    if (parsed is! Map) throw const _SyncException('同步快照不是 JSON 对象');
    return parsed.cast<String, dynamic>();
  }

  Future<WebDavSyncResult> testConnection(WebDavConfig cfg) async {
    if (!cfg.isValid) {
      return const WebDavSyncResult(
        ok: false,
        message: '请先填写完整的 WebDAV 地址（http/https）、账号与密码',
      );
    }
    try {
      await _ensureDirectory(cfg, '');
      return WebDavSyncResult(
        ok: true,
        message: '连接成功（${cfg.normalizedFolder} 目录可读写）',
      );
    } catch (e) {
      return WebDavSyncResult(ok: false, message: '连接失败：$e');
    }
  }

  Future<WebDavSyncResult> syncNow(WebDavConfig cfg) async {
    if (!cfg.isValid) {
      return const WebDavSyncResult(
        ok: false,
        message: '请先填写 WebDAV 服务器地址（http/https）、账号与密码',
      );
    }
    if (!rust.supportsSyncEnvelope) {
      return const WebDavSyncResult(
        ok: false,
        message: 'Rust 核心未加载同步信封函数，无法执行 WebDAV 同步',
      );
    }
    try {
      await _ensureDirectory(cfg, '');
      await _ensureDirectory(cfg, 'sync/');
      await _ensureDirectory(cfg, 'sync/devices/');

      final localId = cfg.deviceId.trim();
      if (localId.isEmpty) {
        throw const _SyncException('缺少本机同步设备 ID');
      }
      final localName = cfg.deviceName.trim().isEmpty
          ? Platform.localHostname
          : cfg.deviceName.trim();
      final localRole = cfg.deviceRole == 'follower' ? 'follower' : 'hub';
      final manifest = loadBuiltinDictionaryManifest(
        ZimePaths.resolveManifestPath(),
      );
      final androidToMac = {for (final e in manifest) e.androidId: e.macId};
      final macToAndroid = {for (final e in manifest) e.macId: e.androidId};
      final manifestMacIds = manifest.map((e) => e.macId).toSet();

      var phrases = rust.loadPhrases(userDir);
      final seenPhrases = phrases.map((p) => '${p.code}\t${p.text}').toSet();
      var phrasesChanged = false;
      var mergedPeerCount = 0;
      var skippedUnchanged = 0;

      final deviceFiles = await _listJsonFiles(cfg, 'sync/devices/');
      for (final fileName in deviceFiles) {
        if (fileName == '$localId.json') continue;
        final relPath = 'sync/devices/$fileName';
        final downloadResult = await _downloadConditional(cfg, relPath);
        if (downloadResult.kind == 1) {
          skippedUnchanged++;
          continue;
        }
        if (downloadResult.kind == 0) continue;
        final remote = _decodeEnvelope(downloadResult.bytes, cfg.passphrase);
        final fallbackId = fileName.endsWith('.json')
            ? fileName.substring(0, fileName.length - '.json'.length)
            : fileName;
        final rawPeerId = (remote['device_id'] ?? '').toString().trim();
        final peerId = rawPeerId.isEmpty ? fallbackId : rawPeerId;
        final shouldMerge = await _mergeRemoteSnapshot(
          remote: remote,
          peerId: peerId,
          localId: localId,
          phrases: phrases,
          seenPhrases: seenPhrases,
        );
        if (shouldMerge.phrasesChanged) phrasesChanged = true;
        mergedPeerCount++;
      }

      if (mergedPeerCount == 0 && skippedUnchanged == 0) {
        final legacy = await _downloadConditional(
          cfg,
          'sync/android_snapshot.json',
        );
        if (legacy.ok) {
          final remote = _decodeEnvelope(legacy.bytes, cfg.passphrase);
          final merged = await _mergeRemoteSnapshot(
            remote: remote,
            peerId: (remote['device_id'] ?? 'legacy-android').toString(),
            localId: localId,
            phrases: phrases,
            seenPhrases: seenPhrases,
          );
          if (merged.phrasesChanged) phrasesChanged = true;
          mergedPeerCount++;
        }
      }

      if (phrasesChanged) {
        if (!rust.savePhrases(userDir, phrases)) {
          throw const _SyncException('合并短语后写入 custom_phrase.txt 失败');
        }
      }

      String hubNote = '';
      String? hubName;
      int? newRevision;
      if (localRole == 'follower') {
        const hubPath = 'sync/hub_config.json';
        final hubRaw = await _downloadConditional(cfg, hubPath);
        if (hubRaw.ok) {
          final hubCfg = _decodeEnvelope(hubRaw.bytes, cfg.passphrase);
          hubName = (_hubNameFrom(hubCfg) ?? '').trim();
          final applied = _applyHubConfig(
            hubCfg: hubCfg,
            androidToMac: androidToMac,
            manifestMacIds: manifestMacIds,
          );
          final detail = hubName.isEmpty ? '' : ' · 已跟随主节点「$hubName」';
          hubNote = applied.isEmpty ? detail : '$detail（${applied.join('、')}）';
        }
      } else {
        final prefs =
            nativePrefs?.readAllSync(_aiPrefKeys) ?? const <String, dynamic>{};
        String s(String key, String fallback) {
          final v = prefs[key];
          return v is String ? v : fallback;
        }

        bool b(String key) {
          final v = prefs[key];
          if (v is bool) return v;
          if (v is num) return v != 0;
          return false;
        }

        final prevRev = prefs['zime.sync.configRevision'] is num
            ? (prefs['zime.sync.configRevision'] as num).toInt()
            : cfg.configRevision;
        newRevision =
            (prevRev > cfg.configRevision ? prevRev : cfg.configRevision) + 1;
        final enabledNow = readEnabledDictionaryIds(userDir);
        final builtinCells = <String>[];
        for (final id in enabledNow) {
          final android = macToAndroid[id];
          if (android != null && !builtinCells.contains(android)) {
            builtinCells.add(android);
          }
        }
        final hubCfg = <String, dynamic>{
          'hub_device_id': localId,
          'hub_device_name': localName,
          'config_rev': newRevision,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
          'enabled_builtin_cells': builtinCells,
          'ai_config': {
            'asr_enabled': b('zime.ai.onlineAsrEnabled'),
            'asr_base_url': s(
              'zime.ai.onlineAsrBaseURL',
              'https://api.siliconflow.cn/v1',
            ),
            'asr_api_key': s('zime.ai.onlineAsrApiKey', ''),
            'asr_model': s(
              'zime.ai.onlineAsrModel',
              'FunAudioLLM/SenseVoiceSmall',
            ),
            'ai_enabled': b('zime.ai.polishEnabled'),
            'ai_base_url': s(
              'zime.ai.apiBaseURL',
              'https://api.deepseek.com/v1',
            ),
            'ai_api_key': s('zime.ai.apiKey', ''),
            'ai_model': s('zime.ai.model', 'deepseek-chat'),
            'ai_style': s('zime.ai.polishStyle', 'smooth'),
          },
        };
        final encodedHub = _encodeEnvelope(hubCfg, cfg.passphrase);
        await _upload(
          cfg,
          'sync/hub_config.json',
          encodedHub,
          'application/octet-stream',
        );
        if (nativePrefs != null && nativePrefs!.isSupported) {
          nativePrefs!.writeInt('zime.sync.configRevision', newRevision);
        }
        hubNote = ' · 主节点配置已发布 (rev $newRevision)';
      }

      final exportedDbs = _collectExportedDatabases();
      final enabledAfter = readEnabledDictionaryIds(userDir);
      final androidBuiltins = <String>[];
      for (final id in enabledAfter) {
        final android = macToAndroid[id];
        if (android != null && !androidBuiltins.contains(android)) {
          androidBuiltins.add(android);
        }
      }
      final localFile = File('$userDir/typing_stats_mac.txt');
      final macStatsText = localFile.existsSync()
          ? localFile.readAsStringSync()
          : TypingStatsRecord().encode();
      final selfSnapshot = <String, dynamic>{
        'device_id': localId,
        'device_name': localName,
        'platform': Platform.isMacOS
            ? 'macos'
            : Platform.isWindows
            ? 'windows'
            : Platform.isAndroid
            ? 'android'
            : 'linux',
        'databases': exportedDbs,
        'phrases': phrases.map((e) => e.toJson()).toList(),
        'enabled_builtin_cells': androidBuiltins,
        'typing_stats': macStatsText,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      };
      final encodedSelf = _encodeEnvelope(selfSnapshot, cfg.passphrase);
      await _upload(
        cfg,
        'sync/devices/$localId.json',
        encodedSelf,
        'application/octet-stream',
      );

      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final timeStr = '${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
      final String peerNote;
      if (mergedPeerCount > 0 && skippedUnchanged > 0) {
        peerNote = '合并 $mergedPeerCount 台 / 跳过 $skippedUnchanged 台未变更';
      } else if (mergedPeerCount > 0) {
        peerNote = '已合并 $mergedPeerCount 台设备';
      } else if (skippedUnchanged > 0) {
        peerNote = '$skippedUnchanged 台设备无变更（304）';
      } else {
        peerNote = '已上传本机快照';
      }
      final secTag = cfg.passphrase.trim().isEmpty ? 'Gzip' : 'E2EE+Gzip';
      return WebDavSyncResult(
        ok: true,
        message: 'WebDAV 同步完成（$timeStr · $peerNote · $secTag$hubNote）',
        mergedPeers: mergedPeerCount,
        skippedUnchanged: skippedUnchanged,
        hubName: hubName,
        configRevision: newRevision,
      );
    } on _SyncException catch (e) {
      return WebDavSyncResult(ok: false, message: 'WebDAV 同步失败：${e.message}');
    } catch (e) {
      return WebDavSyncResult(ok: false, message: 'WebDAV 同步失败：$e');
    }
  }

  String? _hubNameFrom(Map<String, dynamic> hubCfg) {
    final v = hubCfg['hub_device_name'];
    return v is String ? v : null;
  }

  Future<({bool phrasesChanged})> _mergeRemoteSnapshot({
    required Map<String, dynamic> remote,
    required String peerId,
    required String localId,
    required List<ZimePhrase> phrases,
    required Set<String> seenPhrases,
  }) async {
    if (peerId == localId) return (phrasesChanged: false);
    final safePeerId = peerId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final syncRoot = '$userDir/sync';
    final peerDir = Directory('$syncRoot/webdav_$safePeerId');
    try {
      peerDir.createSync(recursive: true);
    } catch (_) {}

    final databases = remote['databases'];
    if (databases is List) {
      for (final raw in databases) {
        if (raw is! Map) continue;
        final originalName = (raw['name'] ?? '').toString();
        final localName = originalName == 'zime' ? 'rime_ice' : originalName;
        final snapshot = (raw['snapshot'] ?? '').toString();
        if (!allowedDbNames.contains(localName)) continue;
        if (!snapshot.startsWith('# Rime user dictionary')) continue;
        final normalized = snapshot
            .replaceAll('#@/db_name\tzime\n', '#@/db_name\trime_ice\n')
            .replaceAll('#@/db_name\tzime.userdb\n', '#@/db_name\trime_ice\n');
        try {
          File('${peerDir.path}/$localName.userdb.txt')
              .writeAsStringSync(normalized, flush: true);
        } catch (_) {}
      }
    }

    var phrasesChanged = false;
    final remotePhrases = remote['phrases'];
    if (remotePhrases is List) {
      for (final raw in remotePhrases) {
        if (raw is! Map) continue;
        final code = (raw['Code'] ?? '').toString();
        final text = (raw['Text'] ?? '').toString();
        final weight = raw['Weight'] is num
            ? (raw['Weight'] as num).toInt()
            : null;
        final key = '$code\t$text';
        if (!rust.phraseCodeValid(code) ||
            text.isEmpty ||
            seenPhrases.contains(key)) {
          continue;
        }
        seenPhrases.add(key);
        phrases.add(ZimePhrase(code: code, text: text, weight: weight));
        phrasesChanged = true;
      }
    }

    final peerStats = (remote['typing_stats'] ?? '').toString();
    if (peerStats.trim().isNotEmpty) {
      final decoded = TypingStatsRecord.decode(peerStats);
      if (!decoded.isEmpty) {
        try {
          final dir = Directory('$userDir/typing_stats_peers');
          dir.createSync(recursive: true);
          File('${dir.path}/webdav_$safePeerId.txt')
              .writeAsStringSync(decoded.encode(), flush: true);
        } catch (_) {}
      }
    }
    return (phrasesChanged: phrasesChanged);
  }

  List<String> _applyHubConfig({
    required Map<String, dynamic> hubCfg,
    required Map<String, String> androidToMac,
    required Set<String> manifestMacIds,
  }) {
    final applied = <String>[];
    final hubName = _hubNameFrom(hubCfg) ?? '';
    if (hubName.isNotEmpty && nativePrefs != null && nativePrefs!.isSupported) {
      nativePrefs!.writeString('zime.sync.lastHubName', hubName);
    }
    final ai = hubCfg['ai_config'];
    if (ai is Map && nativePrefs != null && nativePrefs!.isSupported) {
      final map = ai.cast<String, dynamic>();
      final asrKey = (map['asr_api_key'] ?? '').toString();
      if (asrKey.isNotEmpty) {
        nativePrefs!.writeString(
          'zime.ai.onlineAsrBaseURL',
          (map['asr_base_url'] ?? '').toString(),
        );
        nativePrefs!.writeString('zime.ai.onlineAsrApiKey', asrKey);
        nativePrefs!.writeString(
          'zime.ai.onlineAsrModel',
          (map['asr_model'] ?? '').toString(),
        );
        nativePrefs!.writeBool(
          'zime.ai.onlineAsrEnabled',
          map['asr_enabled'] == true,
        );
        if (map['asr_enabled'] == true) {
          nativePrefs!.writeBool('zime.multimodal.voiceOnDeviceOnly', false);
        }
        applied.add('在线语音配置');
      }
      final aiKey = (map['ai_api_key'] ?? '').toString();
      if (aiKey.isNotEmpty) {
        nativePrefs!.writeString(
          'zime.ai.apiBaseURL',
          (map['ai_base_url'] ?? '').toString(),
        );
        nativePrefs!.writeString('zime.ai.apiKey', aiKey);
        nativePrefs!.writeString(
          'zime.ai.model',
          (map['ai_model'] ?? '').toString(),
        );
        nativePrefs!.writeString(
          'zime.ai.polishStyle',
          (map['ai_style'] ?? '').toString(),
        );
        nativePrefs!.writeBool(
          'zime.ai.polishEnabled',
          map['ai_enabled'] == true,
        );
        applied.add('AI 润色配置');
      }
    }

    final rawCells = hubCfg['enabled_builtin_cells'];
    if (rawCells is List) {
      final mapped = <String>[];
      for (final c in rawCells) {
        final mac = androidToMac[c.toString()];
        if (mac != null && !mapped.contains(mac)) mapped.add(mac);
      }
      final current = readEnabledDictionaryIds(userDir);
      final customOnly = current
          .where((id) => !manifestMacIds.contains(id))
          .toList();
      final next = <String>[...mapped, ...customOnly];
      final saved = saveEnabledDictionaryIds(
        userDir,
        next,
        sharedDataDir: sharedDataDir,
      );
      if (saved) {
        if (nativePrefs != null && nativePrefs!.isSupported) {
          nativePrefs!.writeStringArray('zime.dictionaries.enabledIds', next);
        }
        applied.add('细胞词库 ${next.length} 个');
      }
    }
    return applied;
  }

  List<Map<String, String>> _collectExportedDatabases() {
    final syncRoot = Directory('$userDir/sync');
    if (!syncRoot.existsSync()) return const [];
    final out = <Map<String, String>>[];
    try {
      for (final entity in syncRoot.listSync()) {
        if (entity is! Directory) continue;
        final subName = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (subName == 'android_lan' ||
            subName == 'android_webdav' ||
            subName.startsWith('peer_') ||
            subName.startsWith('webdav_')) {
          continue;
        }
        for (final child in entity.listSync()) {
          if (child is! File) continue;
          final fname = child.uri.pathSegments.last;
          if (!fname.endsWith('.userdb.txt')) continue;
          final baseName = fname.substring(
            0,
            fname.length - '.userdb.txt'.length,
          );
          if (!allowedDbNames.contains(baseName)) continue;
          try {
            final content = child.readAsStringSync();
            if (!content.startsWith('# Rime user dictionary')) continue;
            out.add({'name': baseName, 'snapshot': content});
          } catch (_) {}
        }
      }
    } catch (_) {}
    return out;
  }
}
