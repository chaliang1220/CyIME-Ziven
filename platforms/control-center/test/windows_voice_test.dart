import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zime_control_center/core/windows_asr.dart';
import 'package:zime_control_center/core/windows_memory.dart';

void main() {
  test('Preview fragments never enter committed text', () {
    final asr = WindowsAsr('', '', '', []);
    addTearDown(asr.close);
    asr.accept({
      'type': 'conversation.item.input_audio_transcription.text',
      'text': '节点',
      'stash': '托',
    });
    expect(asr.partial, '节点托');
    expect(asr.committed, '');
    asr.accept({
      'type': 'conversation.item.input_audio_transcription.completed',
      'transcript': '节点拓扑',
    });
    expect(asr.committed, '节点拓扑');
    expect(asr.partial, '');
    for (final finalPiece in [false, true]) {
      asr.accept({
        'header': {'event': 'result-generated'},
        'payload': {
          'output': {
            'sentence': {'text': '更新', 'sentence_end': finalPiece},
          },
        },
      });
    }
    expect(asr.committed, '节点拓扑更新');
  });
  test('Longest match, no cascading replacements', () {
    expect(
      applyVoiceRules('节电拓扑节电', {'节电': '节点', '节电拓扑': '节点拓扑', '节点': '结点'}),
      '节点拓扑节点',
    );
  });
  test('PCM is mono 16-bit 16kHz', () {
    final wav = voiceWav(Uint8List(3200));
    expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
    expect(wav.buffer.asByteData().getUint32(24, Endian.little), 16000);
    expect(wav.length, 3244);
  });
  test(
    'Windows DLL persists corrections, retries Rime and merges idempotently',
    () async {
      final dir = Directory.systemTemp.createTempSync('zime-test');
      addTearDown(() => dir.deleteSync(recursive: true));
      var writes = 0;
      final local = WindowsMemory(dir.path, sync: () async => ++writes > 1);
      final view = await local.request({
        'op': 'correct',
        'wrong': '拓扑金书',
        'right': '拓扑金树',
      });
      expect(view['pending'], true);
      final next = await local.request({'op': 'status'});
      expect(next['pending'], false);
      expect(next['hot'], contains('拓扑金树'));
      final input = File(
        '${dir.path}/sync/peer_voice_memory/rime_ice.userdb.txt',
      );
      expect(input.readAsStringSync(), contains('拓扑金树'));
      final probe = Platform.environment['ZIME_TEST_PROBE'];
      if (probe != null) {
        final root = r'C:\Program Files\ZIME\WinIME';
        Future<String> query(bool sync) async {
          final result = await Process.run(
            probe,
            [
              '--shared',
              '$root/shared',
              '--dll',
              '$root/zime_rime.dll',
              '--user',
              dir.path,
              if (sync) '--sync',
              '--schema',
              'rime_ice',
              '--keys',
              'tuopujinshu',
            ],
            stdoutEncoding: utf8,
            stderrEncoding: null,
          );
          expect(result.exitCode, 0);
          return (result.stdout as String)
              .split('highlighted')
              .last
              .split('\n')[1];
        }

        final before = await query(false);
        final after = await query(true);
        expect(before, isNot(equals(after)));
        expect(after, contains('拓扑金树'));
      }
      final peer = WindowsMemory(
        '${dir.path}/peer',
        sync: () async {
          writes++;
          return true;
        },
      );
      for (var i = 0; i < 2; i++) {
        final merged = await peer.request({
          'op': 'merge',
          'wire': next['wire'],
        });
        expect(merged['rules']['拓扑金书'], '拓扑金树');
      }
      expect(writes, 3);
    },
    skip: Platform.environment['ZIME_CORE_LIB'] == null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
