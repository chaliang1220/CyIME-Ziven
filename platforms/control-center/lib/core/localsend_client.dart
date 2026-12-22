import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'zime_control_client.dart';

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

  const DiscoveredLocalSendPeer({
    required this.fingerprint,
    required this.alias,
    required this.ip,
    required this.port,
    required this.protocol,
    required this.deviceModel,
    required this.deviceType,
  });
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

  final Map<String, DiscoveredLocalSendPeer> _peers = {};
  final Map<String, _IncomingSession> _sessions = {};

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
  })  : alias = (alias == null || alias.trim().isEmpty) ? 'ZIME Hub' : alias.trim(),
        downloadDir = (downloadDir == null || downloadDir.trim().isEmpty)
            ? _defaultDownloadDir()
            : downloadDir.trim(),
        fingerprint = fingerprint ?? _defaultFingerprint();

  static String _defaultDownloadDir() {
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';
    final env = Platform.environment['ZIME_DOWNLOAD_DIR']?.trim() ?? '';
    if (env.isNotEmpty) return env;
    return Platform.isWindows ? '$home\\Downloads\\ZIME-LocalSend' : '$home/Downloads/ZIME-LocalSend';
  }

  static String _defaultFingerprint() {
    final home = Platform.environment['HOME'] ?? '';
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
  List<LocalSendLogEntry> get logs => List.unmodifiable(_logs);
  bool get isRunning => _running;
  int get boundPort => _boundPort;
  String get statusText => _statusText;
  String get lastReceivedText => _lastReceivedText;

  Map<String, dynamic> deviceInfo({bool? announce}) => {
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
        if (announce != null) 'announce': announce,
      };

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

  void _logSink(String line) {
    // Hook point for tests/tools; intentionally silent by default.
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
        final fingerprint = (p['fingerprint'] ?? '').toString();
        if (fingerprint.isEmpty || fingerprint == this.fingerprint) continue;
        nextPeers[fingerprint] = DiscoveredLocalSendPeer(
          fingerprint: fingerprint,
          alias: (p['alias'] ?? 'LocalSend').toString(),
          ip: (p['ip'] ?? '').toString(),
          port: p['port'] is num ? (p['port'] as num).toInt() : multicastPort,
          protocol: (p['protocol'] ?? 'http').toString(),
          deviceModel: (p['deviceModel'] ?? '').toString(),
          deviceType: (p['deviceType'] ?? '').toString(),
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
            old.port != cur.port) {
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
        existing.port == peer.port) {
      return;
    }
    _peers[peer.fingerprint] = peer;
    if (!_peersController.isClosed) _peersController.add(peers);
    _change();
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
    final now = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final r = _fnv1a('$now-${identityHashCode(now)}', 0x811c9dc5).toRadixString(16);
    final raw = (now + r).padRight(32, '0').substring(0, 32);
    return '${raw.substring(0, 8)}-${raw.substring(8, 12)}-${raw.substring(12, 16)}-'
        '${raw.substring(16, 20)}-${raw.substring(20, 32)}';
  }

  Future<void> dispose() async {
    _disposed = true;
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
