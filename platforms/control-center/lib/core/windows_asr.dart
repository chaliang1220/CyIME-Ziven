import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'desktop_shell.dart';

Uint8List voiceWav(Uint8List pcm) {
  final b = ByteData(44);
  void tag(int n, String s) =>
      b.buffer.asUint8List(n, 4).setAll(0, s.codeUnits);
  void number(int n, int value) => b.setUint32(n, value, Endian.little);
  tag(0, 'RIFF');
  number(4, 36 + pcm.length);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  number(16, 16);
  number(20, 0x00010001);
  number(24, 16000);
  number(28, 32000);
  number(32, 0x00100002);
  tag(36, 'data');
  number(40, pcm.length);
  return (BytesBuilder(copy: false)
        ..add(b.buffer.asUint8List())
        ..add(pcm))
      .takeBytes();
}

class WindowsAsr {
  WindowsAsr(this.url, this.key, this.model, this.hot);
  final String url, key, model;
  final List<String> hot;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  WebSocket? _socket;
  final _ready = Completer<void>(), _done = Completer<void>();
  bool stopping = false,
      _cancelled = false,
      _failed = false,
      _recording = false;
  String committed = '', partial = '';
  final _random = Random.secure();
  late final _id = List.generate(
    16,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  bool get _duplex => url.contains('/inference');
  void _send(Map data) => _socket!.add(jsonEncode(data));
  void _fail() {
    _failed = true;
    if (!_ready.isCompleted) _ready.complete();
    if (!_done.isCompleted) _done.complete();
  }

  void accept(Map e) {
    final type = e['type'] ?? e['header']?['event'];
    switch (type) {
      case 'session.updated':
      case 'task-started':
        if (!_ready.isCompleted) _ready.complete();
      case 'conversation.item.input_audio_transcription.text':
        partial = (e['text'] ?? '') + (e['stash'] ?? '');
      case 'conversation.item.input_audio_transcription.delta':
        partial += e['delta'] ?? '';
      case 'conversation.item.input_audio_transcription.completed':
        committed += e['transcript'] ?? '';
        partial = '';
        if (stopping && !_done.isCompleted) _done.complete();
      case 'result-generated':
        final s = e['payload']?['output']?['sentence'];
        partial = s?['text'] ?? '';
        if (s?['sentence_end'] == true) {
          committed += partial;
          partial = '';
        }
      case 'task-finished':
      case 'session.finished':
        if (!_done.isCompleted) _done.complete();
      case 'task-failed':
      case 'error':
        _fail();
    }
  }

  Map _header(String action) => {
    'action': action,
    'task_id': _id,
    'streaming': 'duplex',
  };
  Future<void> _connect(void Function(String) preview) async {
    var uri = Uri.parse(url);
    if (!_duplex) {
      uri = uri.replace(
        queryParameters: {'model': model, ...uri.queryParameters},
      );
    }
    final ws = await WebSocket.connect(
      uri.toString(),
      headers: {'Authorization': 'Bearer $key'},
      customClient: _http,
    );
    if (_cancelled) {
      await ws.close();
      return;
    }
    _socket = ws;
    ws.listen(
      (msg) {
        try {
          accept(jsonDecode(msg as String) as Map);
          if (!_cancelled) preview(committed + partial);
        } catch (_) {
          _fail();
        }
      },
      onError: (Object _) => _fail(),
      onDone: () {
        if (!_done.isCompleted) _fail();
      },
    );
    if (_duplex) {
      _send({
        'header': _header('run-task'),
        'payload': {
          'task_group': 'audio',
          'task': 'asr',
          'function': 'recognition',
          'model': model,
          'parameters': {
            'format': 'pcm',
            'sample_rate': 16000,
            'language_hints': ['zh', 'en'],
            'punctuation_prediction_enabled': true,
            'inverse_text_normalization_enabled': true,
          },
          'input': {},
        },
      });
    } else {
      _send({
        'event_id': 'evt_$_id',
        'type': 'session.update',
        'session': {
          'modalities': ['text'],
          'input_audio_format': 'pcm',
          'sample_rate': 16000,
          'turn_detection': null,
          'input_audio_transcription': {
            'language': 'zh',
            if (hot.isNotEmpty) 'corpus': {'text': hot.take(50).join(' ')},
          },
        },
      });
    }
    await _ready.future.timeout(const Duration(seconds: 10));
  }

  Future<String> run(
    void Function() started,
    void Function(String) preview,
  ) async {
    final batch = BytesBuilder(copy: false);
    try {
      if (url.startsWith('wss://')) {
        await _connect(preview).timeout(const Duration(seconds: 20));
      } else if (!url.startsWith('https://')) {
        throw StateError('请输入 HTTPS 或 WSS 地址');
      }
      if (_cancelled || _failed) throw StateError('语音连接失败，请检查模型和密钥');
      _recording = true;
      if (await DesktopShell.channel.invokeMethod<bool>('micStart') != true) {
        throw StateError('无法打开麦克风，请检查系统录音权限');
      }
      if (_cancelled) return '';
      started();
      final clock = Stopwatch()..start();
      while (!_cancelled && !_failed) {
        await Future<void>.delayed(const Duration(milliseconds: 70));
        if (_cancelled) return '';
        final last = stopping || clock.elapsed.inSeconds >= 120;
        final pcm = await DesktopShell.channel.invokeMethod<Uint8List>(
          last ? 'micStop' : 'micRead',
        );
        if (last) _recording = false;
        if (_cancelled) return '';
        if (pcm != null && pcm.isNotEmpty) {
          if (_socket == null) {
            batch.add(pcm);
          } else if (_duplex) {
            _socket!.add(pcm);
          } else {
            _send({
              'type': 'input_audio_buffer.append',
              'audio': base64Encode(pcm),
            });
          }
        }
        if (last) break;
      }
      if (_failed || _cancelled) throw StateError('语音连接已中断');
      stopping = true;
      if (_socket == null) {
        return await _upload(voiceWav(batch.takeBytes()))
            .timeout(const Duration(seconds: 35));
      }
      if (_duplex) {
        _send({
          'header': _header('finish-task'),
          'payload': {'input': {}},
        });
      } else {
        _send({'type': 'input_audio_buffer.commit'});
        _send({'type': 'session.finish'});
      }
      await _done.future.timeout(const Duration(seconds: 15));
      if (_failed) throw StateError('语音识别失败');
      return committed;
    } finally {
      close();
    }
  }

  void close() {
    _cancelled = true;
    if (_recording) {
      _recording = false;
      unawaited(
        DesktopShell.channel
            .invokeMethod<void>('micStop')
            .catchError((Object _) {}),
      );
    }
    _socket?.close();
    _http.close(force: true);
    _fail();
  }

  Future<String> _upload(Uint8List wav) async {
    final chat = RegExp('qwen|omni|mimo-|dashscope')
        .hasMatch('$model $url'.toLowerCase());
    final tools = url.endsWith('/tools/asr');
    final suffix = chat ? '/chat/completions' : '/audio/transcriptions';
    final req = await _http.postUrl(
      Uri.parse(tools || url.endsWith(suffix) ? url : url + suffix),
    );
    req.followRedirects = false;
    req.headers.set('Authorization', 'Bearer $key');
    if (chat) {
      req.headers.contentType = ContentType.json;
      req.add(
        utf8.encode(
          jsonEncode({
            'model': model,
            'messages': [
              {
                'role': 'user',
                'content': [
                  {
                    'type': 'input_audio',
                    'input_audio': {
                      'format': 'wav',
                      'data': 'data:audio/wav;base64,${base64Encode(wav)}',
                    },
                  },
                  if (model.contains('omni'))
                    {
                      'type': 'text',
                      'text': '只输出逐字听写结果，参考常用词：${hot.join("、")}',
                    },
                ],
              },
            ],
          }),
        ),
      );
    } else {
      req.headers.set('Content-Type', 'multipart/form-data; boundary=$_id');
      void add(String text) => req.add(utf8.encode(text));
      void field(String name, String value) => add(
        '--$_id\r\nContent-Disposition: form-data; name="$name"\r\n\r\n$value\r\n',
      );
      if (!tools) {
        field('model', model);
        field('language', 'zh');
        if (hot.isNotEmpty) field('prompt', hot.join('，'));
      }
      add(
        '--$_id\r\nContent-Disposition: form-data; name="file"; filename="voice.wav"\r\nContent-Type: audio/wav\r\n\r\n',
      );
      req.add(wav);
      add('\r\n--$_id--\r\n');
    }
    final response = await req.close();
    if (response.statusCode != 200) {
      throw StateError('识别失败 HTTP ${response.statusCode}');
    }
    final data = jsonDecode(await response.transform(utf8.decoder).join());
    return data['text'] ?? data['choices']?[0]?['message']?['content'] ?? '';
  }
}
