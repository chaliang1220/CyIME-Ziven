import 'package:flutter/services.dart'
    show
        FilteringTextInputFormatter,
        LengthLimitingTextInputFormatter,
        PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'dictionary_host.dart';
import 'cell_dictionary_panel.dart';
import 'dictionary_lookup_panels.dart';
import 'dictionary_widgets.dart';
import 'models/dictionary_settings.dart';

const _phraseFileFormat =
    '每行：短语 Tab 编码 Tab 排序 Tab 固定在第几位，后两列可不填'
    '（只填固定位置时排序留空）。也认 Gboard 导出的个人词库、搜狗和 QQ 拼音的短语（编码,位置=短语）';

typedef DictionaryExtraTab = ({String title, Widget child});

class DictionarySettingsPage extends StatefulWidget {
  const DictionarySettingsPage({
    super.key,
    required this.host,
    this.onBack,
    this.extraTabs = const [],
    this.embedded = false,
  });

  final DictionaryHost host;
  final VoidCallback? onBack;
  final List<DictionaryExtraTab> extraTabs;
  final bool embedded;

  @override
  State<DictionarySettingsPage> createState() => _DictionarySettingsPageState();
}

class _DictionarySettingsPageState extends State<DictionarySettingsPage> {
  int _tab = 0;
  DictionaryPhrasesData? _phrases;
  bool _phrasesLoading = true;
  bool _phraseFileBusy = false;
  String _phraseQuery = '';
  String _pinFilter = pinFilterAll;
  final _phraseSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPhrases();
  }

  @override
  void dispose() {
    _phraseSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadPhrases() async {
    setState(() {
      _phrasesLoading = true;
    });
    try {
      final data = await widget.host.getDictionaryPhrases();
      if (!mounted) return;
      setState(() {
        _phrases = data;
        _phrasesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _phrasesLoading = false;
      });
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

  void _showFailure(Object error, String fallback) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_errorMessage(error, fallback)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _applyPhrase(
    Future<DictionaryPhrasesData> Function() action, {
    String fallback = '操作失败，请重试',
  }) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() => _phrases = data);
    } catch (error) {
      _showFailure(error, fallback);
    }
  }

  Future<void> _runPhraseFile(
    Future<DictionaryPhrasesData> Function() action,
    String fallback,
  ) async {
    if (_phraseFileBusy) return;
    setState(() => _phraseFileBusy = true);
    try {
      final data = await action();
      if (!mounted) return;
      setState(() => _phrases = data);
    } catch (error) {
      _showFailure(error, fallback);
    } finally {
      if (mounted) setState(() => _phraseFileBusy = false);
    }
  }

  Future<void> _importPhrases() =>
      _runPhraseFile(() => widget.host.importPhrases(), '导入失败，请重试');

  Future<void> _exportPhrases() =>
      _runPhraseFile(() => widget.host.exportPhrases(), '导出失败，请重试');

  int? _placeOf(DictionaryPhraseEntry entry) {
    final data = _phrases;
    if (data == null) return null;
    final key = phrasePinKey(entry.code);
    for (final row in data.pinRows) {
      for (final pin in row.pins) {
        if (pin.word == entry.word && pin.code == key && pin.place > 0) {
          return pin.place;
        }
      }
    }
    return null;
  }

  Future<void> _addPhrase() async {
    final result = await showModalBottomSheet<_PhraseEditResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _PhraseEditSheet(
        title: '添加短语',
        initialWord: '',
        initialCode: '',
        initialWeight: '',
        initialPlace: '',
      ),
    );
    if (result == null || !mounted) return;
    await _applyPhrase(
      () => widget.host.addPhrase(
        word: result.word,
        code: result.code,
        weight: result.weight,
        place: result.place,
      ),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _editPhrase(int index, DictionaryPhraseEntry entry) async {
    final place = _placeOf(entry);
    final result = await showModalBottomSheet<_PhraseEditResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PhraseEditSheet(
        title: '编辑短语',
        initialWord: entry.typedWord,
        initialCode: entry.code,
        initialWeight: entry.weight?.toString() ?? '',
        initialPlace: place?.toString() ?? '',
      ),
    );
    if (result == null || !mounted) return;
    await _applyPhrase(
      () => widget.host.updatePhrase(
        index: index,
        word: result.word,
        code: result.code,
        weight: result.weight,
        place: result.place,
      ),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _deletePhrase(int index) {
    return _applyPhrase(
      () => widget.host.deletePhrase(index),
      fallback: '删除失败，请重试',
    );
  }

  Future<void> _unpin(DictionaryPinRow row) {
    return _applyPhrase(
      () => widget.host.unpinPins(row.pins),
      fallback: '操作失败，请重试',
    );
  }

  void _contribute() {
    widget.host
        .openExternalUrl('https://pinyin.sogou.com/dict/')
        .catchError((_) {});
  }

  Widget _buildContent(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Column(
          children: [
            _buildTabs(context),
            Expanded(
              child: switch (_tab) {
                1 => CellDictionaryPanel(host: widget.host),
                2 => DeletedCandidatesPanel(host: widget.host),
                3 => DictionaryLookupPanel(host: widget.host),
                4 when widget.extraTabs.isNotEmpty =>
                  widget.extraTabs[0].child,
                final index when index >= 4 =>
                  widget.extraTabs[index - 4].child,
                _ => _buildPhraseTab(context),
              },
            ),
          ],
        ),
        if (_tab == 0)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              tooltip: '添加短语',
              onPressed: _addPhrase,
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              child: const Icon(Icons.add),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _buildContent(context);
    return RheinmetallPageScaffold(
      title: '词库',
      code: 'ZIME // DICTIONARY',
      onBack: widget.onBack,
      trailing: TextButton(
        onPressed: _contribute,
        child: const Text('贡献'),
      ),
      child: _buildContent(context),
    );
  }

  Widget _buildTabs(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final titles = [
      '我的短语',
      '导入词库',
      '删掉的候选',
      '查词',
      for (final tab in widget.extraTabs) tab.title,
    ];
    return Container(
      decoration: BoxDecoration(
        color: cs.surface.withValues(alpha: 0.55),
        border: Border(
          bottom: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.55),
            width: 0.85,
          ),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < titles.length; i++)
            Expanded(
              child: InkWell(
                key: ValueKey('dictionary-tab-$i'),
                onTap: () => setState(() => _tab = i),
                child: SizedBox(
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            titles[i],
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: _tab == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _tab == i
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      if (_tab == i)
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 0,
                          child: Container(height: 2.5, color: cs.primary),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (widget.embedded) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: _contribute,
              child: const Text('贡献', style: TextStyle(fontSize: 12)),
            ),
            const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }

  Widget _buildPhraseTab(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = _phrases;
    final entries = data?.entries ?? const <DictionaryPhraseEntry>[];
    final query = _phraseQuery;
    final filtered = query.isEmpty
        ? entries
        : entries
              .where(
                (entry) =>
                    entry.word.contains(query) ||
                    entry.code.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DictionarySearchField(
            controller: _phraseSearchController,
            hintText: '搜索短语或编码',
            onChanged: (value) => setState(() => _phraseQuery = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TextButton(
                    key: const ValueKey('phrase-import'),
                    onPressed: _phraseFileBusy ? null : _importPhrases,
                    child: const Text('从文件导入短语'),
                  ),
                  if (entries.isNotEmpty)
                    TextButton(
                      key: const ValueKey('phrase-export'),
                      onPressed: _phraseFileBusy ? null : _exportPhrases,
                      child: const Text('导出短语'),
                    ),
                ],
              ),
              DictionaryInfoText(data?.importMessage ?? _phraseFileFormat),
            ],
          ),
        ),
        if (_phrasesLoading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (data == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Column(
                children: [
                  Text('加载短语失败', style: TextStyle(color: cs.error)),
                  TextButton(onPressed: _loadPhrases, child: const Text('重试')),
                ],
              ),
            ),
          )
        else ...[
          if (entries.isEmpty)
            const DictionaryEmptyLine('还没有短语，点 + 添加')
          else if (filtered.isEmpty)
            const DictionaryEmptyLine('没有找到')
          else
            DictionaryPanel(
              children: [
                for (final entry in filtered)
                  DictionaryRow(
                    title: entry.shownWord,
                    subtitle: entry.code,
                    onTap: () => _editPhrase(entries.indexOf(entry), entry),
                    trailing: IconButton(
                      tooltip: '删除${entry.shownWord}',
                      onPressed: () => _deletePhrase(entries.indexOf(entry)),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
              ],
            ),
          ..._buildPins(context, data, query),
        ],
      ],
    );
  }

  List<Widget> _buildPins(
    BuildContext context,
    DictionaryPhrasesData data,
    String query,
  ) {
    if (_phrasesLoading || data.pinRows.isEmpty) return const [];
    final cs = Theme.of(context).colorScheme;
    final pinGroups = data.pinGroups;
    final pinFilter =
        _pinFilter == pinFilterAll ||
            _pinFilter == pinFilterCurrent ||
            pinGroups.contains(_pinFilter)
        ? _pinFilter
        : pinFilterAll;
    bool inGroup(DictionaryPinRow row) {
      if (pinFilter == pinFilterAll) return true;
      if (pinFilter == pinFilterCurrent) {
        return row.group == data.currentPinGroup;
      }
      return row.group == pinFilter;
    }

    final pins = data.pinRows
        .where(
          (row) =>
              inGroup(row) &&
              (query.isEmpty ||
                  row.word.contains(query) ||
                  row.codes.any(
                    (code) => code.toLowerCase().contains(query.toLowerCase()),
                  )),
        )
        .toList();
    final widgets = <Widget>[
      const DictionaryGroupTitle('固定的词', top: 12, bottom: 6),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final chip in <(String, String)>[
                (pinFilterAll, '全部'),
                (pinFilterCurrent, '当前方案'),
                ...pinGroups.map((group) => (group, group)),
              ]) ...[
                if (chip.$1 != pinFilterAll) const SizedBox(width: 8),
                DictionaryFilterChip(
                  semanticKey: ValueKey('pin-filter-${chip.$2}'),
                  label: chip.$2,
                  selected: pinFilter == chip.$1,
                  onSelected: () => setState(() => _pinFilter = chip.$1),
                ),
              ],
            ],
          ),
        ),
      ),
    ];
    Widget rowWidget(DictionaryPinRow row) => DictionaryRow(
      title: row.shownWord,
      subtitle: row.detail,
      trailing: TextButton(
        onPressed: () => _unpin(row),
        child: const Text('取消固定'),
      ),
    );
    if (pins.isEmpty) {
      widgets.add(const DictionaryEmptyLine('这一组没有固定的词'));
      return widgets;
    }
    if (pinFilter == pinFilterAll) {
      final groups = <String>[];
      for (final row in pins) {
        if (!groups.contains(row.group)) groups.add(row.group);
      }
      for (final group in groups) {
        final groupRows = pins.where((row) => row.group == group).toList();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4, left: 4),
            child: Text(
              group,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
          ),
        );
        widgets.add(
          DictionaryPanel(
            children: [for (final row in groupRows) rowWidget(row)],
          ),
        );
      }
    } else {
      widgets.add(
        DictionaryPanel(children: [for (final row in pins) rowWidget(row)]),
      );
    }
    return widgets;
  }
}

class _PhraseEditResult {
  const _PhraseEditResult(this.word, this.code, this.weight, this.place);

  final String word;
  final String code;
  final int? weight;
  final int? place;
}

class _PhraseEditSheet extends StatefulWidget {
  const _PhraseEditSheet({
    required this.title,
    required this.initialWord,
    required this.initialCode,
    required this.initialWeight,
    required this.initialPlace,
  });

  final String title;
  final String initialWord;
  final String initialCode;
  final String initialWeight;
  final String initialPlace;

  @override
  State<_PhraseEditSheet> createState() => _PhraseEditSheetState();
}

class _PhraseEditSheetState extends State<_PhraseEditSheet> {
  late final TextEditingController _wordController;
  late final TextEditingController _codeController;
  late final TextEditingController _weightController;
  late final TextEditingController _placeController;

  @override
  void initState() {
    super.initState();
    _wordController = TextEditingController(text: widget.initialWord);
    _codeController = TextEditingController(text: widget.initialCode);
    _weightController = TextEditingController(text: widget.initialWeight);
    _placeController = TextEditingController(text: widget.initialPlace);
  }

  @override
  void dispose() {
    _wordController.dispose();
    _codeController.dispose();
    _weightController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  void _submit() {
    final word = _wordController.text;
    final code = _codeController.text;
    if (word.trim().isEmpty || code.trim().isEmpty) return;
    final weight = int.tryParse(_weightController.text.trim());
    final rawPlace = int.tryParse(_placeController.text.trim());
    final place =
        rawPlace != null && rawPlace >= 1 && rawPlace <= phraseMaxPlace
        ? rawPlace
        : null;
    Navigator.of(context).pop(_PhraseEditResult(word, code, weight, place));
  }

  @override
  Widget build(BuildContext context) {
    final canSave =
        _wordController.text.trim().isNotEmpty &&
        _codeController.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _wordController,
                maxLines: 6,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: '短语'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _codeController,
                maxLines: 1,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: '编码，例如 dz'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _weightController,
                maxLines: 1,
                decoration: const InputDecoration(labelText: '排序(可不填，数字大的在前)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _placeController,
                maxLines: 1,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: const InputDecoration(
                  labelText: '固定在第几位(可不填，1–$phraseMaxPlace)',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: canSave ? _submit : null,
                    child: const Text('保存'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
