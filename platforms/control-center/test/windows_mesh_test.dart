import 'dart:async';

import 'package:zime_control_center/core/windows_mesh.dart';

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/clipboard_sync_server.dart';
import 'package:zime_control_center/core/lan_peer_sync_client.dart';
import 'package:zime_control_center/core/windows_memory.dart';

class _Clipboard extends ClipboardTextStore {
  @override
  Future<String?> readText() async => null;
  @override
  Future<bool> writeText(String text) async => false;
}

void main() {
  test(
    'Windows grants require proof and mute makes voice exchange pull-only',
    () async {
      const code = 'zm2-00000000-123456789abcdef123456789abcdef12';
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final endpoint = '127.0.0.1:${server.port}';
      final dir = Directory.systemTemp.createTempSync('voice-mesh');
      final store = WindowsMemory(dir.path, sync: () async => true);
      await store.request({'op': 'correct', 'wrong': '拓扑金书', 'right': '拓扑金树'});
      var muted = false, paused = false, valid = true, authorized = 0;
      final bodies = <String>[];
      final first = Completer<void>();
      server.listen((r) async {
        final response = r.response;
        if (r.uri.path == '/api/lan/verify') {
          expect(r.headers.value('authorization'), isNull);
          final nonce = r.headers.value('x-zime-nonce');
          final mac = Hmac(
            sha256,
            utf8.encode(code),
          ).convert(utf8.encode('zime-lan-v1\n$nonce\n$endpoint'));
          response.headers.set(
            'X-ZIME-Proof',
            valid ? base64Encode(mac.bytes) : 'invalid',
          );
        } else {
          authorized++;
          expect(
            r.headers.value('authorization'),
            'Basic ${base64Encode(utf8.encode("zime:$code"))}',
          );
          final body = await utf8.decoder.bind(r).join();
          if (r.method == 'POST') {
            expect(r.contentLength, utf8.encode(body).length);
          }
          if (r.uri.path == '/api/mesh') {
            response.write(
              jsonEncode({
                'owner': 'host',
                'muted': [if (muted) 'win'],
                'paused': [if (paused) 'win'],
              }),
            );
          } else if (r.uri.path == '/api/voice-memory') {
            bodies.add(body);
            if (!first.isCompleted) first.complete();
          } else {
            response.statusCode = 204;
          }
        }
        await response.close();
      });
      final client = LanPeerSyncClient(
        clipboard: _Clipboard(),
        memory: store,
        userDir: dir.path,
        myDeviceId: 'win',
        myDeviceName: 'Windows',
        myPlatform: 'windows',
        isHubProvider: () => false,
        peerDeviceId: 'host',
        peerName: 'Mac',
        peerUrl: 'http://$endpoint',
        pairingCode: code,
        peerPlatform: 'macos',
      );
      addTearDown(() async {
        client.stop();
        await server.close(force: true);
        dir.deleteSync(recursive: true);
      });
      client.start();
      await first.future.timeout(const Duration(seconds: 4));
      expect(bodies.single, contains('拓扑金树'));
      muted = true;
      await client.meshAction('mute', '');
      await client.exchangeMemory();
      expect(bodies.last, '');
      paused = true;
      await client.meshAction('status', '');
      await client.exchangeMemory();
      expect(bodies.length, 2);
      valid = false;
      final count = authorized;
      await expectLater(client.meshAction('status', ''), throwsStateError);
      expect(authorized, count);
    },
    skip: Platform.environment['ZIME_CORE_LIB'] == null,
  );
  test(
    'Windows host enforces per-device grants, pause, transfer, kick and leave',
    () async {
      final dir = Directory.systemTemp.createTempSync('host-sync');
      final host = WindowsMesh(dir.path, 'windows', () => 'Windows');
      final phone = host.issue('phone', '手机', 'android');
      final mac = host.issue('mac', '电脑', 'macos');
      expect(phone, isNot(mac));
      const legacy = 'old-pairing-code-not-valid';
      final server = ClipboardSyncServer(
        store: _Clipboard(),
        mesh: host,
        memory: WindowsMemory(dir.path, sync: () async => true),
        config: const ClipboardSyncConfig(
          port: 0,
          bindLocalhostOnly: true,
          pairingCode: legacy,
        ),
      );
      final port = await server.start();
      final url = 'http://127.0.0.1:$port';
      final http = HttpClient()..findProxy = (_) => 'DIRECT';
      addTearDown(() async {
        http.close(force: true);
        await server.stop();
        dir.deleteSync(recursive: true);
      });
      Future<int> post(String code, String route, String body) async {
        final r = await http.postUrl(Uri.parse('$url/api/$route'));
        r.headers.set(
          'Authorization',
          'Basic ${base64Encode(utf8.encode("zime:$code"))}',
        );
        r.add(utf8.encode(body));
        final res = await r.close();
        await res.drain<void>();
        return res.statusCode;
      }

      Future<int> command(String code, String action, [String id = '']) =>
          post(code, 'mesh', jsonEncode({'action': action, 'id': id}));
      final request = await http.getUrl(Uri.parse('$url/api/lan/verify'));
      final nonce = 'a' * 64;
      request.headers.set('X-ZIME-Nonce', nonce);
      request.headers.set('X-ZIME-Grant', phone.substring(0, 13));
      final response = await request.close();
      expect(
        response.headers.value('X-ZIME-Proof'),
        host.proof(phone.substring(0, 13), nonce, '127.0.0.1:$port'),
      );
      await response.drain<void>();
      expect(await command(legacy, 'status'), 401);
      expect(await command(phone, 'kick', 'mac'), 403);
      expect(await command(phone, 'mute'), 200);
      expect(host.muted, contains('phone'));
      expect(await command(phone, 'unmute'), 200);
      host.command('windows', 'pause', 'phone');
      expect(await post(phone, 'voice-memory', ''), 403);
      expect(await post(mac, 'voice-memory', ''), 200);
      expect(await command(phone, 'resume', 'phone'), 403);
      expect(await command(phone, 'status'), 200);
      host.command('windows', 'resume', 'phone');
      expect(await post(phone, 'voice-memory', ''), 200);
      host.command('windows', 'transfer', 'mac');
      expect(host.command('windows', 'kick', 'phone'), isNull);
      expect(await command(mac, 'kick', 'phone'), 200);
      expect(await command(phone, 'status'), 401);
      expect(await command(mac, 'transfer', 'windows'), 200);
      final restored = WindowsMesh(dir.path, 'windows', () => 'Windows');
      expect(restored.ids, {'mac'});
      expect(restored.owner, 'windows');
      expect(await command(mac, 'leave'), 200);
      expect(await command(mac, 'status'), 401);
    },
    skip: Platform.environment['ZIME_CORE_LIB'] == null,
  );
}
