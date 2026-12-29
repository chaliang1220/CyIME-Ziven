import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/desktop_shell.dart';
import '../core/windows_asr.dart';
import '../core/windows_memory.dart';
import 'windows_rewrite.dart';

class WindowsDictation extends StatefulWidget {
  const WindowsDictation({
    super.key,
    required this.memory,
    required this.url,
    required this.apiKey,
    required this.model,
    required this.target,
    required this.stop,
    required this.onLearn,
    this.polish,
  });
  final WindowsMemory memory;
  final WindowsRewrite? polish;
  final String url, apiKey, model;
  final bool target;
  final ValueNotifier<bool> stop;
  final VoidCallback onLearn;
  @override
  State<WindowsDictation> createState() => _WindowsDictationState();
}

class _WindowsDictationState extends State<WindowsDictation> {
  final text = TextEditingController();
  WindowsAsr? session;
  String status = '正在连接语音服务…', original = '';
  bool recording = false, ready = false, saving = false;
  @override
  void initState() {
    super.initState();
    widget.stop.addListener(stop);
    unawaited(start());
  }

  void stop() {
    if (!recording) return;
    session!.stopping = true;
    setState(() {
      recording = false;
      status = '正在等待最终结果…';
    });
  }

  Future<void> start() async {
    try {
      final view = await widget.memory.request({'op': 'status'});
      if (!mounted) return;
      final asr = session = WindowsAsr(
        widget.url,
        widget.apiKey,
        widget.model,
        (view['hot'] as List).cast<String>(),
      );
      final result = await asr.run(
        () {
          if (mounted) {
            setState(() {
              recording = true;
              status = '正在录音 · 最长 2 分钟';
            });
          }
        },
        (s) {
          if (mounted) text.text = s;
        },
      );
      if (!mounted) return;
      text.text = original = applyVoiceRules(
        result.trim(),
        view['rules'] as Map,
      );
      String? failure;
      final polish = widget.polish;
      if (polish != null && original.isNotEmpty) {
        setState(() {
          recording = false;
          status = '正在润色…';
        });
        try {
          final updated = await polish.run(
            original,
            (view['hot'] as List).cast<String>(),
          );
          if (!mounted) return;
          text.text = original = updated;
        } catch (_) {
          if (!mounted) return;
          failure = '润色失败，已保留听写原文。';
        }
      }
      setState(() {
        ready = original.isNotEmpty;
        recording = false;
        status = failure ?? (ready ? '请校对后确认，只有最终文本参与学习。' : '未识别到语音，请重试');
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          recording = false;
          status = e is StateError ? e.message : '录音或识别失败，请检查网络、权限和在线语音设置';
        });
      }
    }
  }

  Future<void> commit(bool insert) async {
    final value = text.text.trim();
    if (saving || value.isEmpty) return;
    setState(() => saving = true);
    var sent = false;
    try {
      if (insert) {
        if (await DesktopShell.channel.invokeMethod<bool>(
              'insertVoice',
              value,
            ) !=
            true) {
          throw StateError('无法返回原窗口，请改用复制');
        }
      } else {
        await Clipboard.setData(ClipboardData(text: value));
      }
      sent = true;
      if (original != value) {
        await widget.memory.request({
          'op': 'edit',
          'before': original,
          'after': value,
        });
      }
      await widget.memory.request({'op': 'hear', 'text': value});
      widget.onLearn();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          ready = !sent;
          status = sent ? '文本已输出，词库学习失败' : '输出失败，请检查目标窗口或改用复制';
        });
      }
    }
  }

  @override
  void dispose() {
    widget.stop.removeListener(stop);
    session?.close();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: const Text('在线语音输入'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(status),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              readOnly: !ready || saving,
              minLines: 3,
              maxLines: 6,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
        if (recording)
          FilledButton.icon(
            onPressed: stop,
            icon: const Icon(Icons.stop),
            label: const Text('结束录音'),
          ),
        if (ready)
          OutlinedButton(
            onPressed: saving ? null : () => commit(false),
            child: const Text('确认并复制'),
          ),
        if (ready && widget.target)
          FilledButton(
            onPressed: saving ? null : () => commit(true),
            child: const Text('确认上屏'),
          ),
      ],
    ),
  );
}
