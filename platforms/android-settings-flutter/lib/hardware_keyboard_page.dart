import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/hardware_keyboard.dart';

class HardwareKeyboardPage extends StatefulWidget {
  const HardwareKeyboardPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<HardwareKeyboardPage> createState() => _HardwareKeyboardPageState();
}

class _HardwareKeyboardPageState extends State<HardwareKeyboardPage> {
  HardwareKeyboardData? _data;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getHardwareKeyboardSettings();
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

  Future<void> _apply(
    Future<HardwareKeyboardData> Function() action,
  ) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() => _data = data);
    } catch (_) {
      if (!mounted) return;
      _showMessage('保存失败，请重试');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _setToggle(String name, bool enabled) =>
      _apply(() => widget.host.setHardwareKeyboardToggle(name, enabled));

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
                          '物理键盘',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // HARDWARE KEYBOARD',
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
                    child: data == null
                        ? Center(
                            child: _loadError == null
                                ? const CircularProgressIndicator(strokeWidth: 2.5)
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '加载物理键盘设置失败',
                                        style: TextStyle(color: cs.onSurfaceVariant),
                                      ),
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: _load,
                                        child: const Text('重试'),
                                      ),
                                    ],
                                  ),
                          )
                        : _buildList(context, data),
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

  Widget _buildList(BuildContext context, HardwareKeyboardData data) {
    final screenKeyboardNote = data.showScreenKeyboard
        ? '已开启显示屏幕键盘，不显示独立候选窗与悬浮工具栏'
        : null;
    final fixedNote = data.fixedEdge == null
        ? null
        : '工具栏已固定在${data.fixedEdgeLabel}，此选项不可用';
    final hiddenNote = data.showScreenKeyboard
        ? screenKeyboardNote
        : (data.showToolbar ? null : '工具栏已隐藏，此选项不可用');
    final arrowDetail = switch (data.arrowKeys) {
      'spelling' => '← → 在拼音编码内逐字母移动光标，↑ ↓ 翻页',
      'editor' => '先将已输入的字母原样上屏，再移动正文光标',
      _ => '← → 切换候选（到边界自动翻页），↑ ↓ 翻页，空格上屏高亮候选；Ctrl + ← → 移动拼音光标',
    };
    final candidateDetail = switch (data.candidateMode) {
      'bottom' => '始终显示在屏幕底部，不受工具栏位置影响',
      'free' => '自由拖动候选窗口并独立记忆位置，不受工具栏位置影响',
      'top' => '始终显示在屏幕顶部，不受工具栏位置影响',
      _ => '显示在当前输入位置附近；光标信息缺失时回到候选窗记忆位置，也可直接拖动调节',
    };
    final symbolCollapsedLock = hiddenNote ??
        (data.toolbarSymbols.isEmpty ? '请先添加自定义符号' : null);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '语言切换',
          code: 'ZIME // LANGUAGE',
          children: [
            _ToggleRow(
              title: 'Ctrl + 空格',
              subtitle: '依次切换已启用的语言',
              value: data.ctrlSpace,
              onChanged: (value) => _setToggle('ctrl_space', value),
            ),
            _divider(Theme.of(context).colorScheme),
            _ToggleRow(
              title: '单独轻按 Shift',
              subtitle: '在当前语言和英文之间切换',
              value: data.shiftTap,
              onChanged: (value) => _setToggle('shift_tap', value),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '工具快捷键',
          code: 'ZIME // SHORTCUTS',
          children: [
            _ToggleRow(
              title: 'Ctrl / Alt 组合键',
              subtitle: '关闭后，由当前应用处理以下组合键',
              value: data.toolShortcuts,
              onChanged: (value) => _setToggle('tool_shortcuts', value),
            ),
            _NoteText(
              'Ctrl + .：切换中英文标点(英文模式固定半角)。\n'
              'Ctrl + 回车：发送。\n'
              'Alt + V：打开或关闭剪贴板，方向键选择，回车粘贴并关闭，Esc 取消。\n'
              'Alt + H：开始或停止语音输入。\n'
              'SYM 键（有的全键盘手机）：打开或关闭符号页。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '候选翻页',
          code: 'ZIME // PAGE KEYS',
          children: [
            Text(
              '方向键',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            _NoteText(arrowDetail),
            const SizedBox(height: 8),
            _ChoiceTiles(
              options: data.arrowKeyOptions,
              selected: data.arrowKeys,
              onSelect: (key) => _apply(
                () => widget.host.setHardwareKeyboardArrowKeys(key),
              ),
            ),
            _divider(Theme.of(context).colorScheme),
            _NoteText('有候选时用这些键翻页，可多选'),
            _ToggleRow(
              title: '减号和等号',
              subtitle: '− 上一页 / = 下一页',
              value: data.pageMinusEquals,
              onChanged: (value) => _setToggle('page_minus_equals', value),
            ),
            _ToggleRow(
              title: '中括号',
              subtitle: '[ 上一页 / ] 下一页',
              value: data.pageBrackets,
              onChanged: (value) => _setToggle('page_brackets', value),
            ),
            _ToggleRow(
              title: '逗号和句号',
              subtitle: ', 上一页 / . 下一页(含 < / >)',
              value: data.pageCommaPeriod,
              onChanged: (value) => _setToggle('page_comma_period', value),
            ),
            _NoteText(
              '组词时按 Shift + Delete 或 Shift + Backspace 可删除或降权高亮候选（3 秒内可撤销）；触屏长按或鼠标右键点击候选可打开固定、拆词与忘记菜单。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '候选窗口',
          code: 'ZIME // CANDIDATE WINDOW',
          children: [
            Text(
              '候选窗口位置',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            _NoteText(candidateDetail),
            if (screenKeyboardNote != null)
              _NoteText(screenKeyboardNote, error: true),
            const SizedBox(height: 8),
            Opacity(
              opacity: screenKeyboardNote == null ? 1 : 0.55,
              child: IgnorePointer(
                ignoring: screenKeyboardNote != null,
                child: _ChoiceTiles(
                  options: data.candidateModeOptions,
                  selected: data.candidateMode,
                  onSelect: (key) => _apply(
                    () => widget.host.setHardwareKeyboardCandidateMode(key),
                  ),
                ),
              ),
            ),
            if (!data.showScreenKeyboard && data.candidateMode == 'bottom') ...[
              _divider(Theme.of(context).colorScheme),
              _ToggleRow(
                title: '底部候选',
                subtitle: '固定在屏幕底部时，候选栏与屏幕等宽',
                value: data.bottomBar,
                onChanged: (value) => _setToggle('bottom_bar', value),
              ),
              const SizedBox(height: 6),
              _BottomCandidatesLegend(on: data.bottomBar),
            ],
            _divider(Theme.of(context).colorScheme),
            _ToggleRow(
              title: '在候选窗显示联想词',
              subtitle: '组词候选、联想词和英文补全统一在同一候选窗显示；关闭后联想词在工具栏显示',
              value: data.associationInWindow,
              lockMessage: screenKeyboardNote,
              onChanged: (value) => _setToggle('association_in_window', value),
            ),
            _ToggleRow(
              title: '自动避开输入区域',
              subtitle: '自动调整位置，避免遮挡正在输入的文字',
              value: data.avoidEditor,
              lockMessage: screenKeyboardNote,
              onChanged: (value) => _setToggle('avoid_editor', value),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '悬浮工具栏',
          code: 'ZIME // FLOATING TOOLBAR',
          children: [
            _ToggleRow(
              title: '显示屏幕键盘',
              subtitle: '连接物理键盘时仍使用完整屏幕键盘，不收起为悬浮工具栏',
              value: data.showScreenKeyboard,
              onChanged: (value) => _setToggle('show_screen_keyboard', value),
            ),
            _divider(Theme.of(context).colorScheme),
            _ToggleRow(
              title: '显示工具栏',
              subtitle: '关闭后仅在输入时显示候选窗，快捷键仍可使用',
              value: data.showToolbar,
              lockMessage: screenKeyboardNote,
              onChanged: (value) => _setToggle('show_toolbar', value),
            ),
            _divider(Theme.of(context).colorScheme),
            Text(
              '工具栏位置',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            _NoteText('固定在屏幕边缘后，无法拖动工具栏'),
            if (hiddenNote != null) _NoteText(hiddenNote, error: true),
            const SizedBox(height: 8),
            Opacity(
              opacity: hiddenNote == null ? 1 : 0.55,
              child: IgnorePointer(
                ignoring: hiddenNote != null,
                child: _ChoiceTiles(
                  options: [
                    const HardwareChoice(key: 'free', label: '自由拖动'),
                    ...data.fixedEdgeOptions,
                  ],
                  selected: data.fixedEdge ?? 'free',
                  onSelect: (key) => _apply(
                    () => widget.host.setHardwareKeyboardFixedEdge(
                      key == 'free' ? null : key,
                    ),
                  ),
                ),
              ),
            ),
            _divider(Theme.of(context).colorScheme),
            _ToggleRow(
              title: '靠边停靠',
              subtitle: '将工具栏拖至屏幕边缘时自动停靠',
              value: data.dockAtEdge,
              lockMessage: hiddenNote ?? fixedNote,
              onChanged: (value) => _setToggle('dock_edge', value),
            ),
            _ToggleRow(
              title: '锁定工具栏位置',
              subtitle: '锁定后无法拖动工具栏',
              value: data.lockPosition,
              lockMessage: hiddenNote ?? fixedNote,
              onChanged: (value) => _setToggle('lock_position', value),
            ),
            _NoteText(
              data.lockPosition || data.fixedEdge != null
                  ? '长按语言键选择语言。'
                  : '拖动可移动工具栏，长按语言键可选择语言。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '工具栏按钮',
          code: 'ZIME // TOOLBAR BUTTONS',
          children: [
            _ToggleRow(
              title: '展开工具栏',
              subtitle: '显示全部已启用按钮与自定义符号；也可点工具栏上的 ⋯ / ‹ 切换',
              value: data.toolbarExpanded,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_expanded', value),
            ),
            _ToggleRow(
              title: '中英文标点',
              subtitle: '在工具栏显示 °，/ ., 标点切换按钮',
              value: data.toolbarPunctuation,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_punctuation', value),
            ),
            _ToggleRow(
              title: '表情',
              subtitle: '在工具栏显示表情按钮',
              value: data.toolbarEmoji,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_emoji', value),
            ),
            _ToggleRow(
              title: '剪贴板',
              subtitle: '在工具栏显示剪贴板按钮',
              value: data.toolbarClipboard,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_clipboard', value),
            ),
            _ToggleRow(
              title: '语音',
              subtitle: '在工具栏显示语音按钮',
              value: data.toolbarVoice,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_voice', value),
            ),
            _ToggleRow(
              title: '手写',
              subtitle: '在工具栏显示手写按钮，可在手写面板切换至公式输入',
              value: data.toolbarHandwriting,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_handwriting', value),
            ),
            _ToggleRow(
              title: '设置按钮',
              subtitle: '在工具栏显示设置齿轮按钮',
              value: data.toolbarSettings,
              lockMessage: hiddenNote,
              onChanged: (value) => _setToggle('toolbar_settings', value),
            ),
            _divider(Theme.of(context).colorScheme),
            _CustomSymbolsCard(
              symbols: data.toolbarSymbols,
              presets: data.presetToolbarSymbols,
              maxSymbols: data.maxToolbarSymbols,
              maxLength: data.maxToolbarSymbolLength,
              lockMessage: hiddenNote,
              onChange: (symbols) => _apply(
                () => widget.host.setHardwareKeyboardSymbols(symbols),
              ),
            ),
            _ToggleRow(
              title: '收起时保留自定义符号',
              subtitle: '工具栏收起时仍显示已添加的自定义符号',
              value: data.toolbarSymbolsCollapsed,
              lockMessage: symbolCollapsedLock,
              onChanged: (value) =>
                  _setToggle('toolbar_symbols_collapsed', value),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '鼠标',
          code: 'ZIME // MOUSE',
          children: [
            _ToggleRow(
              title: '鼠标侧键',
              subtitle: '输入时，后退键删除一个字母，前进键执行空格键操作',
              value: data.mouseSideButtons,
              onChanged: (value) => _setToggle('mouse_side_buttons', value),
            ),
            _NoteText('滚轮可滚动候选栏和分类栏，右键单击相当于长按。'),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '手柄',
          code: 'ZIME // GAMEPAD',
          children: [
            _ToggleRow(
              title: '手柄操作',
              subtitle: '使用手柄选择屏幕键盘上的按键',
              value: data.gamepad,
              onChanged: (value) => _setToggle('gamepad', value),
            ),
            _NoteText(
              '十字键选键，A 按下，X 删除，Y 空格，B 返回；LB、RB 翻候选，LT 大写，RT 换语言，Start 回车，Select 符号。手指碰屏幕就回到触屏。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '游戏',
          code: 'ZIME // GAME',
          children: [
            _ToggleRow(
              title: '游戏直通',
              subtitle: '游戏中隐藏屏幕键盘，按键由游戏直接处理',
              value: data.gamePassthrough,
              onChanged: (value) => _setToggle('game_passthrough', value),
            ),
            _divider(Theme.of(context).colorScheme),
            Text(
              '按应用直通',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            _NoteText(
              '已启用的应用会直接接收按键，不显示屏幕键盘。请先在目标应用中使用实体键盘输入，再返回此页启用。',
            ),
            if (data.passthroughApps.isNotEmpty) const SizedBox(height: 4),
            for (final app in data.passthroughApps)
              _ToggleRow(
                title: app.label,
                subtitle: app.packageName,
                value: app.checked,
                onChanged: (value) => _apply(
                  () => widget.host.setHardwareKeyboardPassthrough(
                    app.packageName,
                    value,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChoiceTiles extends StatelessWidget {
  const _ChoiceTiles({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<HardwareChoice> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final option in options)
          _ChoiceTile(
            label: option.label,
            selected: option.key == selected,
            onTap: () => onSelect(option.key),
          ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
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
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 15,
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
      ),
    );
  }
}

class _BottomCandidatesLegend extends StatelessWidget {
  const _BottomCandidatesLegend({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const words = ['你好', '拟好', '你号', '泥好', '倪浩'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: 64,
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 6,
                top: 6,
                child: Text(
                  '屏幕底部',
                  style: TextStyle(
                    fontSize: 10,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: on ? double.infinity : null,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(on ? 0 : 6),
                  ),
                  child: Row(
                    mainAxisSize: on ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (var i = 0; i < words.length; i++)
                        Text(
                          on ? '${i + 1} ${words[i]}' : words[i],
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.onSurface,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          on ? '在屏幕底部显示，按数字键选词' : '标准候选栏',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: cs.primary,
          ),
        ),
      ],
    );
  }
}

class _CustomSymbolsCard extends StatefulWidget {
  const _CustomSymbolsCard({
    required this.symbols,
    required this.presets,
    required this.maxSymbols,
    required this.maxLength,
    required this.lockMessage,
    required this.onChange,
  });

  final List<String> symbols;
  final List<String> presets;
  final int maxSymbols;
  final int maxLength;
  final String? lockMessage;
  final ValueChanged<List<String>> onChange;

  @override
  State<_CustomSymbolsCard> createState() => _CustomSymbolsCardState();
}

class _CustomSymbolsCardState extends State<_CustomSymbolsCard> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _clean => _controller.text.trim();

  bool get _canAdd =>
      widget.lockMessage == null &&
      _clean.isNotEmpty &&
      !widget.symbols.contains(_clean) &&
      widget.symbols.length < widget.maxSymbols;

  void _add() {
    if (!_canAdd) return;
    widget.onChange([...widget.symbols, _clean]);
    _controller.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final enabled = widget.lockMessage == null;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '自定义符号',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '在工具栏添加快捷符号，点按直接上屏（成对括号自动居中光标）',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.symbols.isNotEmpty)
                  TextButton(
                    onPressed: enabled ? () => widget.onChange(const []) : null,
                    child: const Text('清空'),
                  ),
              ],
            ),
            if (widget.lockMessage != null)
              _NoteText(widget.lockMessage!, error: true),
            if (widget.symbols.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final symbol in widget.symbols)
                    InputChip(
                      label: Text(symbol),
                      selected: true,
                      isEnabled: enabled,
                      onDeleted: enabled
                          ? () => widget.onChange(
                              widget.symbols.where((s) => s != symbol).toList(),
                            )
                          : null,
                      deleteIcon: const Icon(Icons.close, size: 16),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    enabled: enabled && widget.symbols.length < widget.maxSymbols,
                    onChanged: (value) {
                      final cleaned = value
                          .replaceAll('\n', '')
                          .replaceAll('\r', '');
                      final limited = cleaned.length > widget.maxLength
                          ? cleaned.substring(0, widget.maxLength)
                          : cleaned;
                      if (limited != value) {
                        _controller.value = TextEditingValue(
                          text: limited,
                          selection: TextSelection.collapsed(
                            offset: limited.length,
                          ),
                        );
                      }
                      setState(() {});
                    },
                    onSubmitted: (_) => _add(),
                    decoration: InputDecoration(
                      hintText: '输入自定义符号',
                      filled: true,
                      fillColor: tokens.panelWell,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _canAdd ? _add : null,
                  child: const Text('添加'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '点击下方常用符号可快速添加或移除（最多 ${widget.maxSymbols} 个）',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in widget.presets)
                  FilterChip(
                    label: Text(preset),
                    selected: widget.symbols.contains(preset),
                    onSelected:
                        enabled &&
                            (widget.symbols.contains(preset) ||
                                widget.symbols.length < widget.maxSymbols)
                        ? (active) {
                            if (widget.symbols.contains(preset)) {
                              widget.onChange(
                                widget.symbols
                                    .where((s) => s != preset)
                                    .toList(),
                              );
                            } else if (widget.symbols.length <
                                widget.maxSymbols) {
                              widget.onChange([...widget.symbols, preset]);
                            }
                          }
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.lockMessage,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? lockMessage;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = lockMessage != null;
    return Opacity(
      opacity: locked ? 0.6 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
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
              ),
            ),
            const SizedBox(width: 12),
            RheinmetallSwitch(
              value: value,
              onChanged: locked ? null : onChanged,
              semanticLabel: title,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteText extends StatelessWidget {
  const _NoteText(this.text, {this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.35,
          fontWeight: error ? FontWeight.w600 : FontWeight.w400,
          color: error ? cs.error : cs.onSurfaceVariant,
        ),
      ),
    );
  }
}
