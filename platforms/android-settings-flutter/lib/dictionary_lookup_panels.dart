import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'dictionary_widgets.dart';
import 'models/dictionary_settings.dart';

class DeletedCandidatesPanel extends StatefulWidget {
  const DeletedCandidatesPanel({super.key, required this.host});

  final SettingsHost host;

  @override
  State<DeletedCandidatesPanel> createState() =>
      _DeletedCandidatesPanelState();
}

class _DeletedCandidatesPanelState extends State<DeletedCandidatesPanel> {
  List<DeletedCandidate> _words = const [];
  bool _busy = true;
  String? _error;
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
    try {
      final words = await widget.host.getDeletedCandidates();
      if (!mounted) return;
      setState(() {
        _words = words;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '暂时读不到，请稍后再试';
        _busy = false;
      });
    }
  }

  Future<void> _restore(String word) async {
    if (_busy) return;
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await widget.host.restoreDeletedCandidate(word);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      if (ok) {
        _words = _words.where((item) => item.word != word).toList();
        _error = null;
      } else {
        _error = '恢复失败，请重试';
      }
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final needle = _query.trim();
    final filtered = needle.isEmpty
        ? _words
        : _words
              .where(
                (item) =>
                    item.word.toLowerCase().contains(needle.toLowerCase()),
              )
              .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_words.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DictionarySearchField(
              controller: _searchController,
              hintText: '搜索已删除的字词',
              rounded: true,
              showSearchIcon: true,
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(_error!, style: TextStyle(color: cs.error)),
          ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: LinearProgressIndicator(),
          ),
        if (!_busy && _words.isEmpty && _error == null)
          const DictionaryEmptyLine('没有删掉的候选')
        else if (!_busy && filtered.isEmpty && _error == null)
          const DictionaryEmptyLine('没有找到'),
        if (filtered.isNotEmpty)
          DictionaryPanel(
            children: [
              for (final item in filtered)
                DictionaryRow(
                  title: item.word,
                  subtitle: item.t9 ? '九键' : '全部键盘',
                  trailing: TextButton(
                    onPressed: _busy ? null : () => _restore(item.word),
                    child: const Text('放回'),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class DictionaryLookupPanel extends StatefulWidget {
  const DictionaryLookupPanel({super.key, required this.host});

  final SettingsHost host;

  @override
  State<DictionaryLookupPanel> createState() => _DictionaryLookupPanelState();
}

class _DictionaryLookupPanelState extends State<DictionaryLookupPanel> {
  static const _debounce = Duration(milliseconds: 300);

  final _searchController = TextEditingController();
  final _readingController = TextEditingController();
  Timer? _searchTimer;
  int _generation = 0;
  String _query = '';
  String? _readingEdit;
  bool _searching = false;
  LookupResponse? _result;
  String? _error;
  int _keyboardIndex = 0;
  LookupCandidate? _picked;
  bool _busy = false;
  String? _note;
  List<DeletedCandidate> _deletedWords = const [];
  int _jaFilterMode = 0;
  String _jaFilterQuery = '';

  @override
  void initState() {
    super.initState();
    _loadDeleted();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    _readingController.dispose();
    super.dispose();
  }

  Future<void> _loadDeleted() async {
    try {
      final words = await widget.host.getDeletedCandidates();
      if (!mounted) return;
      setState(() => _deletedWords = words);
    } catch (_) {
      // 已删除列表读不到时不影响查词。
    }
  }

  void _handleQueryChanged(String value) {
    _searchTimer?.cancel();
    final target = value.trim();
    final generation = ++_generation;
    setState(() {
      _query = value;
      _picked = null;
      _note = null;
      _readingEdit = null;
      _readingController.clear();
      if (target.isEmpty) {
        _result = null;
        _error = null;
        _searching = false;
      }
    });
    if (target.isNotEmpty) {
      _searchTimer = Timer(_debounce, () => _search(target, generation));
    }
  }

  void _handleReadingChanged(String value) {
    setState(() => _readingEdit = value);
    _searchTimer?.cancel();
    final target = _query.trim();
    if (target.isEmpty) return;
    final generation = ++_generation;
    _searchTimer = Timer(_debounce, () => _search(target, generation));
  }

  void _setQuery(String word) {
    _searchController.value = TextEditingValue(
      text: word,
      selection: TextSelection.collapsed(offset: word.length),
    );
    _handleQueryChanged(word);
  }

  Future<void> _search(String target, int generation) async {
    if (!mounted) return;
    setState(() => _searching = true);
    try {
      final response = await widget.host.lookupWord(
        target,
        reading: _readingEdit,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _result = response;
        if (response.error) {
          _error = '暂时查不了，请稍后再试';
        } else {
          _error = null;
        }
        _searching = false;
        final japanese = response.japanese;
        if (japanese != null && japanese.query != _jaFilterQuery) {
          _jaFilterQuery = japanese.query;
          _jaFilterMode = 0;
        }
        final word = response.word;
        if (word != null && word.unlisted) {
          if (_readingEdit == null) {
            _readingController.value = TextEditingValue(
              text: word.reading,
              selection: TextSelection.collapsed(offset: word.reading.length),
            );
          }
        }
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = '暂时查不了，请稍后再试';
        _searching = false;
      });
    }
  }

  Future<void> _act(
    String failure, {
    String? done,
    required Future<bool> Function() block,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await block();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _note = ok ? done : failure;
      _busy = false;
      _picked = null;
    });
    await _loadDeleted();
    if (!mounted) return;
    final target = _query.trim();
    if (target.isNotEmpty) {
      _searchTimer?.cancel();
      final generation = ++_generation;
      await _search(target, generation);
    }
  }

  Future<void> _copyText(String label, String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // 无剪贴板时仍给出结果提示。
    }
    if (!mounted) return;
    setState(() => _note = '已复制「$text」');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final trimmed = _query.trim();
    final response = _result;
    final shown = response?.word != null && response!.word!.word == trimmed
        ? response.word
        : null;
    final japanese = response?.japanese;
    final jaShown =
        japanese != null &&
            japanese.query == trimmed &&
            japanese.hasContent
        ? japanese
        : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DictionarySearchField(
            key: const ValueKey('lookup-search'),
            controller: _searchController,
            hintText: '输入要查的词',
            rounded: true,
            showSearchIcon: true,
            onChanged: _handleQueryChanged,
          ),
        ),
        if (_searching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: LinearProgressIndicator(),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(_error!, style: TextStyle(color: cs.error)),
          ),
        ...trimmed.isEmpty
            ? _buildEmptyQuery(context)
            : shown != null || jaShown != null
            ? _buildFound(context, shown, jaShown)
            : const <Widget>[],
      ],
    );
  }

  List<Widget> _buildEmptyQuery(BuildContext context) {
    final children = <Widget>[];
    if (_note != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DictionaryInfoText(_note!),
        ),
      );
    }
    if (_deletedWords.isNotEmpty) {
      children.add(const DictionaryGroupTitle('已删除的字词', top: 4, bottom: 6));
      children.add(
        DictionaryPanel(
          children: [
            for (final item in _deletedWords)
              DictionaryRow(
                title: item.word,
                subtitle: item.t9 ? '九键' : '全部键盘',
                onTap: () => _setQuery(item.word),
                trailing: TextButton(
                  onPressed: _busy
                      ? null
                      : () => _act(
                          '恢复失败，请重试',
                          done: '已恢复「${item.word}」',
                          block: () => widget.host.lookupRestore(item.word),
                        ),
                  child: const Text('恢复'),
                ),
              ),
          ],
        ),
      );
    }
    return children;
  }

  List<Widget> _buildFound(
    BuildContext context,
    WordLookupData? shown,
    JapaneseLookupData? jaShown,
  ) {
    final children = <Widget>[];
    if (jaShown != null) {
      children.add(
        _JapaneseDictionaryCard(
          result: jaShown,
          filterMode: _jaFilterMode,
          onFilterChanged: (value) => setState(() => _jaFilterMode = value),
          onSelectWord: _setQuery,
          onCopyText: _copyText,
        ),
      );
    }
    if (shown != null && (!shown.unlisted || jaShown == null)) {
      children.add(
        _WordCard(
          result: shown,
          busy: _busy,
          readingEdit: _readingEdit ?? shown.reading,
          readingController: _readingController,
          onReadingChange: _handleReadingChanged,
          onDelete: () => _act(
            '删除失败，请重试',
            done: '已加入删除列表；清空搜索框或切到「删掉的候选」可随时恢复',
            block: () => widget.host.lookupDelete(shown.word),
          ),
          onRestore: () => _act(
            '恢复失败，请重试',
            done: '已恢复「${shown.word}」',
            block: () => widget.host.lookupRestore(shown.word),
          ),
          onAddPhrase: () => _act(
            '加入失败，请重试',
            block: () => widget.host.lookupAddPhrase(shown.word, shown.reading),
          ),
          onLearn: () => _act(
            '没能添加：这个读音打不出这个词，改一下读音再试',
            block: () => widget.host.lookupLearn(shown.word, shown.keyboards),
          ),
        ),
      );
    }
    if (_note != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DictionaryInfoText(_note!),
        ),
      );
    }
    if (shown != null && shown.keyboards.isNotEmpty) {
      final maxIndex = shown.keyboards.length - 1;
      final index = _keyboardIndex < 0
          ? 0
          : (_keyboardIndex > maxIndex ? maxIndex : _keyboardIndex);
      final keyboard = shown.keyboards[index];
      final rows = index < shown.candidates.length
          ? shown.candidates[index]
          : const <LookupCandidate>[];
      children.add(const DictionaryGroupTitle('候选', top: 8, bottom: 6));
      children.add(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < shown.keyboards.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                DictionaryFilterChip(
                  semanticKey: ValueKey('lookup-keyboard-$i'),
                  label: shown.keyboards[i].label,
                  selected: i == index,
                  onSelected: () => setState(() {
                    _keyboardIndex = i;
                    _picked = null;
                  }),
                ),
              ],
            ],
          ),
        ),
      );
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            keyboard.code,
            style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      );
      if (rows.isEmpty) {
        children.add(const DictionaryEmptyLine('没有候选'));
      } else {
        children.add(
          DictionaryPanel(
            children: [
              for (final row in rows)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CandidateLine(
                      row: row,
                      highlighted: row.text == shown.word,
                      onTap: () => setState(() => _picked = row),
                    ),
                    if (_picked?.text == row.text)
                      _CandidateActions(
                        row: row,
                        keyboard: keyboard,
                        busy: _busy,
                        onPin: (pin) => _act(
                          '没改成，请重试',
                          block: () => widget.host.lookupSetPinned(
                            keyboard,
                            row.text,
                            pin,
                          ),
                        ),
                        onDelete: () => _act(
                          '删除失败，请重试',
                          done: '已加入删除列表；清空搜索框或切到「删掉的候选」可随时恢复',
                          block: () => widget.host.lookupDelete(row.text),
                        ),
                        onRestore: () => _act(
                          '恢复失败，请重试',
                          done: '已恢复「${row.text}」',
                          block: () => widget.host.lookupRestore(row.text),
                        ),
                        onLookUp: () => _setQuery(row.text),
                      ),
                  ],
                ),
            ],
          ),
        );
      }
    }
    return children;
  }
}

class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.result,
    required this.busy,
    required this.readingEdit,
    required this.readingController,
    required this.onReadingChange,
    required this.onDelete,
    required this.onRestore,
    required this.onAddPhrase,
    required this.onLearn,
  });

  final WordLookupData result;
  final bool busy;
  final String readingEdit;
  final TextEditingController readingController;
  final ValueChanged<String> onReadingChange;
  final VoidCallback onDelete;
  final VoidCallback onRestore;
  final VoidCallback onAddPhrase;
  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('lookup-word-card'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Opacity(
                opacity: result.deleted ? 0.5 : 1,
                child: Text(
                  result.word,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    height: 1.15,
                  ),
                ),
              ),
              if (!result.unlisted && result.reading.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 10, bottom: 4),
                  child: Text(
                    result.reading,
                    style: TextStyle(
                      fontSize: 15,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              if (result.deleted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: LookupTag('删除', color: cs.error),
                )
              else if (result.unlisted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: LookupTag('未收录', color: cs.onSurfaceVariant),
                ),
            ],
          ),
          for (final source in result.sources)
            _CardRow(title: source.name, detail: source.detail),
          if (result.learned)
            const _CardRow(title: '学习', detail: '学到的词'),
          if (result.keyboards.isNotEmpty && !result.unlisted)
            _CardRow(
              title: '排第几',
              detail: result.ranks,
              detailColor: cs.primary,
            ),
          if (result.unlisted) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '读音',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: SizedBox(
                      width: 170,
                      child: TextField(
                        key: const ValueKey('lookup-reading'),
                        controller: readingController,
                        onChanged: onReadingChange,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '多音字可改',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (result.deleted)
                  FilledButton.tonal(
                    onPressed: busy ? null : onRestore,
                    child: const Text('恢复'),
                  )
                else if (result.unlisted)
                  FilledButton.tonal(
                    onPressed:
                        !busy &&
                            result.keyboards.isNotEmpty &&
                            readingEdit.trim().isNotEmpty
                        ? onLearn
                        : null,
                    child: const Text('添加'),
                  )
                else ...[
                  OutlinedButton(
                    onPressed: busy ? null : onDelete,
                    child: const Text('删除'),
                  ),
                  if (!result.inPhrases && result.reading.isNotEmpty)
                    OutlinedButton(
                      onPressed: busy ? null : onAddPhrase,
                      child: const Text('加入短语'),
                    ),
                ],
              ],
            ),
          ),
          if (!result.deleted &&
              !result.unlisted &&
              result.keyboards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '删除会在所有键盘隐藏该字词；若只想换掉首选，可点下方目标字选「固定在第一」',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({required this.title, required this.detail, this.detailColor});

  final String title;
  final String detail;
  final Color? detailColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: RheinmetallRuleDivider(),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    title,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    detail,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: detailColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CandidateLine extends StatelessWidget {
  const _CandidateLine({
    required this.row,
    required this.highlighted,
    required this.onTap,
  });

  final LookupCandidate row;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurfaceVariant;
    final tags = <Widget>[
      if (row.pinned) LookupTag('固定', color: cs.tertiary),
      if (row.deleted) LookupTag('删除', color: cs.error),
      if (row.learned) LookupTag('学习', color: cs.primary),
      if (row.builtIn && !row.single) LookupTag('内置', color: muted),
      if (row.imported) LookupTag('导入', color: muted),
      if (row.phrase) LookupTag('短语', color: muted),
    ];
    final trailing = row.single
        ? '单字'
        : row.weight != null
        ? row.weight.toString()
        : row.learned
        ? '新加'
        : '';
    return Opacity(
      key: ValueKey('lookup-candidate-${row.text}'),
      opacity: row.deleted ? 0.5 : 1,
      child: Material(
        color: highlighted
            ? cs.secondaryContainer.withValues(alpha: 0.5)
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 32,
                    child: Text(
                      row.rank?.toString() ?? '—',
                      style: TextStyle(color: muted),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          row.text,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            decoration: row.deleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        ...tags,
                      ],
                    ),
                  ),
                  Text(
                    trailing,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateActions extends StatelessWidget {
  const _CandidateActions({
    required this.row,
    required this.keyboard,
    required this.busy,
    required this.onPin,
    required this.onDelete,
    required this.onRestore,
    required this.onLookUp,
  });

  final LookupCandidate row;
  final LookupKeyboard keyboard;
  final bool busy;
  final ValueChanged<bool> onPin;
  final VoidCallback onDelete;
  final VoidCallback onRestore;
  final VoidCallback onLookUp;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('lookup-actions'),
      padding: const EdgeInsets.fromLTRB(48, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${keyboard.label} · ${keyboard.code}',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!row.deleted) ...[
                  if (row.pinned)
                    FilledButton.tonal(
                      onPressed: busy ? null : () => onPin(false),
                      child: const Text('取消固定'),
                    )
                  else
                    OutlinedButton(
                      onPressed: busy ? null : () => onPin(true),
                      child: const Text('固定在第一'),
                    ),
                  OutlinedButton(
                    onPressed: busy ? null : onDelete,
                    child: const Text('删除'),
                  ),
                ] else
                  FilledButton.tonal(
                    onPressed: busy ? null : onRestore,
                    child: const Text('恢复'),
                  ),
                OutlinedButton(
                  onPressed: busy ? null : onLookUp,
                  child: const Text('查词'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JapaneseDictionaryCard extends StatelessWidget {
  const _JapaneseDictionaryCard({
    required this.result,
    required this.filterMode,
    required this.onFilterChanged,
    required this.onSelectWord,
    required this.onCopyText,
  });

  final JapaneseLookupData result;
  final int filterMode;
  final ValueChanged<int> onFilterChanged;
  final ValueChanged<String> onSelectWord;
  final Future<void> Function(String label, String text) onCopyText;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final relatedAll = <JapaneseRelatedWord>[];
    final seenSurfaces = <String>{};
    for (final word in [
      ...result.readingMatches,
      ...result.prefixMatches,
      ...result.suffixMatches,
    ]) {
      if (seenSurfaces.add(word.surface)) relatedAll.add(word);
    }
    final shownWords =
        (filterMode == 1
                ? result.prefixMatches
                : filterMode == 2
                ? result.suffixMatches
                : relatedAll)
            .take(12)
            .toList();
    final exact = result.exactReading ?? '';
    return Container(
      key: const ValueKey('lookup-japanese-card'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                result.query,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  height: 1.15,
                ),
              ),
              if (exact.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 10, bottom: 3),
                  child: Text(
                    exact,
                    style: TextStyle(fontSize: 16, color: cs.primary),
                  ),
                ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: LookupTag('日语词典', color: cs.primary),
              ),
            ],
          ),
          if (exact.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () =>
                      onCopyText('日语读音', exact.split('/').first),
                  child: const Text('复制读音'),
                ),
                OutlinedButton(
                  onPressed: () => onCopyText('日语词条', result.query),
                  child: const Text('复制词条'),
                ),
              ],
            ),
          ],
          if (result.kanjiEntries.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '汉字信息',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            for (final entry in result.kanjiEntries)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: () => onSelectWord(entry.kanji),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              entry.kanji,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (entry.strokes > 0) ...[
                              const SizedBox(width: 8),
                              Text(
                                '${entry.strokes}画',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (entry.jlpt.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              LookupTag(entry.jlpt, color: cs.secondary),
                            ],
                          ],
                        ),
                        if (entry.onReadings.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '音读：${entry.onReadings}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        if (entry.kunReadings.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '训读：${entry.kunReadings}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        if (entry.meaning.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              entry.meaning,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.35,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          if (relatedAll.isNotEmpty) ...[
            if (result.prefixMatches.isNotEmpty ||
                result.suffixMatches.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  DictionaryFilterChip(
                    label: '全部',
                    selected: filterMode == 0,
                    onSelected: () => onFilterChanged(0),
                  ),
                  if (result.prefixMatches.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    DictionaryFilterChip(
                      label: '开头',
                      selected: filterMode == 1,
                      onSelected: () => onFilterChanged(1),
                    ),
                  ],
                  if (result.suffixMatches.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    DictionaryFilterChip(
                      label: '结尾',
                      selected: filterMode == 2,
                      onSelected: () => onFilterChanged(2),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final word in shownWords)
                  InkWell(
                    onTap: () => onSelectWord(word.surface),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            word.surface,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            ' ${word.reading.split('/').first}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
