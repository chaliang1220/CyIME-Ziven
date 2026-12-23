import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/double_pinyin_settings.dart';

class DoublePinyinSettingsPage extends StatefulWidget {
  const DoublePinyinSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<DoublePinyinSettingsPage> createState() =>
      _DoublePinyinSettingsPageState();
}

class _DoublePinyinSettingsPageState extends State<DoublePinyinSettingsPage> {
  DoublePinyinSettingsData? _data;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;
  DoublePinyinSchemeData? _draft;
  DoublePinyinSchemeData? _original;
  String? _picked;
  String _message = '';
  TextEditingController? _nameController;
  final Map<String, TextEditingController> _zeroControllers = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposeEditorControllers();
    super.dispose();
  }

  void _disposeEditorControllers() {
    _nameController?.dispose();
    _nameController = null;
    for (final controller in _zeroControllers.values) {
      controller.dispose();
    }
    _zeroControllers.clear();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getDoublePinyinSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  String _errorText(Object error, String fallback) {
    if (error is PlatformException &&
        error.message != null &&
        error.message!.isNotEmpty) {
      return error.message!;
    }
    return fallback;
  }

  void _openEditor(
    DoublePinyinSchemeData scheme,
    DoublePinyinSettingsData data,
  ) {
    _disposeEditorControllers();
    _nameController = TextEditingController(text: scheme.name);
    for (final syllable in data.zeroSyllables) {
      _zeroControllers[syllable] = TextEditingController(
        text: scheme.zero[syllable] ?? '',
      );
    }
    setState(() {
      _draft = scheme;
      _original = scheme;
      _picked = null;
      _message = '';
    });
  }

  void _closeEditor({String? message}) {
    _disposeEditorControllers();
    setState(() {
      _draft = null;
      _original = null;
      _picked = null;
      if (message != null) _message = message;
    });
  }

  bool _sameScheme(DoublePinyinSchemeData a, DoublePinyinSchemeData b) {
    bool sameMap(Map<String, String> left, Map<String, String> right) {
      if (left.length != right.length) return false;
      for (final entry in left.entries) {
        if (right[entry.key] != entry.value) return false;
      }
      return true;
    }

    return a.id == b.id &&
        a.name == b.name &&
        sameMap(a.initials, b.initials) &&
        sameMap(a.finals, b.finals) &&
        sameMap(a.zero, b.zero) &&
        sameMap(a.plainInitials, b.plainInitials);
  }

  Future<void> _requestBack() async {
    if (_busy) return;
    final draft = _draft;
    if (draft == null) {
      Navigator.of(context).pop();
      return;
    }
    final original = _original;
    if (original != null && !_sameScheme(draft, original)) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('放弃未保存的修改？'),
          actions: [
            TextButton(
              key: const ValueKey('double-pinyin-discard-continue'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('继续编辑'),
            ),
            TextButton(
              key: const ValueKey('double-pinyin-discard'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('放弃'),
            ),
          ],
        ),
      );
      if (discard == true && mounted) _closeEditor();
      return;
    }
    _closeEditor();
  }

  Future<void> _setFlag(String name, bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await widget.host.setDoublePinyinFlag(name, value);
      if (!mounted) return;
      setState(() {
        _data = data;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = _errorText(error, '保存失败，请重试');
      });
    }
  }

  Future<void> _toggleEnabled(String id, bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await widget.host.setDoublePinyinEnabled(id, enabled);
      if (!mounted) return;
      setState(() {
        _data = data;
        _busy = false;
        _message = enabled ? '已打开，正在应用' : '已从方案栏隐藏';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '设置失败：${_errorText(error, '请重试')}';
      });
    }
  }

  Future<void> _copyScheme(String sourceId) async {
    if (_busy) return;
    final data = _data;
    if (data == null) return;
    setState(() => _busy = true);
    try {
      final scheme = await widget.host.copyDoublePinyinScheme(sourceId);
      if (!mounted) return;
      setState(() => _busy = false);
      _openEditor(scheme, data);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '复制失败：${_errorText(error, '请重试')}';
      });
    }
  }

  Future<void> _saveDraft() async {
    final draft = _draft;
    final data = _data;
    if (_busy || draft == null || data == null) return;
    final saving = draft.copyWith(name: draft.name.trim());
    final problems = data.problemsFor(saving);
    if (problems.isNotEmpty) return;
    setState(() {
      _busy = true;
      _message = '正在保存…';
    });
    try {
      final updated = await widget.host.saveDoublePinyinScheme(saving);
      if (!mounted) return;
      setState(() {
        _data = updated;
        _busy = false;
      });
      _closeEditor(message: '已保存，正在应用');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '保存失败：${_errorText(error, '请重试')}';
      });
    }
  }

  Future<void> _requestDelete(String id) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除此双拼方案？'),
        content: const Text('只删除键位，不删词库。正在用的话会换回小鹤双拼。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const ValueKey('double-pinyin-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final data = await widget.host.deleteDoublePinyinScheme(id);
      if (!mounted) return;
      setState(() {
        _data = data;
        _busy = false;
        _message = '已删除';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '删除失败：${_errorText(error, '请重试')}';
      });
    }
  }

  void _chooseItem(String item) {
    if (_busy) return;
    setState(() => _picked = _picked == item ? null : item);
  }

  void _assignKey(String key) {
    final picked = _picked;
    final draft = _draft;
    final data = _data;
    if (_busy || picked == null || draft == null || data == null) return;
    if (data.specials.contains(picked)) {
      setState(() {
        _draft = draft.copyWith(initials: {...draft.initials, picked: key});
      });
    } else {
      setState(() {
        _draft = draft.copyWith(finals: {...draft.finals, picked: key});
      });
    }
  }

  void _updateName(String value) {
    final draft = _draft;
    if (draft == null) return;
    final limited = value.length > 32 ? value.substring(0, 32) : value;
    final controller = _nameController;
    if (controller != null && controller.text != limited) {
      controller.value = TextEditingValue(
        text: limited,
        selection: TextSelection.collapsed(offset: limited.length),
      );
    }
    setState(() => _draft = draft.copyWith(name: limited));
  }

  void _updateZero(String syllable, String value) {
    final draft = _draft;
    if (draft == null) return;
    final letters = value.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    final limited = letters.length > 2 ? letters.substring(0, 2) : letters;
    final controller = _zeroControllers[syllable];
    if (controller != null && controller.text != limited) {
      controller.value = TextEditingValue(
        text: limited,
        selection: TextSelection.collapsed(offset: limited.length),
      );
    }
    setState(() {
      _draft = draft.copyWith(zero: {...draft.zero, syllable: limited});
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestBack();
      },
      child: RheinmetallPageScaffold(
        title: draft == null ? '双拼方案' : '编辑双拼方案',
        code: draft == null
            ? 'ZIME // DOUBLE PINYIN'
            : 'ZIME // DOUBLE PINYIN EDITOR',
        onBack: _requestBack,
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null) {
      return RheinmetallLoadError(message: '加载双拼方案失败', onRetry: _load);
    }
    final draft = _draft;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (draft == null)
          _buildListView(context, data)
        else
          _buildEditor(context, data, draft),
      ],
    );
  }

  Widget _buildListView(BuildContext context, DoublePinyinSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NoteText('在「语言与方案」里切换双拼。内置方案可以复制后改键位。'),
        const SizedBox(height: 6),
        _NoteText('键盘上的双拼键位提示在「主题与外观 › 角标与气泡」'),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '通用',
          code: 'MODULE // GENERAL',
          children: [
            RheinmetallSwitchTile(
              key: const ValueKey('double-pinyin-abbreviation'),
              secondary: Icon(Icons.content_cut, size: 19, color: cs.primary),
              title: const Text('双拼简拼'),
              subtitle: const Text('只打声母也出词，如 wxzf 出“微信支付”'),
              semanticLabel: '双拼简拼',
              value: data.abbreviation,
              onChanged: _busy
                  ? null
                  : (value) => _setFlag('abbreviation', value),
            ),
            _AbbreviationLegend(on: data.abbreviation),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              key: const ValueKey('double-pinyin-show-full-pinyin'),
              secondary: Icon(Icons.keyboard, size: 19, color: cs.primary),
              title: const Text('双拼编码显示全拼'),
              subtitle: const Text('编码显示成全拼，如 shuang pin'),
              semanticLabel: '双拼编码显示全拼',
              value: data.showFullPinyin,
              onChanged: _busy
                  ? null
                  : (value) => _setFlag('showFullPinyin', value),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _NoteText('辅助码（形码、笔画、声调）在「语言与方案 › 辅助码」'),
        const SizedBox(height: 10),
        FilledButton(
          key: const ValueKey('double-pinyin-new'),
          onPressed: _busy ? null : () => _copyScheme('double_pinyin_flypy'),
          child: const Text('新建双拼方案'),
        ),
        const SizedBox(height: 16),
        for (final scheme in data.schemes) ...[
          _SchemeCard(
            scheme: scheme,
            data: data,
            busy: _busy,
            onToggleEnabled: (enabled) => _toggleEnabled(scheme.id, enabled),
            onToggleT9: (enabled) => _toggleEnabled(scheme.t9Id, enabled),
            onToggleSemicolon: (enabled) =>
                _setFlag('semicolonOnShift', enabled),
            onEdit: () => _openEditor(scheme, data),
            onCopy: () => _copyScheme(scheme.id),
            onDelete: () => _requestDelete(scheme.id),
          ),
          const SizedBox(height: 16),
        ],
        if (_message.isNotEmpty) _MessageText(_message),
      ],
    );
  }

  Widget _buildEditor(
    BuildContext context,
    DoublePinyinSettingsData data,
    DoublePinyinSchemeData draft,
  ) {
    final cs = Theme.of(context).colorScheme;
    final checked = draft.copyWith(name: draft.name.trim());
    final problems = data.problemsFor(checked);
    final collisions = data.collisionsFor(checked);
    final labels = data.keyLabelsFor(draft);
    final highlight = _picked == null
        ? null
        : (draft.initials[_picked] ?? draft.finals[_picked]);
    final items = [...data.specials, ...data.finalList];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RheinmetallCard(
          title: '方案名称',
          code: 'MODULE // SCHEME NAME',
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: TextField(
                key: const ValueKey('double-pinyin-name'),
                controller: _nameController,
                enabled: !_busy,
                maxLength: 32,
                decoration: const InputDecoration(
                  labelText: '方案名称',
                  counterText: '',
                ),
                onChanged: _updateName,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '键位',
          code: 'MODULE // KEY MAP',
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('选择声母或韵母，再点击要分配的按键。'),
                  const SizedBox(height: 12),
                  _DoublePinyinKeyMap(
                    scheme: draft,
                    data: data,
                    labels: labels,
                    highlight: highlight,
                    onKey: _busy ? null : _assignKey,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final item in items)
                        FilterChip(
                          key: ValueKey('double-pinyin-item:$item'),
                          label: Text(
                            '${doublePinyinFinalLabel(item)} · ${(draft.initials[item] ?? draft.finals[item])?.toUpperCase() ?? '?'}',
                          ),
                          selected: _picked == item,
                          onSelected: _busy ? null : (_) => _chooseItem(item),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '其他声母就在本字母键上。',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '零声母音节',
          code: 'MODULE // ZERO-INITIAL SYLLABLES',
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '没有声母的音节，每个打两个字母。',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final syllable in data.zeroSyllables)
                        SizedBox(
                          width: 96,
                          child: TextField(
                            key: ValueKey('double-pinyin-zero:$syllable'),
                            controller: _zeroControllers[syllable],
                            enabled: !_busy,
                            maxLines: 1,
                            maxLength: 2,
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp('[a-zA-Z]'),
                              ),
                            ],
                            decoration: InputDecoration(
                              labelText: syllable,
                              counterText: '',
                            ),
                            onChanged: (value) => _updateZero(syllable, value),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (problems.isNotEmpty || collisions.isNotEmpty) ...[
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '检查',
            code: 'MODULE // VALIDATION',
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final problem in problems)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          problem,
                          style: TextStyle(fontSize: 13, color: cs.error),
                        ),
                      ),
                    if (collisions.isNotEmpty)
                      Text(
                        '同码音节：${collisions.entries.map((entry) => '${entry.key.toUpperCase()} = ${entry.value.join(' / ')}').join('；')}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('double-pinyin-save'),
          onPressed: _busy || problems.isNotEmpty ? null : _saveDraft,
          child: Text(_busy ? '保存中…' : '保存方案'),
        ),
        if (_message.isNotEmpty) ...[
          const SizedBox(height: 10),
          _MessageText(_message),
        ],
      ],
    );
  }
}

class _SchemeCard extends StatelessWidget {
  const _SchemeCard({
    required this.scheme,
    required this.data,
    required this.busy,
    required this.onToggleEnabled,
    required this.onToggleT9,
    required this.onToggleSemicolon,
    required this.onEdit,
    required this.onCopy,
    required this.onDelete,
  });

  final DoublePinyinSchemeData scheme;
  final DoublePinyinSettingsData data;
  final bool busy;
  final ValueChanged<bool> onToggleEnabled;
  final ValueChanged<bool> onToggleT9;
  final ValueChanged<bool> onToggleSemicolon;
  final VoidCallback onEdit;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final usesSemicolon = scheme.finals.values.contains(';');
    final lockMessage = data.semicolonOnShift
        ? null
        : data.semicolonLockMessage;
    final labels = data.keyLabelsFor(scheme);
    final detail =
        '${scheme.custom ? '自定义' : '内置'} · “双拼”打作 ${scheme.preview}'
        '${scheme.collisionCount > 0 ? ' · ${scheme.collisionCount} 组同码' : ''}';
    return RheinmetallCard(
      key: ValueKey('double-pinyin:${scheme.id}'),
      title: scheme.name,
      code: 'MODULE // ${scheme.custom ? 'CUSTOM SCHEME' : 'BUILTIN SCHEME'}',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                detail,
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              _DoublePinyinKeyMap(scheme: scheme, data: data, labels: labels),
              const SizedBox(height: 8),
              RheinmetallSwitchTile(
                key: ValueKey('double-pinyin-enabled:${scheme.id}'),
                title: const Text('在方案栏显示'),
                subtitle: const Text('在「语言与方案」里可以选它'),
                semanticLabel: '在方案栏显示',
                value: scheme.enabled,
                onChanged: busy ? null : onToggleEnabled,
              ),
              if (scheme.ownLayout == null) ...[
                const RheinmetallRuleDivider(),
                RheinmetallSwitchTile(
                  key: ValueKey('double-pinyin-enabled:${scheme.t9Id}'),
                  title: const Text('九键版本'),
                  subtitle: Text('在九键上用${scheme.name}'),
                  semanticLabel: '九键版本',
                  value: scheme.t9Enabled,
                  onChanged: busy ? null : onToggleT9,
                ),
              ],
              if (usesSemicolon) ...[
                const RheinmetallRuleDivider(),
                RheinmetallSwitchTile(
                  key: ValueKey(
                    'double-pinyin-semicolon-on-shift:${scheme.id}',
                  ),
                  title: const Text('ing 放在 Shift 键上'),
                  subtitle: const Text('打了声母后 Shift 键变成 ing'),
                  note: lockMessage,
                  semanticLabel: 'ing 放在 Shift 键上',
                  value: data.semicolonOnShift,
                  onChanged: busy || lockMessage != null
                      ? null
                      : onToggleSemicolon,
                ),
                _SemicolonOnShiftLegend(onShift: data.semicolonOnShift),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                  child: Text(
                    '未放到 Shift 键时，26 键默认开启「键盘布局 › 26 键」中的中排显示分号键。',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              Row(
                children: [
                  if (scheme.custom)
                    TextButton(
                      key: ValueKey('double-pinyin-edit:${scheme.id}'),
                      onPressed: busy ? null : onEdit,
                      child: const Text('编辑'),
                    ),
                  if (scheme.copyAllowed)
                    TextButton(
                      key: ValueKey('double-pinyin-copy:${scheme.id}'),
                      onPressed: busy ? null : onCopy,
                      child: Text(scheme.custom ? '复制' : '复制修改'),
                    ),
                  if (scheme.custom)
                    TextButton(
                      key: ValueKey('double-pinyin-delete:${scheme.id}'),
                      onPressed: busy ? null : onDelete,
                      child: const Text('删除'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DoublePinyinKeyMap extends StatelessWidget {
  const _DoublePinyinKeyMap({
    required this.scheme,
    required this.data,
    required this.labels,
    this.highlight,
    this.onKey,
  });

  final DoublePinyinSchemeData scheme;
  final DoublePinyinSettingsData data;
  final Map<String, DoublePinyinKeyLabel> labels;
  final String? highlight;
  final ValueChanged<String>? onKey;

  @override
  Widget build(BuildContext context) {
    final rows = data.keyRowsFor(scheme);
    final ownRows = scheme.ownLayout != null && scheme.ownKeyRows.isNotEmpty;
    var columns = 10;
    if (ownRows) {
      for (final row in rows) {
        if (row.length > columns) columns = row.length;
      }
    }
    const gap = 3.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var rowIndex = 0; rowIndex < rows.length; rowIndex++)
              Padding(
                padding: EdgeInsets.only(
                  top: rowIndex == 0 ? 0 : gap,
                  left: ownRows || rows[rowIndex].length == columns
                      ? 0
                      : (slot + gap) * rowIndex * 0.5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rows[rowIndex].length; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      _KeyCap(
                        keyLetter: rows[rowIndex][i],
                        label:
                            labels[rows[rowIndex][i]] ??
                            const DoublePinyinKeyLabel(
                              special: null,
                              finals: [],
                              moved: [],
                            ),
                        width: slot,
                        height: 60,
                        chosen: highlight == rows[rowIndex][i],
                        onTap: onKey == null
                            ? null
                            : () => onKey!(rows[rowIndex][i]),
                        editingKeyId: onKey == null
                            ? null
                            : 'double-pinyin-key:${rows[rowIndex][i]}',
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({
    required this.keyLetter,
    required this.label,
    required this.width,
    required this.height,
    required this.chosen,
    this.onTap,
    this.editingKeyId,
  });

  final String keyLetter;
  final DoublePinyinKeyLabel label;
  final double width;
  final double height;
  final bool chosen;
  final VoidCallback? onTap;
  final String? editingKeyId;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final content = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: chosen ? cs.primaryContainer : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: chosen ? cs.primary : cs.outlineVariant,
          width: chosen ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                keyLetter.toUpperCase(),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (label.initial != null)
                Padding(
                  padding: const EdgeInsets.only(left: 1),
                  child: Text(
                    label.initial!,
                    maxLines: 1,
                    style: TextStyle(fontSize: 9, color: cs.primary),
                  ),
                ),
            ],
          ),
          Text(
            label.finals.map(doublePinyinFinalLabel).join('\n'),
            maxLines: 3,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9,
              height: 1.1,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label: '${keyLetter.toUpperCase()}键：${label.description}',
      button: onTap != null,
      child: InkWell(
        key: editingKeyId == null ? null : ValueKey(editingKeyId!),
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: content,
      ),
    );
  }
}

class _AbbreviationLegend extends StatelessWidget {
  const _AbbreviationLegend({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.5),
            width: 0.6,
          ),
        ),
        child: Row(
          children: [
            Text(
              'wxzf',
              style: TextStyle(
                fontSize: 10,
                color: cs.onSurfaceVariant.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(width: 10),
            if (on)
              _LegendChip(text: '微信支付')
            else
              Text(
                '只打声母不出词',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

class _SemicolonOnShiftLegend extends StatelessWidget {
  const _SemicolonOnShiftLegend({required this.onShift});

  final bool onShift;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _MiniKey(text: 'j'),
              const SizedBox(width: 4),
              const _MiniKey(text: 'k'),
              const SizedBox(width: 4),
              const _MiniKey(text: 'l'),
              if (!onShift) ...[
                const SizedBox(width: 4),
                _MiniKey(text: ';', below: 'ing', accent: cs.primary),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _MiniKey(
                text: onShift ? 'ing' : '⇧',
                accent: onShift ? cs.primary : null,
              ),
              const SizedBox(width: 4),
              const _MiniKey(text: 'z'),
              const SizedBox(width: 4),
              const _MiniKey(text: 'x'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniKey extends StatelessWidget {
  const _MiniKey({required this.text, this.below, this.accent});

  final String text;
  final String? below;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 28),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: accent != null
            ? accent!.withValues(alpha: 0.15)
            : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: accent ?? cs.outlineVariant, width: 0.6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: accent ?? cs.onSurface,
              fontWeight: accent != null ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          if (below != null)
            Text(
              below!,
              style: TextStyle(fontSize: 8, color: accent ?? cs.primary),
            ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          color: cs.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _NoteText extends StatelessWidget {
  const _NoteText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.4,
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _MessageText extends StatelessWidget {
  const _MessageText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Text(
        message,
        key: const ValueKey('double-pinyin-message'),
        style: const TextStyle(fontSize: 13),
      ),
    );
  }
}
