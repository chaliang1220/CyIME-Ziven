import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/gesture_settings.dart';

class GesturesSettingsPage extends StatefulWidget {
  const GesturesSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<GesturesSettingsPage> createState() => _GesturesSettingsPageState();
}

class _GesturesSettingsPageState extends State<GesturesSettingsPage> {
  GestureSettingsData? _data;
  Object? _loadError;
  String _keyboard = 'CHINESE_LETTERS';
  bool _timingExpanded = false;
  final Map<String, double> _drafts = {};
  String? _tryResult;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getGestureSettings();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadError = null;
        if (data.keyboards.isNotEmpty &&
            !data.keyboards.any((kb) => kb.name == _keyboard)) {
          _keyboard = data.keyboards.first.name;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _apply(Future<GestureSettingsData> Function() action) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() {
        _data = data;
        _drafts.clear();
        if (data.note != null && data.note!.isNotEmpty) {
          _showMessage(data.note!);
        }
        if (data.keyboards.isNotEmpty &&
            !data.keyboards.any((kb) => kb.name == _keyboard)) {
          _keyboard = data.keyboards.first.name;
        }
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

  Future<void> _openNative(String route) async {
    try {
      await widget.host.openNativeRoute(route);
    } catch (_) {
      _showMessage('打开设置页失败');
    }
  }

  Future<void> _openTool(String tool) async {
    try {
      await widget.host.openLayoutTool(tool);
    } catch (_) {
      _showMessage('打开设置页失败');
    }
  }

  double _value(String name, double fallback) => _drafts[name] ?? fallback;

  Widget _slider({
    required String name,
    required String title,
    required String? description,
    required double value,
    required double min,
    required double max,
    required int divisions,
    String? display,
  }) {
    final current = _value(name, value);
    final label = display ?? title;
    return _SliderRow(
      title: label,
      description: description,
      value: current.clamp(min, max),
      min: min,
      max: max,
      divisions: divisions,
      onChanged: (next) => setState(() => _drafts[name] = next),
      onChangeEnd: (next) {
        setState(() => _drafts[name] = next);
        _apply(() => widget.host.setGestureNumber(name, next));
      },
    );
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
                          '按键与手势',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // GESTURES',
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
                                        '加载按键与手势设置失败',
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

  Widget _buildList(BuildContext context, GestureSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final keyboard = data.keyboards.firstWhere(
      (kb) => kb.name == _keyboard,
      orElse: () => data.keyboards.first,
    );
    final shared = data.shared;
    final delete = data.delete;
    final cursor = data.cursor;
    final edge = data.edge;
    final english = data.englishLongPress;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '选键盘',
          code: 'MODULE // KEYBOARD',
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.9,
              children: [
                for (final kb in data.keyboards)
                  _KeyboardPickTile(
                    keyboard: kb,
                    selected: kb.name == keyboard.name,
                    onTap: () => setState(() {
                      _keyboard = kb.name;
                      _tryResult = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '下面「键上手势」和「角标输入方式」只改这个键盘。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '键上手势',
          code: 'ZIME // SLIDES',
          children: [
            for (var i = 0; i < keyboard.slides.length; i++) ...[
              if (i > 0) _divider(cs),
              _SlideRow(
                slide: keyboard.slides[i],
                onChanged: (enabled) => _apply(
                  () => widget.host.setKeySlide(
                    keyboard.name,
                    keyboard.slides[i].name,
                    enabled,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '角标输入方式',
          code: 'ZIME // CORNER',
          children: [
            if (!keyboard.corner.cornerOn)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '「输入角标」关着，这个键盘没有角标',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.error,
                  ),
                ),
              ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.65,
              children: [
                for (final mode in keyboard.corner.modes)
                  _CornerModeTile(
                    mode: mode,
                    selected: mode.name == keyboard.corner.stored,
                    enabled: keyboard.corner.cornerOn,
                    onTap: () => _apply(
                      () => widget.host.setGestureCornerMode(
                        keyboard.name,
                        mode.name,
                      ),
                    ),
                  ),
              ],
            ),
            if (keyboard.corner.temporaryNote != null)
              _NoteText(keyboard.corner.temporaryNote!),
            if (keyboard.corner.strokeNote != null)
              _NoteText(keyboard.corner.strokeNote!),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '所有键盘共用',
          code: 'ZIME // SHARED',
          children: [
            Text(
              '角标滑动方向',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SharedDirectionTile(
                    label: '同向',
                    sample: keyboard.sampleLabel,
                    upper: keyboard.sampleUpper,
                    lower: keyboard.sampleLower,
                    up: keyboard.sampleUpper,
                    down: keyboard.sampleLower,
                    selected: shared.reverseSymbolSwipe,
                    onTap: () => _apply(
                      () => widget.host.setGestureChoice(
                        'reverseSymbolSwipe',
                        'same',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SharedDirectionTile(
                    label: '反向',
                    sample: keyboard.sampleLabel,
                    upper: keyboard.sampleUpper,
                    lower: keyboard.sampleLower,
                    up: keyboard.sampleLower,
                    down: keyboard.sampleUpper,
                    selected: !shared.reverseSymbolSwipe,
                    onTap: () => _apply(
                      () => widget.host.setGestureChoice(
                        'reverseSymbolSwipe',
                        'reverse',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '所有键盘一样；删除键的方向在「删除键」里单独设',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            _divider(cs),
            _slider(
              name: 'symbolLongPressSeconds',
              title: '长按时长：${shared.symbolLongPressLabel} 秒',
              display:
                  '长按时长：${_value('symbolLongPressSeconds', shared.symbolLongPressSeconds).toStringAsFixed(1)} 秒',
              description: shared.longPressNote,
              value: shared.symbolLongPressSeconds,
              min: 0.1,
              max: 1.0,
              divisions: 18,
            ),
            _divider(cs),
            _slider(
              name: 'symbolSwipeDp',
              title: '角标与动作滑动距离：${shared.symbolSwipeDp.toInt()} dp',
              display:
                  '角标与动作滑动距离：${_value('symbolSwipeDp', shared.symbolSwipeDp).round()} dp',
              description: '滑多远出角标或按键滑动动作，越大越不容易误触',
              value: shared.symbolSwipeDp,
              min: 30,
              max: 90,
              divisions: 15,
            ),
            _divider(cs),
            _slider(
              name: 'fourteenLetterSwipeDp',
              title:
                  '选字母与拂动距离：${shared.fourteenLetterSwipeDp.toInt()} dp',
              display:
                  '选字母与拂动距离：${_value('fourteenLetterSwipeDp', shared.fourteenLetterSwipeDp).round()} dp',
              description: '双字母键左右滑、九键拂动、日语假名拂动选字母的距离',
              value: shared.fourteenLetterSwipeDp,
              min: 12,
              max: 72,
              divisions: 30,
            ),
            _divider(cs),
            _LinkRow(
              icon: Icons.dashboard_customize_outlined,
              title: '改每个键的符号和滑动动作',
              subtitle: '哪个键出什么、26 键与九键滑动动作，在「自定义按键」里',
              onTap: () => _openTool('key_editor'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '试一下',
          code: 'ZIME // TRY',
          children: [
            Center(
              child: Text(
                _tryResult ?? '按一下、滑一下或长按这个键',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: _TryKeyFace(
                tryKey: keyboard.tryKey,
                swipePx: shared.symbolSwipeDp * 0.6,
                label: keyboard.sampleLabel,
                upper: keyboard.sampleUpper,
                lower: keyboard.sampleLower,
                onResult: (text) => setState(() => _tryResult = text),
              ),
            ),
            const SizedBox(height: 10),
            _TryLine(label: '点按', result: keyboard.tryKey.plan.tap),
            _TryLine(label: '↑上滑', result: keyboard.tryKey.plan.up),
            _TryLine(label: '↓下滑', result: keyboard.tryKey.plan.down),
            _TryLine(
              label: '←→左右滑',
              result:
                  keyboard.tryKey.plan.left != null ||
                      keyboard.tryKey.plan.right != null
                  ? '${keyboard.tryKey.plan.left ?? '无'} / ${keyboard.tryKey.plan.right ?? '无'}'
                  : keyboard.tryKey.side,
            ),
            _TryLine(label: '长按', result: keyboard.tryKey.plan.longPress),
            if (keyboard.corner.strokeNote != null)
              _TryLine(
                label: '打拼音时',
                result:
                    '滑动 笔画，长按 ${keyboard.tryKey.strokeLongPress ?? '无'}',
              ),
            _NoteText('「无」= 这个方向没绑动作：滑到别的键松手按那个键'),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '英文长按弹出',
          code: 'ZIME // ENGLISH',
          children: [
            Text(
              '英文键盘长按字母弹出的一排里有什么。大小写总在，下面勾几类就多几类。中文键盘和韩语等语言键盘不受影响。',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: cs.onSurfaceVariant,
              ),
            ),
            if (english.hint != null) _NoteText(english.hint!, error: true),
            for (var i = 0; i < english.groups.length; i++) ...[
              _divider(cs),
              _EnglishGroupRow(
                group: english.groups[i],
                onChanged: (checked) => _apply(
                  () => widget.host.setEnglishLongPressGroup(
                    english.groups[i].name,
                    checked,
                  ),
                ),
              ),
            ],
            _divider(cs),
            Text(
              english.previewA,
              style: TextStyle(fontSize: 12.5, color: cs.onSurface),
            ),
            const SizedBox(height: 2),
            Text(
              english.previewQ,
              style: TextStyle(fontSize: 12.5, color: cs.onSurface),
            ),
            _NoteText(
              '勾得多，弹出的一排会收窄。xime.custom.yaml 里给某个键自己写了 long_press 的，那个键照你写的。',
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '删除键',
          code: 'ZIME // DELETE',
          children: [
            _ToggleRow(
              title: '左右滑动删除',
              subtitle: '按住删除键左右滑动，连续删除光标前后的字',
              value: delete.swipeDistanceDelete,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('swipeDistanceDelete', v),
              ),
            ),
            _divider(cs),
            _slider(
              name: 'deleteRepeatSpeed',
              title: '长按删除速度',
              display:
                  '长按删除速度：${_repeatLabel(delete, _value('deleteRepeatSpeed', delete.deleteRepeatSpeedIndex.toDouble()))}',
              description: '按住删除键时连续删除的快慢',
              value: delete.deleteRepeatSpeedIndex.toDouble(),
              min: 0,
              max: (delete.deleteRepeatSpeedLabels.length - 1).clamp(1, 10).toDouble(),
              divisions: (delete.deleteRepeatSpeedLabels.length - 1).clamp(1, 10),
            ),
            _divider(cs),
            _ToggleRow(
              title: '删除键单独反向',
              subtitle: '开：上滑清空、下滑撤回；关：下滑清空、上滑撤回。和角标方向无关',
              value: delete.reverseDeleteSwipe,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('reverseDeleteSwipe', v),
              ),
            ),
            _divider(cs),
            _slider(
              name: 'clearSwipePercent',
              title: '清空滑动距离：${delete.clearSwipePercent == 100 ? '标准' : '${delete.clearSwipePercent}%'}',
              display:
                  '清空滑动距离：${_clearDistanceLabel(_value('clearSwipePercent', delete.clearSwipePercent.toDouble()))}',
              description: '删除键滑动清空要滑多远',
              value: delete.clearSwipePercent.toDouble(),
              min: 70,
              max: 120,
              divisions: 5,
            ),
            _divider(cs),
            _ToggleRow(
              title: '打字中清空整个输入框',
              subtitle: '打字时滑动清空，输入框里的字也清掉',
              value: delete.clearAllWhileComposing,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('clearAllWhileComposing', v),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '只清空光标前的内容',
              subtitle: '清空时保留光标后面的字',
              value: delete.clearBeforeCursorOnly,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('clearBeforeCursorOnly', v),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '退格直接删字',
              subtitle: '有联想词时，退格直接删字',
              value: delete.deleteSkipsAssociation,
              warning: delete.predictionOn ? null : '「智能联想」关着，这项不起作用。',
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('deleteSkipsAssociation', v),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '删字后给同音字',
              subtitle: '单删汉字时短暂显示其他同音字，连删不显示',
              value: delete.deleteRecovery,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('deleteRecovery', v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '光标与空格',
          code: 'ZIME // CURSOR',
          children: [
            Text(
              '长按空格',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < cursor.spaceHoldOptions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _SpaceHoldTile(
                      option: cursor.spaceHoldOptions[i],
                      selected:
                          cursor.spaceHoldOptions[i].name == cursor.spaceHold,
                      onTap: () => _apply(
                        () => widget.host.setGestureChoice(
                          'spaceHold',
                          cursor.spaceHoldOptions[i].name,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (cursor.spaceHold == 'VOICE_TOGGLE' && !cursor.sttEnabled)
              _NoteText('打开「语音转文本」后可用', error: true),
            if (cursor.spaceHold == 'VOICE_TOGGLE') ...[
              _divider(cs),
              _ToggleRow(
                title: '上滑取消',
                subtitle: '说话时上滑松手，不上屏',
                value: cursor.voiceSwipeCancel,
                lockMessage: cursor.voiceSwipeCancelLock,
                onChanged: (v) => _apply(
                  () => widget.host.setGestureToggle('voiceSwipeCancel', v),
                ),
              ),
            ],
            _divider(cs),
            _ToggleRow(
              title: '左右滑移动光标',
              subtitle:
                  '所有键盘一起开：在键盘上左右横扫移光标，按住 Shift 滑是选中，上下滑角标照旧；和它冲突的滑行输入、左右滑选字母、拂动选字母、键上手写会关掉，关这个开关不会自动开回来。只想某个键盘移光标，在「按键与手势 › 键上手势」单独开',
              value: cursor.keyboardSwipeOn,
              lockMessage: cursor.keyboardSwipeLock,
              onChanged: (v) => _apply(
                () => widget.host.setGestureChoice(
                  'keyboardSwipe',
                  v ? 'on' : 'off',
                ),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '底部留白滑动移动光标',
              subtitle: '在「键盘尺寸与位置」里拖出底部留白后，在留白处左右滑动移动光标，按住 Shift 滑动是选中文字',
              value: cursor.bottomLiftCursor,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('bottomLiftCursor', v),
              ),
            ),
            if (cursor.showCursorDistance && cursor.showStepHaptics) ...[
              _divider(cs),
              _ToggleRow(
                title: '移动光标时振动',
                subtitle: '光标每移一字振动一下',
                value: cursor.cursorStepHaptic,
                onChanged: (v) => _apply(
                  () => widget.host.setGestureToggle('cursorStepHaptic', v),
                ),
              ),
            ],
            if (cursor.showCursorDistance && cursor.showStepSound) ...[
              _divider(cs),
              _ToggleRow(
                title: '移动光标时播放按键音',
                subtitle: '光标每移一字响一下',
                value: cursor.cursorStepSound,
                onChanged: (v) => _apply(
                  () => widget.host.setGestureToggle('cursorStepSound', v),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '屏幕边缘',
          code: 'ZIME // EDGE',
          children: [
            _ToggleRow(
              title: '贴边按键不触发返回手势',
              subtitle: edge.subtitle,
              value: edge.edgeGestureExclusion,
              enabled: edge.supported,
              onChanged: (v) => _apply(
                () => widget.host.setGestureToggle('edgeGestureExclusion', v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '时长与距离',
          code: 'ZIME // TIMING',
          trailing: IconButton(
            onPressed: () => setState(() => _timingExpanded = !_timingExpanded),
            icon: Icon(
              _timingExpanded ? Icons.expand_less : Icons.expand_more,
            ),
            tooltip: _timingExpanded ? '收起' : '展开',
          ),
          children: [
            if (!_timingExpanded)
              InkWell(
                onTap: () => setState(() => _timingExpanded = true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '空格与语言键长按、光标灵敏度',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else ...[
              _slider(
                name: 'cursorHoldSeconds',
                title:
                    '长按空格多久开始${cursor.spaceHoldActionText}：${cursor.cursorHoldSeconds.toStringAsFixed(1)} 秒',
                display:
                    '长按空格多久开始${cursor.spaceHoldActionText}：${_value('cursorHoldSeconds', cursor.cursorHoldSeconds).toStringAsFixed(1)} 秒',
                description: null,
                value: cursor.cursorHoldSeconds,
                min: 0.1,
                max: 1.0,
                divisions: 9,
              ),
              if (cursor.showCursorDistance) ...[
                _divider(cs),
                _slider(
                  name: 'cursorSwipeLines',
                  title:
                      '从中间滑到屏幕边缘走：${_trimNumber(cursor.cursorSwipeLines)} 行',
                  display:
                      '从中间滑到屏幕边缘走：${_trimNumber(_value('cursorSwipeLines', cursor.cursorSwipeLines))} 行',
                  description: '按输入框宽度算',
                  value: cursor.cursorSwipeLines,
                  min: 0.5,
                  max: 3.0,
                  divisions: 10,
                ),
                _divider(cs),
                _slider(
                  name: 'cursorStepDp',
                  title:
                      '光标移动一字的距离：${cursor.cursorStepDp.toInt()} 档(约 ${cursor.cursorStepMm.toStringAsFixed(1)} 毫米)',
                  display:
                      '光标移动一字的距离：${_value('cursorStepDp', cursor.cursorStepDp).round()} 档',
                  description: '越小越灵敏',
                  value: cursor.cursorStepDp,
                  min: 6,
                  max: 24,
                  divisions: 18,
                ),
              ],
              _divider(cs),
              Text(
                '长按语言键',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _TextChoiceTile(
                      label: '语言列表',
                      selected: !cursor.languageKeyImePicker,
                      onTap: () => _apply(
                        () => widget.host.setGestureToggle(
                          'languageKeyImePicker',
                          false,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TextChoiceTile(
                      label: '输入法列表',
                      selected: cursor.languageKeyImePicker,
                      onTap: () => _apply(
                        () => widget.host.setGestureToggle(
                          'languageKeyImePicker',
                          true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                cursor.languageKeyImePicker
                    ? '弹出系统的输入法列表，换到别的输入法；语言靠点按语言键轮换'
                    : '弹出语言列表，选要打的语言',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              _slider(
                name: 'languageMenuHoldSeconds',
                title:
                    '按住 ${_trim2(cursor.languageMenuHoldSeconds)} 秒弹出',
                display:
                    '按住 ${_trim2(_value('languageMenuHoldSeconds', cursor.languageMenuHoldSeconds))} 秒弹出',
                description: null,
                value: cursor.languageMenuHoldSeconds,
                min: 0.05,
                max: 1.0,
                divisions: 19,
              ),
              _divider(cs),
              _slider(
                name: 'symbolKeyHoldSeconds',
                title:
                    '符号键变 Ctrl 的时长：${cursor.symbolKeyHoldSeconds.toStringAsFixed(1)} 秒',
                display:
                    '符号键变 Ctrl 的时长：${_value('symbolKeyHoldSeconds', cursor.symbolKeyHoldSeconds).toStringAsFixed(1)} 秒',
                description: '长按 !@# 达到设定时间后切换为 Ctrl',
                value: cursor.symbolKeyHoldSeconds,
                min: 0.1,
                max: 2.0,
                divisions: 19,
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '说明',
          code: 'ZIME // HELP',
          children: [
            _LinkRow(
              icon: Icons.lightbulb_outline,
              title: '按键技巧',
              subtitle: 'Shift、Ctrl、九键和其他按键的用法',
              onTap: () => _openNative('layout_display?page=key_tips'),
            ),
          ],
        ),
      ],
    );
  }

  String _repeatLabel(DeleteGesture delete, double value) {
    if (delete.deleteRepeatSpeedLabels.isEmpty) return '';
    final index = value.round().clamp(0, delete.deleteRepeatSpeedLabels.length - 1);
    return delete.deleteRepeatSpeedLabels[index];
  }

  String _clearDistanceLabel(double value) {
    final percent = value.round();
    return percent == 100 ? '标准' : '$percent%';
  }

  String _trimNumber(double value) {
    var text = value.toStringAsFixed(2);
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return text;
  }

  String _trim2(double value) => value.toStringAsFixed(2);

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

class _KeyboardPickTile extends StatelessWidget {
  const _KeyboardPickTile({
    required this.keyboard,
    required this.selected,
    required this.onTap,
  });

  final GestureKeyboard keyboard;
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 16,
              color: cs.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                keyboard.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
              ),
              child: Text(
                keyboard.sampleLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideRow extends StatelessWidget {
  const _SlideRow({required this.slide, required this.onChanged});

  final GestureSlide slide;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slide.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  slide.subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RheinmetallSwitch(
            value: slide.enabled,
            onChanged: onChanged,
            semanticLabel: slide.title,
          ),
        ],
      ),
    );
  }
}

class _CornerModeTile extends StatelessWidget {
  const _CornerModeTile({
    required this.mode,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final GestureCornerMode mode;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(2),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 15,
                    color: cs.primary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      mode.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  if (mode.badge != null)
                    Text(
                      mode.badge!,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '↑ ${mode.plan.up}   ↓ ${mode.plan.down}',
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurfaceVariant,
                ),
              ),
              Text(
                '长按 ${mode.plan.longPress}',
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SharedDirectionTile extends StatelessWidget {
  const _SharedDirectionTile({
    required this.label,
    required this.sample,
    required this.upper,
    required this.lower,
    required this.up,
    required this.down,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String sample;
  final String? upper;
  final String? lower;
  final String? up;
  final String? down;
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
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    sample,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '↑上滑 ${up ?? '无'}   ↓下滑 ${down ?? '无'}',
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (upper != null || lower != null)
                        Text(
                          '角标 ${upper ?? '无'} / ${lower ?? '无'}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: cs.onSurfaceVariant.withValues(alpha: 0.85),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.title,
    required this.description,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final String title;
  final String? description;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
          if (description != null)
            Text(
              description!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: cs.onSurfaceVariant,
              ),
            ),
        ],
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
    this.warning,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? lockMessage;
  final String? warning;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = lockMessage != null;
    return Padding(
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
                if (warning != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      warning!,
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
            onChanged: (locked || !enabled) ? null : onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _EnglishGroupRow extends StatelessWidget {
  const _EnglishGroupRow({required this.group, required this.onChanged});

  final EnglishLongPressGroup group;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                Text(
                  group.sample,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          RheinmetallSwitch(
            value: group.checked,
            onChanged: onChanged,
            semanticLabel: group.title,
          ),
        ],
      ),
    );
  }
}

class _SpaceHoldTile extends StatelessWidget {
  const _SpaceHoldTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final CursorSpaceHoldOption option;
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
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 15,
                  color: cs.primary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              option.hint,
              style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextChoiceTile extends StatelessWidget {
  const _TextChoiceTile({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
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

class _TryKeyFace extends StatefulWidget {
  const _TryKeyFace({
    required this.tryKey,
    required this.swipePx,
    required this.label,
    required this.upper,
    required this.lower,
    required this.onResult,
  });

  final GestureTryKey tryKey;
  final double swipePx;
  final String label;
  final String? upper;
  final String? lower;
  final ValueChanged<String> onResult;

  @override
  State<_TryKeyFace> createState() => _TryKeyFaceState();
}

class _TryKeyFaceState extends State<_TryKeyFace> {
  Offset? _start;
  Offset? _last;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    final plan = widget.tryKey.plan;
    return GestureDetector(
      onTap: () => widget.onResult('点按 → ${plan.tap}'),
      onLongPress: () => widget.onResult('长按 → ${plan.longPress}'),
      onPanStart: (details) {
        _start = details.localPosition;
        _last = details.localPosition;
      },
      onPanUpdate: (details) => _last = details.localPosition,
      onPanEnd: (_) {
        final start = _start;
        final last = _last;
        if (start == null || last == null) return;
        final delta = last - start;
        final threshold = widget.swipePx;
        if (delta.distance < threshold) {
          widget.onResult('点按 → ${plan.tap}');
          return;
        }
        if (delta.dy.abs() >= delta.dx.abs()) {
          if (delta.dy < 0) {
            widget.onResult('上滑 → ${plan.up}');
          } else {
            widget.onResult('下滑 → ${plan.down}');
          }
        } else if (delta.dx < 0) {
          widget.onResult('左滑 → ${plan.left ?? widget.tryKey.side}');
        } else {
          widget.onResult('右滑 → ${plan.right ?? widget.tryKey.side}');
        }
      },
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: tokens.panelWell,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.75),
          ),
        ),
        child: Stack(
          children: [
            if (widget.upper != null)
              Positioned(
                left: 6,
                top: 4,
                child: Text(
                  widget.upper!,
                  style: TextStyle(
                    fontSize: 11,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            if (widget.lower != null)
              Positioned(
                right: 6,
                bottom: 4,
                child: Text(
                  widget.lower!,
                  style: TextStyle(
                    fontSize: 11,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            Center(
              child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: widget.label.length > 2 ? 18 : 26,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TryLine extends StatelessWidget {
  const _TryLine({required this.label, required this.result});

  final String label;
  final String result;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              result,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cs.primary,
              ),
            ),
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
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Container(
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
            ),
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
