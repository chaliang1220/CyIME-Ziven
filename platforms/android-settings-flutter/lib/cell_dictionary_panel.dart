import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'dictionary_widgets.dart';
import 'models/dictionary_settings.dart';

const _myImportsCategory = '我导入的';
const _sogouSourceUrl = 'https://pinyin.sogou.com/dict/';

class CellDictionaryPanel extends StatefulWidget {
  const CellDictionaryPanel({super.key, required this.host});

  final SettingsHost host;

  @override
  State<CellDictionaryPanel> createState() => _CellDictionaryPanelState();
}

class _CellDictionaryPanelState extends State<CellDictionaryPanel> {
  CellDictionaryData? _data;
  Object? _loadError;
  bool _busy = false;
  String? _statusMessage;
  bool _statusError = false;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final data = await widget.host.getCellDictionaries();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  String _errorMessage(Object error, String fallback) {
    if (error is PlatformException &&
        error.message != null &&
        error.message!.isNotEmpty) {
      return error.message!;
    }
    return fallback;
  }

  Future<void> _work(
    Future<CellDictionaryData> Function() action, {
    required String pendingMessage,
    bool preserveOnCancel = false,
  }) async {
    if (_busy) return;
    final previousMessage = _statusMessage;
    final previousError = _statusError;
    setState(() {
      _busy = true;
      _statusMessage = pendingMessage;
      _statusError = false;
    });
    try {
      final data = await action();
      if (!mounted) return;
      final cancelled =
          preserveOnCancel && data.message == null && !data.error;
      setState(() {
        _data = data;
        _busy = false;
        if (cancelled) {
          _statusMessage = previousMessage;
          _statusError = previousError;
        } else {
          _statusMessage = data.message;
          _statusError = data.error;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = _errorMessage(error, '操作失败，请重试');
        _statusError = true;
      });
    }
  }

  Future<void> _select(String id, bool selected) async {
    final current = _data;
    if (current == null || _busy) return;
    final state = current.dictionaries;
    final nextSelected = {...state.selected};
    if (selected) {
      nextSelected.add(id);
    } else {
      nextSelected.remove(id);
    }
    final pending =
        !_sameSet(nextSelected, state.applied) ||
        state.selectedEnglish != state.appliedEnglish;
    final optimistic = state.copyWith(
      selected: nextSelected,
      pending: pending,
    );
    final previous = current;
    setState(() {
      _data = _withDictionaries(current, optimistic);
    });
    try {
      final data = await widget.host.cellDictionarySelect(id, selected);
      if (!mounted) return;
      setState(() => _data = data);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _data = previous;
        _statusMessage = _errorMessage(error, '保存失败，请重试');
        _statusError = true;
      });
    }
  }

  Future<void> _selectEnglish(bool enabled) async {
    final current = _data;
    if (current == null || _busy) return;
    final state = current.dictionaries;
    final pending =
        !_sameSet(state.selected, state.applied) ||
        enabled != state.appliedEnglish;
    final optimistic = state.copyWith(
      selectedEnglish: enabled,
      pending: pending,
    );
    final previous = current;
    setState(() {
      _data = _withDictionaries(current, optimistic);
    });
    try {
      final data = await widget.host.cellDictionarySelectEnglish(enabled);
      if (!mounted) return;
      setState(() => _data = data);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _data = previous;
        _statusMessage = _errorMessage(error, '保存失败，请重试');
        _statusError = true;
      });
    }
  }

  Future<void> _setAutoUpdate(bool enabled) async {
    try {
      final data = await widget.host.cellDictionarySetAutoUpdate(enabled);
      if (!mounted) return;
      setState(() {
        _data = data;
        if (data.error && data.message != null) {
          _statusMessage = data.message;
          _statusError = true;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _statusMessage = _errorMessage(error, '保存失败，请重试');
        _statusError = true;
      });
    }
  }

  int _selectedEntriesInt(CellDictionaryData data) {
    return data.dictionaries.installed
        .where((pack) => data.dictionaries.selected.contains(pack.id))
        .fold(0, (sum, pack) => sum + pack.count);
  }

  double _share(
    CellDictionaryData data,
    int selectedEntries,
    String id,
    int entries,
  ) {
    final others =
        selectedEntries -
        (data.dictionaries.selected.contains(id) ? entries : 0);
    return data.costCurve.share(others, entries);
  }

  Color _costColor(BuildContext context, DictionaryCostLevel level) {
    final cs = Theme.of(context).colorScheme;
    switch (level) {
      case DictionaryCostLevel.normal:
        return cs.onSurfaceVariant;
      case DictionaryCostLevel.noticeable:
        return Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFFFFB74D)
            : const Color(0xFFB45F00);
      case DictionaryCostLevel.heavy:
        return cs.error;
    }
  }

  Future<void> _openSource(String url) async {
    try {
      await widget.host.openExternalUrl(url);
    } catch (_) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          content: const Text('无法打开浏览器'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _showGuide() async {
    final shouldImport = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final maxHeight = MediaQuery.of(sheetContext).size.height * 0.88;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: _ImportGuideSheet(
            onImport: () => Navigator.of(sheetContext).pop(true),
          ),
        );
      },
    );
    if (shouldImport == true && mounted) {
      await _importFile();
    }
  }

  Future<void> _showExport() async {
    final data = _data;
    if (data == null || _busy) return;
    final picked = await showDialog<_ExportPick>(
      context: context,
      builder: (_) => _ExportDialog(installed: data.dictionaries.installed, formats: data.exportFormats),
    );
    if (picked == null || !mounted) return;
    await _work(
      () => widget.host.cellDictionaryExport(
        source: picked.source,
        name: picked.name,
        format: picked.format,
      ),
      pendingMessage: '正在导出词库…',
      preserveOnCancel: true,
    );
  }

  Future<void> _download(CellDictionaryOffer offer) {
    return _work(
      () => widget.host.cellDictionaryDownload(offer.id),
      pendingMessage: '正在下载 ${offer.name}…',
    );
  }

  Future<void> _importFile() {
    return _work(
      () => widget.host.cellDictionaryImport(),
      pendingMessage: '正在导入词库…',
      preserveOnCancel: true,
    );
  }

  Future<void> _apply() {
    return _work(
      () => widget.host.cellDictionaryApply(),
      pendingMessage: '正在应用词库，输入法会短暂暂停…',
    );
  }

  Future<void> _remove(String id) {
    return _work(
      () => widget.host.cellDictionaryRemove(id),
      pendingMessage: '删除词库…',
    );
  }

  Future<void> _checkUpdates() {
    return _work(
      () => widget.host.cellDictionaryCheckUpdates(),
      pendingMessage: '正在检查词库更新…',
    );
  }

  Future<void> _confirmAndApply(CellDictionaryData data) async {
    final selectedEntries = _selectedEntriesInt(data);
    final total = data.costCurve.slowdown(selectedEntries);
    if (DictionaryCostCurve.level(total) == DictionaryCostLevel.heavy) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('词库较多'),
          content: Text(
            '开启的词库共${wordsCount(selectedEntries)}，打字最多慢 '
            '${DictionaryCostCurve.format(total)}，候选里也会多一些不常用的词。仍要应用吗？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('仍然应用'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _apply();
  }

  bool _sameSet(Set<String> a, Set<String> b) {
    if (a.length != b.length) return false;
    for (final item in a) {
      if (!b.contains(item)) return false;
    }
    return true;
  }

  CellDictionaryData _withDictionaries(
    CellDictionaryData data,
    CellDictionaryStateData dictionaries,
  ) {
    return CellDictionaryData(
      dictionaries: dictionaries,
      autoUpdate: data.autoUpdate,
      builtins: data.builtins,
      offers: data.offers,
      exportFormats: data.exportFormats,
      sourceUrl: data.sourceUrl,
      costCurve: data.costCurve,
      message: data.message,
      error: data.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return Center(
        child: _loadError == null
            ? const CircularProgressIndicator(strokeWidth: 2.5)
            : RheinmetallLoadError(message: '加载词库失败', onRetry: _load),
      );
    }
    return Column(
      children: [
        Expanded(child: _buildList(context, data)),
        _buildBottomBar(context, data),
      ],
    );
  }

  Widget _buildList(BuildContext context, CellDictionaryData data) {
    final cs = Theme.of(context).colorScheme;
    final installed = {for (final pack in data.dictionaries.installed) pack.id: pack};
    final builtinIds = data.builtins.map((item) => item.id).toSet();
    final catalogIds = {
      ...data.offers.map((item) => item.id),
      ...builtinIds,
    };
    final query = _query.trim();
    bool matches(String name, String category, String aliases) {
      return query.isEmpty ||
          name.toLowerCase().contains(query.toLowerCase()) ||
          category.contains(query) ||
          aliases.toLowerCase().contains(query.toLowerCase());
    }

    final entries = <_DictionaryItem>[];
    for (final builtin in data.builtins) {
      final pack = installed[builtin.id];
      if (pack == null) continue;
      entries.add(
        _DictionaryItem(
          id: builtin.id,
          name: builtin.name,
          category: builtin.category,
          installed: pack,
          offer: null,
          sourceUrl: builtin.sourceUrl,
        ),
      );
    }
    for (final offer in data.offers) {
      entries.add(
        _DictionaryItem(
          id: offer.id,
          name: offer.name,
          category: offer.category,
          installed: installed[offer.id],
          offer: offer,
          sourceUrl: offer.sourceUrl,
        ),
      );
    }
    for (final pack in data.dictionaries.installed) {
      if (catalogIds.contains(pack.id)) continue;
      entries.add(
        _DictionaryItem(
          id: pack.id,
          name: pack.name,
          category: _myImportsCategory,
          installed: pack,
          offer: null,
          sourceUrl: '',
        ),
      );
    }
    final grouped = <String, List<_DictionaryItem>>{};
    for (final item in entries) {
      if (!matches(item.name, item.category, item.offer?.aliases ?? '')) {
        continue;
      }
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    final selectedEntries = _selectedEntriesInt(data);
    final pending = data.dictionaries.pending;
    final hasBottom =
        pending || data.dictionaries.selected.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: DictionarySearchField(
                controller: _searchController,
                hintText: '搜索词库',
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(width: 6),
            TextButton(
              onPressed: _busy ? null : _importFile,
              child: const Text('导入文件'),
            ),
            TextButton(
              key: const ValueKey('cell-dictionary-export'),
              onPressed: _busy ? null : _showExport,
              child: const Text('导出'),
            ),
          ],
        ),
        if (_statusMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: LinearProgressIndicator(),
                  ),
                Text(
                  _statusMessage!,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: _statusError ? cs.error : cs.primary,
                  ),
                ),
              ],
            ),
          ),
        if (grouped.isEmpty) const DictionaryEmptyLine('没有找到词库'),
        for (final category in grouped.keys) ...[
          DictionaryGroupTitle(category),
          DictionaryPanel(
            children: [
              for (final item in grouped[category]!)
                _DictionaryRow(
                  item: item,
                  selected: data.dictionaries.selected.contains(item.id),
                  applied: data.dictionaries.applied.contains(item.id),
                  busy: _busy,
                  cost: _share(
                    data,
                    selectedEntries,
                    item.id,
                    item.installed?.count ?? item.offer?.entryCount ?? 0,
                  ),
                  costColor: _costColor,
                  onSelect: (value) => _select(item.id, value),
                  onDownload: item.offer == null
                      ? null
                      : () => _download(item.offer!),
                  onSource: item.sourceUrl.trim().isEmpty
                      ? null
                      : () => _openSource(item.sourceUrl),
                  onRemove: builtinIds.contains(item.id)
                      ? null
                      : () => _remove(item.id),
                ),
            ],
          ),
        ],
        Center(
          child: TextButton(
            onPressed: () => _openSource(_sogouSourceUrl),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text('到搜狗词库网站找更多'),
          ),
        ),
        const DictionaryGroupTitle('设置'),
        DictionaryPanel(
          children: [
            RheinmetallSwitchTile(
              title: const Text('自动更新词库'),
              subtitle: const Text('每天查一次新词，只下载不上传'),
              value: data.autoUpdate,
              onChanged: _setAutoUpdate,
            ),
            RheinmetallSwitchTile(
              title: const Text('分类词库英文候选'),
              subtitle: const Text('中文键盘里也给出词库里的英文词'),
              note: _busy ? '正在处理词库' : null,
              value: data.dictionaries.selectedEnglish,
              onChanged: _busy ? null : _selectEnglish,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _busy ? null : _checkUpdates,
              child: const Text('检查内置词库更新'),
            ),
          ),
        ),
        InkWell(
          key: const ValueKey('cell-dictionary-import-hint'),
          onTap: _showGuide,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const Expanded(
                  child: DictionaryInfoText(
                    '支持搜狗、QQ、百度、Gboard、微软拼音、Rime 等格式',
                  ),
                ),
                TextButton(
                  onPressed: _showGuide,
                  child: const Text('格式与示例'),
                ),
              ],
            ),
          ),
        ),
        if (hasBottom) const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, CellDictionaryData data) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final dictionaries = data.dictionaries;
    final pending = dictionaries.pending;
    final hasSelected = dictionaries.selected.isNotEmpty;
    if (!pending && !hasSelected) return const SizedBox.shrink();
    final selectedEntries = _selectedEntriesInt(data);
    final total = data.costCurve.slowdown(selectedEntries);
    final totalLevel = DictionaryCostCurve.level(total);
    final suffix = switch (totalLevel) {
      DictionaryCostLevel.normal => '',
      DictionaryCostLevel.noticeable => '，偏慢',
      DictionaryCostLevel.heavy => '，会明显卡顿',
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        color: tokens.panelBottom,
        border: Border(
          top: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.75),
            width: 0.85,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasSelected)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                key: const ValueKey('cell-dictionary-total-cost'),
                '开着 ${dictionaries.selected.length} 个词库，'
                '${wordsCount(selectedEntries)}，'
                '打字最多慢 ${DictionaryCostCurve.format(total)}$suffix',
                style: TextStyle(
                  fontSize: 11.5,
                  color: _costColor(context, totalLevel),
                ),
              ),
            ),
          if (pending)
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _busy ? null : () => _confirmAndApply(data),
                child: const Text('应用更改'),
              ),
            ),
        ],
      ),
    );
  }
}

class _DictionaryItem {
  const _DictionaryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.installed,
    required this.offer,
    required this.sourceUrl,
  });

  final String id;
  final String name;
  final String category;
  final InstalledCellDictionary? installed;
  final CellDictionaryOffer? offer;
  final String sourceUrl;
}

class _DictionaryRow extends StatelessWidget {
  const _DictionaryRow({
    required this.item,
    required this.selected,
    required this.applied,
    required this.busy,
    required this.cost,
    required this.costColor,
    required this.onSelect,
    required this.onDownload,
    required this.onSource,
    required this.onRemove,
  });

  final _DictionaryItem item;
  final bool selected;
  final bool applied;
  final bool busy;
  final double cost;
  final Color Function(BuildContext context, DictionaryCostLevel level) costColor;
  final ValueChanged<bool> onSelect;
  final VoidCallback? onDownload;
  final VoidCallback? onSource;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final installed = item.installed;
    final costText = DictionaryCostCurve.format(cost);
    final detail = installed == null
        ? '${wordsCount(item.offer?.entryCount ?? 0)} · 最多慢 $costText · 需下载'
        : selected != applied
        ? '${wordsCount(installed.totalWords)} · 最多慢 $costText · 应用后生效'
        : '${wordsCount(installed.totalWords)} · 最多慢 $costText';
    final level = DictionaryCostCurve.level(cost);
    final detailColor = level == DictionaryCostLevel.normal
        ? null
        : costColor(context, level);
    final removable =
        installed != null && onRemove != null && !selected && !applied && !busy;
    final removeLabel = onRemove == null
        ? '内置词库，可关闭'
        : selected
        ? '删除前请关闭词库并应用更改'
        : applied
        ? '应用更改后可删除'
        : '删除词库';
    final menuItems = <PopupMenuEntry<String>>[
      if (onSource != null)
        const PopupMenuItem<String>(
          value: 'source',
          child: Text('查看来源'),
        ),
      if (installed != null)
        PopupMenuItem<String>(
          value: 'remove',
          enabled: removable,
          child: Text(
            removeLabel,
            style: TextStyle(
              color: removable ? cs.error : cs.onSurfaceVariant,
            ),
          ),
        ),
    ];
    return DictionaryRow(
      title: item.name,
      subtitle: detail,
      subtitleColor: detailColor,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (installed != null)
            RheinmetallSwitch(
              value: selected,
              onChanged: busy ? null : onSelect,
              semanticLabel: '启用${item.name}',
            )
          else
            TextButton(
              onPressed: busy ? null : onDownload,
              child: const Text('下载'),
            ),
          if (menuItems.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: '${item.name}的更多操作',
              icon: const Icon(Icons.more_vert, size: 20),
              padding: EdgeInsets.zero,
              onSelected: (value) {
                if (value == 'source') onSource?.call();
                if (value == 'remove') onRemove?.call();
              },
              itemBuilder: (_) => menuItems,
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _ExportPick {
  const _ExportPick(this.source, this.name, this.format);

  final String? source;
  final String name;
  final String format;
}

class _ExportDialog extends StatefulWidget {
  const _ExportDialog({required this.installed, required this.formats});

  final List<InstalledCellDictionary> installed;
  final List<DictionaryExportFormatOption> formats;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  String? _source;
  String? _format;

  @override
  void initState() {
    super.initState();
    if (widget.formats.any((item) => item.name == 'ZIME')) {
      _format = 'ZIME';
    } else if (widget.formats.isNotEmpty) {
      _format = widget.formats.first.name;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('导出词库'),
      content: SizedBox(
        width: 360,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 480),
          child: SingleChildScrollView(
            key: const ValueKey('dictionary-export-dialog'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '导出哪些词',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                ),
                _choice(
                  tag: 'dictionary-export-source:user',
                  title: '我学到的词',
                  note: '当前输入方案打字时记下的词',
                  selected: _source == null,
                  onTap: () => setState(() => _source = null),
                ),
                for (final pack in widget.installed)
                  _choice(
                    tag: 'dictionary-export-source:${pack.id}',
                    title: pack.name,
                    note: '导入的词库，${pack.count + pack.english} 个词',
                    selected: _source == pack.id,
                    onTap: () => setState(() => _source = pack.id),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 2),
                  child: Text(
                    '导出成',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                ),
                for (final option in widget.formats)
                  _choice(
                    tag: 'dictionary-export-format:${option.name}',
                    title: '${option.label} (.${option.extension})',
                    note: option.note,
                    selected: _format == option.name,
                    onTap: () => setState(() => _format = option.name),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: DictionaryInfoText(
                    '只导出两个字以上、带拼音的词；英文词只在「文本」和「Rime 词典」里。',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: _format == null
              ? null
              : () {
                  final name = _source == null
                      ? '我学到的词'
                      : widget.installed
                                .where((pack) => pack.id == _source)
                                .firstOrNull
                                ?.name ??
                            '词库';
                  Navigator.of(
                    context,
                  ).pop(_ExportPick(_source, name, _format!));
                },
          child: const Text('导出'),
        ),
      ],
    );
  }

  Widget _choice({
    required String tag,
    required String title,
    required String note,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      key: ValueKey(tag),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 2),
                  DictionaryInfoText(note),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportGuideSheet extends StatelessWidget {
  const _ImportGuideSheet({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget heading(String text) => DictionaryGroupTitle(text, top: 8, bottom: 2);
    Widget body(String text) => DictionaryInfoText(text);
    Widget format(String name, String detail) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        body(detail),
      ],
    );
    Widget example(String text) => Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(12),
        child: Text(
          text.replaceAll('\t', '    '),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            height: 1.35,
          ),
        ),
      ),
    );

    return SingleChildScrollView(
      key: const ValueKey('cell-dictionary-import-guide'),
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '导入词库',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          heading('怎么导入'),
          body('1. 先把词库文件存到手机上：搜狗词库网站下载的、微信或 QQ 收到的文件、用数据线从电脑拷过来的都可以。'),
          body('2. 点「导入文件」，在文件选择器里找到它。'),
          body('3. 导入后自动打开，点底部「应用更改」生效。'),
          heading('支持的格式'),
          format('搜狗细胞词库(.scel)', '搜狗词库网站下载的文件，直接导入。'),
          format(
            '文本词库(.txt)',
            '每行一个词，词和拼音用空格、Tab 或逗号隔开。各输入法导出的文本一般可以直接导入。',
          ),
          example("你好 ni hao\nnihao 你好\n'shang'hai 上海\n计算机\tji suan ji\t100\nTeam Spirit"),
          body('没有汉字的行当作英文词，# 开头的行跳过。'),
          format(
            '笔画词库(.txt)',
            "每行「词 笔画编码」，编码只用 h s p n z(横竖撇点折)，每字首笔、整串笔画或用 ' 隔开都行。"
                '这些词只给笔画输入的分词打词用，拼音打不出来。',
          ),
          example("骆驼 zz\n猫娘 pzpshhsszhsh'zphnzhhzpn"),
          format('Rime 词典(.dict.yaml)', '每行「词⇥拼音⇥权重」。'),
          format('Gboard 个人词典(.zip)', 'Gboard 导出的压缩包直接导入。'),
          format('微软拼音(.dctx)', '微软拼音导出的词库文件，声调去掉后导入。'),
          body('搜狗 .bin 和微软拼音 .dat 读不了，请先在原输入法里导出成文本。'),
          format('JSON(.json)', 'ZIME 自己的格式，拼音按字用空格隔开：'),
          example(
            '{"format": "zime.dictionary.v1", "name": "我的词库",\n'
            ' "language": "zh", "scheme": "pinyin",\n'
            ' "entries": [{"word": "你好", "code": "ni hao"}]}',
          ),
          heading('限制'),
          body('文本和 Rime 词典最多 200 万个词，搜狗词库和 JSON 最多 25 万个词。单字会跳过；形码只认笔画，五笔等形码词库不能从这里导入。'),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: onImport,
              style: FilledButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(2),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.22),
                    width: 0.75,
                  ),
                ),
                textStyle: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              child: const Text('选择文件导入'),
            ),
          ),
        ],
      ),
    );
  }
}
