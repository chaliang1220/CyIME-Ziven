import 'package:material_ui/material_ui.dart';

typedef VoiceMemoryRequest = Future<Map<String, dynamic>> Function(
  Map<String, dynamic>,
);

class VoiceMemoryButton extends StatelessWidget {
  const VoiceMemoryButton({super.key, required this.request});
  final VoiceMemoryRequest request;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.record_voice_over_outlined, size: 17),
    label: const Text('语音记忆与跨端纠错'),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => _VoiceMemoryDialog(request: request),
    ),
  );
}

class _VoiceMemoryDialog extends StatefulWidget {
  const _VoiceMemoryDialog({required this.request});
  final VoiceMemoryRequest request;
  @override
  State<_VoiceMemoryDialog> createState() => _VoiceMemoryDialogState();
}

class _VoiceMemoryDialogState extends State<_VoiceMemoryDialog> {
  final wrong = TextEditingController(), right = TextEditingController();
  Map<String, dynamic> data = {};
  String error = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    _run({'op': 'status'});
  }

  @override
  void dispose() {
    wrong.dispose();
    right.dispose();
    super.dispose();
  }

  Future<void> _run(Map<String, dynamic> cmd) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final next = await widget.request(cmd);
      if (!mounted) return;
      data = next;
      if (cmd['op'] == 'correct') {
        wrong.clear();
        right.clear();
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = data['enabled'] == true;
    final rules = data['rules'] as Map? ?? {};
    final recent = data['recent'] as List? ?? [];
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      title: const Text(
        '语音记忆与跨端纠错',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy) const LinearProgressIndicator(),
              if (error.isNotEmpty)
                Text(error, style: TextStyle(color: cs.error)),
              if (data.isNotEmpty) ...[
                Row(
                  children: [
                    const Expanded(child: Text('从语音上屏学习')),
                    Switch(
                      value: enabled,
                      onChanged: busy
                          ? null
                          : (v) => _run({'op': 'toggle', 'enabled': v}),
                    ),
                  ],
                ),
                Text(
                  enabled
                      ? '同一词在 3 次语音中出现后加入拼音候选。已入库的词和下方规则会在已授权的局域网设备间同步。在线识别可使用这些热词。'
                      : '已暂停学习和语音记忆交换。已写入的 Rime 词频仍保留。',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (enabled) ...[
                  const Divider(height: 24),
                  const Text(
                    '纠错后立即学习',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: wrong,
                    decoration: const InputDecoration(
                      labelText: '识别错词',
                      hintText: '莱茵金书',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: right,
                    decoration: const InputDecoration(
                      labelText: '正确词形',
                      hintText: '莱茵金属',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () {
                            if (wrong.text.trim().isEmpty ||
                                right.text.trim().isEmpty) {
                              setState(() => error = '请填入错词和正确词形，每项 2～12 个汉字');
                              return;
                            }
                            _run({
                              'op': 'correct',
                              'wrong': wrong.text.trim(),
                              'right': right.text.trim(),
                            });
                          },
                    child: const Text('保存并学习'),
                  ),
                  for (final entry in rules.entries)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${entry.key} → ${entry.value}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        IconButton(
                          tooltip: '删除替换规则，保留已学词频',
                          onPressed: busy
                              ? null
                              : () => _run({
                                  'op': 'correct',
                                  'wrong': entry.key,
                                  'right': '',
                                }),
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ],
                    ),
                  const Divider(height: 24),
                  Text(
                    '已学 ${data['total']} 词 · 最近记录',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (data['pending'] == true)
                    const Text('等待写入拼音词库，结束组字后点刷新重试。'),
                  if (recent.isEmpty)
                    const Text(
                      '还没有记录，试试说几次同一个专业词。',
                      style: TextStyle(fontSize: 12),
                    ),
                  for (final item in recent)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['word'],
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            item['score'] < 3
                                ? '观察中  ${item['score']}/3'
                                : '权重  ${item['score']}',
                            style: TextStyle(
                              fontSize: 12,
                              color: item['score'] < 3
                                  ? cs.onSurfaceVariant
                                  : cs.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => _run({'op': 'status'}),
          child: const Text('刷新'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('完成'),
        ),
      ],
    );
  }
}
