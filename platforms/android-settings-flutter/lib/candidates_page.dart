import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/candidate.dart';

const _preeditStyles = <(String, String, String)>[
  ('bubble', '气泡', '浮在键盘上方，会挡住一点输入框'),
  ('line', '小标签', '贴着键盘上边，和拼音一样宽，不挡输入框'),
  ('block', '方块', '比小标签更高、字更大，不挡输入框'),
  ('strip', '整行', '键盘加高一行放拼音，和键盘连成一块。'),
];

const _preeditAligns = <(String, String)>[
  ('left', '靠左'),
  ('center', '居中'),
  ('right', '靠右'),
];

String _rightKeyName(String key) => switch (key) {
  'CLOSE' => '经典',
  'HIDE' => '右侧收起',
  _ => '默认',
};

class CandidatesPage extends StatefulWidget {
  const CandidatesPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<CandidatesPage> createState() => _CandidatesPageState();
}

class _CandidatesPageState extends State<CandidatesPage> {
  CandidateSettingsData? _data;
  Object? _loadError;
  final Map<String, double> _drafts = {};

  @override
  void initState() {
    super.initState();
    widget.host.setCandidateListener(_handleExternal);
    _load();
  }

  @override
  void dispose() {
    widget.host.setCandidateListener(null);
    super.dispose();
  }

  void _handleExternal(CandidateSettingsData data) {
    if (!mounted) return;
    setState(() {
      _data = data;
      _drafts.clear();
    });
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getCandidateSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadError = null;
        _drafts.clear();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _apply(Future<CandidateSettingsData> Function() action) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() {
        _data = data;
        _drafts.clear();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _drafts.clear());
      _showMessage('保存失败，请重试');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  double _value(String key, double fallback) => _drafts[key] ?? fallback;

  void _setDraft(String key, double value) {
    setState(() => _drafts[key] = value);
  }

  void _persistNumber(String name, double value) {
    setState(() => _drafts[name] = value);
    _apply(() => widget.host.setCandidateNumber(name, value));
  }

  void _toggle(String name, bool enabled) {
    _apply(() => widget.host.setCandidateToggle(name, enabled));
  }

  void _choice(String name, String value) {
    _apply(() => widget.host.setCandidateChoice(name, value));
  }

  void _content(String content) {
    _apply(() => widget.host.setCandidateCommentContent(content));
  }

  void _downloadGloss() {
    _apply(() => widget.host.downloadGlossDictionary());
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
                          '候选词',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // CANDIDATES',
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
                    child: _buildBody(context, data),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, CandidateSettingsData? data) {
    final cs = Theme.of(context).colorScheme;
    if (data == null) {
      if (_loadError != null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('读取失败', style: TextStyle(color: cs.error)),
              const SizedBox(height: 8),
              TextButton(onPressed: _load, child: const Text('重试')),
            ],
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _buildPreeditCard(context, data),
        const SizedBox(height: 14),
        _buildStyleCard(context, data),
        const SizedBox(height: 14),
        _buildButtonsCard(context, data),
        const SizedBox(height: 14),
        _buildCommentsCard(context, data),
      ],
    );
  }

  Widget _divider(ColorScheme cs) => Divider(
    height: 1,
    thickness: 0.6,
    color: cs.outlineVariant.withValues(alpha: 0.45),
  );

  Widget _sectionHeading(
    BuildContext context,
    String title,
    String subtitle,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreeditCard(BuildContext context, CandidateSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final location = data.inputTextLocation;
    final showPreview = data.showPreeditPreview;
    final style = data.preeditStyle;
    final opacity = _value('preeditBubbleOpacity', data.preeditBubbleOpacity);
    final styleDescription = _preeditStyles
        .firstWhere((item) => item.$1 == style, orElse: () => _preeditStyles.first)
        .$3;
    return RheinmetallCard(
      title: '拼音显示',
      code: 'MODULE // PREEDIT',
      children: [
        _sectionHeading(context, '编码显示', '未上屏的编码显示在哪里'),
        SizedBox(
          height: 136,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _CodeDisplayCard(
                  title: '显示在输入框',
                  showCodeInInputBox: true,
                  selected: location == 'input_box',
                  onTap: () => _choice('inputTextLocation', 'input_box'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CodeDisplayCard(
                  title: '显示在候选栏',
                  showCodeInInputBox: false,
                  selected: location == 'candidate_bar',
                  onTap: () => _choice('inputTextLocation', 'candidate_bar'),
                ),
              ),
            ],
          ),
        ),
        if (location == 'candidate_bar') ...[
          _divider(cs),
          _CandidateToggleRow(
            title: '显示拼音编辑栏',
            subtitle: '打字时显示拼音，部分方案可点按修改',
            value: showPreview,
            onChanged: (value) => _toggle('showPreeditPreview', value),
          ),
          if (showPreview) ...[
            _divider(cs),
            _sectionHeading(context, '拼音位置', ''),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final entry in _preeditStyles)
                      SizedBox(
                        width: width,
                        height: 128,
                        child: _PreeditStyleCard(
                          title: entry.$2,
                          style: entry.$1,
                          align: data.preeditAlign,
                          selected: style == entry.$1,
                          onTap: () => _choice('preeditStyle', entry.$1),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            Text(
              styleDescription,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            _sectionHeading(context, '拼音靠哪边', ''),
            SizedBox(
              height: 124,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < _preeditAligns.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _PreeditStyleCard(
                        title: _preeditAligns[i].$2,
                        style: style,
                        align: _preeditAligns[i].$1,
                        selected: data.preeditAlign == _preeditAligns[i].$1,
                        onTap: () =>
                            _choice('preeditAlign', _preeditAligns[i].$1),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (style != 'bubble') ...[
              _divider(cs),
              _CandidateToggleRow(
                title: '拼音显示改正后的读音',
                subtitle:
                    '首选是纠错来的词时，拼音换成改正后的读音，改动的字母标红。关掉时照打的字母显示',
                value: data.preeditLineCorrected,
                onChanged: (value) => _toggle('preeditLineCorrected', value),
              ),
            ],
            if (style == 'bubble') ...[
              _divider(cs),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '拼音气泡不透明度：${(opacity * 100).round()}%',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '调低更透明',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    Slider(
                      key: const ValueKey('candidate-bubble-opacity'),
                      value: opacity.clamp(0.2, 1.0),
                      min: 0.2,
                      max: 1.0,
                      divisions: 16,
                      onChanged: (value) => _setDraft(
                        'preeditBubbleOpacity',
                        (value * 20).round() / 20,
                      ),
                      onChangeEnd: (value) => _persistNumber(
                        'preeditBubbleOpacity',
                        (value * 20).round() / 20,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            _divider(cs),
            _CandidateToggleRow(
              title: '拼音显示声调',
              subtitle: "按首选字标调，如 jiù'shì'zhè'yàng，只改显示",
              value: data.preeditTones,
              onChanged: (value) => _toggle('preeditTones', value),
            ),
          ],
        ],
        _divider(cs),
        _CandidateToggleRow(
          title: '双拼编码显示全拼',
          subtitle: '编码显示成全拼，如 shuang pin',
          value: data.doublePinyinExpand,
          onChanged: (value) => _toggle('doublePinyinExpand', value),
        ),
        _divider(cs),
        _CandidateToggleRow(
          title: '显示纠错标记',
          subtitle: '在纠错候选旁显示改正后的拼音',
          value: data.showCorrectionMarks,
          onChanged: (value) => _toggle('showCorrectionMarks', value),
        ),
      ],
    );
  }

  Widget _buildStyleCard(BuildContext context, CandidateSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final sizeDraft = _value(
      'candidateTextSize',
      data.candidateTextSize.toDouble(),
    );
    final shownSp = sizeDraft.round();
    final pageDraft = _value('pageSize', data.pageSize.toDouble());
    return RheinmetallCard(
      title: '候选样式',
      code: 'MODULE // STYLE',
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          child: Row(
            children: [
              Text(
                '候选字大小',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$shownSp sp',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
              if (shownSp == 19) ...[
                const SizedBox(width: 6),
                Text(
                  '默认',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
              const Spacer(),
              TextButton(
                onPressed: shownSp == 19
                    ? null
                    : () => _persistNumber('candidateTextSize', 19),
                child: const Text('恢复默认'),
              ),
            ],
          ),
        ),
        _CandidateTextSizeCard(
          size: shownSp.toDouble(),
          emphasize: data.emphasizeSelected,
        ),
        const SizedBox(height: 10),
        Slider(
          key: const ValueKey('candidate-text-size'),
          value: sizeDraft.clamp(12, 44),
          min: 12,
          max: 44,
          divisions: 32,
          onChanged: (value) => _setDraft('candidateTextSize', value.roundToDouble()),
          onChangeEnd: (value) =>
              _persistNumber('candidateTextSize', value.roundToDouble()),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final mark in const ['12', '19 默认', '22', '33', '44'])
                Text(
                  mark,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '超过 22 时候选栏会变高',
          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
        ),
        _divider(cs),
        _CandidateToggleRow(
          title: '突出显示选中词',
          subtitle: '关闭后只用底色标出选中词',
          value: data.emphasizeSelected,
          onChanged: (value) => _toggle('emphasizeSelected', value),
        ),
        _divider(cs),
        _CandidateToggleRow(
          title: '候选词间距加宽',
          subtitle: '候选之间留宽一些，用竖线隔开',
          value: data.wideCandidateSpacing,
          onChanged: (value) => _toggle('wideCandidateSpacing', value),
        ),
        const SizedBox(height: 4),
        _CandidateSpacingLegend(wide: data.wideCandidateSpacing),
        const SizedBox(height: 8),
        _divider(cs),
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Row(
            children: [
              Text(
                '每页候选词数',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                data.swipeExpand ? '一屏' : '${pageDraft.round()} 个',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ],
          ),
        ),
        Slider(
          key: const ValueKey('candidate-page-size'),
          value: pageDraft.clamp(20, 50),
          min: 20,
          max: 50,
          divisions: 30,
          onChanged: data.swipeExpand
              ? null
              : (value) => _setDraft('pageSize', value.roundToDouble()),
          onChangeEnd: data.swipeExpand
              ? null
              : (value) =>
                    _persistNumber('pageSize', value.roundToDouble()),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 4),
          child: Text(
            data.swipeExpand
                ? '已开启「左右滑展开候选」，每页显示的数量由候选栏宽度决定。滑至末尾后继续拖动可展开全部候选。关闭后可自定义每页数量。'
                : '下次打字时生效',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: cs.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButtonsCard(BuildContext context, CandidateSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final rightKey = data.rightKey;
    final rightKeyCloses = rightKey == 'CLOSE';
    final locked = rightKey != 'EXPAND';
    final lockMessage = locked
        ? '「${_rightKeyName(rightKey)}」仅支持滑动展开候选。请将「${_rightKeyName(rightKey)}」改为「默认」，再关闭此选项。'
        : null;
    final threshold = _value(
      'pullThresholdDp',
      data.pullThresholdDp,
    ).clamp(16, 64).toDouble();
    final normalizedThreshold =
        ((threshold.clamp(16, 64) + 2) / 4).floorToDouble() * 4;
    return RheinmetallCard(
      title: '候选栏按钮',
      code: 'MODULE // BUTTONS',
      children: [
        const SizedBox(height: 4),
        for (final mode in const ['EXPAND', 'CLOSE', 'HIDE']) ...[
          _CandidateModeCard(
            mode: mode,
            name: _rightKeyName(mode),
            selected: rightKey == mode,
            onTap: () => _choice('rightKey', mode),
          ),
          const SizedBox(height: 10),
        ],
        _divider(cs),
        _CandidateToggleRow(
          title: '左右滑展开候选',
          subtitle: '滑至末尾后继续拖动可展开，向左或向右滑动可收起',
          value: data.swipeExpand,
          onChanged: locked ? null : (value) => _toggle('swipeExpand', value),
          lockMessage: lockMessage,
        ),
        if (data.swipeExpand) ...[
          _divider(cs),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '左右滑展开距离',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${normalizedThreshold.round()} dp',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                      ),
                    ),
                    if (normalizedThreshold == 48) ...[
                      const SizedBox(width: 6),
                      Text(
                        '默认',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const Spacer(),
                    TextButton(
                      onPressed: normalizedThreshold == 48
                          ? null
                          : () => _persistNumber('pullThresholdDp', 48),
                      child: const Text('恢复默认'),
                    ),
                  ],
                ),
                Text(
                  '拉出这么远松手就展开或收起，越小越灵敏，越大越不易误触',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                Slider(
                  key: const ValueKey('candidate-pull-threshold'),
                  value: normalizedThreshold.clamp(16, 64),
                  min: 16,
                  max: 64,
                  divisions: 12,
                  onChanged: (value) => _setDraft(
                    'pullThresholdDp',
                    (value / 4).roundToDouble() * 4,
                  ),
                  onChangeEnd: (value) => _persistNumber(
                    'pullThresholdDp',
                    (value / 4).roundToDouble() * 4,
                  ),
                ),
              ],
            ),
          ),
        ],
        _divider(cs),
        _CandidateToggleRow(
          title: '拖选长句片段重新选词',
          subtitle:
              '首选词达到 5 个字时，长按并横向拖动可选中片段重新选词。长按不拖动可固定或删除。全拼和双拼的 26 键、14 键及自建布局（含十八键等合并键布局）支持上滑后左右滑动修改单字。九键全拼完整输入后，可上滑选择同音字，点击整句确认，按退格取消。',
          value: data.sentenceDragEdit,
          onChanged: (value) => _toggle('sentenceDragEdit', value),
        ),
        if (!rightKeyCloses) ...[
          _divider(cs),
          _CandidateToggleRow(
            title: '显示 ‹ 取消键',
            subtitle: '',
            value: data.showCandidateCancel,
            onChanged: (value) => _toggle('showCandidateCancel', value),
          ),
          _divider(cs),
          _CandidateToggleRow(
            title: '关联想用 ⊗',
            subtitle: '联想时在候选栏左侧显示 ⊗，点击可关闭联想。隐藏取消键时仍显示此按钮。',
            value: data.associationCancelCross,
            onChanged: (value) => _toggle('associationCancelCross', value),
          ),
        ],
        if (rightKey == 'EXPAND')
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              '默认关闭。开启后仍保留右侧的 ▾ 按钮。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _buildCommentsCard(BuildContext context, CandidateSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final commentMode = data.commentMode;
    final content = data.commentContent;
    return RheinmetallCard(
      title: '注释',
      code: 'MODULE // COMMENTS',
      children: [
        _sectionHeading(context, '候选注释', '自动：宽时显示，窄时隐藏'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < const ['AUTO', 'SHOW', 'HIDE'].length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _IllustratedChoiceCard(
                  title: switch (i) {
                    0 => '自动',
                    1 => '显示',
                    _ => '隐藏',
                  },
                  selected: commentMode == const ['AUTO', 'SHOW', 'HIDE'][i],
                  onTap: () => _choice(
                    'commentMode',
                    const ['AUTO', 'SHOW', 'HIDE'][i],
                  ),
                  child: _CommentModeIllustration(
                    mode: const ['AUTO', 'SHOW', 'HIDE'][i],
                  ),
                ),
              ),
            ],
          ],
        ),
        if (commentMode != 'HIDE') ...[
          _divider(cs),
          _CandidateToggleRow(
            title: '手写候选显示五笔编码',
            subtitle: '用五笔方案时，手写候选显示五笔编码',
            value: data.handwritingWubiHints,
            onChanged: (value) => _toggle('handwritingWubiHints', value),
          ),
          _divider(cs),
          _sectionHeading(
            context,
            '候选注释内容',
            '释义：中文候选显示英文，英文候选显示中文；辅助码：显示形码表或方案编码提示',
          ),
          if (content == 'GLOSS') _GlossStatus(data: data.gloss, onDownload: _downloadGloss),
          if (content == 'AUX_CODE')
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Text(
                data.shapeCodeTitle != null
                    ? '当前使用「${data.shapeCodeTitle}」标注候选编码（可在「辅助码 → 形码表」切换）'
                    : '未选内置形码表时保留方案自带注释（含 helpcode / hint）；也可在「辅助码 → 形码表」选用自然码或小鹤形码',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < const ['PINYIN', 'GLOSS', 'AUX_CODE'].length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _IllustratedChoiceCard(
                    title: switch (i) {
                      0 => '拼音',
                      1 => '释义',
                      _ => '辅助码',
                    },
                    selected: content == const ['PINYIN', 'GLOSS', 'AUX_CODE'][i],
                    onTap: () => _content(const ['PINYIN', 'GLOSS', 'AUX_CODE'][i]),
                    child: _CommentContentIllustration(content: const ['PINYIN', 'GLOSS', 'AUX_CODE'][i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _CandidateToggleRow extends StatelessWidget {
  const _CandidateToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.lockMessage,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? lockMessage;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = onChanged == null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
                if (lockMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    lockMessage!,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: cs.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          IgnorePointer(
            ignoring: locked,
            child: RheinmetallSwitch(
              value: value,
              onChanged: onChanged,
              semanticLabel: title,
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeDisplayCard extends StatelessWidget {
  const _CodeDisplayCard({
    required this.title,
    required this.showCodeInInputBox,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool showCodeInInputBox;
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
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: cs.outlineVariant,
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.centerLeft,
                      child: showCodeInInputBox
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    'ZIME shu ru fa',
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 12,
                                  color: cs.primary,
                                ),
                              ],
                            )
                          : null,
                    ),
                    const Spacer(),
                    if (!showCodeInInputBox)
                      Text(
                        'shu ru fa',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 9,
                          color: cs.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '输入法',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: cs.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '力学',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreeditStyleCard extends StatelessWidget {
  const _PreeditStyleCard({
    required this.title,
    required this.style,
    required this.align,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String style;
  final String align;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final app = cs.surfaceContainerHighest;
    final keyboard = Color.lerp(app, cs.onSurface, 0.22)!;
    final bubble = style == 'bubble';
    final strip = style == 'strip';
    final block = style == 'block';
    final alignment = switch (align) {
      'right' => Alignment.centerRight,
      'center' => Alignment.center,
      _ => Alignment.centerLeft,
    };
    final tabHeight = block
        ? 16.0
        : bubble
        ? 16.0
        : 11.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  color: app,
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: cs.outlineVariant,
                            width: 0.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!strip)
                              Align(
                                alignment: alignment,
                                child: Container(
                                  height: tabHeight,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bubble ? cs.surface : keyboard,
                                    borderRadius: BorderRadius.circular(
                                      bubble ? 4 : 2,
                                    ),
                                    border: bubble
                                        ? Border.all(
                                            color: cs.outlineVariant,
                                            width: 0.5,
                                          )
                                        : null,
                                  ),
                                  child: Text(
                                    "shu'ru'fa",
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: block ? 10 : 8,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                            Container(
                              decoration: BoxDecoration(
                                color: keyboard,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                              padding: const EdgeInsets.all(3),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (strip)
                                    Text(
                                      "shu'ru'fa",
                                      maxLines: 1,
                                      textAlign: switch (align) {
                                        'right' => TextAlign.right,
                                        'center' => TextAlign.center,
                                        _ => TextAlign.left,
                                      },
                                      style: TextStyle(
                                        fontSize: 8,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cs.primary.withValues(
                                            alpha: 0.15,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            3,
                                          ),
                                        ),
                                        child: Text(
                                          '输入法',
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.w600,
                                            color: cs.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '力学',
                                        style: TextStyle(
                                          fontSize: 8,
                                          color: cs.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      for (var i = 0; i < 6; i++) ...[
                                        if (i > 0) const SizedBox(width: 2),
                                        Expanded(
                                          child: Container(
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: cs.surface,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CandidateTextSizeCard extends StatelessWidget {
  const _CandidateTextSizeCard({required this.size, required this.emphasize});

  final double size;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'shu ru fa',
            style: TextStyle(
              fontSize: 10,
              color: cs.onSurface.withValues(alpha: 0.6),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '输入法',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: size,
                    fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
                    color: emphasize ? cs.primary : cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '力学',
                maxLines: 1,
                style: TextStyle(fontSize: size, color: cs.onSurface),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CandidateSpacingLegend extends StatelessWidget {
  const _CandidateSpacingLegend({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const words = ['你', '尼', '泥', '拟', '逆'];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < words.length; i++) ...[
            if (i > 0 && wide)
              SizedBox(
                width: 22,
                child: Center(
                  child: Container(
                    width: 1,
                    height: 12,
                    color: cs.onSurface.withValues(alpha: 0.2),
                  ),
                ),
              )
            else if (i > 0)
              const SizedBox(width: 10),
            Text(
              words[i],
              style: TextStyle(
                fontSize: 13,
                fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400,
                color: i == 0 ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CandidateModeCard extends StatelessWidget {
  const _CandidateModeCard({
    required this.mode,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String mode;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  String get _tag => switch (mode) {
    'CLOSE' => '适合全面屏手势',
    'HIDE' => '适合全面屏，随时收键盘',
    _ => '适合三键导航',
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: selected ? cs.primary : cs.onSurface,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _sampleStrip(context, left: mode != 'CLOSE', right: switch (mode) {
              'CLOSE' => Icons.close,
              _ => Icons.keyboard_arrow_down,
            }),
            if (mode == 'CLOSE') ...[
              const SizedBox(height: 6),
              _toolbarSample(context),
            ],
            const SizedBox(height: 6),
            ..._captions(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _captions(BuildContext context) {
    return switch (mode) {
      'CLOSE' => [
        _ModeCaption(where: '右边 ×', what: '关候选、关联想，同一处再点收键盘'),
        _ModeCaption(where: '左右拉', what: '展开更多候选'),
      ],
      'HIDE' => [
        _ModeCaption(where: '左边 ‹', what: '取消输入、关掉联想'),
        _ModeCaption(where: '右边 ⌄', what: '随时收起键盘'),
        _ModeCaption(where: '左右拉', what: '展开更多候选'),
      ],
      _ => [
        _ModeCaption(where: '左边 ‹', what: '取消输入、关掉联想'),
        _ModeCaption(where: '右边 ▾', what: '展开更多候选'),
      ],
    };
  }

  Widget _sampleStrip(
    BuildContext context, {
    required bool left,
    required IconData right,
  }) {
    final cs = Theme.of(context).colorScheme;
    const words = ['测试', '测是', '侧视', '侧室', '策士', '测'];
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          if (left)
            SizedBox(
              width: 28,
              child: Icon(Icons.chevron_left, size: 20, color: cs.onSurface),
            )
          else
            const SizedBox(width: 4),
          Expanded(
            child: ClipRect(
              child: Row(
                children: [
                  for (var i = 0; i < words.length; i++) ...[
                    if (i > 0)
                      Container(
                        width: 1,
                        height: 14,
                        color: cs.onSurface.withValues(alpha: 0.16),
                      ),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: i == 0
                              ? cs.primary.withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          words[i],
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: i == 0
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: i == 0 ? cs.primary : cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(
            width: 28,
            child: Icon(right, size: 20, color: cs.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _toolbarSample(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Center(
              child: Text(
                'ZIME',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: cs.onSurface.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 28,
            child: Icon(
              Icons.keyboard_arrow_down,
              size: 20,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeCaption extends StatelessWidget {
  const _ModeCaption({required this.where, required this.what});

  final String where;
  final String what;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 3, left: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: Text(
              where,
              style: TextStyle(
                fontSize: 12.5,
                color: cs.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              what,
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IllustratedChoiceCard extends StatelessWidget {
  const _IllustratedChoiceCard({
    required this.title,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          children: [
            SizedBox(height: 52, child: child),
            const SizedBox(height: 4),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentModeIllustration extends StatelessWidget {
  const _CommentModeIllustration({required this.mode});

  final String mode;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget strip({required bool withComments, required bool narrow}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(3),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '你好',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
              if (withComments)
                Text(
                  ' nǐ hǎo',
                  style: TextStyle(
                    fontSize: 8,
                    color: cs.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              if (!narrow) ...[
                const SizedBox(width: 6),
                Text('拟好', style: TextStyle(fontSize: 11, color: cs.onSurface)),
                if (withComments)
                  Text(
                    ' nǐ hǎo',
                    style: TextStyle(
                      fontSize: 8,
                      color: cs.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
              ],
            ],
          ),
        ),
      );
    }

    return switch (mode) {
      'SHOW' => Align(alignment: Alignment.center, child: strip(withComments: true, narrow: false)),
      'HIDE' => Align(alignment: Alignment.center, child: strip(withComments: false, narrow: false)),
      _ => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            strip(withComments: true, narrow: false),
            const SizedBox(height: 4),
            Align(alignment: Alignment.centerLeft, child: SizedBox(width: 80, child: strip(withComments: false, narrow: true))),
          ],
        ),
    };
  }
}

class _CommentContentIllustration extends StatelessWidget {
  const _CommentContentIllustration({required this.content});

  final String content;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pairs = switch (content) {
      'GLOSS' => const [('你好', ' hello'), ('apple', ' 苹果')],
      'AUX_CODE' => const [('好', ' nz'), ('我', ' pd')],
      _ => const [('你好', ' nǐ hǎo'), ('苹果', ' píng guǒ')],
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < pairs.length; i++) ...[
          if (i > 0) const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(3),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    pairs[i].$1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400,
                      color: i == 0 ? cs.primary : cs.onSurface,
                    ),
                  ),
                  Text(
                    pairs[i].$2,
                    style: TextStyle(
                      fontSize: 8,
                      color: cs.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GlossStatus extends StatelessWidget {
  const _GlossStatus({required this.data, required this.onDownload});

  final CandidateGlossState data;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (data.installed) return const SizedBox.shrink();
    final downloading = data.downloading;
    final error = data.error;
    final message = downloading
        ? (data.progress > 0
              ? '正在下载释义词典 ${(data.progress * 100).toInt()}%…'
              : '正在下载释义词典…')
        : (error != null
              ? '释义词典下载失败：$error'
              : '释义词典还没下载(约 ${data.size})。');
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: downloading ? cs.onSurfaceVariant : cs.error,
              ),
            ),
          ),
          if (!downloading) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onDownload,
              child: Text(error != null ? '重试' : '下载'),
            ),
          ],
        ],
      ),
    );
  }
}
