import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'zime_paths.dart';

/// Client for the resident ZIME.app local control endpoint (loopback JSON lines).
/// The endpoint file is written by ZIME.app with mode 0600 and contains an
/// ephemeral port plus a per-process auth token.
class ZimeControlClient {
  final String userDir;

  ZimeControlClient({String? userDir}) : userDir = userDir ?? ZimePaths.userDataDir;

  String get endpointPath => '$userDir/control_endpoint.json';

  Map<String, dynamic>? readEndpoint() {
    try {
      final file = File(endpointPath);
      if (!file.existsSync()) return null;
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is! Map<String, dynamic>) return null;
      final port = raw['port'];
      final token = raw['token'];
      if (port is! num || token is! String || token.isEmpty) return null;
      final p = port.toInt();
      if (p <= 0 || p > 65535) return null;
      return {'port': p, 'token': token};
    } catch (_) {
      return null;
    }
  }

  bool get isAvailable => readEndpoint() != null;

  Future<Map<String, dynamic>> request(
    String op, {
    Map<String, dynamic> fields = const {},
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final endpoint = readEndpoint();
    if (endpoint == null) {
      throw Exception('ZIME 主进程未运行（未找到 control_endpoint.json）');
    }
    final socket = await Socket.connect(
      '127.0.0.1',
      endpoint['port'] as int,
      timeout: const Duration(seconds: 2),
    );
    try {
      final payload = jsonEncode(<String, dynamic>{
        'token': endpoint['token'],
        'op': op,
        ...fields,
      });
      socket.write('$payload\n');
      await socket.flush();
      final line = await socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(timeout);
      final decoded = jsonDecode(line);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('ZIME 控制接口返回格式无效');
      }
      if (decoded['ok'] == false && decoded['error'] != null) {
        throw Exception(decoded['error']);
      }
      return decoded;
    } finally {
      socket.destroy();
    }
  }
}
