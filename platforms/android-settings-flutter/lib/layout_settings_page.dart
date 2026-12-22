import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/settings_overview.dart';

class LayoutSettingsPage extends StatefulWidget {
  const LayoutSettingsPage({
    super.key,
    required this.host,
    required this.initial,
  });

  final SettingsHost host;
  final KeyboardLayoutSettings initial;

  @override
  State<LayoutSettingsPage> createState() => _LayoutSettingsPageState();
}

class _LayoutSettingsPageState extends State<LayoutSettingsPage> {
  late KeyboardLayoutSettings _settings = widget.initial;

  @override
  void initState() {
    super.initState();
    _settings = widget.initial;
  }

  Future<void> _persist(
    KeyboardLayoutSettings previous,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      setState(() => _settings = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('保存失败，请重试'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _setToggle(String name, bool enabled) {
    final previous = _settings;
    setState(() => _settings = previous.withToggle(name, enabled));
    _persist(
      previous,
      () => widget.host.setKeyboardLayoutToggle(name, enabled),
    );
  }

  void _setNumberPadTop789(bool enabled) {
    final previous = _settings;
    setState(() => _settings = previous.copyWith(numberPadTop789: enabled));
    _persist(previous, () => widget.host.setNumberPadTop789(enabled));
  }

  Future<void> _openNative(String route) async {
    try {
      await widget.host.openNativeRoute(route);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('打开设置页失败'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openTool(String tool) async {
    try {
      await widget.host.openLayoutTool(tool);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('打开设置页失败'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final settings = _settings;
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
                          '键盘布局',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // LAYOUT',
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
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      children: [
                        RheinmetallCard(
                          title: '各布局',
                          code: 'MODULE // LAYOUTS',
                          children: [
                            _LinkRow(
                              icon: Icons.keyboard,
                              title: '26 键',
                              subtitle: '中英混输、字母错位、标点键、分词键',
                              onTap: () => _openNative('layout_input_qwerty'),
                            ),
                            _divider(cs),
                            _LinkRow(
                              icon: Icons.dialpad,
                              title: '九键与合并键',
                              subtitle: settings.japaneseEnabled
                                  ? '拂动选字母、双字母键、假名提示'
                                  : '中英混输、拂动选字母、双字母键',
                              onTap: () => _openNative('layout_input_nine'),
                            ),
                            _divider(cs),
                            _LinkRow(
                              icon: Icons.swipe,
                              title: '滑行输入',
                              subtitle: '英文、中文、九键滑行',
                              onTap: () => _openNative('layout_input_glide'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '布局与符号',
                          code: 'MODULE // SYMBOLS',
                          children: [
                            _LinkRow(
                              icon: Icons.dashboard_customize_outlined,
                              title: '布局管理',
                              subtitle: '选择切换栏里的布局，编辑自定义布局',
                              onTap: () => _openTool('custom_layout'),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.screen_rotation,
                              title: '横竖屏分开记布局',
                              subtitle: '横屏、竖屏和折叠屏的两块屏各用各的布局',
                              value: settings.orientationLayouts,
                              onChanged: (v) => _setToggle('orientationLayouts', v),
                            ),
                            _divider(cs),
                            _LinkRow(
                              icon: Icons.emoji_symbols,
                              title: '自定义按键',
                              subtitle:
                                  '每个键的符号和滑动动作（26 键、九键）、角标输入与反转方向、侧栏和数字行',
                              onTap: () => _openTool('key_editor'),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.spellcheck,
                              title: '标点上屏首选',
                              subtitle: '打字时点标点，先上屏首选再接标点',
                              value: settings.punctuationCandidate,
                              onChanged: (v) =>
                                  _setToggle('punctuationCandidate', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.data_object,
                              title: '输入成对符号',
                              subtitle: '输入左括号、左引号时自动补上右半边',
                              value: settings.pairedSymbols,
                              onChanged: (v) => _setToggle('pairedSymbols', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.dialpad,
                              title: '数字后标点自动半角',
                              subtitle:
                                  '数字后输入「。」「，」「：」（日语「、」）先上半角，后续非数字再转全角；关闭则原样上屏，退格一次可转半角',
                              value: settings.digitSmartPunctuation,
                              onChanged: (v) =>
                                  _setToggle('digitSmartPunctuation', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.emoji_emotions_outlined,
                              title: '选完 Emoji 自动返回',
                              subtitle: '选中表情后回到打字键盘',
                              value: settings.emojiReturn,
                              onChanged: (v) => _setToggle('emojiReturn', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.send,
                              title: '回车发送',
                              subtitle: settings.enterSends
                                  ? '应用支持时点按发送，长按换行'
                                  : '回车换行，!@# + 回车发送',
                              value: settings.enterSends,
                              onChanged: (v) => _setToggle('enterSends', v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '分体与键宽',
                          code: 'MODULE // SPLIT',
                          children: [
                            _ToggleRow(
                              icon: Icons.keyboard_alt_outlined,
                              title: '分体键盘',
                              subtitle:
                                  '26 键和 14 键分成左右两半，九键分成数字和字母两半；竖屏不分，折叠屏展开时可以分',
                              value: settings.splitKeyboard,
                              onChanged: (v) => _setToggle('splitKeyboard', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.keyboard,
                              title: '右半边也放 G 键',
                              subtitle: '分体时右半边也有一个 G 键',
                              value: settings.splitRightG,
                              lockMessage: settings.splitKeyboard
                                  ? null
                                  : '打开上面的「分体键盘」后可用',
                              onChanged: (v) => _setToggle('splitRightG', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.format_color_fill,
                              title: '填满留空处',
                              subtitle: '用键盘背景填满分体中缝和两侧空白',
                              value: settings.fillBlankAreas,
                              onChanged: (v) => _setToggle('fillBlankAreas', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.straighten,
                              title: '加宽按键',
                              subtitle: '缩小边距和键缝，按键更宽',
                              value: settings.wideKeys,
                              onChanged: (v) => _setToggle('wideKeys', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.view_week_outlined,
                              title: '合并键均匀排布',
                              subtitle: '14 键等合并键布局里，各键宽度更均匀',
                              value: settings.evenMergedKeys,
                              lockMessage: settings.splitKeyboard
                                  ? '关闭「分体键盘」后可用'
                                  : null,
                              onChanged: (v) =>
                                  _setToggle('evenMergedKeys', v),
                            ),
                            if (settings.zhuyinEnabled) ...[
                              _divider(cs),
                              _ToggleRow(
                                icon: Icons.view_week_outlined,
                                title: '注音键盘对齐排列',
                                subtitle:
                                    '注音键上下对齐，ㄦ 和删除键放到最下面一排；关掉是大千的交错排法',
                                value: settings.zhuyinAligned,
                                onChanged: (v) =>
                                    _setToggle('zhuyinAligned', v),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '尺寸与位置',
                          code: 'MODULE // SIZE',
                          children: [
                            _LinkRow(
                              icon: Icons.aspect_ratio,
                              title: '键盘尺寸与位置',
                              subtitle: '高度、宽度、悬浮、透明度',
                              onTap: () => _openNative('keyboard_resize'),
                            ),
                            _divider(cs),
                            _LinkRow(
                              icon: Icons.vertical_align_bottom,
                              title: '底部留白校准',
                              subtitle: '调整键盘底排的高度',
                              onTap: () =>
                                  _openNative('layout_display?page=bottom_gap'),
                            ),
                            _divider(cs),
                            _LinkRow(
                              icon: Icons.reorder,
                              title: '工具栏与菜单排列',
                              subtitle: '工具栏和菜单里放什么、怎么排',
                              onTap: () => _openNative('toolbar_arrange'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        RheinmetallCard(
                          title: '数字键盘',
                          code: 'MODULE // NUMBERS',
                          children: [
                            _ToggleRow(
                              icon: Icons.dialpad,
                              title: '数字框自动数字键盘',
                              subtitle: '在号码、验证码等输入框里自动打开数字键盘',
                              value: settings.autoNumberKeyboard,
                              onChanged: (v) =>
                                  _setToggle('autoNumberKeyboard', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.dialpad,
                              title: '记住上次停在的数字/符号页',
                              subtitle:
                                  '收起键盘时停在数字键盘或符号页，下次在同一个应用里打开还在这页；数字框、密码框照输入框的要求',
                              value: settings.keyboardPageMemory,
                              onChanged: (v) =>
                                  _setToggle('keyboardPageMemory', v),
                            ),
                            _divider(cs),
                            _NumberPadOrderChoice(
                              top789: settings.numberPadTop789,
                              onSelected: _setNumberPadTop789,
                            ),
                            _divider(cs),
                            _LinkRow(
                              icon: Icons.emoji_symbols,
                              title: '左栏符号',
                              subtitle: '数字键盘左侧一列的符号',
                              onTap: () => _openTool('number_side_symbols'),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.format_list_numbered,
                              title: '数字行',
                              subtitle: '在 26 键、14 键字母上方加一排数字',
                              value: settings.numberRow,
                              onChanged: (v) => _setToggle('numberRow', v),
                              onTap: () => _openTool('number_row_symbols'),
                            ),
                            if (settings.numberRow) ...[
                              _divider(cs),
                              _ToggleRow(
                                icon: Icons.format_list_numbered,
                                title: '数字行和字母一样高',
                                subtitle: '关着时数字行矮一点。键盘总高不变',
                                value: settings.numberRowFullHeight,
                                onChanged: (v) =>
                                    _setToggle('numberRowFullHeight', v),
                              ),
                            ],
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.dialpad,
                              title: '数字出短语',
                              subtitle: '打数字时，候选里给出编码相符的「我的短语」',
                              value: settings.digitPhrases,
                              onChanged: (v) => _setToggle('digitPhrases', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.dialpad,
                              title: '英文出短语',
                              subtitle: '英文打出短语编码时，候选里给出「我的短语」',
                              value: settings.englishPhrases,
                              onChanged: (v) =>
                                  _setToggle('englishPhrases', v),
                            ),
                            _divider(cs),
                            _ToggleRow(
                              icon: Icons.dialpad,
                              title: '联想常用数字',
                              subtitle: '打过的常用长数字，打开头时直接给出',
                              value: settings.numberHistory,
                              onChanged: (v) => _setToggle('numberHistory', v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _divider(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Divider(
        height: 1,
        thickness: 0.6,
        color: cs.outlineVariant.withValues(alpha: 0.45),
      ),
    );
  }
}

class _IconWell extends StatelessWidget {
  const _IconWell({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: tokens.panelWell,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.65),
          width: 0.8,
        ),
      ),
      child: Icon(icon, size: 19, color: cs.primary),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.onTap,
    this.lockMessage,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onTap;
  final String? lockMessage;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = lockMessage != null;
    final text = Column(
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
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.35,
            color: cs.onSurfaceVariant,
          ),
        ),
        if (lockMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              lockMessage!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.error,
              ),
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          _IconWell(icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: onTap == null
                ? text
                : InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(2),
                    child: text,
                  ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(2),
              child: Icon(
                Icons.chevron_right,
                size: 20,
                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            ),
          ],
          const SizedBox(width: 12),
          RheinmetallSwitch(
            value: value,
            onChanged: locked ? null : onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            _IconWell(icon: icon),
            const SizedBox(width: 12),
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
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: cs.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberPadOrderChoice extends StatelessWidget {
  const _NumberPadOrderChoice({
    required this.top789,
    required this.onSelected,
  });

  final bool top789;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _IconWell(icon: Icons.dialpad),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数字位置',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '数字键盘最上面一排是 1 2 3 还是 7 8 9',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _NumberPadOption(
                  label: '1 2 3 在上',
                  top789: false,
                  selected: !top789,
                  onTap: () => onSelected(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _NumberPadOption(
                  label: '7 8 9 在上',
                  top789: true,
                  selected: top789,
                  onTap: () => onSelected(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NumberPadOption extends StatelessWidget {
  const _NumberPadOption({
    required this.label,
    required this.top789,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool top789;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final rows = top789
        ? const [
            ['7', '8', '9'],
            ['4', '5', '6'],
            ['1', '2', '3'],
          ]
        : const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: cs.primary,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    for (final digit in row)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            digit,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
