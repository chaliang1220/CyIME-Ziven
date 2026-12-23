import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/clipboard_groups.dart';

const _groupNameMaxLength = 10;

String _cleanGroupName(String name) =>
    name.replaceAll(RegExp(r'[\x00-\x1F\x7F-\x9F]'), '').trim();

class ClipboardGroupsPage extends StatefulWidget {
  const ClipboardGroupsPage({
    super.key,
    required this.host,
    required this.onBack,
  });

  final SettingsHost host;
  final VoidCallback onBack;

  @override
  State<ClipboardGroupsPage> createState() => _ClipboardGroupsPageState();
}

class _ClipboardGroupsPageState extends State<ClipboardGroupsPage> {
  ClipboardGroupsData? _data;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;
  bool _entryLoaded = false;
  String? _pendingRecord;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final dataFuture = widget.host.getClipboardGroups();
      final entryFuture = _entryLoaded
          ? Future<String?>.value(null)
          : widget.host.takeClipboardGroupEntry().catchError((_) => null);
      final data = await dataFuture;
      final entry = await entryFuture;
      if (!mounted) return;
      setState(() {
        _data = data;
        if (!_entryLoaded && entry != null && entry.isNotEmpty) {
          _pendingRecord = entry;
        }
        _entryLoaded = true;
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

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _setCategoryHidden(String filter, bool hidden) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await widget.host.setClipboardGroupCategoryHidden(
        filter,
        hidden,
      );
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      _showMessage('保存失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    final current = _data;
    if (current == null || _busy) return;
    final target = newIndex;
    if (target == oldIndex) return;
    final tabs = [...current.tabs];
    final moved = tabs.removeAt(oldIndex);
    tabs.insert(target, moved);
    setState(() {
      _busy = true;
      _data = current.copyWithTabs(tabs);
    });
    try {
      final data = await widget.host.setClipboardGroupOrder(
        tabs.map((tab) => tab.key).toList(),
      );
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      if (!mounted) return;
      setState(() => _data = current);
      _showMessage('保存失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _nameProblem(
    String raw, {
    required String initialName,
    required String? editingId,
  }) {
    final initialDifferent = raw.trim() != initialName;
    if (raw.trim().isEmpty || !initialDifferent) return null;
    final data = _data;
    if (data == null) return null;
    final clean = _cleanGroupName(raw);
    if (clean.isEmpty) return '请输入分组名称';
    if (clean.runes.length > _groupNameMaxLength) {
      return '分组名称最多 $_groupNameMaxLength 个字';
    }
    if (data.builtInNames.contains(clean)) return '「$clean」是自带分类';
    final duplicate = data.tabs.any(
      (tab) => tab.isGroup && tab.groupId != editingId && tab.label == clean,
    );
    if (duplicate) return '已经有「$clean」分组';
    return null;
  }

  Future<String?> _submitGroupName(String? editingId, String raw) async {
    try {
      final result = editingId == null
          ? await widget.host.addClipboardGroup(raw, _pendingRecord)
          : await widget.host.renameClipboardGroup(editingId, raw);
      if (result.error != null) return result.error;
      if (!mounted) return null;
      setState(() {
        _data = result.data;
        if (editingId == null) _pendingRecord = null;
      });
      return null;
    } catch (_) {
      return '保存失败，请重试';
    }
  }

  Future<void> _showNameDialog(ClipboardGroupTabData? group) async {
    if (_busy) return;
    final editingId = group?.groupId;
    final initialName = group?.label ?? '';
    await showDialog<void>(
      context: context,
      builder: (_) => _GroupNameDialog(
        initialName: initialName,
        editingId: editingId,
        problemOf: (raw) =>
            _nameProblem(raw, initialName: initialName, editingId: editingId),
        onSubmit: (raw) => _submitGroupName(editingId, raw),
      ),
    );
  }

  Future<void> _confirmDelete(ClipboardGroupTabData group) async {
    if (_busy || group.groupId == null) return;
    final count = group.count;
    final removed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text('删除分组「${group.label}」？'),
          content: Text(
            count == 0 ? '分组里没有记录。' : '里面的 $count 条记录不会删除，仍在「全部」里。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              key: const ValueKey('clipboard-group-delete-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('删除', style: TextStyle(color: cs.error)),
            ),
          ],
        );
      },
    );
    if (removed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final data = await widget.host.deleteClipboardGroup(group.groupId!);
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      _showMessage('保存失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _iconTile(IconData icon) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 21, color: cs.primary),
    );
  }

  IconData _categoryIcon(String? filter) => switch (filter) {
    'LINK' => Icons.link,
    'ADDRESS' => Icons.place_outlined,
    'PHONE' => Icons.phone_outlined,
    'EMAIL' => Icons.email_outlined,
    'IMAGE' => Icons.image_outlined,
    _ => Icons.text_fields,
  };

  Widget _buildTabRow(ClipboardGroupTabData tab, int index) {
    final Widget row;
    if (tab.isGroup) {
      final cs = Theme.of(context).colorScheme;
      row = RheinmetallSettingRow(
        key: ValueKey('clipboard-group-row:${tab.groupId}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        secondary: _iconTile(Icons.folder_outlined),
        title: Text(tab.label),
        subtitle: Text(tab.detail),
        onTap: _busy ? null : () => _showNameDialog(tab),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '改名',
              onPressed: _busy ? null : () => _showNameDialog(tab),
              icon: Icon(
                Icons.edit_outlined,
                size: 19,
                color: cs.onSurfaceVariant,
              ),
            ),
            IconButton(
              tooltip: '删除',
              onPressed: _busy ? null : () => _confirmDelete(tab),
              icon: Icon(
                Icons.delete_outline,
                size: 20,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    } else {
      row = RheinmetallSwitchTile(
        key: ValueKey('clipboard-category:${tab.filter}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        secondary: _iconTile(_categoryIcon(tab.filter)),
        title: Text(tab.label),
        subtitle: Text(tab.detail),
        semanticLabel: tab.label,
        value: !tab.hidden,
        onChanged: _busy || tab.filter == null
            ? null
            : (value) => _setCategoryHidden(tab.filter!, !value),
      );
    }
    return ReorderableDelayedDragStartListener(index: index, child: row);
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '剪贴板分组',
      code: 'ZIME // CLIPBOARD GROUPS',
      onBack: widget.onBack,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null) {
      return RheinmetallLoadError(message: '加载剪贴板分组失败', onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '分组',
          code: 'MODULE // GROUPS',
          children: [
            SizedBox(
              width: double.infinity,
              child: ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                padding: EdgeInsets.zero,
                itemCount: data.tabs.length,
                onReorderItem: (oldIndex, newIndex) {
                  unawaited(_reorder(oldIndex, newIndex));
                },
                itemBuilder: (context, index) {
                  final tab = data.tabs[index];
                  return Column(
                    key: ValueKey('clipboard-order:${tab.key}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTabRow(tab, index),
                      if (index < data.tabs.length - 1)
                        const RheinmetallRuleDivider(),
                    ],
                  );
                },
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSettingRow(
              key: const ValueKey('clipboard-group-add'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 6,
              ),
              secondary: Icon(
                Icons.create_new_folder_outlined,
                size: 22,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: const Text('新建分组'),
              subtitle: const Text('比如常用语、工作、家人'),
              trailing: Icon(
                Icons.chevron_right,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: _busy ? null : () => _showNameDialog(null),
            ),
            const SizedBox(height: 12),
            const RheinmetallInfoNote(text: '长按拖动调整顺序。关掉的分类不显示，记录仍在「全部」里。'),
          ],
        ),
      ],
    );
  }
}

class _GroupNameDialog extends StatefulWidget {
  const _GroupNameDialog({
    required this.initialName,
    required this.editingId,
    required this.problemOf,
    required this.onSubmit,
  });

  final String initialName;
  final String? editingId;
  final String? Function(String raw) problemOf;
  final Future<String?> Function(String raw) onSubmit;

  @override
  State<_GroupNameDialog> createState() => _GroupNameDialogState();
}

class _GroupNameDialogState extends State<_GroupNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  bool _saving = false;
  String? _serverError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _serverError = null;
    });
    final error = await widget.onSubmit(_controller.text);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _serverError = error;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final problem = widget.problemOf(_controller.text);
    final message = _serverError ?? problem;
    final canSave =
        !_saving && _controller.text.trim().isNotEmpty && problem == null;
    return AlertDialog(
      title: Text(widget.editingId == null ? '新建分组' : '改名'),
      content: TextField(
        key: const ValueKey('clipboard-group-name'),
        controller: _controller,
        autofocus: true,
        onChanged: (_) => setState(() => _serverError = null),
        onSubmitted: (_) {
          if (canSave) _submit();
        },
        decoration: InputDecoration(labelText: '分组名称', errorText: message),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          key: const ValueKey('clipboard-group-name-save'),
          onPressed: canSave ? _submit : null,
          child: const Text('确定'),
        ),
      ],
    );
  }
}
