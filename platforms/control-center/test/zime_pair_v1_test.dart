import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/clipboard_sync_server.dart';
import 'package:zime_control_center/core/lan_peer_sync_client.dart';
import 'package:zime_control_center/core/localsend_client.dart';
import 'package:zime_control_center/core/native_preferences.dart';
import 'package:zime_control_center/core/zime_rust_ffi.dart';

class _MemClipboardStore extends ClipboardTextStore {
  String? _text;

  @override
  Future<String?> readText() async => _text;

  @override
  Future<bool> writeText(String text) async {
    _text = text;
    return true;
  }
}

void main() {
  test('zime-pair-v1 advertises zimeSync and completes 6-digit approval + one-time grant', () async {
    var syncServerEnabled = false;
    final host = LocalSendHubClient(
      alias: 'ZIME-WinHost',
      zimeSyncInfoProvider: () => ZimeSyncHostInfo(
        deviceId: 'win-host-01',
        deviceName: 'ZIME-WinHost',
        syncPort: 18740,
        syncEnabled: syncServerEnabled,
        role: 'hub',
        pairingCode: 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4',
      ),
      onEnsureSyncServerEnabled: () async {
        syncServerEnabled = true;
      },
    );
    final client = LocalSendHubClient(
      alias: 'ZIME-MacPeer',
      zimeSyncInfoProvider: () => const ZimeSyncHostInfo(
        deviceId: 'mac-peer-02',
        deviceName: 'ZIME-MacPeer',
        syncPort: 18740,
        syncEnabled: false,
        role: 'follower',
        pairingCode: '',
      ),
    );
    try {
      await host.start();
      await client.start();
      expect(host.isRunning, isTrue);

      // 1. Verify /api/localsend/v2/info carries zimeSync metadata
      final httpClient = HttpClient();
      try {
        final infoReq = await httpClient.getUrl(
          Uri.parse('http://127.0.0.1:${host.boundPort}/api/localsend/v2/info'),
        );
        final infoResp = await infoReq.close();
        final infoBody = jsonDecode(await infoResp.transform(utf8.decoder).join()) as Map<String, dynamic>;
        final zimeSync = infoBody['zimeSync'] as Map<String, dynamic>?;
        expect(zimeSync, isNotNull);
        expect(zimeSync!['deviceId'], 'win-host-01');
        expect(zimeSync['syncPort'], 18740);
        expect(zimeSync['role'], 'hub');
      } finally {
        httpClient.close(force: true);
      }

      // 2. Client requests 6-digit pairing from Host
      final hostPeer = DiscoveredLocalSendPeer(
        fingerprint: host.fingerprint,
        alias: 'ZIME-WinHost',
        ip: '127.0.0.1',
        port: host.boundPort,
        protocol: 'http',
        deviceModel: 'Windows',
        deviceType: 'desktop',
        zimeSync: const ZimeSyncPeerMeta(
          deviceId: 'win-host-01',
          syncPort: 18740,
          syncEnabled: false,
          role: 'hub',
        ),
      );

      String? generatedCode;
      final grantFuture = client.requestZimePairing(
        hostPeer,
        myDeviceId: 'mac-peer-02',
        myAlias: 'ZIME-MacPeer',
        myPlatform: 'macos',
        mySyncPort: 18740,
        onCodeGenerated: (code) => generatedCode = code,
      );

      // Wait for host to receive pending pair request
      PendingPairRequest? pending;
      for (var i = 0; i < 40; i++) {
        if (host.pendingPairRequests.isNotEmpty) {
          pending = host.pendingPairRequests.first;
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(pending, isNotNull);
      expect(pending!.fromAlias, 'ZIME-MacPeer');
      expect(pending.fromDeviceId, 'mac-peer-02');
      expect(pending.code.length, 6);
      expect(generatedCode, pending.code);

      // 3. Host approves pairing -> auto-enables sync server -> client gets grant
      await host.approvePairing(pending.requestId);
      expect(syncServerEnabled, isTrue);

      final grant = await grantFuture.timeout(const Duration(seconds: 6));
      expect(grant.pairingCode, 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4');
      expect(grant.serverUrl, 'http://127.0.0.1:18740');
      expect(grant.deviceId, 'win-host-01');
      expect(grant.deviceName, 'ZIME-WinHost');
      expect(grant.role, 'hub');

      // 4. One-time delivery: second status poll returns 404
      final verifyClient = HttpClient();
      try {
        final req = await verifyClient.getUrl(
          Uri.parse('http://127.0.0.1:${host.boundPort}/api/zime/v1/pair/status?requestId=${pending.requestId}'),
        );
        final resp = await req.close();
        await resp.drain<void>();
        expect(resp.statusCode, HttpStatus.notFound);
      } finally {
        verifyClient.close(force: true);
      }
    } finally {
      await client.dispose();
      await host.dispose();
    }
  });

  test('ClipboardSyncServer serves POST /api/userdb/sync with Basic auth', () async {
    const code = 'deadbeefcafebabe0123456789abcdef';
    Map<String, dynamic>? receivedPayload;
    final server = ClipboardSyncServer(
      store: _MemClipboardStore(),
      config: const ClipboardSyncConfig(
        port: 0,
        pairingCode: code,
        bindLocalhostOnly: true,
      ),
      onUserDbSync: (incoming) async {
        receivedPayload = incoming;
        return (
          HttpStatus.ok,
          <String, dynamic>{
            'device_id': 'win-host-01',
            'device_name': 'WinHub',
            'platform': 'windows',
            'is_hub': true,
            'phrases': const [
              {'shortcut': 'zime', 'content': 'ZIME Sync OK', 'rank': 1},
            ],
            'updated_at': 123456,
          },
        );
      },
    );
    await server.start();
    final port = server.boundPort!;
    final httpClient = HttpClient();
    try {
      // Unauthenticated -> 401
      final unauthReq = await httpClient.postUrl(
        Uri.parse('http://127.0.0.1:$port/api/userdb/sync'),
      );
      unauthReq.add(utf8.encode('{}'));
      final unauthResp = await unauthReq.close();
      await unauthResp.drain<void>();
      expect(unauthResp.statusCode, HttpStatus.unauthorized);

      // Authenticated -> 200 with merged response
      final authHeader = 'Basic ${base64Encode(utf8.encode('zime:$code'))}';
      final req = await httpClient.postUrl(
        Uri.parse('http://127.0.0.1:$port/api/userdb/sync'),
      );
      req.headers.set(HttpHeaders.authorizationHeader, authHeader);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode({
        'device_id': 'mac-peer-02',
        'phrases': const [
          {'shortcut': 'mac', 'content': 'From Mac', 'rank': 1},
        ],
      })));
      final resp = await req.close();
      final body = jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;
      expect(resp.statusCode, HttpStatus.ok);
      expect(receivedPayload?['device_id'], 'mac-peer-02');
      expect((body['phrases'] as List).length, 1);
      expect((body['phrases'] as List).first['content'], 'ZIME Sync OK');
    } finally {
      httpClient.close(force: true);
      await server.stop();
    }
  });

  test('computeZimeMeshId matches standard SHA-256 and adopt-mesh unifies A-B-C mesh keys', () async {
    const keyA = 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4';
    const keyB = '99998888777766665555444433332222';
    expect(computeZimeMeshId(keyA), '94d8dcd0eff6');

    var bKey = keyB;
    final peerB = LocalSendHubClient(
      alias: 'Node-B',
      zimeSyncInfoProvider: () => ZimeSyncHostInfo(
        deviceId: 'node-b',
        deviceName: 'Node-B',
        syncPort: 18740,
        syncEnabled: true,
        role: 'follower',
        pairingCode: bKey,
        hasMesh: false,
      ),
      onAdoptMeshPairingCode: (newCode) async {
        bKey = newCode;
      },
    );
    final peerA = LocalSendHubClient(
      alias: 'Node-A',
      zimeSyncInfoProvider: () => const ZimeSyncHostInfo(
        deviceId: 'node-a',
        deviceName: 'Node-A',
        syncPort: 18740,
        syncEnabled: true,
        role: 'hub',
        pairingCode: keyA,
        hasMesh: true,
      ),
    );
    try {
      await peerB.start();
      await peerA.start();

      final targetB = DiscoveredLocalSendPeer(
        fingerprint: peerB.fingerprint,
        alias: 'Node-B',
        ip: '127.0.0.1',
        port: peerB.boundPort,
        protocol: 'http',
        deviceModel: 'Windows',
        deviceType: 'desktop',
        zimeSync: ZimeSyncPeerMeta(
          deviceId: 'node-b',
          syncPort: 18740,
          syncEnabled: true,
          role: 'follower',
          meshId: computeZimeMeshId(keyB),
        ),
      );

      // Wrong currentPairingCode must be rejected (403)
      final rejected = await peerA.adoptPeerMeshKey(
        targetB,
        currentPairingCode: 'wrong-code-1234567890',
        newPairingCode: keyA,
      );
      expect(rejected, isFalse);
      expect(bKey, keyB);

      // Valid currentPairingCode (granted after 6-digit approval) adopts keyA
      final adopted = await peerA.adoptPeerMeshKey(
        targetB,
        currentPairingCode: keyB,
        newPairingCode: keyA,
      );
      expect(adopted, isTrue);
      expect(bKey, keyA);
      expect(computeZimeMeshId(bKey), computeZimeMeshId(keyA));
    } finally {
      await peerA.dispose();
      await peerB.dispose();
    }
  });

  test('LanPeerSyncClient roundtrips ai_config and unlocks voiceOnDeviceOnly for online ASR', () {
    final tmp = Directory.systemTemp.createTempSync('zime_ai_sync_test');
    try {
      final macPrefs = NativePreferences(
        localConfigPath: '${tmp.path}/mac_prefs.json',
      );
      final winPrefs = NativePreferences(
        localConfigPath: '${tmp.path}/win_prefs.json',
      );

      macPrefs.writeBool('zime.ai.onlineAsrEnabled', true);
      macPrefs.writeString('zime.ai.onlineAsrBaseURL', 'https://api.siliconflow.cn/v1');
      macPrefs.writeString('zime.ai.onlineAsrApiKey', 'sk-asr-test-123');
      macPrefs.writeString('zime.ai.onlineAsrModel', 'FunAudioLLM/SenseVoiceSmall');
      macPrefs.writeBool('zime.ai.polishEnabled', true);
      macPrefs.writeString('zime.ai.apiBaseURL', 'https://api.deepseek.com/v1');
      macPrefs.writeString('zime.ai.apiKey', 'sk-ai-test-456');
      macPrefs.writeString('zime.ai.model', 'deepseek-chat');
      macPrefs.writeString('zime.ai.polishStyle', 'formal');

      // Windows starts with default voiceOnDeviceOnly=true and empty keys
      winPrefs.writeBool('zime.multimodal.voiceOnDeviceOnly', true);

      final macPayload = LanPeerSyncClient.buildLocalUserDbPayload(
        userDir: tmp.path,
        rust: ZimeRustCore.instance,
        deviceId: 'mac-hub-01',
        deviceName: 'MacHub',
        platform: 'macos',
        isHub: true,
        nativePrefs: macPrefs,
      );
      final wireAi = macPayload['ai_config'] as Map<String, dynamic>?;
      expect(wireAi, isNotNull);
      expect(wireAi!['asr_enabled'], isTrue);
      expect(wireAi['asr_api_key'], 'sk-asr-test-123');
      expect(wireAi['ai_enabled'], isTrue);
      expect(wireAi['ai_api_key'], 'sk-ai-test-456');
      expect(wireAi['ai_style'], 'formal');

      final merged = LanPeerSyncClient.mergeRemoteUserDbPayload(
        userDir: tmp.path,
        rust: ZimeRustCore.instance,
        myDeviceId: 'win-follower-01',
        incoming: macPayload,
        nativePrefs: winPrefs,
        localIsHub: false,
      );
      expect(merged.aiConfigUpdated, isTrue);

      final synced = winPrefs.readAllSync(const [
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
      ]);
      expect(synced['zime.ai.onlineAsrEnabled'], isTrue);
      expect(synced['zime.ai.onlineAsrBaseURL'], 'https://api.siliconflow.cn/v1');
      expect(synced['zime.ai.onlineAsrApiKey'], 'sk-asr-test-123');
      expect(synced['zime.ai.onlineAsrModel'], 'FunAudioLLM/SenseVoiceSmall');
      expect(synced['zime.ai.polishEnabled'], isTrue);
      expect(synced['zime.ai.apiBaseURL'], 'https://api.deepseek.com/v1');
      expect(synced['zime.ai.apiKey'], 'sk-ai-test-456');
      expect(synced['zime.ai.model'], 'deepseek-chat');
      expect(synced['zime.ai.polishStyle'], 'formal');
      expect(synced['zime.multimodal.voiceOnDeviceOnly'], isFalse);

      // Re-merging identical payload should report aiConfigUpdated == false
      final mergedAgain = LanPeerSyncClient.mergeRemoteUserDbPayload(
        userDir: tmp.path,
        rust: ZimeRustCore.instance,
        myDeviceId: 'win-follower-01',
        incoming: macPayload,
        nativePrefs: winPrefs,
        localIsHub: false,
      );
      expect(mergedAgain.aiConfigUpdated, isFalse);

      // Hub updating model & toggling polish off overwrites follower
      macPrefs.writeString('zime.ai.model', 'deepseek-reasoner');
      macPrefs.writeBool('zime.ai.polishEnabled', false);
      final updatedPayload = LanPeerSyncClient.buildLocalUserDbPayload(
        userDir: tmp.path,
        rust: ZimeRustCore.instance,
        deviceId: 'mac-hub-01',
        deviceName: 'MacHub',
        platform: 'macos',
        isHub: true,
        nativePrefs: macPrefs,
      );
      final mergedUpdate = LanPeerSyncClient.mergeRemoteUserDbPayload(
        userDir: tmp.path,
        rust: ZimeRustCore.instance,
        myDeviceId: 'win-follower-01',
        incoming: updatedPayload,
        nativePrefs: winPrefs,
        localIsHub: false,
      );
      expect(mergedUpdate.aiConfigUpdated, isTrue);
      final syncedAfter = winPrefs.readAllSync(const [
        'zime.ai.model',
        'zime.ai.polishEnabled',
      ]);
      expect(syncedAfter['zime.ai.model'], 'deepseek-reasoner');
      expect(syncedAfter['zime.ai.polishEnabled'], isFalse);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  });
}
