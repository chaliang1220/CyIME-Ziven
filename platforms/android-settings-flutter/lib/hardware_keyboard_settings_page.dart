import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/hardware_keyboard.dart';

class HardwareKeyboardSettingsPage extends StatefulWidget {
  const HardwareKeyboardSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<HardwareKeyboardSettingsPage> createState() =>
      _HardwareKeyboardSettingsPageState();
}

class _HardwareKeyboardSettingsPageState
    extends State<HardwareKeyboardSettingsPage> {
  HardwareKeyboardData? _data;
  Object? _loadError;
  bool _loading = true;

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
      final data = await widget.host.getHardwareKeyboardSettings();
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

  Future<void> _apply(Future<HardwareKeyboardData> Function() action) async {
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
    return RheinmetallPageScaffold(
      title: '物理键盘',
      code: 'ZIME // HARDWARE KEYBOARD',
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
      return RheinmetallLoadError(message: '加载物理键盘设置失败', onRetry: _load);
    }
    return _buildList(context, data);
  }

  RheinmetallSwitchTile _toggleRow({
    required String name,
    required String title,
    required String subtitle,
    required bool value,
    String? lockMessage,
  }) {
    final locked = lockMessage != null;
    return RheinmetallSwitchTile(
      key: ValueKey('hardware-toggle-$name'),
      title: Text(title),
      subtitle: Text(subtitle),
      note: lockMessage,
      semanticLabel: title,
      value: value,
      onChanged: locked ? null : (enabled) => _setToggle(name, enabled),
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
    final symbolCollapsedLock =
        hiddenNote ?? (data.toolbarSymbols.isEmpty ? '请先添加自定义符号' : null);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '语言切换',
          code: 'ZIME // LANGUAGE',
          children: [
            _toggleRow(
              name: 'ctrl_space',
              title: 'Ctrl + 空格',
              subtitle: '依次切换已启用的语言',
              value: data.ctrlSpace,
            ),
            const RheinmetallRuleDivider(),
            _toggleRow(
              name: 'shift_tap',
              title: '单独轻按 Shift',
              subtitle: '在当前语言和英文之间切换',
              value: data.shiftTap,
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '工具快捷键',
          code: 'ZIME // SHORTCUTS',
          children: [
            _toggleRow(
              name: 'tool_shortcuts',
              title: 'Ctrl / Alt 组合键',
              subtitle: '关闭后，由当前应用处理以下组合键',
              value: data.toolShortcuts,
            ),
            const _NoteText(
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
            const _SectionLabel('方向键'),
            _NoteText(arrowDetail),
            const SizedBox(height: 8),
            _ChoiceTiles(
              keyPrefix: 'arrow',
              options: data.arrowKeyOptions,
              selected: data.arrowKeys,
              onSelect: (key) =>
                  _apply(() => widget.host.setHardwareKeyboardArrowKeys(key)),
            ),
            const RheinmetallRuleDivider(),
            const _NoteText('有候选时用这些键翻页，可多选'),
            _toggleRow(
              name: 'page_minus_equals',
              title: '减号和等号',
              subtitle: '− 上一页 / = 下一页',
              value: data.pageMinusEquals,
            ),
            _toggleRow(
              name: 'page_brackets',
              title: '中括号',
              subtitle: '[ 上一页 / ] 下一页',
              value: data.pageBrackets,
            ),
            _toggleRow(
              name: 'page_comma_period',
              title: '逗号和句号',
              subtitle: ', 上一页 / . 下一页(含 < / >)',
              value: data.pageCommaPeriod,
            ),
            const _NoteText(
              '组词时按 Shift + Delete 或 Shift + Backspace 可删除或降权高亮候选（3 秒内可撤销）；触屏长按或鼠标右键点击候选可打开固定、拆词与忘记菜单。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '候选窗口',
          code: 'ZIME // CANDIDATE WINDOW',
          children: [
            const _SectionLabel('候选窗口位置'),
            _NoteText(candidateDetail),
            if (screenKeyboardNote != null)
              _NoteText(screenKeyboardNote, error: true),
            const SizedBox(height: 8),
            Opacity(
              opacity: screenKeyboardNote == null ? 1 : 0.55,
              child: IgnorePointer(
                ignoring: screenKeyboardNote != null,
                child: _ChoiceTiles(
                  keyPrefix: 'candidate',
                  options: data.candidateModeOptions,
                  selected: data.candidateMode,
                  onSelect: (key) => _apply(
                    () => widget.host.setHardwareKeyboardCandidateMode(key),
                  ),
                ),
              ),
            ),
            if (!data.showScreenKeyboard && data.candidateMode == 'bottom') ...[
              const RheinmetallRuleDivider(),
              _toggleRow(
                name: 'bottom_bar',
                title: '底部候选',
                subtitle: '固定在屏幕底部时，候选栏与屏幕等宽',
                value: data.bottomBar,
              ),
              const SizedBox(height: 6),
              _BottomCandidatesLegend(on: data.bottomBar),
            ],
            const RheinmetallRuleDivider(),
            _toggleRow(
              name: 'association_in_window',
              title: '在候选窗显示联想词',
              subtitle: '组词候选、联想词和英文补全统一在同一候选窗显示；关闭后联想词在工具栏显示',
              value: data.associationInWindow,
              lockMessage: screenKeyboardNote,
            ),
            _toggleRow(
              name: 'avoid_editor',
              title: '自动避开输入区域',
              subtitle: '自动调整位置，避免遮挡正在输入的文字',
              value: data.avoidEditor,
              lockMessage: screenKeyboardNote,
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '悬浮工具栏',
          code: 'ZIME // FLOATING TOOLBAR',
          children: [
            _toggleRow(
              name: 'show_screen_keyboard',
              title: '显示屏幕键盘',
              subtitle: '连接物理键盘时仍使用完整屏幕键盘，不收起为悬浮工具栏',
              value: data.showScreenKeyboard,
            ),
            const RheinmetallRuleDivider(),
            _toggleRow(
              name: 'show_toolbar',
              title: '显示工具栏',
              subtitle: '关闭后仅在输入时显示候选窗，快捷键仍可使用',
              value: data.showToolbar,
              lockMessage: screenKeyboardNote,
            ),
            const RheinmetallRuleDivider(),
            const _SectionLabel('工具栏位置'),
            const _NoteText('固定在屏幕边缘后，无法拖动工具栏'),
            if (hiddenNote != null) _NoteText(hiddenNote, error: true),
            const SizedBox(height: 8),
            Opacity(
              opacity: hiddenNote == null ? 1 : 0.55,
              child: IgnorePointer(
                ignoring: hiddenNote != null,
                child: _ChoiceTiles(
                  keyPrefix: 'fixed-edge',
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
            const RheinmetallRuleDivider(),
            _toggleRow(
              name: 'dock_edge',
              title: '靠边停靠',
              subtitle: '将工具栏拖至屏幕边缘时自动停靠',
              value: data.dockAtEdge,
              lockMessage: hiddenNote ?? fixedNote,
            ),
            _toggleRow(
              name: 'lock_position',
              title: '锁定工具栏位置',
              subtitle: '锁定后无法拖动工具栏',
              value: data.lockPosition,
              lockMessage: hiddenNote ?? fixedNote,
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
            _toggleRow(
              name: 'toolbar_expanded',
              title: '展开工具栏',
              subtitle: '显示全部已启用按钮与自定义符号；也可点工具栏上的 ⋯ / ‹ 切换',
              value: data.toolbarExpanded,
              lockMessage: hiddenNote,
            ),
            _toggleRow(
              name: 'toolbar_punctuation',
              title: '中英文标点',
              subtitle: '在工具栏显示 °，/ ., 标点切换按钮',
              value: data.toolbarPunctuation,
              lockMessage: hiddenNote,
            ),
            _toggleRow(
              name: 'toolbar_emoji',
              title: '表情',
              subtitle: '在工具栏显示表情按钮',
              value: data.toolbarEmoji,
              lockMessage: hiddenNote,
            ),
            _toggleRow(
              name: 'toolbar_clipboard',
              title: '剪贴板',
              subtitle: '在工具栏显示剪贴板按钮',
              value: data.toolbarClipboard,
              lockMessage: hiddenNote,
            ),
            _toggleRow(
              name: 'toolbar_voice',
              title: '语音',
              subtitle: '在工具栏显示语音按钮',
              value: data.toolbarVoice,
              lockMessage: hiddenNote,
            ),
            _toggleRow(
              name: 'toolbar_handwriting',
              title: '手写',
              subtitle: '在工具栏显示手写按钮，可在手写面板切换至公式输入',
              value: data.toolbarHandwriting,
              lockMessage: hiddenNote,
            ),
            _toggleRow(
              name: 'toolbar_settings',
              title: '设置按钮',
              subtitle: '在工具栏显示设置齿轮按钮',
              value: data.toolbarSettings,
              lockMessage: hiddenNote,
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '自定义符号',
          code: 'ZIME // SYMBOLS',
          subtitle: '在工具栏添加快捷符号，点按直接上屏（成对括号自动居中光标）',
          trailing: data.toolbarSymbols.isEmpty
              ? null
              : TextButton(
                  key: const ValueKey('hardware-symbol-clear'),
                  onPressed: hiddenNote == null
                      ? () => _apply(
                          () =>
                              widget.host.setHardwareKeyboardSymbols(const []),
                        )
                      : null,
                  child: const Text('清空'),
                ),
          children: [
            _CustomSymbolsSection(
              symbols: data.toolbarSymbols,
              presets: data.presetToolbarSymbols,
              maxSymbols: data.maxToolbarSymbols,
              maxLength: data.maxToolbarSymbolLength,
              lockMessage: hiddenNote,
              onChange: (symbols) =>
                  _apply(() => widget.host.setHardwareKeyboardSymbols(symbols)),
            ),
            const RheinmetallRuleDivider(),
            _toggleRow(
              name: 'toolbar_symbols_collapsed',
              title: '收起时保留自定义符号',
              subtitle: '工具栏收起时仍显示已添加的自定义符号',
              value: data.toolbarSymbolsCollapsed,
              lockMessage: symbolCollapsedLock,
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '鼠标',
          code: 'ZIME // MOUSE',
          children: [
            _toggleRow(
              name: 'mouse_side_buttons',
              title: '鼠标侧键',
              subtitle: '输入时，后退键删除一个字母，前进键执行空格键操作',
              value: data.mouseSideButtons,
            ),
            const _NoteText('滚轮可滚动候选栏和分类栏，右键单击相当于长按。'),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '手柄',
          code: 'ZIME // GAMEPAD',
          children: [
            _toggleRow(
              name: 'gamepad',
              title: '手柄操作',
              subtitle: '使用手柄选择屏幕键盘上的按键',
              value: data.gamepad,
            ),
            const _NoteText(
              '十字键选键，A 按下，X 删除，Y 空格，B 返回；LB、RB 翻候选，LT 大写，RT 换语言，Start 回车，Select 符号。手指碰屏幕就回到触屏。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '游戏',
          code: 'ZIME // GAME',
          children: [
            _toggleRow(
              name: 'game_passthrough',
              title: '游戏直通',
              subtitle: '游戏中隐藏屏幕键盘，按键由游戏直接处理',
              value: data.gamePassthrough,
            ),
            const RheinmetallRuleDivider(),
            const _SectionLabel('按应用直通'),
            const _NoteText('已启用的应用会直接接收按键，不显示屏幕键盘。请先在目标应用中使用实体键盘输入，再返回此页启用。'),
            if (data.passthroughApps.isNotEmpty) const SizedBox(height: 4),
            for (final app in data.passthroughApps)
              RheinmetallSwitchTile(
                key: ValueKey('hardware-passthrough-${app.packageName}'),
                title: Text(app.label),
                subtitle: Text(app.packageName),
                semanticLabel: app.label,
                value: app.checked,
                onChanged: (enabled) => _apply(
                  () => widget.host.setHardwareKeyboardPassthrough(
                    app.packageName,
                    enabled,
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
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final String keyPrefix;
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
            key: ValueKey('hardware-$keyPrefix:${option.key}'),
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
                  style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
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
                          style: TextStyle(fontSize: 11.5, color: cs.onSurface),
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

class _CustomSymbolsSection extends StatefulWidget {
  const _CustomSymbolsSection({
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
  State<_CustomSymbolsSection> createState() => _CustomSymbolsSectionState();
}

class _CustomSymbolsSectionState extends State<_CustomSymbolsSection> {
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
    final atLimit = widget.symbols.length >= widget.maxSymbols;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.lockMessage != null)
            _NoteText(widget.lockMessage!, error: true),
          if (widget.symbols.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final symbol in widget.symbols)
                  InputChip(
                    key: ValueKey('hardware-symbol-chip:$symbol'),
                    label: Text(symbol),
                    selected: true,
                    isEnabled: enabled,
                    onSelected: enabled
                        ? (_) => widget.onChange(
                            widget.symbols.where((s) => s != symbol).toList(),
                          )
                        : null,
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('hardware-symbol-input'),
                  controller: _controller,
                  enabled: enabled && !atLimit,
                  textInputAction: TextInputAction.done,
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
                key: const ValueKey('hardware-symbol-add'),
                onPressed: _canAdd ? _add : null,
                child: const Text('添加'),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
                  key: ValueKey('hardware-preset-symbol:$preset'),
                  label: Text(preset),
                  selected: widget.symbols.contains(preset),
                  onSelected:
                      enabled && (widget.symbols.contains(preset) || !atLimit)
                      ? (active) {
                          if (widget.symbols.contains(preset)) {
                            widget.onChange(
                              widget.symbols.where((s) => s != preset).toList(),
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
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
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
    if (!error) {
      return RheinmetallInfoNote(
        text: text,
        padding: const EdgeInsets.only(top: 6),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.35,
          fontWeight: FontWeight.w600,
          color: cs.error,
        ),
      ),
    );
  }
}
