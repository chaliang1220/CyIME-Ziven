import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/schema_settings.dart';

class SchemaSettingsPage extends StatefulWidget {
  const SchemaSettingsPage({
    super.key,
    required this.host,
    this.startImport = false,
    this.onBack,
  });

  final SettingsHost host;
  final bool startImport;
  final VoidCallback? onBack;

  @override
  State<SchemaSettingsPage> createState() => _SchemaSettingsPageState();
}

class _SchemaSettingsPageState extends State<SchemaSettingsPage>
    with WidgetsBindingObserver {
  SchemaSettingsData? _data;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;
  bool _refreshing = false;
  Timer? _pollTimer;
  bool _startImportHandled = false;
  bool _warningDialogOpen = false;
  bool _reportDialogOpen = false;
  bool _conflictDialogOpen = false;
  String? _dismissedReport;
  String? _suppressedConflictId;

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

  bool _needsPolling(SchemaSettingsData data) =>
      data.isApplying ||
      data.isDeploying ||
      data.packagesLoading ||
      data.installingId != null;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.host.getSchemaSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      _schedulePoll();
      if (data.toast != null && data.toast!.isNotEmpty) {
        _showMessage(data.toast!);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncDialogs();
        if (widget.startImport && !_startImportHandled) {
          _startImportHandled = true;
          _requireImportWarning();
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  void _applyData(SchemaSettingsData data) {
    if (!mounted) return;
    setState(() => _data = data);
    if (data.toast != null && data.toast!.isNotEmpty) {
      _showMessage(data.toast!);
    }
    _schedulePoll();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncDialogs();
    });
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
      final data = await widget.host.getSchemaSettings();
      if (!mounted) return;
      _applyData(data);
    } catch (_) {
      if (mounted) _schedulePoll();
    } finally {
      _refreshing = false;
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
    Future<SchemaSettingsData> Function() action, {
    String fallback = '操作失败，请稍后重试',
  }) async {
    if (_busy) return;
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

  void _syncDialogs() {
    final data = _data;
    if (data == null || !mounted) return;
    if (data.conflict == null) _suppressedConflictId = null;
    if (data.importReport == null) _dismissedReport = null;
    final report = data.importReport;
    if (report != null && !_reportDialogOpen && report != _dismissedReport) {
      _openImportReportDialog(report);
    }
    final conflict = data.conflict;
    if (conflict != null &&
        !_conflictDialogOpen &&
        conflict.packageId != _suppressedConflictId) {
      _openConflictDialog(conflict);
    }
  }

  Future<void> _openImportReportDialog(String report) async {
    _reportDialogOpen = true;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('方案导入结果'),
        content: SingleChildScrollView(child: Text(report)),
        actions: [
          TextButton(
            key: const ValueKey('schema-import-report-ok'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
    _reportDialogOpen = false;
    if (report.isNotEmpty) _dismissedReport = report;
    if (mounted) await _clearImportReport();
  }

  Future<void> _clearImportReport() async {
    try {
      final data = await widget.host.clearSchemaImportReport();
      if (!mounted) return;
      _applyData(data);
    } catch (error) {
      if (mounted) _showFailure(error, '操作失败，请稍后重试');
    }
  }

  Future<void> _openConflictDialog(SchemaConflictData conflict) async {
    _conflictDialogOpen = true;
    final userConfigConflicts = conflict.files
        .where((file) => file.userConfig)
        .toList();
    final regularConflicts = conflict.files
        .where((file) => !file.userConfig)
        .toList();
    final title = userConfigConflicts.isNotEmpty && regularConflicts.isNotEmpty
        ? '更新共用文件与个人配置'
        : userConfigConflicts.isNotEmpty
        ? '覆盖已有个人配置'
        : '更新共用文件';
    final message = StringBuffer();
    if (userConfigConflicts.isNotEmpty) {
      message
        ..write('以下个人配置会被整份替换（可能影响键盘布局绑定、键帽、手势或主题）：\n')
        ..write(userConfigConflicts.map((file) => file.fileName).join('、'))
        ..write('\n原文件会先备份到应用内部历史版本，但卸载新方案不会自动恢复个人配置。');
    }
    if (regularConflicts.isNotEmpty) {
      if (message.isNotEmpty) message.write('\n\n');
      message
        ..write('以下 ${regularConflicts.length} 个同名文件会先备份再更新：\n')
        ..write(regularConflicts.map((file) => file.fileName).join('、'))
        ..write('\n卸载新方案时会恢复原文件。');
    }
    var keepUserConfig = conflict.canKeepUserConfig;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message.toString()),
                if (conflict.canKeepUserConfig) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    key: const ValueKey('schema-conflict-keep'),
                    onTap: () =>
                        setDialogState(() => keepUserConfig = !keepUserConfig),
                    child: Row(
                      children: [
                        Checkbox(
                          value: keepUserConfig,
                          onChanged: (value) => setDialogState(
                            () => keepUserConfig = value ?? false,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '保留已有个人配置，仅安装其余文件',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('schema-conflict-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: const Text('取消'),
            ),
            TextButton(
              key: const ValueKey('schema-conflict-confirm'),
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop(keepUserConfig ? 'keep' : 'replace'),
              child: Text(keepUserConfig ? '保留并安装' : '备份并更新'),
            ),
          ],
        ),
      ),
    );
    _conflictDialogOpen = false;
    if (!mounted) return;
    final keep = result == 'keep';
    try {
      final data = result == null || result == 'cancel'
          ? await widget.host.cancelSchemaConflict()
          : await widget.host.confirmSchemaConflict(keep);
      if (mounted) _applyData(data);
    } catch (error) {
      if (!mounted) return;
      _suppressedConflictId = conflict.packageId;
      _showFailure(error, '操作失败，请稍后重试');
    }
  }

  Future<void> _requireImportWarning() async {
    final data = _data;
    if (data == null || _warningDialogOpen) return;
    if (data.importWarningDismissed) {
      await _startImport();
      return;
    }
    _warningDialogOpen = true;
    var dontShow = false;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('导入方案'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('可以导入：'),
                const Text(
                  '· Rime 方案压缩包(.zip、.tar.gz)\n'
                  '· 单个方案或词库文件(.schema.yaml、.dict.yaml)',
                ),
                const SizedBox(height: 12),
                const Text('导入后自动安装启用，同名文件会先问你。'),
                const SizedBox(height: 12),
                Text(
                  '五笔等常用方案在「扩展 › 方案」里获取。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '推荐自带拼音，装上整句模型后更准。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  key: const ValueKey('schema-import-dont-show'),
                  onTap: () => setDialogState(() => dontShow = !dontShow),
                  child: Row(
                    children: [
                      Checkbox(
                        value: dontShow,
                        onChanged: (value) =>
                            setDialogState(() => dontShow = value ?? false),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '不再显示',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('schema-import-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              key: const ValueKey('schema-import-choose'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('选择文件'),
            ),
          ],
        ),
      ),
    );
    _warningDialogOpen = false;
    if (proceed != true || !mounted) return;
    if (dontShow) {
      try {
        final data = await widget.host.setSchemaImportWarningDismissed(true);
        if (!mounted) return;
        _applyData(data);
      } catch (error) {
        if (!mounted) return;
        _showFailure(error, '操作失败，请稍后重试');
        return;
      }
    }
    await _startImport();
  }

  Future<void> _startImport() async {
    await _run(() => widget.host.importSchemaFiles(), fallback: '导入失败，请重试');
  }

  Future<void> _chooseLanguage(SchemaEntryData schema) async {
    final data = _data;
    if (data == null) return;
    final current = schema.languageId == data.unspecifiedLanguageId
        ? null
        : schema.languageId;
    final currentName = current == null
        ? null
        : data.languageChoices
                  .where((choice) => choice.id == current)
                  .map((choice) => choice.name)
                  .firstOrNull ??
              schema.languageName;
    final prefix = !schema.languageChosen && currentName != null
        ? '方案未指定语言，已根据名称识别为$currentName。'
        : '方案未指定语言。';
    final intro = '$prefix键盘布局、语音和手写识别将使用所选语言。';
    final picked = await showDialog<_LanguagePick>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('「${schema.name}」的语言'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  intro,
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final choice in data.languageChoices)
                _LanguageOptionRow(
                  key: ValueKey(
                    'schema-language-choice:${schema.id}:${choice.id}',
                  ),
                  label: choice.name,
                  selected: current == choice.id,
                  onTap: () =>
                      Navigator.of(dialogContext).pop(_LanguagePick(choice.id)),
                ),
              _LanguageOptionRow(
                key: ValueKey(
                  'schema-language-choice:${schema.id}:${data.unspecifiedLanguageId}',
                ),
                label: '不指定(${data.unspecifiedLanguageName})',
                selected: current == null,
                onTap: () =>
                    Navigator.of(dialogContext).pop(const _LanguagePick(null)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('schema-language-close'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _run(
      () => widget.host.setSchemaLanguage(schema.id, picked.languageId),
      fallback: '操作失败，请稍后重试',
    );
  }

  Future<void> _reorderEnabled(int oldIndex, int newIndex) async {
    final rows = _data?.enabledRows;
    if (rows == null || _busy) return;
    if (newIndex < 0 || newIndex >= rows.length || newIndex == oldIndex) return;
    final ids = rows.map((row) => row.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    await _run(() => widget.host.reorderSchemas(ids), fallback: '排序失败，请稍后重试');
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '已安装的方案',
      code: 'ZIME // SCHEMA SETTINGS',
      onBack: widget.onBack ?? () => Navigator.of(context).pop(),
      trailing: TextButton(
        key: const ValueKey('schema-import'),
        onPressed: _busy ? null : _requireImportWarning,
        child: const Text('导入方案'),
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
      return RheinmetallLoadError(message: '加载方案设置失败', onRetry: _load);
    }
    final enabledRows = data.enabledRows;
    final disabledSchemas = data.disabledSchemas;
    final packages = data.packages
        .where((pkg) => pkg.packageId != 'builtin')
        .toList();
    return Column(
      children: [
        Expanded(
          child: ReorderableListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            buildDefaultDragHandles: false,
            onReorderItem: _reorderEnabled,
            header: _buildHeader(context, data),
            footer: _buildFooter(context, data, disabledSchemas, packages),
            children: [
              for (var i = 0; i < enabledRows.length; i++)
                ReorderableDelayedDragStartListener(
                  key: ValueKey('schema-enabled:${enabledRows[i].id}'),
                  index: i,
                  enabled: enabledRows.length > 1 && !_busy,
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i == enabledRows.length - 1 ? 0 : 6,
                    ),
                    child: _SchemaToggleRow(
                      entry: enabledRows[i],
                      busy: _busy,
                      onToggle: enabledRows[i].isBuiltIn
                          ? null
                          : () => _run(
                              () => widget.host.toggleSchema(enabledRows[i].id),
                              fallback: '操作失败，请稍后重试',
                            ),
                      onSelect:
                          !enabledRows[i].isBuiltIn && enabledRows[i].isCompiled
                          ? () => _run(
                              () => widget.host.selectSchema(enabledRows[i].id),
                              fallback: '操作失败，请稍后重试',
                            )
                          : null,
                      onChooseLanguage:
                          enabledRows[i].languageAssignable &&
                              !enabledRows[i].isBuiltIn
                          ? () => _chooseLanguage(enabledRows[i])
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (data.isApplying || data.isDeploying)
          Container(
            key: const ValueKey('schema-applying'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  data.isDeploying ? '正在重新部署…' : '正在应用方案更改…',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, SchemaSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final enabled = data.enabledRows;
    Widget? deployReport;
    if (data.deployReport != null) {
      deployReport = Padding(
        key: const ValueKey('schema-deploy-report'),
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                data.deployReport!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: cs.error),
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => widget.host.clearSchemaDeployReport(),
                      fallback: '操作失败，请稍后重试',
                    ),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?deployReport,
        for (final problem in data.missingProblems)
          Padding(
            key: ValueKey('schema-missing:${problem.id}'),
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${problem.id}：${problem.reason}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: cs.error),
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () => widget.host.toggleSchema(problem.id),
                          fallback: '操作失败，请稍后重试',
                        ),
                  child: const Text('停用'),
                ),
              ],
            ),
          ),
        _SchemaGroupTitle('已启用的输入组合', padding: const EdgeInsets.only(top: 8)),
        if (enabled.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              '暂未启用任何方案',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _buildFooter(
    BuildContext context,
    SchemaSettingsData data,
    List<SchemaEntryData> disabledSchemas,
    List<SchemaPackageData> packages,
  ) {
    final cs = Theme.of(context).colorScheme;
    final hintPackages = packages
        .where(
          (pkg) => pkg.missingPunctuation && data.installingId != pkg.packageId,
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.enabledRows.isNotEmpty) const SizedBox(height: 4),
        _SchemaNoteText('长按可在同一语言里排序；语言的先后和默认组合在「语言与方案」里改。'),
        _SchemaNoteText('安装或启停方案后自动生效。'),
        const SizedBox(height: 8),
        for (final schema in disabledSchemas)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _SchemaToggleRow(
              entry: schema,
              busy: _busy,
              onToggle: () => _run(
                () => widget.host.toggleSchema(schema.id),
                fallback: '操作失败，请稍后重试',
              ),
              onSelect: null,
              onChooseLanguage: schema.languageAssignable
                  ? () => _chooseLanguage(schema)
                  : null,
            ),
          ),
        if (disabledSchemas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              '没有其他可用方案',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        for (final pkg in hintPackages)
          Padding(
            key: ValueKey('package-punctuation:${pkg.packageId}'),
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '「${pkg.displayName}」可以用上自带的标点',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Text(
                  '这个包是以前导入的，当时没有存下它自带的标点表。重新安装一次，包里的方案就用它自己的标点；碰到你改过的配置会先问你。',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
                Row(
                  children: [
                    TextButton(
                      key: ValueKey('package-reinstall:${pkg.packageId}'),
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => widget.host.installSchemaPackage(
                                pkg.packageId,
                              ),
                              fallback: '安装失败，请稍后重试',
                            ),
                      child: const Text('重新安装'),
                    ),
                    TextButton(
                      key: ValueKey('package-dismiss-hint:${pkg.packageId}'),
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => widget.host.dismissSchemaPunctuationHint(
                                pkg.packageId,
                              ),
                              fallback: '操作失败，请稍后重试',
                            ),
                      child: const Text('不再提示'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (packages.isNotEmpty) ...[
          _SchemaGroupTitle(
            '导入和下载的方案包',
            padding: const EdgeInsets.only(top: 8),
          ),
          for (var i = 0; i < packages.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == packages.length - 1 ? 0 : 6,
              ),
              child: _SchemaPackageRow(
                pkg: packages[i],
                installing: data.installingId == packages[i].packageId,
                busy: _busy,
                onInstall: () => _run(
                  () => widget.host.installSchemaPackage(packages[i].packageId),
                  fallback: '安装失败，请稍后重试',
                ),
                onDelete: () => _run(
                  () => widget.host.deleteSchemaPackage(packages[i].packageId),
                  fallback: '删除失败，请稍后重试',
                ),
                onUninstall: () => _run(
                  () =>
                      widget.host.uninstallSchemaPackage(packages[i].packageId),
                  fallback: '卸载失败，请稍后重试',
                ),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('schema-rime-files'),
            onPressed: () {},
            child: const Text('Rime 配置文件(高级)'),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('schema-deploy'),
            onPressed: data.isDeploying || _busy
                ? null
                : () => _run(
                    () => widget.host.deploySchema(),
                    fallback: '重新部署失败，请稍后重试',
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (data.isDeploying) ...[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                ],
                const Text('重新部署(修复)'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _LanguagePick {
  const _LanguagePick(this.languageId);

  final String? languageId;
}

class _LanguageOptionRow extends StatelessWidget {
  const _LanguageOptionRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SchemaGroupTitle extends StatelessWidget {
  const _SchemaGroupTitle(this.title, {this.padding = EdgeInsets.zero});

  final String title;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: padding.add(const EdgeInsets.fromLTRB(4, 6, 4, 7)),
      child: Row(
        children: [
          Container(width: 3, height: 13, color: cs.primary),
          const SizedBox(width: 7),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SchemaNoteText extends StatelessWidget {
  const _SchemaNoteText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: cs.onSurfaceVariant),
      ),
    );
  }
}

class _SchemaToggleRow extends StatelessWidget {
  const _SchemaToggleRow({
    required this.entry,
    required this.busy,
    required this.onToggle,
    required this.onSelect,
    required this.onChooseLanguage,
  });

  final SchemaEntryData entry;
  final bool busy;
  final VoidCallback? onToggle;
  final VoidCallback? onSelect;
  final VoidCallback? onChooseLanguage;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = entry.enabled;
    final status = entry.status;
    return GestureDetector(
      key: ValueKey('schema-card:${entry.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: Container(
        decoration: BoxDecoration(
          color: entry.isCurrent
              ? Color.alphaBlend(
                  cs.primary.withValues(alpha: 0.4),
                  cs.surfaceContainerLow,
                )
              : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.55),
            width: 0.7,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.resourceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: enabled ? cs.onSurface : cs.outline,
                              ),
                        ),
                      ),
                      if (entry.isCurrent && entry.isCompiled) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: '当前方案',
                          child: Icon(
                            Icons.check_circle,
                            size: 16,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${entry.languageName} · ${entry.profileSummary}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  if (entry.languageAssignable &&
                      !entry.isBuiltIn &&
                      onChooseLanguage != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        key: ValueKey('schema-language:${entry.id}'),
                        onPressed: busy ? null : onChooseLanguage,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          entry.languageActionLabel,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    ),
                  if (entry.description != null)
                    Text(
                      entry.description!,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  if (entry.isBuiltIn)
                    Text(
                      '内置英文模式 · 始终开启',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: cs.outline),
                    )
                  else
                    Row(
                      children: [
                        if (entry.version.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: Text(
                              entry.version,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: cs.outline),
                            ),
                          ),
                        if (entry.author.isNotEmpty)
                          Flexible(
                            child: Text(
                              entry.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: cs.outline),
                            ),
                          ),
                        if (status != null && !status.isError) ...[
                          const SizedBox(width: 12),
                          Text(
                            status.text,
                            key: ValueKey('schema-status:${entry.id}'),
                            maxLines: 1,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: cs.primary),
                          ),
                        ],
                      ],
                    ),
                  if (status != null && status.isError)
                    Text(
                      status.text,
                      key: ValueKey('schema-status:${entry.id}'),
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: cs.error),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RheinmetallSwitch(
              key: ValueKey('schema-toggle:${entry.id}'),
              value: enabled,
              semanticLabel: entry.resourceLabel,
              onChanged: entry.isBuiltIn || busy
                  ? null
                  : (value) {
                      onToggle?.call();
                    },
            ),
          ],
        ),
      ),
    );
  }
}

class _SchemaPackageRow extends StatelessWidget {
  const _SchemaPackageRow({
    required this.pkg,
    required this.installing,
    required this.busy,
    required this.onInstall,
    required this.onDelete,
    required this.onUninstall,
  });

  final SchemaPackageData pkg;
  final bool installing;
  final bool busy;
  final VoidCallback onInstall;
  final VoidCallback onDelete;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final detail = StringBuffer(pkg.installed ? '已安装' : '未安装');
    if (pkg.version.isNotEmpty) detail.write(' · ${pkg.version}');
    if (pkg.fileCount > 0) detail.write(' · ${pkg.fileCount} 个文件');
    return Container(
      key: ValueKey('schema-package:${pkg.packageId}'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.55),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  pkg.displayName,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail.toString(),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (installing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (pkg.installed)
            TextButton(
              onPressed: busy ? null : onUninstall,
              child: const Text('卸载'),
            )
          else ...[
            TextButton(
              onPressed: busy ? null : onInstall,
              child: const Text('安装'),
            ),
            IconButton(
              tooltip: '删除下载文件',
              onPressed: busy ? null : onDelete,
              icon: Icon(Icons.delete, color: cs.error),
            ),
          ],
        ],
      ),
    );
  }
}
