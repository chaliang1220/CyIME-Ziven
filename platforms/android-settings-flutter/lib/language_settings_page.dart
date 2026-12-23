import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'double_pinyin_settings_page.dart';
import 'language_input_pages.dart';
import 'models/language_settings.dart';
import 'models/smart_prediction.dart';
import 'schema_settings_page.dart';

class LanguageSettingsPage extends StatefulWidget {
  const LanguageSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<LanguageSettingsPage> createState() => _LanguageSettingsPageState();
}

class _LanguageSettingsPageState extends State<LanguageSettingsPage>
    with WidgetsBindingObserver {
  LanguageSettingsData? _data;
  SmartPredictionData? _smart;
  Object? _loadError;
  Timer? _pollTimer;
  bool _refreshing = false;
  bool _busy = false;
  bool _smartBusy = false;
  int _warmPolls = 0;
  String? _expandedLanguageId;
  bool _moreOpen = false;
  bool _switchExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.host.setSmartPredictionListener(_handleSmartChanged);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    widget.host.setSmartPredictionListener(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _data != null) {
      _refreshAfterResume();
    }
  }

  String? _firstEnabledId(LanguageSettingsData data) {
    for (final row in data.rows) {
      if (row.enabled) return row.id;
    }
    return null;
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    Future<LanguageSettingsData?> loadLanguages() async {
      try {
        return await widget.host.getLanguageSettings();
      } catch (error) {
        _loadError = error;
        return null;
      }
    }

    Future<SmartPredictionData?> loadSmart() async {
      try {
        return await widget.host.getSmartPredictionSettings();
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait<Object?>([loadLanguages(), loadSmart()]);
    if (!mounted) return;
    final data = results[0] as LanguageSettingsData?;
    final smart = results[1] as SmartPredictionData?;
    if (data == null) {
      setState(() {});
      return;
    }
    setState(() {
      if (_data == null) _expandedLanguageId = _firstEnabledId(data);
      _data = data;
      _smart = smart;
      _loadError = null;
    });
    _schedulePoll();
  }

  void _handleSmartChanged(SmartPredictionData data) {
    if (!mounted) return;
    final toast = data.toastMessage;
    setState(() => _smart = data);
    if (toast != null && toast.isNotEmpty) _showMessage(toast);
  }

  Future<void> _refreshAfterResume() async {
    await _refreshLanguages();
    await _refreshSmart();
    if (!mounted) return;
    _schedulePoll();
  }

  Future<void> _refreshLanguages() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final data = await widget.host.getLanguageSettings();
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      // Keep the last rendered snapshot when a background refresh fails.
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _refreshSmart() async {
    try {
      final data = await widget.host.getSmartPredictionSettings();
      if (!mounted) return;
      setState(() => _smart = data);
    } catch (_) {
      // Keep the current toggles if the smart settings reload fails.
    }
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    _pollTimer = null;
    final data = _data;
    if (!mounted || data == null) return;
    if (!data.needsPolling && _warmPolls <= 0) return;
    _pollTimer = Timer(const Duration(seconds: 1), _pollOnce);
  }

  Future<void> _pollOnce() async {
    if (!mounted) return;
    if (_warmPolls > 0) _warmPolls--;
    await _refreshLanguages();
    if (!mounted) return;
    _schedulePoll();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _showFailure(Object error, String fallback) {
    if (error is PlatformException &&
        error.message != null &&
        error.message!.isNotEmpty) {
      _showMessage(error.message!);
    } else {
      _showMessage(fallback);
    }
  }

  void _applyLanguageResult(
    LanguageSettingsResult result, {
    bool warm = false,
    String? expandLanguageId,
  }) {
    final data = result.data;
    final message = result.message;
    if (warm || data.needsPolling) _warmPolls = 6;
    setState(() {
      _data = data;
      _busy = false;
      if (expandLanguageId != null) {
        _expandedLanguageId = expandLanguageId;
      }
    });
    _schedulePoll();
    if (message != null && message.trim().isNotEmpty) {
      _showMessage(message.trim());
    }
  }

  Future<void> _mutate(
    Future<LanguageSettingsResult> Function() action, {
    bool warm = false,
    String? expandLanguageId,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      if (!mounted) return;
      _applyLanguageResult(
        result,
        warm: warm,
        expandLanguageId: expandLanguageId,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showFailure(error, '操作失败，请稍后再试');
    }
  }

  Future<void> _toggleLanguage(LanguageRowData row, bool enabled) {
    return _mutate(
      () => widget.host.setLanguageEnabled(row.id, enabled),
      warm: enabled,
      expandLanguageId: enabled ? row.id : null,
    );
  }

  Future<void> _selectLayout(LanguageRowData row, LanguageLayoutChoice choice) {
    return _mutate(() => widget.host.selectLanguageLayout(row.id, choice.id));
  }

  Future<void> _selectScheme(LanguageRowData row, LanguageSchemeChoice choice) {
    return _mutate(() => widget.host.selectLanguageProfile(row.id, choice.id));
  }

  Future<void> _moveLanguage(String languageId, int delta) {
    final data = _data;
    if (data == null) return Future.value();
    final enabledRows = data.rows.where((row) => row.enabled).toList();
    final index = enabledRows.indexWhere((row) => row.id == languageId);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= enabledRows.length) {
      return Future.value();
    }
    final ids = enabledRows.map((row) => row.id).toList();
    final moved = ids.removeAt(index);
    ids.insert(target, moved);
    return _mutate(() => widget.host.reorderLanguages(ids));
  }

  Future<void> _setSmartEnabled(bool enabled) async {
    if (_smartBusy) return;
    setState(() => _smartBusy = true);
    try {
      final data = await widget.host.setSmartPredictionEnabled(enabled);
      if (!mounted) return;
      final toast = data.toastMessage;
      setState(() {
        _smart = data;
        _smartBusy = false;
      });
      if (toast != null && toast.isNotEmpty) _showMessage(toast);
    } catch (error) {
      if (!mounted) return;
      setState(() => _smartBusy = false);
      _showFailure(error, '保存失败，请重试');
    }
  }

  Future<void> _setSmartCorrection(bool enabled) async {
    if (_smartBusy) return;
    setState(() => _smartBusy = true);
    try {
      final data = await widget.host.setSmartPredictionToggle(
        'smartCorrection',
        enabled,
      );
      if (!mounted) return;
      final toast = data.toastMessage;
      setState(() {
        _smart = data;
        _smartBusy = false;
      });
      if (toast != null && toast.isNotEmpty) _showMessage(toast);
    } catch (error) {
      if (!mounted) return;
      setState(() => _smartBusy = false);
      _showFailure(error, '保存失败，请重试');
    }
  }

  Future<void> _openNativeRoute(String route) async {
    if (route == 'chinese_input') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChineseInputSettingsPage(host: widget.host),
        ),
      );
      return;
    }
    if (route == 'english_input') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EnglishInputSettingsPage(host: widget.host),
        ),
      );
      return;
    }
    if (route == 'japanese_input') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => JapaneseInputSettingsPage(host: widget.host),
        ),
      );
      return;
    }
    if (route == 'double_pinyin') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DoublePinyinSettingsPage(host: widget.host),
        ),
      );
      return;
    }
    if (route == 'schema' || route == 'schema_import') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SchemaSettingsPage(
            host: widget.host,
            startImport: route == 'schema_import',
          ),
        ),
      );
      return;
    }
    try {
      await widget.host.openNativeRoute(route);
    } catch (_) {
      _showMessage('打开设置页失败');
    }
  }

  Future<void> _pickSchemaLanguage(UnlabeledSchemaData schema) async {
    final data = _data;
    if (data == null) return;
    final choices = data.languageChoices;
    final selectedId = schema.languageId == 'und' ? null : schema.languageId;
    final autoName = schema.status.replaceAll('(自动)', '');
    final prefix = schema.languageChosen || schema.languageId == 'und'
        ? '方案未指定语言。'
        : '方案未指定语言，已根据名称识别为$autoName。';
    final description = '$prefix键盘布局、语音和手写识别将使用所选语言。';
    final picked = await showDialog<_LanguagePick>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text('「${schema.name}」的语言'),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final choice in choices)
                    _RadioOption(
                      label: choice.name,
                      selected: selectedId == choice.id,
                      onTap: () =>
                          Navigator.of(dialogContext)
                              .pop(_LanguagePick(choice.id)),
                    ),
                  _RadioOption(
                    label: '不指定(未标注语言)',
                    selected: selectedId == null,
                    onTap: () =>
                        Navigator.of(dialogContext)
                            .pop(const _LanguagePick(null)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
    if (picked == null) return;
    await _mutate(
      () =>
          widget.host.assignSchemaLanguage(schema.schemaId, picked.languageId),
      warm: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return RheinmetallPageScaffold(
      title: '语言与方案',
      code: 'ZIME // LANGUAGES & SCHEMES',
      onBack: () => Navigator.of(context).pop(),
      child: data == null
          ? (_loadError == null
                ? const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : RheinmetallLoadError(message: '加载语言设置失败', onRetry: _load))
          : _buildList(context, data),
    );
  }

  Widget _buildList(BuildContext context, LanguageSettingsData data) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '输入语言',
          code: 'MODULE // LANGUAGES',
          subtitle: '点开语言选择方案和布局，可调整启用顺序',
          children: _buildLanguageRows(context, data),
        ),
        const SizedBox(height: 14),
        _schemeRoutesCard(context),
        if (data.unlabeledSchemas.isNotEmpty) ...[
          const SizedBox(height: 14),
          _unlabeledCard(context, data),
        ],
        const SizedBox(height: 14),
        _smartCard(context),
        const SizedBox(height: 14),
        _inputSettingsCard(context, data),
        const SizedBox(height: 14),
        _languageSwitchCard(context, data.languageSwitch),
      ],
    );
  }

  List<Widget> _buildLanguageRows(
    BuildContext context,
    LanguageSettingsData data,
  ) {
    final enabledIds = data.rows
        .where((row) => row.enabled)
        .map((row) => row.id)
        .toList();
    final widgets = <Widget>[];
    for (final row in data.rows) {
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 10));
      final enabledIndex = row.enabled ? enabledIds.indexOf(row.id) : -1;
      widgets.add(
        _languagePanel(
          context,
          row,
          enabledIndex: enabledIndex,
          enabledCount: enabledIds.length,
        ),
      );
    }
    if (data.moreLanguages.isNotEmpty) {
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 10));
      widgets.add(_moreLanguagesTile(context, data.moreLanguages));
      if (_moreOpen) {
        for (final row in data.moreLanguages) {
          widgets.add(const SizedBox(height: 10));
          widgets.add(
            _languagePanel(
              context,
              row,
              enabledIndex: -1,
              enabledCount: enabledIds.length,
            ),
          );
        }
      }
    }
    return widgets;
  }

  Widget _languagePanel(
    BuildContext context,
    LanguageRowData row, {
    required int enabledIndex,
    required int enabledCount,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final expanded = row.enabled && _expandedLanguageId == row.id;
    return Container(
      decoration: BoxDecoration(
        color: expanded
            ? cs.primary.withValues(alpha: 0.05)
            : tokens.panelWell.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: expanded
              ? cs.primary.withValues(alpha: 0.55)
              : cs.outlineVariant.withValues(alpha: 0.65),
          width: expanded ? 1.1 : 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RheinmetallSettingRow(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            title: Text(row.name),
            subtitle: Text(row.selectedLabel),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (row.enabled)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      size: 19,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                RheinmetallSwitch(
                  value: row.enabled,
                  onChanged: row.canToggle && !_busy
                      ? (value) => _toggleLanguage(row, value)
                      : null,
                  semanticLabel: '${row.name}开关',
                ),
              ],
            ),
            onTap: row.enabled
                ? () => setState(() {
                    _expandedLanguageId = expanded ? null : row.id;
                  })
                : null,
          ),
          if (row.enabled) ...[
            if (row.japanesePack != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: _statusPanel(
                  context,
                  row.japanesePack!,
                  () => _mutate(
                    () => widget.host.downloadJapanesePack(),
                    warm: true,
                  ),
                ),
              ),
            if (expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                child: _profileSelectors(
                  context,
                  row,
                  enabledIndex: enabledIndex,
                  enabledCount: enabledCount,
                ),
              ),
            if (row.wordList != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: _statusPanel(
                  context,
                  row.wordList!,
                  () => _mutate(
                    () => widget.host.downloadWordList(row.id),
                    warm: true,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _moreLanguagesTile(
    BuildContext context,
    List<LanguageRowData> folded,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final names = folded.map((row) => row.name).join('、');
    return Container(
      decoration: BoxDecoration(
        color: tokens.panelWell.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.8,
        ),
      ),
      child: RheinmetallSettingRow(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        title: const Text('更多语言'),
        subtitle: Text(names),
        trailing: Icon(
          _moreOpen ? Icons.expand_less : Icons.expand_more,
          size: 19,
          color: cs.onSurfaceVariant,
        ),
        onTap: () => setState(() => _moreOpen = !_moreOpen),
      ),
    );
  }

  Widget _statusPanel(
    BuildContext context,
    LanguageStatusInfo status,
    VoidCallback onDownload,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.panelWell,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: status.error
              ? cs.error.withValues(alpha: 0.5)
              : cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          if (status.downloading)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            )
          else
            Icon(
              status.error ? Icons.error_outline : Icons.download_outlined,
              size: 15,
              color: status.error ? cs.error : cs.onSurfaceVariant,
            ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              status.text,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: status.error ? cs.error : cs.onSurfaceVariant,
              ),
            ),
          ),
          if (!status.downloading && status.canDownload) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: _busy ? null : onDownload,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(status.buttonLabel),
            ),
          ],
        ],
      ),
    );
  }

  Widget _profileSelectors(
    BuildContext context,
    LanguageRowData row, {
    required int enabledIndex,
    required int enabledCount,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (enabledCount > 1) ...[
          Row(
            children: [
              Text(
                '语言顺序',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: !_busy && enabledIndex > 0
                    ? () => _moveLanguage(row.id, -1)
                    : null,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.arrow_upward, size: 14),
                label: const Text('上移'),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed:
                    !_busy &&
                        enabledIndex >= 0 &&
                        enabledIndex < enabledCount - 1
                    ? () => _moveLanguage(row.id, 1)
                    : null,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.arrow_downward, size: 14),
                label: const Text('下移'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (row.selectedSchemaId == null)
          const RheinmetallInfoNote(text: '正在准备可用组合…')
        else ...[
          _selectorLabel(context, '布局'),
          const SizedBox(height: 6),
          _layoutChoices(context, row),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: RheinmetallRuleDivider(),
          ),
          _selectorLabel(context, '方案'),
          const SizedBox(height: 6),
          _schemeChoices(context, row),
        ],
      ],
    );
  }

  Widget _selectorLabel(BuildContext context, String label) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      label,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: cs.onSurfaceVariant,
      ),
    );
  }

  Widget _layoutChoices(BuildContext context, LanguageRowData row) {
    if (row.layouts.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < row.layouts.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _layoutCard(context, row, row.layouts[i]),
          ],
        ],
      ),
    );
  }

  Widget _layoutCard(
    BuildContext context,
    LanguageRowData row,
    LanguageLayoutChoice choice,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final borderColor = choice.selected
        ? cs.primary
        : choice.unavailable
        ? tokens.amber.withValues(alpha: 0.75)
        : cs.outlineVariant.withValues(alpha: 0.8);
    return InkWell(
      onTap: _busy ? null : () => _selectLayout(row, choice),
      borderRadius: BorderRadius.circular(2),
      child: Container(
        width: 118,
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: choice.selected
              ? cs.primary.withValues(alpha: 0.12)
              : tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: borderColor,
            width: choice.selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    choice.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: choice.selected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: choice.selected ? cs.primary : cs.onSurface,
                    ),
                  ),
                ),
                if (choice.selected)
                  Icon(Icons.check, size: 14, color: cs.primary),
              ],
            ),
            if (choice.unavailable && choice.unavailableNote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  choice.unavailableNote,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.25,
                    color: tokens.amber,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _schemeChoices(BuildContext context, LanguageRowData row) {
    if (row.schemes.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < row.schemes.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _schemeCard(context, row, row.schemes[i]),
          ],
        ],
      ),
    );
  }

  Widget _schemeCard(
    BuildContext context,
    LanguageRowData row,
    LanguageSchemeChoice choice,
  ) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: _busy ? null : () => _selectScheme(row, choice),
      borderRadius: BorderRadius.circular(2),
      child: Container(
        width: 118,
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: choice.selected
              ? cs.primary.withValues(alpha: 0.12)
              : tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: choice.selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.8),
            width: choice.selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    choice.preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
                if (choice.selected)
                  Icon(Icons.check, size: 14, color: cs.primary),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              choice.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: choice.selected ? FontWeight.w700 : FontWeight.w600,
                color: choice.selected ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _schemeRoutesCard(BuildContext context) {
    return RheinmetallCard(
      title: '方案',
      code: 'MODULE // SCHEMES',
      children: [
        _routeRow(
          context,
          Icons.file_download_outlined,
          '导入方案',
          '选 Rime 方案文件或压缩包导入',
          'schema_import',
        ),
        const RheinmetallRuleDivider(),
        _routeRow(
          context,
          Icons.inventory_2_outlined,
          '已安装的方案',
          '启用、停用和排序输入方案',
          'schema',
        ),
        const RheinmetallRuleDivider(),
        _routeRow(
          context,
          Icons.view_module_outlined,
          '双拼方案',
          '选择双拼方案，或自建方案',
          'double_pinyin',
        ),
      ],
    );
  }

  Widget _unlabeledCard(BuildContext context, LanguageSettingsData data) {
    return RheinmetallCard(
      title: '导入方案的语言',
      code: 'MODULE // IMPORTED SCHEMAS',
      children: [
        for (var i = 0; i < data.unlabeledSchemas.length; i++) ...[
          if (i > 0) const RheinmetallRuleDivider(),
          _unlabeledRow(context, data.unlabeledSchemas[i]),
        ],
      ],
    );
  }

  Widget _unlabeledRow(BuildContext context, UnlabeledSchemaData schema) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      secondary: Icon(Icons.translate, size: 19, color: cs.onSurfaceVariant),
      title: Text(schema.name),
      subtitle: const Text('方案没标语言，点开选择'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RheinmetallStatusTag(
            label: schema.status.isNotEmpty ? schema.status : '未标注语言',
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
        ],
      ),
      onTap: () => _pickSchemaLanguage(schema),
    );
  }

  Widget _smartCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final smart = _smart;
    final loading = smart?.isLoading ?? false;
    final firstEnabled = smart != null && !_smartBusy && !loading;
    return RheinmetallCard(
      title: '智能联想',
      code: 'MODULE // SMART',
      children: [
        RheinmetallSwitchTile(
          secondary: Icon(
            Icons.auto_awesome,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('输入联想词'),
          subtitle: const Text('上屏后提示常接的词语'),
          semanticLabel: '输入联想词',
          value: smart?.isEnabled ?? false,
          onChanged: firstEnabled ? _setSmartEnabled : null,
        ),
        const RheinmetallRuleDivider(),
        RheinmetallSwitchTile(
          secondary: Icon(
            Icons.spellcheck,
            size: 19,
            color: cs.onSurfaceVariant,
          ),
          title: const Text('智能纠错'),
          subtitle: const Text('按邻键自动纠正打错的拼音'),
          semanticLabel: '智能纠错',
          value: smart?.smartCorrection ?? false,
          onChanged: smart != null && !_smartBusy ? _setSmartCorrection : null,
        ),
      ],
    );
  }

  Widget _inputSettingsCard(BuildContext context, LanguageSettingsData data) {
    final japaneseEnabled = [
      ...data.rows,
      ...data.moreLanguages,
    ].any((row) => row.id == 'ja' && row.enabled);
    return RheinmetallCard(
      title: '输入设置',
      code: 'MODULE // INPUT',
      children: [
        _routeRow(
          context,
          Icons.translate,
          '中文输入',
          '繁体、生僻字、拼音纠错、模糊音',
          'chinese_input',
        ),
        const RheinmetallRuleDivider(),
        _routeRow(
          context,
          Icons.abc,
          '英文输入',
          '自动切英文、自动加空格、邮箱后缀',
          'english_input',
        ),
        if (japaneseEnabled) ...[
          const RheinmetallRuleDivider(),
          _routeRow(
            context,
            Icons.translate,
            '日语输入',
            '假名直出、长音键、手写笔顺容错、查词读音',
            'japanese_input',
          ),
        ],
      ],
    );
  }

  Widget _routeRow(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    String route,
  ) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      secondary: Icon(icon, size: 19, color: cs.onSurfaceVariant),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
      onTap: () => _openNativeRoute(route),
    );
  }

  Widget _languageSwitchCard(BuildContext context, LanguageSwitchData data) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallCard(
      title: '语言键切换方式',
      code: 'MODULE // LANGUAGE KEY',
      trailing: IconButton(
        tooltip: _switchExpanded ? '收起语言键切换方式' : '展开语言键切换方式',
        onPressed: () => setState(() => _switchExpanded = !_switchExpanded),
        icon: Icon(
          _switchExpanded ? Icons.expand_less : Icons.expand_more,
          size: 20,
        ),
      ),
      children: [
        InkWell(
          onTap: () => setState(() => _switchExpanded = !_switchExpanded),
          borderRadius: BorderRadius.circular(2),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Text(
              data.summary,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
          ),
        ),
        if (_switchExpanded) ...[
          const SizedBox(height: 8),
          Text(
            data.hint,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          _radioOption(
            context,
            '两种语言互切(默认)',
            key: const ValueKey('language-switch-mode-pair'),
            selected: data.pairMode,
            onTap: _busy || data.pairMode
                ? null
                : () => _mutate(() => widget.host.setLanguageSwitchMode(false)),
          ),
          _radioOption(
            context,
            '按已启用语言顺序循环切换',
            key: const ValueKey('language-switch-mode-cycle'),
            selected: data.cycleMode,
            onTap: _busy || data.cycleMode
                ? null
                : () => _mutate(() => widget.host.setLanguageSwitchMode(true)),
          ),
          if (data.pairMode) ...[
            const SizedBox(height: 6),
            _switchGroupLabel(context, '第一种'),
            for (final choice in data.firstChoices)
              _radioOption(
                context,
                choice.name,
                key: ValueKey(
                  'language-switch-first-${choice.id ?? 'current'}',
                ),
                selected: choice.selected,
                onTap: _busy || choice.selected
                    ? null
                    : () => _mutate(
                        () => widget.host.setLanguageSwitchPair(
                          choice.id,
                          data.pairPartnerId,
                        ),
                      ),
              ),
            const SizedBox(height: 6),
            _switchGroupLabel(context, '另一种'),
            for (final choice in data.partnerChoices)
              _radioOption(
                context,
                choice.name,
                key: ValueKey('language-switch-partner-${choice.id ?? 'en'}'),
                selected: choice.selected,
                onTap: _busy || choice.selected
                    ? null
                    : () => _mutate(
                        () => widget.host.setLanguageSwitchPair(
                          data.pairFirstId,
                          choice.id ?? 'en',
                        ),
                      ),
              ),
            if (data.noNativeLanguages)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '先在上面打开其他语言。',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _switchGroupLabel(BuildContext context, String label) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: cs.onSurfaceVariant,
      ),
    );
  }

  Widget _radioOption(
    BuildContext context,
    String label, {
    Key? key,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final alpha = selected || enabled ? 1.0 : 0.55;
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 18,
              color: selected
                  ? cs.primary
                  : cs.onSurfaceVariant.withValues(alpha: alpha),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: cs.onSurface.withValues(alpha: alpha),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguagePick {
  const _LanguagePick(this.languageId);

  final String? languageId;
}

class _RadioOption extends StatelessWidget {
  const _RadioOption({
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
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: cs.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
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
