import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'dictionary_settings_page.dart';
import 'models/language_input_settings.dart';

class ChineseInputSettingsPage extends StatelessWidget {
  const ChineseInputSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  Widget build(BuildContext context) {
    return _LanguageInputPage(
      host: host,
      kind: 'chinese',
      title: '中文输入',
      code: 'ZIME // CHINESE INPUT',
      builder: _buildChinese,
    );
  }
}

class EnglishInputSettingsPage extends StatelessWidget {
  const EnglishInputSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  Widget build(BuildContext context) {
    return _LanguageInputPage(
      host: host,
      kind: 'english',
      title: '英文输入',
      code: 'ZIME // ENGLISH INPUT',
      builder: _buildEnglish,
    );
  }
}

class JapaneseInputSettingsPage extends StatelessWidget {
  const JapaneseInputSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  Widget build(BuildContext context) {
    return _LanguageInputPage(
      host: host,
      kind: 'japanese',
      title: '日语输入',
      code: 'ZIME // JAPANESE INPUT',
      builder: (context, data, actions) => _buildJapanese(
        context,
        data,
        actions,
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DictionarySettingsPage(host: host),
          ),
        ),
      ),
    );
  }
}

class _InputActions {
  const _InputActions({
    required this.busy,
    required this.setBool,
    required this.setValue,
  });

  final bool busy;
  final Future<void> Function(String name, bool value, {bool optimistic})
  setBool;
  final Future<void> Function(String name, String value) setValue;
}

class _LanguageInputPage extends StatefulWidget {
  const _LanguageInputPage({
    required this.host,
    required this.kind,
    required this.title,
    required this.code,
    required this.builder,
  });

  final SettingsHost host;
  final String kind;
  final String title;
  final String code;
  final Widget Function(
    BuildContext context,
    LanguageInputSettingsData data,
    _InputActions actions,
  )
  builder;

  @override
  State<_LanguageInputPage> createState() => _LanguageInputPageState();
}

class _LanguageInputPageState extends State<_LanguageInputPage> {
  LanguageInputSettingsData? _data;
  Object? _loadError;
  bool _loading = true;
  bool _busy = false;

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
      final data = await widget.host.getLanguageInputSettings(widget.kind);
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

  Future<void> _setBool(
    String name,
    bool value, {
    bool optimistic = true,
  }) async {
    if (_busy) return;
    final previous = _data;
    if (previous == null) return;
    setState(() {
      _busy = true;
      if (optimistic) _data = previous.copyWithToggle(name, value);
    });
    try {
      final updated = await widget.host.setLanguageInputSetting(
        widget.kind,
        name,
        value,
      );
      if (!mounted) return;
      setState(() {
        _data = updated;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _data = previous;
        _busy = false;
      });
      _showFailure(error);
    }
  }

  Future<void> _setValue(String name, String value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.host.setLanguageInputSetting(
        widget.kind,
        name,
        value,
      );
      if (!mounted) return;
      setState(() {
        _data = updated;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showFailure(error);
    }
  }

  void _showFailure(Object error) {
    if (!mounted) return;
    final message =
        error is PlatformException && error.message?.isNotEmpty == true
        ? error.message!
        : '保存失败，请重试';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: widget.title,
      code: widget.code,
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final data = _data;
    if (_loadError != null || data == null) {
      return RheinmetallLoadError(
        message: '加载${widget.title}设置失败',
        onRetry: _load,
      );
    }
    final actions = _InputActions(
      busy: _busy,
      setBool: _setBool,
      setValue: _setValue,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [widget.builder(context, data, actions)],
    );
  }
}

Widget _buildChinese(
  BuildContext context,
  LanguageInputSettingsData data,
  _InputActions actions,
) {
  final children = <Widget>[];
  void toggle(
    String name,
    IconData icon,
    String title,
    String subtitle, {
    String? note,
    bool Function()? locked,
    String? lockMessage,
    Widget? legend,
  }) {
    final lock = locked?.call() == true ? lockMessage : null;
    children.add(
      RheinmetallSwitchTile(
        key: ValueKey('lang-toggle-$name'),
        secondary: Icon(
          icon,
          size: 19,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        note: lock,
        semanticLabel: title,
        value: data.enabled(name),
        onChanged: actions.busy || lock != null
            ? null
            : (value) => actions.setBool(name, value),
      ),
    );
    if (legend != null) children.add(legend);
  }

  void divider() => children.add(const RheinmetallRuleDivider());

  if (data.hasCylm) {
    toggle('cylmLongAlternative', Icons.translate, '全拼长句备选', '打长句时多给一个整句候选');
    divider();
  }
  toggle('traditionalOutput', Icons.translate, '繁体输出', '候选和上屏都用繁体字');
  divider();
  toggle(
    'rareCharacters',
    Icons.font_download_outlined,
    '生僻字',
    '在常用字后面给出中文生僻字',
    legend: _CandidateLegend(
      code: 'chan',
      words: const ['缠', '馋', '产'],
      extra: '瀺',
      on: data.enabled('rareCharacters'),
      skipped: true,
    ),
  );
  divider();
  toggle(
    'japaneseKanji',
    Icons.font_download_outlined,
    '日文汉字',
    '在中文字后面给出日本用字和人名地名',
    legend: _CandidateLegend(
      code: 'ze',
      words: const ['泽', '则', '责'],
      extra: '沢',
      on: data.enabled('japaneseKanji'),
      skipped: true,
    ),
  );
  divider();
  toggle(
    'koreanHanja',
    Icons.font_download_outlined,
    '韩文汉字',
    '在中文字后面给出韩国自造的汉字',
    legend: _CandidateLegend(
      code: 'jia',
      words: const ['家', '加', '假'],
      extra: '乫',
      on: data.enabled('koreanHanja'),
      skipped: true,
    ),
  );
  divider();
  toggle(
    'cantoneseCharacters',
    Icons.font_download_outlined,
    '粤语字',
    '在中文字后面给出粤语用字',
    legend: _CandidateLegend(
      code: 'qu',
      words: const ['去', '区', '取'],
      extra: '佢',
      on: data.enabled('cantoneseCharacters'),
      skipped: true,
    ),
  );
  divider();
  toggle(
    'mixedAutoSpace',
    Icons.space_bar,
    '中英自动加空格',
    '候选里中文和英文、数字相接时自动留空格，如 B站 → B 站、用 AI 写',
  );
  divider();
  toggle(
    'calculator',
    Icons.functions,
    '行内计算器',
    '打 cC 后接算式，如 cC1+2*3，候选直接给出计算结果',
  );
  divider();
  final now = DateTime.now();
  final nowText =
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  toggle(
    'datetimeCandidates',
    Icons.schedule,
    '时间日期候选',
    '打“时间”“日期”“星期”时给出当前时间，首栏最多一个、最早排第三，其余格式在展开页',
    legend: _CandidateLegend(
      code: 'shijian',
      words: const ['时间', '事件'],
      extra: nowText,
      on: data.enabled('datetimeCandidates'),
    ),
  );
  divider();
  toggle(
    'candidateEmoji',
    Icons.emoji_emotions_outlined,
    '候选里显示表情',
    '给出对应的表情，最多一个、最早排第三，长按换肤色',
    legend: _CandidateLegend(
      code: 'kaixin',
      words: const ['开心', '凯欣'],
      extra: '😄',
      on: data.enabled('candidateEmoji'),
    ),
  );
  divider();
  toggle(
    'symbolNames',
    Icons.functions,
    '打符号名出符号',
    '打符号名时给出符号，如 加号 +、平方 ²',
    legend: _CandidateLegend(
      code: 'sheshidu',
      words: const ['摄氏度'],
      extra: '℃',
      on: data.enabled('symbolNames'),
    ),
  );
  divider();
  toggle(
    'chemicalFormulas',
    Icons.science_outlined,
    '化学式',
    '打物质名时给出化学式，如 硫酸亚铁 FeSO₄',
    legend: _CandidateLegend(
      code: 'liusuanyatie',
      words: const ['硫酸亚铁'],
      extra: 'FeSO₄',
      on: data.enabled('chemicalFormulas'),
    ),
  );
  divider();
  toggle(
    'greekLetters',
    Icons.functions,
    '希腊字母',
    '打 xita、pi、alpha 时给出 θ、π、α',
    legend: _CandidateLegend(
      code: 'pi',
      words: const ['批', '皮'],
      extra: 'π',
      on: data.enabled('greekLetters'),
    ),
  );

  final supportFull = data.supportFullPinyin;
  final supportDouble = data.supportDoublePinyin;
  final supportNine = data.supportNineKey;
  final neighbor = data.enabled('neighborCorrection');
  final doubleCorrection = data.enabled('doublePinyinCorrection');
  final anyKeyboardLock = !(supportFull || supportDouble || supportNine)
      ? '只用于 26 键全拼、双拼、九键'
      : null;
  final fullOrDoubleLock = !(supportFull || supportDouble)
      ? '只用于 26 键全拼、双拼'
      : null;
  final needsNeighbor = neighbor ? null : '要先打开「邻键纠错」';

  final typoChildren = <Widget>[
    _SectionIntro(
      text: '打错时也给出想打的词，原来的候选还在',
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
    ),
    _ToggleOnly(
      key: const ValueKey('lang-toggle-neighborCorrection'),
      icon: Icons.spellcheck,
      title: '邻键纠错',
      subtitle: '按到旁边的键时也能出想打的词',
      note: anyKeyboardLock,
      value: neighbor,
      busy: actions.busy,
      onChanged: anyKeyboardLock == null
          ? (value) => actions.setBool('neighborCorrection', value)
          : null,
    ),
    if (neighbor && (supportFull || (supportDouble && doubleCorrection))) ...[
      _TypoStrengthSlider(
        key: const ValueKey('typo-lead-strength'),
        title: '邻键纠错强度',
        description: '越保守，纠正的词越少排到第一',
        options: data.leadOptions,
        current: data.typoLead,
        effect: data.leadText,
        onSelected: (value) => actions.setValue('typoLead', value),
      ),
    ],
    if (data.showDoublePinyinCorrection) ...[
      const RheinmetallRuleDivider(),
      _ToggleOnly(
        key: const ValueKey('lang-toggle-doublePinyinCorrection'),
        icon: Icons.spellcheck,
        title: '双拼邻键纠错',
        subtitle: '双拼按到旁边的键时也能出想打的词',
        note: needsNeighbor,
        value: doubleCorrection,
        busy: actions.busy,
        onChanged: needsNeighbor == null
            ? (value) => actions.setBool('doublePinyinCorrection', value)
            : null,
      ),
    ],
    for (final typo in const [
      (
        'typoTransposition',
        '顺序纠错',
        '两个字母打反也能出想打的词，如 shenem 出“什么”',
        'transposition',
        false,
      ),
      ('typoExtra', '多键纠错', '多按了一个键也能出想打的词，如 woomen 出“我们”', 'extra', false),
      (
        'typoOmission',
        '漏键纠错',
        '漏打一个字母也能出想打的词，如 chengong 出“成功”',
        'omission',
        true,
      ),
    ]) ...[
      const RheinmetallRuleDivider(),
      Builder(
        builder: (context) {
          final lock = fullOrDoubleLock ?? (typo.$5 ? null : needsNeighbor);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ToggleOnly(
                key: ValueKey('lang-toggle-${typo.$1}'),
                icon: Icons.spellcheck,
                title: typo.$2,
                subtitle: typo.$3,
                note: lock,
                value: data.enabled(typo.$1),
                busy: actions.busy,
                onChanged: lock == null
                    ? (value) => actions.setBool(typo.$1, value)
                    : null,
              ),
              if (data.typoEffects[typo.$4] != null)
                _EffectNote(
                  key: ValueKey('typo-effect:${typo.$4}'),
                  text: data.typoEffects[typo.$4]!,
                ),
            ],
          );
        },
      ),
    ],
    if (supportNine) ...[
      const RheinmetallRuleDivider(),
      _ToggleOnly(
        key: const ValueKey('lang-toggle-t9TypingCorrection'),
        icon: Icons.spellcheck,
        title: '九键打字时纠错',
        subtitle: '按到旁边的键、多按一下，不用停下就纠回',
        value: data.enabled('t9TypingCorrection'),
        busy: actions.busy,
        onChanged: (value) => actions.setBool('t9TypingCorrection', value),
      ),
      const RheinmetallRuleDivider(),
      _TypoStrengthSlider(
        key: const ValueKey('typo-t9-strength'),
        title: '九键纠错强度',
        description: '九键停顿后给出纠正的多少',
        options: data.digitOptions,
        current: data.typoDigit,
        effect: data.digitText,
        onSelected: (value) => actions.setValue('typoDigit', value),
      ),
    ],
    if (data.typoSummary.isNotEmpty) ...[
      const RheinmetallRuleDivider(),
      Padding(
        key: const ValueKey('typo-effect-summary'),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '当前设置的效果',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 3),
            for (final line in data.typoSummary)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  line,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  ];

  final fuzzyChildren = <Widget>[
    _SectionIntro(
      text: '九键左栏会合并同键近音读法，点对应音节就能同时选模糊音候选。',
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
    ),
    Builder(
      builder: (context) {
        final anyFuzzy = data.fuzzyItems.any((item) => item.enabled);
        final lock = anyFuzzy ? null : '下面至少开一组才起作用';
        return _ToggleOnly(
          key: const ValueKey('lang-toggle-fuzzyT9Digits'),
          icon: Icons.hearing,
          title: '九键按数字也模糊',
          subtitle: '九键按数字时也用下面开着的模糊音，开得越多越慢',
          note: lock,
          value: data.enabled('fuzzyT9Digits'),
          busy: actions.busy,
          onChanged: lock == null
              ? (value) => actions.setBool('fuzzyT9Digits', value)
              : null,
        );
      },
    ),
    if (data.usingNineKey &&
        (!data.usingDoublePinyin || data.enabled('fuzzyDoublePinyin')) &&
        !data.enabled('fuzzyT9Digits') &&
        data.fuzzyItems.any((item) => item.enabled))
      _HintText(
        key: const ValueKey('fuzzy-nine-key-hint'),
        text: '现在点左栏才会合并近音。打开后，直接按数字也会列出近音词。',
      ),
    if (!data.enabled('fuzzyDoublePinyin')) ...[
      const RheinmetallRuleDivider(),
      _ToggleOnly(
        key: const ValueKey('lang-toggle-fuzzyDoublePinyin'),
        icon: Icons.hearing,
        title: '模糊音也用于双拼',
        subtitle: '双拼也用下面的模糊音',
        value: data.enabled('fuzzyDoublePinyin'),
        busy: actions.busy,
        onChanged: (value) => actions.setBool('fuzzyDoublePinyin', value),
      ),
      if (data.usingDoublePinyin && !data.enabled('fuzzyDoublePinyin'))
        _HintText(
          key: const ValueKey('fuzzy-double-pinyin-hint'),
          text: '打开上面的开关后，双拼才用模糊音',
        ),
    ],
    for (final item in data.fuzzyItems) ...[
      const RheinmetallRuleDivider(),
      RheinmetallSwitchTile(
        key: ValueKey('lang-toggle-fuzzy:${item.id}'),
        secondary: Icon(
          Icons.hearing,
          size: 19,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(item.title),
        subtitle: Text(item.example),
        semanticLabel: item.title,
        value: item.enabled,
        onChanged: actions.busy
            ? null
            : (value) =>
                  actions.setBool('fuzzy:${item.id}', value, optimistic: false),
      ),
    ],
  ];

  return Column(
    children: [
      RheinmetallCard(
        title: '中文输出',
        code: 'MODULE // CHINESE OUTPUT',
        children: children,
      ),
      const SizedBox(height: 14),
      RheinmetallCard(
        title: '拼音纠错',
        code: 'MODULE // TYPO CORRECTION',
        children: typoChildren,
      ),
      const SizedBox(height: 14),
      RheinmetallCard(
        title: '模糊音',
        code: 'MODULE // FUZZY PINYIN',
        children: fuzzyChildren,
      ),
    ],
  );
}

Widget _buildEnglish(
  BuildContext context,
  LanguageInputSettingsData data,
  _InputActions actions,
) {
  final children = <Widget>[];
  void toggle(
    String name,
    IconData icon,
    String title,
    String subtitle, {
    Widget? legend,
  }) {
    children.add(
      RheinmetallSwitchTile(
        key: ValueKey('lang-toggle-$name'),
        secondary: Icon(
          icon,
          size: 19,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        semanticLabel: title,
        value: data.enabled(name),
        onChanged: actions.busy
            ? null
            : (value) => actions.setBool(name, value),
      ),
    );
    if (legend != null) children.add(legend);
  }

  void divider() => children.add(const RheinmetallRuleDivider());

  toggle('addressFieldsEnglish', Icons.link, '网址、邮箱框自动切英文', '在网址和邮箱输入框里自动用英文');
  divider();
  toggle(
    'leaveEnglishOnOpen',
    Icons.translate,
    '打开键盘时退出英文',
    '换输入框或回到应用时，从英文切回中文等原来的语言',
  );
  divider();
  toggle(
    'englishAutoSpace',
    Icons.space_bar,
    '选词后自动加空格',
    '英文选词后自动加一个空格',
    legend: _AutoSpaceLegend(
      label: '点 world',
      before: 'hello world',
      after: '|',
      on: data.enabled('englishAutoSpace'),
    ),
  );
  divider();
  toggle('directWordCompletion', Icons.translate, '英文补全建议', '按已打字母补全英文等单词');
  divider();
  toggle('englishNextWord', Icons.translate, '英文下一词', '按空格后提示下一个英文单词');
  divider();
  toggle(
    'englishPunctuationSpace',
    Icons.space_bar,
    '标点后自动加空格',
    '英文打 , . ? ! 后自动加一个空格',
    legend: _AutoSpaceLegend(
      label: '打 ,',
      before: 'Hello,',
      after: '|',
      on: data.enabled('englishPunctuationSpace'),
    ),
  );
  divider();
  toggle(
    'englishTypoCorrection',
    Icons.spellcheck,
    '拼错时给正确的词',
    '按键盘上的键距给改对的词，如 fime → fine、thankyou → thank you；只进候选栏，空格照旧',
  );
  divider();
  toggle(
    'englishCapitalI',
    Icons.font_download_outlined,
    '单独的 i 改成 I',
    '句中单独打的 i 按空格时改成 I',
  );
  divider();
  toggle(
    'emailSuffixes',
    Icons.alternate_email,
    '打 @ 时给邮箱后缀',
    '打 @ 后给出 gmail.com 等常用后缀',
    legend: _EmailSuffixLegend(on: data.enabled('emailSuffixes')),
  );

  return RheinmetallCard(
    title: '英文输入',
    code: 'MODULE // ENGLISH INPUT',
    children: children,
  );
}

Widget _buildJapanese(
  BuildContext context,
  LanguageInputSettingsData data,
  _InputActions actions,
  VoidCallback onOpenLookup,
) {
  final cs = Theme.of(context).colorScheme;
  final directKana = data.enabled('directKana');
  final directKatakana = data.enabled('directKatakana');
  Widget toggle(
    String name,
    IconData icon,
    String title,
    String subtitle, {
    String? note,
  }) {
    return RheinmetallSwitchTile(
      key: ValueKey('lang-toggle-$name'),
      secondary: Icon(icon, size: 19, color: cs.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      note: note,
      semanticLabel: title,
      value: data.enabled(name),
      onChanged: actions.busy ? null : (value) => actions.setBool(name, value),
    );
  }

  final kanaCard = RheinmetallCard(
    title: '假名输入',
    code: 'MODULE // KANA',
    children: [
      toggle(
        'directKana',
        Icons.translate,
        '假名输入直出',
        '假名键与日语 26 键直接输出假名，不经过汉字转换（适合查词与纯假名场景）',
      ),
      const RheinmetallRuleDivider(),
      toggle(
        'directKatakana',
        Icons.translate,
        '假名直出默认片假名',
        '开启后直出片假名（アイウ），关闭时直出平假名（あいう）',
        note: !directKana && !directKatakana ? '需先打开「假名输入直出」' : null,
      ),
      const RheinmetallRuleDivider(),
      toggle(
        'kanaDirectionHints',
        Icons.translate,
        '假名方向提示',
        '在日语十二键键面上显示四个方向的假名提示',
      ),
      const RheinmetallRuleDivider(),
      _JapaneseLongVowelSettings(
        selected: data.longVowelKey,
        busy: actions.busy,
        onSelected: (mode) => actions.setValue('longVowelKey', mode),
      ),
    ],
  );

  final handwritingCard = RheinmetallCard(
    title: '日语手写',
    code: 'MODULE // HANDWRITING',
    children: [
      toggle(
        'handwritingVisualAssist',
        Icons.spellcheck,
        '日语手写笔顺容错识别',
        '融合 2D 字形与日本新字体模板，覆盖 3400+ 汉字与假名，写错笔顺或拆笔也能认出',
      ),
      const RheinmetallRuleDivider(),
      toggle(
        'handwritingKeepInk',
        Icons.font_download_outlined,
        '日语手写单字查字模式',
        '停顿不自动清空画板，边写边出候选与读音，点候选上屏后清空（类似 MOJi 手写）',
      ),
      const RheinmetallRuleDivider(),
      toggle(
        'handwritingReadings',
        Icons.translate,
        '日语手写显示汉字读音',
        '在日语手写候选上方显示假名读音',
      ),
    ],
  );

  final dictionaryCard = RheinmetallCard(
    title: '日语词典',
    code: 'MODULE // DICTIONARY',
    children: [
      toggle(
        'candidateReadings',
        Icons.translate,
        '日语候选显示读音',
        '在日语打字候选旁显示离线词典假名读音（遵循候选注释开关）',
      ),
      const RheinmetallRuleDivider(),
      RheinmetallSettingRow(
        key: const ValueKey('japanese-open-lookup'),
        secondary: Icon(Icons.translate, size: 19, color: cs.onSurfaceVariant),
        title: const Text('日语词典查词'),
        subtitle: const Text('在词库查词页查看日语词条读音、汉字音训读、画数与联想词'),
        trailing: Icon(
          Icons.chevron_right,
          size: 18,
          color: cs.onSurfaceVariant,
        ),
        onTap: onOpenLookup,
      ),
    ],
  );

  return Column(
    children: [
      kanaCard,
      const SizedBox(height: 14),
      handwritingCard,
      const SizedBox(height: 14),
      dictionaryCard,
    ],
  );
}

class _ToggleOnly extends StatelessWidget {
  const _ToggleOnly({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.busy,
    required this.onChanged,
    this.note,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? note;
  final bool value;
  final bool busy;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return RheinmetallSwitchTile(
      secondary: Icon(
        icon,
        size: 19,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      note: note,
      semanticLabel: title,
      value: value,
      onChanged: busy ? null : onChanged,
    );
  }
}

class _SectionIntro extends StatelessWidget {
  const _SectionIntro({required this.text, required this.padding});

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _HintText extends StatelessWidget {
  const _HintText({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.4,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _EffectNote extends StatelessWidget {
  const _EffectNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _TypoStrengthSlider extends StatefulWidget {
  const _TypoStrengthSlider({
    super.key,
    required this.title,
    required this.description,
    required this.options,
    required this.current,
    required this.effect,
    required this.onSelected,
  });

  final String title;
  final String description;
  final List<LanguageInputOption> options;
  final String current;
  final String? effect;
  final ValueChanged<String> onSelected;

  @override
  State<_TypoStrengthSlider> createState() => _TypoStrengthSliderState();
}

class _TypoStrengthSliderState extends State<_TypoStrengthSlider> {
  double _position = 0;

  @override
  void initState() {
    super.initState();
    _position = _initialPosition();
  }

  @override
  void didUpdateWidget(covariant _TypoStrengthSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current ||
        oldWidget.options.length != widget.options.length) {
      _position = _initialPosition();
    }
  }

  double _initialPosition() {
    if (widget.options.isEmpty) return 0;
    final index = widget.options.indexWhere(
      (item) => item.id == widget.current,
    );
    return (index < 0 ? 0 : index).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final selectedIndex = _position.round().clamp(0, widget.options.length - 1);
    final shown = widget.options[selectedIndex];
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                shown.title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            widget.description,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
          Slider(
            value: _position.clamp(0, (widget.options.length - 1).toDouble()),
            min: 0,
            max: (widget.options.length - 1).toDouble(),
            divisions: widget.options.length > 1
                ? widget.options.length - 1
                : null,
            onChanged: (value) => setState(() => _position = value),
            onChangeEnd: (value) {
              final index = value.round().clamp(0, widget.options.length - 1);
              final chosen = widget.options[index].id;
              if (chosen != widget.current) widget.onSelected(chosen);
            },
          ),
          Row(
            children: [
              Text(
                widget.options.first.title,
                style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
              ),
              const Spacer(),
              Text(
                widget.options.last.title,
                style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
              ),
            ],
          ),
          if (widget.effect != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                widget.effect!,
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

class _CandidateLegend extends StatelessWidget {
  const _CandidateLegend({
    required this.code,
    required this.words,
    required this.extra,
    required this.on,
    this.skipped = false,
  });

  final String code;
  final List<String> words;
  final String extra;
  final bool on;
  final bool skipped;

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
              code,
              style: TextStyle(
                fontSize: 10,
                color: cs.onSurfaceVariant.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(width: 8),
            for (var i = 0; i < words.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Text(
                words[i],
                style: TextStyle(
                  fontSize: 13,
                  color: i == 0 ? cs.primary : cs.onSurface,
                  fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
            if (on) ...[
              const SizedBox(width: 10),
              if (skipped)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '…',
                    style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              _LegendChip(text: extra),
            ],
          ],
        ),
      ),
    );
  }
}

class _AutoSpaceLegend extends StatelessWidget {
  const _AutoSpaceLegend({
    required this.label,
    required this.before,
    required this.after,
    required this.on,
  });

  final String label;
  final String before;
  final String after;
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
              label,
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            const SizedBox(width: 8),
            Text(before, style: TextStyle(fontSize: 13, color: cs.onSurface)),
            if (on) ...[const SizedBox(width: 4), _LegendChip(text: '␣')],
            Text(after, style: TextStyle(fontSize: 13, color: cs.onSurface)),
          ],
        ),
      ),
    );
  }
}

class _EmailSuffixLegend extends StatelessWidget {
  const _EmailSuffixLegend({required this.on});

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'abc@',
                  style: TextStyle(fontSize: 13, color: cs.onSurface),
                ),
                if (on) ...[
                  const SizedBox(width: 8),
                  const _LegendChip(text: 'qq.com'),
                  const SizedBox(width: 6),
                  const _LegendChip(text: '163.com'),
                ],
              ],
            ),
            if (!on)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '候选栏不给后缀',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.75),
                  ),
                ),
              ),
          ],
        ),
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

class _JapaneseLongVowelSettings extends StatelessWidget {
  const _JapaneseLongVowelSettings({
    required this.selected,
    required this.busy,
    required this.onSelected,
  });

  final String selected;
  final bool busy;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '长音键',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '日语 26 键上输入 ー 的键',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final mode in const [
                ('L_KEY', 'L 键'),
                ('SEPARATE', 'L 右侧单独键'),
                ('SHIFT', '代替 Shift'),
              ]) ...[
                if (mode.$1 != 'L_KEY') const SizedBox(width: 8),
                Expanded(
                  child: _LongVowelChoice(
                    key: ValueKey('long-vowel-key:${mode.$1}'),
                    label: mode.$2,
                    mode: mode.$1,
                    selected: selected == mode.$1,
                    enabled: !busy,
                    onTap: () => onSelected(mode.$1),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _LongVowelChoice extends StatelessWidget {
  const _LongVowelChoice({
    super.key,
    required this.label,
    required this.mode,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String mode;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.1)
              : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.6),
            width: selected ? 1.2 : 0.7,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
            const SizedBox(height: 5),
            _LongVowelIllustration(mode: mode),
          ],
        ),
      ),
    );
  }
}

class _LongVowelIllustration extends StatelessWidget {
  const _LongVowelIllustration({required this.mode});

  final String mode;

  @override
  Widget build(BuildContext context) {
    Widget key(
      String main, {
      String? below,
      String? corner,
      bool accent = false,
    }) {
      final cs = Theme.of(context).colorScheme;
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: accent
              ? cs.primary.withValues(alpha: 0.15)
              : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: accent ? cs.primary : cs.outlineVariant,
            width: accent ? 1 : 0.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              main,
              style: TextStyle(
                fontSize: below != null ? 12 : 14,
                color: accent ? cs.primary : cs.onSurface,
              ),
            ),
            if (below != null)
              Positioned(
                bottom: 1,
                child: Text(
                  below,
                  style: TextStyle(
                    fontSize: 9,
                    color: cs.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (corner != null)
              Positioned(
                top: 1,
                right: 3,
                child: Text(
                  corner,
                  style: TextStyle(fontSize: 7, color: cs.onSurfaceVariant),
                ),
              ),
          ],
        ),
      );
    }

    final first = switch (mode) {
      'L_KEY' => [key('k'), key('ー', corner: 'l', accent: true)],
      'SEPARATE' => [key('l'), key('ー', accent: true)],
      _ => [key('k'), key('l')],
    };
    final second = mode == 'SHIFT'
        ? [key('ー', corner: '⇧', accent: true), key('z')]
        : [key('⇧'), key('z')];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [...first]),
        const SizedBox(height: 4),
        Row(mainAxisSize: MainAxisSize.min, children: [...second]),
      ],
    );
  }
}
