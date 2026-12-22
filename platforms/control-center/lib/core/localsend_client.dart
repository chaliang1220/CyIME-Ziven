import 'dart:async';
import 'dart:convert';
import 'dart:io';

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

/// Pure-Dart LocalSend Protocol v2.1 LAN scanner & text sender (works identically on macOS/Windows/Linux/Android).
class LocalSendHubClient {
  static const _multicastAddr = '224.0.0.167';
  static const _multicastPort = 53317;

  RawDatagramSocket? _socket;
  final Map<String, DiscoveredLocalSendPeer> _peers = {};
  final _controller = StreamController<List<DiscoveredLocalSendPeer>>.broadcast();

  Stream<List<DiscoveredLocalSendPeer>> get peersStream => _controller.stream;
  List<DiscoveredLocalSendPeer> get peers => _peers.values.toList();

  final String _fingerprint = 'zime-hub-${Platform.operatingSystem}-${DateTime.now().millisecondsSinceEpoch}';

  Future<void> startAndScan() async {
    try {
      if (_socket == null) {
        final sock = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          _multicastPort,
          reuseAddress: true,
          reusePort: !Platform.isWindows,
        );
        sock.joinMulticast(InternetAddress(_multicastAddr));
        sock.listen((event) {
          if (event != RawSocketEvent.read) return;
          final dg = sock.receive();
          if (dg == null) return;
          try {
            final map = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
            final fp = (map['fingerprint'] ?? '').toString();
            if (fp.isEmpty || fp == _fingerprint) return;
            _peers[fp] = DiscoveredLocalSendPeer(
              fingerprint: fp,
              alias: (map['alias'] ?? 'LocalSend').toString(),
              ip: dg.address.address,
              port: (map['port'] is num) ? (map['port'] as num).toInt() : 53317,
              protocol: (map['protocol'] ?? 'https').toString(),
              deviceModel: (map['deviceModel'] ?? '').toString(),
              deviceType: (map['deviceType'] ?? 'desktop').toString(),
            );
            _controller.add(peers);
          } catch (_) {}
        });
        _socket = sock;
      }
      final announce = utf8.encode(jsonEncode({
        'alias': 'ZIME Hub (${Platform.operatingSystem})',
        'version': '2.1',
        'deviceModel': Platform.operatingSystem,
        'deviceType': 'desktop',
        'fingerprint': _fingerprint,
        'port': 53317,
        'protocol': 'http',
        'download': false,
        'announce': true,
      }));
      _socket?.send(announce, InternetAddress(_multicastAddr), _multicastPort);
    } catch (_) {}
  }

  Future<String> sendText(DiscoveredLocalSendPeer peer, String text) async {
    final client = HttpClient();
    client.badCertificateCallback = (_, __, ___) => true;
    client.connectionTimeout = const Duration(seconds: 6);
    try {
      final scheme = peer.protocol.toLowerCase() == 'https' ? 'https' : 'http';
      final fileId = 'msg-${DateTime.now().millisecondsSinceEpoch}';
      final bytes = utf8.encode(text);
      final prepReq = await client.postUrl(Uri.parse('$scheme://${peer.ip}:${peer.port}/api/localsend/v2/prepare-upload'));
      prepReq.headers.contentType = ContentType.json;
      prepReq.write(jsonEncode({
        'info': {
          'alias': 'ZIME Hub',
          'version': '2.1',
          'deviceModel': Platform.operatingSystem,
          'deviceType': 'desktop',
          'fingerprint': _fingerprint,
          'port': 53317,
          'protocol': 'http',
        },
        'files': {
          fileId: {
            'id': fileId,
            'fileName': 'message.txt',
            'size': bytes.length,
            'fileType': 'text/plain',
            'preview': text,
          }
        }
      }));
      final prepResp = await prepReq.close();
      final prepBody = await prepResp.transform(utf8.decoder).join();
      if (prepResp.statusCode != 200) {
        throw Exception('握手失败 (HTTP ${prepResp.statusCode})');
      }
      final prepMap = jsonDecode(prepBody) as Map<String, dynamic>;
      final sid = prepMap['sessionId'] as String;
      final token = (prepMap['files'] as Map<String, dynamic>)[fileId] as String;

      final upReq = await client.postUrl(
        Uri.parse('$scheme://${peer.ip}:${peer.port}/api/localsend/v2/upload?sessionId=$sid&fileId=$fileId&token=$token'),
      );
      upReq.headers.contentType = ContentType.binary;
      upReq.add(bytes);
      final upResp = await upReq.close();
      if (upResp.statusCode < 200 || upResp.statusCode >= 300) {
        throw Exception('发送失败 (HTTP ${upResp.statusCode})');
      }
      return '已发送文本至 ${peer.alias}';
    } finally {
      client.close(force: true);
    }
  }

  void dispose() {
    _socket?.close();
    _controller.close();
  }
}
