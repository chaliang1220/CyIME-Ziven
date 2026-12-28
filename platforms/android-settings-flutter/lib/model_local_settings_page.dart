import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/model_local_settings.dart';

class ModelLocalSettingsPage extends StatefulWidget {
  const ModelLocalSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<ModelLocalSettingsPage> createState() => _ModelLocalSettingsPageState();
}

class _ModelLocalSettingsPageState extends State<ModelLocalSettingsPage>
    with WidgetsBindingObserver {
  ModelLocalSettingsData? _data;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;
  bool _refreshing = false;
  bool _importing = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _data != null && !_loading) {
      _refreshSilently();
    }
  }

  bool _needsPolling(ModelLocalSettingsData data) => data.refreshing;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getModelLocalSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      if (data.toast != null && data.toast!.isNotEmpty) {
        _showMessage(data.toast!);
      }
      _schedulePoll();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  void _applyData(ModelLocalSettingsData data) {
    if (!mounted) return;
    setState(() => _data = data);
    if (data.toast != null && data.toast!.isNotEmpty) {
      _showMessage(data.toast!);
    }
    _schedulePoll();
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    _pollTimer = null;
    final data = _data;
    if (!mounted || data == null || !_needsPolling(data)) return;
    _pollTimer = Timer(const Duration(seconds: 1), _pollOnce);
  }

  Future<void> _pollOnce() async {
    _pollTimer = null;
    if (!mounted) return;
    await _refreshSilently();
  }

  Future<void> _refreshSilently() async {
    if (_refreshing || _busy) return;
    _refreshing = true;
    try {
      final data = await widget.host.getModelLocalSettings();
      if (!mounted) return;
      _applyData(data);
    } catch (_) {
      if (mounted) _schedulePoll();
    } finally {
      _refreshing = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _refresh() async {
    if (_busy || _refreshing) return;
    setState(() => _refreshing = true);
    try {
      final data = await widget.host.refreshModelLocalSettings();
      if (!mounted) return;
      setState(() => _refreshing = false);
      _applyData(data);
    } catch (error) {
      if (!mounted) return;
      setState(() => _refreshing = false);
      _showFailure(error, '刷新失败，请重试');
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

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _showFailure(Object error, String fallback) {
    _showMessage(_errorText(error, fallback));
  }

  Future<void> _run(
    Future<ModelLocalSettingsData> Function() action, {
    String fallback = '操作失败，请稍后重试',
  }) async {
    if (_busy || _refreshing) return;
    setState(() => _busy = true);
    try {
      final data = await action();
      if (!mounted) return;
      setState(() => _busy = false);
      _applyData(data);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showFailure(error, fallback);
    }
  }

  Future<void> _import({required bool folder}) async {
    if (_busy || _refreshing) return;
    setState(() {
      _busy = true;
      _importing = true;
    });
    try {
      final data = folder
          ? await widget.host.importModelFolder()
          : await widget.host.importModelFiles();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _importing = false;
      });
      _applyData(data);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _importing = false;
      });
      _showFailure(error, '导入失败，请重试');
    }
  }

  Future<void> _confirmDeleteModel(ModelLocalModelData model) async {
    final note = model.deleteNote;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('删除模型'),
          content: Text(
            '删除「${model.name}」？删除后不能恢复。'
            '${note != null ? '\n$note' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              key: const ValueKey('model-delete-confirm'),
              style: TextButton.styleFrom(foregroundColor: cs.error),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await _run(() => widget.host.deleteLocalModel(model.id), fallback: '删除失败');
  }

  Future<void> _confirmDeleteUnknown(ModelLocalUnknownData item) async {
    final files = item.files.isNotEmpty ? item.files.join('、') : item.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('删除文件'),
          content: Text('删除 $files？它不是 ZIME 认得的版本，删除后不能恢复。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              key: const ValueKey('model-unknown-delete-confirm'),
              style: TextButton.styleFrom(foregroundColor: cs.error),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => widget.host.deleteModelUnknownFiles(item.modelId),
      fallback: '删除失败',
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final refreshing = _refreshing || (data?.refreshing ?? false);
    return RheinmetallPageScaffold(
      title: '模型管理',
      code: 'ZIME // MODEL MANAGEMENT',
      onBack: () => Navigator.of(context).pop(),
      trailing: IconButton(
        key: const ValueKey('model-refresh'),
        tooltip: '刷新',
        onPressed: (_busy || refreshing) ? null : _refresh,
        icon: const Icon(Icons.refresh),
      ),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null) {
      return RheinmetallLoadError(message: '加载模型管理失败', onRetry: _load);
    }
    final busy = _busy || _refreshing || _importing;
    final missing = data.models.where((m) => !m.installed).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _modelsCard(context, data, busy),
        if (missing.isNotEmpty) ...[
          const SizedBox(height: 14),
          RheinmetallCard(
            title: '其他模型与资源',
            children: [
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('未安装或待检查 (${missing.length})'),
                subtitle: const Text('展开查看用途，不会自动下载'),
                children: [
                  for (final model in missing)
                    _ModelRow(model: model, busy: true, onDelete: () {}),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        _autoUpdateCard(context, data, busy),
        const SizedBox(height: 14),
        _downloadRegionCard(context, data, busy),
        const SizedBox(height: 14),
        _importCard(context, busy),
      ],
    );
  }

  Widget _modelsCard(
    BuildContext context,
    ModelLocalSettingsData data,
    bool busy,
  ) {
    final installed = data.models.where((m) => m.installed).toList();
    final children = <Widget>[
      const _ModelNote('本地方案表示设置选择。最近使用以模型返回非空结果为准，从本版开始记录，精确到分钟。未记录不代表从未使用。'),
      const RheinmetallRuleDivider(),
    ];
    for (var i = 0; i < installed.length; i++) {
      if (i > 0) children.add(const RheinmetallRuleDivider());
      children.add(
        _ModelRow(
          model: installed[i],
          busy: busy,
          onDelete: () => _confirmDeleteModel(installed[i]),
        ),
      );
    }
    for (var i = 0; i < data.unknownItems.length; i++) {
      if (installed.isNotEmpty || i > 0) {
        children.add(const RheinmetallRuleDivider());
      }
      children.add(
        _UnknownModelRow(
          item: data.unknownItems[i],
          busy: busy,
          onDelete: () => _confirmDeleteUnknown(data.unknownItems[i]),
        ),
      );
    }
    if (installed.isEmpty && data.unknownItems.isEmpty && data.refreshing) {
      children.add(const _ModelNote('正在检查已下载的模型…'));
      children.add(const RheinmetallRuleDivider());
    } else if (installed.isNotEmpty || data.unknownItems.isNotEmpty) {
      children.add(const RheinmetallRuleDivider());
    }
    children.add(const _ModelNote('模型在手机上运行，会耗电、发热。'));
    return RheinmetallCard(
      title: '已安装模型(${installed.length})',
      code: 'MODULE // INSTALLED MODELS',
      children: children,
    );
  }

  Widget _autoUpdateCard(
    BuildContext context,
    ModelLocalSettingsData data,
    bool busy,
  ) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: '自动更新',
      code: 'MODULE // AUTO UPDATE',
      children: [
        RheinmetallSwitchTile(
          key: const ValueKey('model-auto-update'),
          secondary: Icon(Icons.update, size: 19, color: cs.onSurfaceVariant),
          title: const Text('自动更新模型'),
          subtitle: const Text('有新版本时连着 Wi-Fi 自动更新'),
          semanticLabel: '自动更新模型',
          value: data.autoUpdate,
          onChanged: busy
              ? null
              : (value) => _run(
                  () => widget.host.setModelAutoUpdate(value),
                  fallback: '保存失败，请重试',
                ),
        ),
      ],
    );
  }

  Widget _downloadRegionCard(
    BuildContext context,
    ModelLocalSettingsData data,
    bool busy,
  ) {
    final children = <Widget>[];
    for (var i = 0; i < data.downloadRegions.length; i++) {
      if (i > 0) children.add(const RheinmetallRuleDivider());
      final option = data.downloadRegions[i];
      children.add(
        _RegionRow(
          option: option,
          busy: busy,
          onTap: () => _run(
            () => widget.host.setModelDownloadRegion(option.name),
            fallback: '保存失败，请重试',
          ),
        ),
      );
    }
    children.add(const RheinmetallRuleDivider());
    children.add(const _ModelNote('下载失败会自动换线路。'));
    return RheinmetallCard(
      title: '下载线路',
      code: 'MODULE // DOWNLOAD REGION',
      children: children,
    );
  }

  Widget _importCard(BuildContext context, bool busy) {
    final cs = Theme.of(context).colorScheme;
    final importing = _importing;
    return RheinmetallCard(
      title: '从本机导入',
      code: 'MODULE // IMPORT',
      children: [
        Text(
          '选模型文件、压缩包或文件夹，自动识别是哪个模型。',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              key: const ValueKey('model-import-files'),
              onPressed: busy ? null : () => _import(folder: false),
              child: const Text('选择文件'),
            ),
            OutlinedButton(
              key: const ValueKey('model-import-folder'),
              onPressed: busy ? null : () => _import(folder: true),
              child: const Text('选择文件夹'),
            ),
            if (importing)
              Text(
                '正在导入…',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: cs.onSurfaceVariant),
              ),
          ],
        ),
      ],
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.model,
    required this.busy,
    required this.onDelete,
  });

  final ModelLocalModelData model;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      key: ValueKey('model-local:${model.id}'),
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      title: Row(
        children: [
          Flexible(
            child: Text(
              model.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (model.categoryLabel.isNotEmpty) ...[
            const SizedBox(width: 8),
            _ModelTag(model.categoryLabel),
          ],
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.purpose.isNotEmpty) Text(model.purpose),
          if (model.detail.isNotEmpty) Text(model.detail),
          if (model.role.isNotEmpty)
            Text(model.role, style: TextStyle(color: cs.primary)),
          if (model.lastResult > 0)
            Text(
              '最近使用 · ${DateTime.fromMillisecondsSinceEpoch(model.lastResult).toString().substring(0, 16)}',
            )
          else if (model.installed && model.purpose.isNotEmpty)
            Text(model.tracked ? '尚无使用记录' : '暂无调用统计'),
        ],
      ),
      trailing: model.canDelete
          ? IconButton(
              key: ValueKey('model-delete:${model.id}'),
              tooltip: '删除${model.name}',
              onPressed: busy ? null : onDelete,
              icon: Icon(Icons.delete, color: cs.error),
            )
          : const SizedBox(width: 48),
    );
  }
}

class _UnknownModelRow extends StatelessWidget {
  const _UnknownModelRow({
    required this.item,
    required this.busy,
    required this.onDelete,
  });

  final ModelLocalUnknownData item;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      key: ValueKey('model-unknown-file:${item.modelId}'),
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      title: Row(
        children: [
          Flexible(
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (item.tag.isNotEmpty) ...[
            const SizedBox(width: 8),
            _ModelTag(item.tag),
          ],
        ],
      ),
      subtitle: item.detail.isEmpty ? null : Text(item.detail),
      trailing: IconButton(
        key: ValueKey('model-unknown-delete:${item.modelId}'),
        tooltip: '删除${item.name}',
        onPressed: busy ? null : onDelete,
        icon: Icon(Icons.delete, color: cs.error),
      ),
    );
  }
}

class _RegionRow extends StatelessWidget {
  const _RegionRow({
    required this.option,
    required this.busy,
    required this.onTap,
  });

  final ModelDownloadRegionOptionData option;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selected = option.selected;
    return InkWell(
      key: ValueKey('model-source:${option.name}'),
      onTap: busy ? null : onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (option.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        option.description,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _ModelTag extends StatelessWidget {
  const _ModelTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: cs.primary,
        ),
      ),
    );
  }
}

class _ModelNote extends StatelessWidget {
  const _ModelNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
      ),
    );
  }
}
