import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'zime_rust_ffi.dart';
import 'windows_mesh.dart';
import 'windows_memory.dart';

class ClipboardSyncConfig {
  final int port;
  final String pairingCode;
  final bool allowSend;
  final bool allowReceive;
  final bool bindLocalhostOnly;

  const ClipboardSyncConfig({
    this.port = 18740,
    required this.pairingCode,
    this.allowSend = true,
    this.allowReceive = true,
    this.bindLocalhostOnly = false,
  });
}

class ClipboardImageData {
  final List<int> data;
  final String contentType;
  final String hash;

  const ClipboardImageData({
    required this.data,
    required this.contentType,
    required this.hash,
  });
}

/// Host clipboard surface used by [ClipboardSyncServer].
abstract class ClipboardTextStore {
  Future<String?> readText();
  Future<bool> writeText(String text);
  Future<ClipboardImageData?> readImage() async => null;
  Future<bool> writeImage(List<int> data) async => false;
}

class _PayloadTooLarge implements Exception {
  const _PayloadTooLarge();
}

/// Cross-platform `protocol/clipboard-v1` HTTP server.
///
/// Mirrors the macOS `ClipboardSyncServer` routes (`/api/clipboard`,
/// `/api/clipboard/image`, `/api/clipboard/events`) and delegates profile
/// hashing/validation and Basic auth verification to Rust `zime-core`.
class ClipboardSyncServer {
  static const maxTextBytes = 65536;
  static const maxBodyBytes = 262144;
  static const maxImageBytes = 6000000;
  static const maxUserDbBytes = 16 * 1024 * 1024;

  final WindowsMesh? mesh;
  final WindowsMemory? memory;
  void resetSubscriptions() {
    for (final response in _sseClients.toList()) {
      unawaited(response.close().catchError((Object _) {}));
    }
    _sseClients.clear();
  }

  final ClipboardTextStore store;
  final ZimeRustCore rust;
  ClipboardSyncConfig config;
  Future<(int, Map<String, dynamic>)> Function(Map<String, dynamic> incoming)?
  onUserDbSync;

  HttpServer? _http;
  Timer? _sseTimer;
  final Set<HttpResponse> _sseClients = {};
  int _changeCount = 0;
  String? _lastSseHash;

  ClipboardSyncServer({
    required this.store,
    required this.config,
    this.mesh,
    this.memory,
    this.onUserDbSync,
    ZimeRustCore? rust,
  }) : rust = rust ?? ZimeRustCore.instance;

  bool get isRunning => _http != null;
  int? get boundPort => _http?.port;

  void updateConfig(ClipboardSyncConfig next) {
    config = next;
  }

  Future<int> start() async {
    await stop();
    final address = config.bindLocalhostOnly
        ? InternetAddress.loopbackIPv4
        : InternetAddress.anyIPv4;
    final server = await HttpServer.bind(address, config.port, shared: false);
    _http = server;
    server.listen((request) => unawaited(_handle(request)), onError: (_) {});
    return server.port;
  }

  Future<void> stop() async {
    _sseTimer?.cancel();
    _sseTimer = null;
    _lastSseHash = null;
    for (final client in List<HttpResponse>.of(_sseClients)) {
      try {
        await client.close();
      } catch (_) {}
    }
    _sseClients.clear();
    final server = _http;
    _http = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    final access = mesh;
    if (access != null && path == '/api/lan/verify') {
      final address = request.requestedUri.host;
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: true,
      );
      if (request.method != 'GET' ||
          !interfaces.any(
            (i) => i.addresses.any((a) => a.address == address),
          )) {
        await _respond(request, 400);
        return;
      }
      final proof = access.proof(
        request.headers.value('X-ZIME-Grant') ?? '',
        request.headers.value('X-ZIME-Nonce') ?? '',
        '$address:$boundPort',
      );
      await _respond(
        request,
        proof == null ? 401 : 200,
        headers: {
          'X-ZIME-Proof': ?proof,
          'Cache-Control': 'no-store',
        },
      );
      return;
    }
    final allowed = {
      if (access != null) ...['/api/mesh', '/api/voice-memory'],
      '/api/clipboard',
      '/api/clipboard/image',
      '/api/clipboard/events',
      '/api/userdb/sync',
    };
    if (!allowed.contains(path)) {
      await _respond(request, HttpStatus.notFound);
      return;
    }
    final authHeader =
        request.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final actor = access?.ids
        .where(
          (id) => rust.verifyClipboardBasicAuth(authHeader, access.grant(id)!),
        )
        .firstOrNull;
    if (access == null
        ? !rust.verifyClipboardBasicAuth(authHeader, config.pairingCode)
        : actor == null) {
      await _respond(
        request,
        HttpStatus.unauthorized,
        headers: const {'WWW-Authenticate': 'Basic realm="ZIME"'},
      );
      return;
    }
    try {
      if (access != null && actor != null) {
        access.touch(actor);
        if (path == '/api/mesh' || path == '/api/voice-memory') {
          if (request.method != 'POST') return await _respond(request, 405);
          final body = utf8.decode(
            await _readBody(request, path == '/api/mesh' ? 4096 : 250000),
          );
          if (!valid(request, actor)) return await _respond(request, 403);
          if (path == '/api/mesh') {
            final data = jsonDecode(body) as Map;
            final result = access.command(
              actor,
              data['action'],
              data['id'] ?? '',
            );
            if (result == null) return await _respond(request, 403);
            return await _respond(
              request,
              200,
              bodyBytes: utf8.encode(jsonEncode(result)),
            );
          }
          if (!access.active(actor) || memory == null) {
            return await _respond(request, 403);
          }
          final view = await memory!.request(
            body.isEmpty || access.muted.contains(actor)
                ? {'op': 'status'}
                : {'op': 'merge', 'wire': body},
          );
          if (!valid(request, actor) || !access.active(actor)) {
            return await _respond(request, 403);
          }
          return await _respond(
            request,
            200,
            bodyBytes: utf8.encode(
              view['enabled'] == true && !access.muted.contains(access.host)
                  ? view['wire']
                  : '',
            ),
          );
        }
        if (!access.active(actor) ||
            (request.method == 'PUT' && access.muted.contains(actor)) ||
            (request.method == 'GET' && access.muted.contains(access.host))) {
          return await _respond(request, 403);
        }
      }
      if (path == '/api/userdb/sync') {
        if (request.method != 'POST') {
          await _respond(request, HttpStatus.methodNotAllowed);
          return;
        }
        await _postUserDbSync(request, actor);
        return;
      }
      if (path == '/api/clipboard/image') {
        if (request.method == 'GET') {
          await _getImage(request);
        } else if (request.method == 'PUT') {
          await _putImage(request);
        } else {
          await _respond(request, HttpStatus.methodNotAllowed);
        }
        return;
      }
      if (path == '/api/clipboard/events') {
        if (request.method != 'GET') {
          await _respond(request, HttpStatus.methodNotAllowed);
          return;
        }
        await _subscribeEvents(request);
        return;
      }
      if (request.method == 'GET') {
        await _getClipboard(request);
      } else if (request.method == 'PUT') {
        await _putClipboard(request);
      } else {
        await _respond(request, HttpStatus.methodNotAllowed);
      }
    } catch (_) {
      await _respond(request, HttpStatus.internalServerError);
    }
  }

  bool valid(HttpRequest request, String actor) {
    final token = mesh?.grant(actor);
    return token != null &&
        rust.verifyClipboardBasicAuth(
          request.headers.value(HttpHeaders.authorizationHeader) ?? '',
          token,
        );
  }

  Future<void> _postUserDbSync(HttpRequest request, String? actor) async {
    final handler = onUserDbSync;
    if (handler == null) {
      await _respond(request, HttpStatus.notImplemented);
      return;
    }
    List<int> body;
    try {
      body = await _readBody(request, maxUserDbBytes);
    } on _PayloadTooLarge {
      await _respond(request, HttpStatus.requestEntityTooLarge);
      return;
    }
    Map<String, dynamic> incoming;
    try {
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is! Map) {
        await _respond(request, HttpStatus.badRequest);
        return;
      }
      incoming = decoded.cast<String, dynamic>();
    } catch (_) {
      await _respond(request, HttpStatus.badRequest);
      return;
    }
    final access = mesh;
    if (access != null && actor != null) {
      if (!valid(request, actor) ||
          !access.active(actor) ||
          incoming['device_id'] != actor ||
          (incoming['is_hub'] == true &&
              (access.owner != actor || incoming['hub_device_id'] != actor))) {
        return await _respond(request, 403);
      }
      if (access.muted.contains(actor)) incoming = {'device_id': actor};
    }
    final (status, payload) = await handler(incoming);
    if (access != null &&
        actor != null &&
        (!valid(request, actor) ||
            !access.active(actor) ||
            access.muted.contains(access.host))) {
      return await _respond(request, 403);
    }
    await _respond(
      request,
      status,
      headers: const {
        HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      },
      jsonBody: jsonEncode(payload),
    );
  }

  Future<void> _getClipboard(HttpRequest request) async {
    if (!config.allowSend) {
      await _respond(request, HttpStatus.forbidden);
      return;
    }
    String? text;
    try {
      text = await store.readText();
    } catch (_) {
      await _respond(request, HttpStatus.serviceUnavailable);
      return;
    }
    if (!_servableText(text)) {
      await _respond(request, HttpStatus.noContent);
      return;
    }
    final profileJson = rust.createClipboardProfile(text!, source: 'ZIME-Hub');
    if (profileJson == null) {
      await _respond(request, HttpStatus.serviceUnavailable);
      return;
    }
    final profile = jsonDecode(profileJson) as Map<String, dynamic>;
    final hash = profile['hash']?.toString() ?? '';
    final etag = '"$hash"';
    final inm = request.headers.value(HttpHeaders.ifNoneMatchHeader);
    if (inm == etag || inm == hash) {
      await _respond(
        request,
        HttpStatus.notModified,
        headers: {HttpHeaders.etagHeader: etag},
      );
      return;
    }
    await _respond(
      request,
      HttpStatus.ok,
      headers: {
        HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
        HttpHeaders.etagHeader: etag,
      },
      jsonBody: profileJson,
    );
  }

  Future<void> _putClipboard(HttpRequest request) async {
    if (!config.allowReceive) {
      await _respond(request, HttpStatus.forbidden);
      return;
    }
    List<int> body;
    try {
      body = await _readBody(request, maxBodyBytes);
    } on _PayloadTooLarge {
      await _respond(request, HttpStatus.requestEntityTooLarge);
      return;
    }
    String json;
    try {
      json = utf8.decode(body);
    } catch (_) {
      await _respond(request, HttpStatus.badRequest);
      return;
    }
    final validated = rust.validateClipboardProfile(json);
    if (validated == null) {
      await _respond(request, HttpStatus.badRequest);
      return;
    }
    final incoming = jsonDecode(validated) as Map<String, dynamic>;
    final text = incoming['text'];
    if (text is! String) {
      await _respond(request, HttpStatus.badRequest);
      return;
    }
    bool written;
    try {
      written = await store.writeText(text);
    } catch (_) {
      written = false;
    }
    if (!written) {
      await _respond(request, HttpStatus.serviceUnavailable);
      return;
    }
    _changeCount++;
    final source = incoming['source'] is String
        ? incoming['source'] as String
        : 'ZIME-Hub';
    final confirmed =
        rust.createClipboardProfile(text, source: source) ?? validated;
    final confirmedMap = jsonDecode(confirmed) as Map<String, dynamic>;
    final etag = '"${confirmedMap['hash']}"';
    await _respond(
      request,
      HttpStatus.ok,
      headers: {
        HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
        HttpHeaders.etagHeader: etag,
      },
      jsonBody: confirmed,
    );
  }

  Future<void> _getImage(HttpRequest request) async {
    if (!config.allowSend) {
      await _respond(request, HttpStatus.forbidden);
      return;
    }
    ClipboardImageData? image;
    try {
      image = await store.readImage();
    } catch (_) {
      await _respond(request, HttpStatus.serviceUnavailable);
      return;
    }
    if (image == null || image.data.isEmpty) {
      await _respond(request, HttpStatus.noContent);
      return;
    }
    final etag = '"${image.hash}"';
    final inm = request.headers.value(HttpHeaders.ifNoneMatchHeader);
    if (inm == etag || inm == image.hash) {
      await _respond(
        request,
        HttpStatus.notModified,
        headers: {HttpHeaders.etagHeader: etag},
      );
      return;
    }
    await _respond(
      request,
      HttpStatus.ok,
      headers: {
        HttpHeaders.contentTypeHeader: image.contentType,
        HttpHeaders.etagHeader: etag,
        'X-Image-Hash': image.hash,
      },
      bodyBytes: image.data,
    );
  }

  Future<void> _putImage(HttpRequest request) async {
    if (!config.allowReceive) {
      await _respond(request, HttpStatus.forbidden);
      return;
    }
    List<int> body;
    try {
      body = await _readBody(request, maxImageBytes);
    } on _PayloadTooLarge {
      await _respond(request, HttpStatus.requestEntityTooLarge);
      return;
    }
    if (body.isEmpty) {
      await _respond(request, HttpStatus.requestEntityTooLarge);
      return;
    }
    bool written;
    try {
      written = await store.writeImage(body);
    } catch (_) {
      written = false;
    }
    if (!written) {
      await _respond(request, HttpStatus.badRequest);
      return;
    }
    _changeCount++;
    await _respond(
      request,
      HttpStatus.ok,
      headers: {
        HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
      },
      jsonBody: '{"ok":true,"size":${body.length}}',
    );
  }

  Future<void> _subscribeEvents(HttpRequest request) async {
    final response = request.response;
    response.statusCode = HttpStatus.ok;
    response.headers.set(
      HttpHeaders.contentTypeHeader,
      'text/event-stream; charset=utf-8',
    );
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    response.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
    response.bufferOutput = false;
    response.write(': connected\n\n');
    await response.flush();
    _sseClients.add(response);
    response.done.whenComplete(() {
      _sseClients.remove(response);
      if (_sseClients.isEmpty) {
        _sseTimer?.cancel();
        _sseTimer = null;
        _lastSseHash = null;
      }
    });
    _lastSseHash ??= await _currentClipboardHash();
    _sseTimer ??= Timer.periodic(
      const Duration(milliseconds: 350),
      (_) => unawaited(_pollClipboardChange()),
    );
  }

  Future<String> _currentClipboardHash() async {
    try {
      final text = await store.readText();
      if (!_servableText(text)) return '';
      final profileJson = rust.createClipboardProfile(
        text!,
        source: 'ZIME-Hub',
      );
      if (profileJson == null) return '';
      final profile = jsonDecode(profileJson) as Map<String, dynamic>;
      return profile['hash']?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _pollClipboardChange() async {
    if (_sseClients.isEmpty) return;
    final hash = await _currentClipboardHash();
    if (hash.isEmpty || hash == _lastSseHash) return;
    _lastSseHash = hash;
    _changeCount++;
    final payload =
        'event: clipboard\ndata: {"kind":"text","changeCount":$_changeCount}\n\n';
    for (final client in List<HttpResponse>.of(_sseClients)) {
      try {
        client.write(payload);
        await client.flush();
      } catch (_) {
        _sseClients.remove(client);
      }
    }
  }

  static bool _servableText(String? text) {
    if (text == null || text.isEmpty || text.trim().isEmpty) return false;
    if (text.contains('\u0000')) return false;
    return utf8.encode(text).length <= maxTextBytes;
  }

  Future<List<int>> _readBody(HttpRequest request, int maxBytes) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request) {
      if (builder.length + chunk.length > maxBytes) {
        throw const _PayloadTooLarge();
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  Future<void> _respond(
    HttpRequest request,
    int status, {
    Map<String, String> headers = const {},
    String? jsonBody,
    List<int>? bodyBytes,
  }) async {
    final response = request.response;
    if (bodyBytes != null) response.contentLength = bodyBytes.length;
    response.statusCode = status;
    headers.forEach(response.headers.set);
    if (bodyBytes != null) {
      response.add(bodyBytes);
    } else if (jsonBody != null) {
      response.write(jsonBody);
    }
    try {
      await response.close();
    } catch (_) {}
  }
}
