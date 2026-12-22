import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/smart_prediction.dart';

class SmartPredictionPage extends StatefulWidget {
  const SmartPredictionPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<SmartPredictionPage> createState() => _SmartPredictionPageState();
}

class _SmartPredictionPageState extends State<SmartPredictionPage> {
  SmartPredictionData? _data;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    widget.host.setSmartPredictionListener(_update);
    _load();
  }

  @override
  void dispose() {
    widget.host.setSmartPredictionListener(null);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getSmartPredictionSettings();
      _update(data);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  void _update(SmartPredictionData data) {
    if (!mounted) return;
    final toast = data.toastMessage;
    setState(() {
      _data = toast == null ? data : data.copyWith(clearToast: true);
      _loadError = null;
    });
    if (toast != null && toast.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showMessage(toast);
      });
    }
  }

  Future<void> _apply(Future<SmartPredictionData> Function() action) async {
    try {
      _update(await action());
    } catch (_) {
      _showMessage('保存失败，请重试');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _import() async {
    bool picked;
    try {
      picked = await widget.host.pickLearningImportFile();
    } catch (_) {
      _showMessage('无法打开文件');
      return;
    }
    if (!picked || !mounted) return;
    final merge = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入学习文件或文字'),
        content: const Text('新增：保留已学的，加入文件里的内容。\n替换：用文件内容替换已学的。\n也可以选普通文字文件，当作打过一遍来学。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('替换'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('新增'),
          ),
        ],
      ),
    );
    if (merge == null || !mounted) return;
    await _apply(() => widget.host.importLearningData(merge));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = _data;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RheinmetallBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      tooltip: '返回',
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '智能联想',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // PREDICTION',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: data == null
                        ? Center(
                            child: _loadError == null
                                ? const CircularProgressIndicator(strokeWidth: 2.5)
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '加载智能联想设置失败',
                                        style: TextStyle(
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: _load,
                                        child: const Text('重试'),
                                      ),
                                    ],
                                  ),
                          )
                        : _buildList(context, data),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, SmartPredictionData data) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '功能开关',
          code: 'ZIME // SWITCHES',
          children: [
            _ToggleRow(
              title: '中文上屏联想',
              subtitle: '上屏后提示常接的中文词语',
              value: data.isEnabled,
              enabled: !data.isLoading,
              onChanged: (v) =>
                  _apply(() => widget.host.setSmartPredictionEnabled(v)),
            ),
            if (data.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: LinearProgressIndicator(minHeight: 3),
              ),
            _divider(cs),
            _ToggleRow(
              title: '英文补全建议',
              subtitle: '按已打字母补全英文等单词',
              value: data.directWordCompletion,
              onChanged: (v) => _apply(
                () => widget.host.setSmartPredictionToggle(
                  'directWordCompletion',
                  v,
                ),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '英文下一词',
              subtitle: '按空格后提示下一个英文单词',
              value: data.englishNextWord,
              onChanged: (v) => _apply(
                () => widget.host.setSmartPredictionToggle(
                  'englishNextWord',
                  v,
                ),
              ),
            ),
          ],
        ),
        if (data.isEnabled) ...[
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '联想行为',
            code: 'ZIME // BEHAVIOR',
            children: [
              _ToggleRow(
                title: '空格上屏联想候选',
                subtitle: '有联想词时，按空格上屏第一个',
                value: data.spaceCommitAssociation,
                onChanged: (v) => _apply(
                  () => widget.host.setSmartPredictionToggle(
                    'spaceCommitAssociation',
                    v,
                  ),
                ),
              ),
              _divider(cs),
              Text(
                '联想方式',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ChoiceTile(
                      label: '连续联想',
                      selected: !data.singleAssociationMode,
                      onTap: () => _apply(
                        () => widget.host.setAssociationSingleMode(false),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChoiceTile(
                      label: '单次联想',
                      selected: data.singleAssociationMode,
                      onTap: () => _apply(
                        () => widget.host.setAssociationSingleMode(true),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                data.singleAssociationMode
                    ? '选一个联想词就停，下次打字再出'
                    : '选了联想词后接着出下一批，接不上时自动停',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '退格直接删字、删字后给同音字在「按键与手势 › 删除键」。',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '无痕',
          code: 'ZIME // PRIVATE',
          children: [
            _ToggleRow(
              title: '无痕模式',
              subtitle: '不学习打过的词，不记录剪贴板',
              value: data.incognito,
              onChanged: (v) => _apply(
                () => widget.host.setSmartPredictionToggle('incognito', v),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '删掉刚打的词不学习',
              subtitle: '刚上屏就删掉的词不记进词库',
              value: data.unlearnRejectedCommit,
              lockMessage: data.incognito ? '无痕模式开着时不需要' : null,
              onChanged: (v) => _apply(
                () => widget.host.setSmartPredictionToggle(
                  'unlearnRejectedCommit',
                  v,
                ),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '锁定词序',
              subtitle: '候选顺序固定，不随使用改变，也不记新词',
              value: data.lockWordOrder,
              lockMessage: data.incognito ? '无痕模式开着时不需要' : null,
              onChanged: (v) => _apply(
                () => widget.host.setSmartPredictionToggle('lockWordOrder', v),
              ),
            ),
            _divider(cs),
            _LearnedMarkChoice(
              current: data.learnedMarkStyle,
              onChoose: (style) => _apply(
                () => widget.host.setLearnedMarkStyle(style),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '用户学习数据',
          code: 'ZIME // LEARNING',
          children: [
            Text(
              '本机学习：${data.cacheSize} 种组合 · 累计 ${data.observations} 次',
              style: TextStyle(fontSize: 13.5, color: cs.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              '词组搭配：${data.phrasePairs} 种',
              style: TextStyle(fontSize: 13.5, color: cs.onSurface),
            ),
            if (data.profileSize > 0) ...[
              const SizedBox(height: 4),
              Text(
                '个人语料方案：${data.profileSize} 条联想',
                style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              '打字时自动学习，可导入导出。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: data.isSaving
                    ? null
                    : () => _apply(widget.host.exportLearningData),
                child: const Text('导出文件'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: data.isSaving ? null : _import,
                child: const Text('导入学习文件'),
              ),
            ),
            if (data.learningStatus.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                data.learningStatus,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _divider(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Divider(
        height: 1,
        thickness: 0.6,
        color: cs.outlineVariant.withValues(alpha: 0.45),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.lockMessage,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? lockMessage;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = lockMessage != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (lockMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      lockMessage!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: cs.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RheinmetallSwitch(
            value: value,
            onChanged: (locked || !enabled) ? null : onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 15,
              color: cs.primary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LearnedMarkChoice extends StatelessWidget {
  const _LearnedMarkChoice({required this.current, required this.onChoose});

  final String current;
  final ValueChanged<String> onChoose;

  static const _styles = [
    ('PEN', '笔'),
    ('DOT', '点'),
    ('OFF', '关'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '学习标记',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < _styles.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _LearnedMarkTile(
                    styleName: _styles[i].$1,
                    label: _styles[i].$2,
                    selected: current == _styles[i].$1,
                    onTap: () => onChoose(_styles[i].$1),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '学过的词在候选右上角做个记号，只是显示，照常学习。',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _LearnedMarkTile extends StatelessWidget {
  const _LearnedMarkTile({
    required this.styleName,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String styleName;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 14,
                  color: cs.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '加群',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                if (styleName == 'PEN')
                  Positioned(
                    right: -4,
                    top: -6,
                    child: Icon(Icons.edit, size: 12, color: cs.primary),
                  ),
                if (styleName == 'DOT')
                  Positioned(
                    right: 1,
                    top: 0,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
