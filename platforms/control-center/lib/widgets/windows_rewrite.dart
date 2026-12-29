import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/zime_rust_ffi.dart';

class WindowsRewrite {
  WindowsRewrite(this.base, this.key, this.model, this.style);
  final String base, key, model, style;
  Future<String> run(String text, List<String> hot, {String? mode}) async {
    final url = base.trim().replaceFirst(RegExp(r'/+$'), '');
    final endpoint = Uri.parse(
      url.endsWith('/chat/completions') ? url : '$url/chat/completions',
    );
    if (endpoint.scheme != 'https' &&
        !(endpoint.scheme == 'http' &&
            ['localhost', '127.0.0.1', '::1'].contains(endpoint.host))) {
      throw StateError('请使用 HTTPS 或本机接口');
    }
    if (key.isEmpty || model.isEmpty) throw StateError('请先填写 AI 模型和密钥');
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await http.postUrl(endpoint);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
      req.headers.contentType = ContentType.json;
      final body = utf8.encode(
        jsonEncode({
          'model': model,
          'messages': [
            {
              'role': 'system',
              'content': ZimeRustCore.instance.aiPolishPrompt(
                mode ?? style,
                hot,
              ),
            },
            {'role': 'user', 'content': text},
          ],
        }),
      );
      req.contentLength = body.length;
      req.add(body);
      final response = await req.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw StateError('改写失败 HTTP ${response.statusCode}');
      }
      final json = jsonDecode(
        await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 15)),
      );
      final output = json['choices']?[0]?['message']?['content'];
      if (output is! String || output.trim().isEmpty) {
        throw StateError('没有收到改写结果');
      }
      return output.trim();
    } finally {
      http.close(force: true);
    }
  }
}

class RewriteDialog extends StatefulWidget {
  const RewriteDialog({super.key, required this.service});
  final WindowsRewrite service;
  @override
  State<RewriteDialog> createState() => _RewriteDialogState();
}

class _RewriteDialogState extends State<RewriteDialog> {
  final input = TextEditingController();
  late String mode = widget.service.style;
  String output = '', error = '';
  bool busy = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> run() async {
    if (input.text.trim().isEmpty) return;
    setState(() {
      busy = true;
      error = '';
      output = '';
    });
    try {
      output = await widget.service.run(input.text.trim(), [], mode: mode);
    } catch (e) {
      error = e is StateError ? e.message : '请检查网络和 AI 设置';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('AI 改写'),
    content: SizedBox(
      width: 510,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('点击改写后将原文发送至 ${widget.service.model}'),
            TextField(
              controller: input,
              minLines: 3,
              maxLines: 6,
              enabled: !busy,
              decoration: const InputDecoration(hintText: '输入或粘贴要改写的文字'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                for (final item in const {
                  'smooth': '润色',
                  'correct': '校对',
                  'formal': '正式',
                  'concise': '精简',
                  'casual': '聊天',
                  'translate': '中英互译',
                }.entries)
                  ChoiceChip(
                    label: Text(item.value),
                    selected: mode == item.key,
                    onSelected: busy
                        ? null
                        : (_) => setState(() => mode = item.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (busy) const LinearProgressIndicator(),
            if (output.isNotEmpty) SelectableText(output),
            if (error.isNotEmpty) Text(error),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('关闭'),
      ),
      if (output.isNotEmpty)
        OutlinedButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: output));
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('复制结果'),
        ),
      FilledButton(onPressed: busy ? null : run, child: const Text('改写')),
    ],
  );
}
