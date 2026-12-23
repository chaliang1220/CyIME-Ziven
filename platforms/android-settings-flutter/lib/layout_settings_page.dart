import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'hardware_keyboard_settings_page.dart';
import 'models/candidate.dart';
import 'models/gesture_settings.dart';
import 'models/key_effect.dart';
import 'models/settings_overview.dart';

const _heightPresets = <(String, String)>[
  ('compact', '紧凑'),
  ('standard', '标准'),
  ('comfortable', '舒适'),
];

const _candidatePresets = <(int, String)>[(16, '小'), (19, '中'), (23, '大')];

const _inputTextLocations = <(String, String)>[
  ('input_box', '显示在输入框'),
  ('candidate_bar', '显示在候选栏'),
];

const _preeditStyles = <(String, String, String)>[
  ('bubble', '气泡', '浮在键盘上方，会挡住一点输入框'),
  ('line', '小标签', '贴着键盘上边，和拼音一样宽，不挡输入框'),
  ('block', '方块', '比小标签更高、字更大，不挡输入框'),
  ('strip', '整行', '键盘加高一行放拼音，和键盘连成一块'),
];

const _preeditAligns = <(String, String)>[
  ('left', '靠左'),
  ('center', '居中'),
  ('right', '靠右'),
];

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
  String _heightPreset = 'standard';
  late bool _numberRow = widget.initial.numberRow;
  late bool _enterSends = widget.initial.enterSends;
  CandidateSettingsData? _candidate;
  KeyEffectData? _keyEffect;
  GestureSettingsData? _gesture;
  double _soundVolume = 50;
  double? _preeditOpacityDraft;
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
      final results = await Future.wait<Object>([
        widget.host.getKeyboardHeightPreset(),
        widget.host.getKeyEffectSettings(),
        widget.host.getCandidateSettings(),
        widget.host.getGestureSettings(),
      ]);
      if (!mounted) return;
      final effect = results[1] as KeyEffectData;
      setState(() {
        _heightPreset = results[0] as String;
        _keyEffect = effect;
        _soundVolume = effect.soundVolume.toDouble();
        _candidate = results[2] as CandidateSettingsData;
        _gesture = results[3] as GestureSettingsData;
        _preeditOpacityDraft = null;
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

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('保存失败，请重试'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveHeight(String preset) async {
    final previous = _heightPreset;
    setState(() => _heightPreset = preset);
    try {
      final saved = await widget.host.setKeyboardHeightPreset(preset);
      if (!mounted) return;
      setState(() => _heightPreset = saved);
    } catch (_) {
      if (!mounted) return;
      setState(() => _heightPreset = previous);
      _showError();
    }
  }

  Future<void> _saveNumberRow(bool enabled) async {
    final previous = _numberRow;
    setState(() => _numberRow = enabled);
    try {
      await widget.host.setKeyboardLayoutToggle('numberRow', enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _numberRow = previous);
      _showError();
    }
  }

  Future<void> _saveEnterSends(bool enabled) async {
    final previous = _enterSends;
    setState(() => _enterSends = enabled);
    try {
      await widget.host.setKeyboardLayoutToggle('enterSends', enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _enterSends = previous);
      _showError();
    }
  }

  Future<void> _saveCandidateSize(int sp) async {
    try {
      final data = await widget.host.setCandidateNumber(
        'candidateTextSize',
        sp.toDouble(),
      );
      if (!mounted) return;
      setState(() => _candidate = data);
    } catch (_) {
      _showError();
    }
  }

  Future<void> _applyCandidate(
    Future<CandidateSettingsData> Function() action,
  ) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() => _candidate = data);
    } catch (_) {
      _showError();
    }
  }

  Future<void> _savePreeditBubbleOpacity(double value) async {
    try {
      final data = await widget.host.setCandidateNumber(
        'preeditBubbleOpacity',
        value,
      );
      if (!mounted) return;
      setState(() {
        _candidate = data;
        _preeditOpacityDraft = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _preeditOpacityDraft = null);
      _showError();
    }
  }

  Future<void> _applyEffect(Future<KeyEffectData> Function() action) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() {
        _keyEffect = data;
        _soundVolume = data.soundVolume.toDouble();
      });
    } catch (_) {
      _showError();
    }
  }

  Future<void> _applyGesture(
    Future<GestureSettingsData> Function() action,
  ) async {
    try {
      final data = await action();
      if (!mounted) return;
      setState(() => _gesture = data);
    } catch (_) {
      _showError();
    }
  }

  Future<void> _toggleSlide(String slide, bool enabled) async {
    final current = _gesture;
    if (current == null) return;
    try {
      var data = current;
      for (final keyboard in current.keyboards) {
        final slideState = keyboard.slides.where((item) => item.name == slide);
        if (slideState.isEmpty) continue;
        data = await widget.host.setKeySlide(keyboard.name, slide, enabled);
      }
      if (!mounted) return;
      setState(() => _gesture = data);
    } catch (_) {
      _showError();
    }
  }

  bool _cornerOn(GestureSettingsData data) =>
      data.keyboards.isNotEmpty &&
      data.keyboards.every((kb) => kb.corner.cornerOn);

  bool _glideOn(GestureSettingsData data) => data.keyboards.any(
    (kb) => kb.slides.any((slide) => slide.name == 'GLIDE' && slide.enabled),
  );

  @override
  Widget build(BuildContext context) {
    return RheinmetallPageScaffold(
      title: '键盘与手感',
      code: 'ZIME // KEYBOARD & FEEL',
      onBack: () => Navigator.of(context).pop(),
      child: _buildBody(context),
    );
  }

  Widget _buildPreeditCard(
    BuildContext context,
    CandidateSettingsData candidate,
  ) {
    final style = _preeditStyles.firstWhere(
      (item) => item.$1 == candidate.preeditStyle,
      orElse: () => _preeditStyles.first,
    );
    final opacity = (_preeditOpacityDraft ?? candidate.preeditBubbleOpacity)
        .clamp(0.2, 1.0)
        .toDouble();
    final onSurfaceVariant = Theme.of(context).colorScheme.onSurfaceVariant;
    return RheinmetallCard(
      title: '拼音显示',
      code: 'MODULE // PREEDIT',
      children: [
        const RheinmetallSettingRow(
          contentPadding: EdgeInsets.symmetric(vertical: 4),
          title: Text('编码显示'),
          subtitle: Text('未上屏的编码显示在哪里'),
        ),
        const SizedBox(height: 8),
        RheinmetallSegmented<String>(
          values: _inputTextLocations.map((item) => item.$1).toList(),
          selected: candidate.inputTextLocation,
          labelOf: (value) =>
              _inputTextLocations.firstWhere((item) => item.$1 == value).$2,
          onSelected: (value) => _applyCandidate(
            () => widget.host.setCandidateChoice('inputTextLocation', value),
          ),
        ),
        if (candidate.inputTextLocation == 'candidate_bar') ...[
          const RheinmetallRuleDivider(),
          RheinmetallSwitchTile(
            title: const Text('显示拼音编辑栏'),
            subtitle: const Text('打字时显示拼音，部分方案可点按修改'),
            semanticLabel: '显示拼音编辑栏',
            value: candidate.showPreeditPreview,
            onChanged: (value) => _applyCandidate(
              () => widget.host.setCandidateToggle('showPreeditPreview', value),
            ),
          ),
          if (candidate.showPreeditPreview) ...[
            const RheinmetallRuleDivider(),
            const RheinmetallSettingRow(
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              title: Text('拼音位置'),
              subtitle: Text('气泡、小标签、方块或键盘顶上一行'),
            ),
            const SizedBox(height: 8),
            RheinmetallSegmented<String>(
              values: _preeditStyles.map((item) => item.$1).toList(),
              selected: style.$1,
              labelOf: (value) =>
                  _preeditStyles.firstWhere((item) => item.$1 == value).$2,
              onSelected: (value) => _applyCandidate(
                () => widget.host.setCandidateChoice('preeditStyle', value),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              style.$3,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: onSurfaceVariant,
              ),
            ),
            const RheinmetallRuleDivider(),
            const RheinmetallSettingRow(
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              title: Text('拼音靠哪边'),
              subtitle: Text('四种样式都能选靠左、居中或靠右'),
            ),
            const SizedBox(height: 8),
            RheinmetallSegmented<String>(
              values: _preeditAligns.map((item) => item.$1).toList(),
              selected: candidate.preeditAlign,
              labelOf: (value) =>
                  _preeditAligns.firstWhere((item) => item.$1 == value).$2,
              onSelected: (value) => _applyCandidate(
                () => widget.host.setCandidateChoice('preeditAlign', value),
              ),
            ),
            if (candidate.preeditStyle != 'bubble') ...[
              const RheinmetallRuleDivider(),
              RheinmetallSwitchTile(
                title: const Text('拼音显示改正后的读音'),
                subtitle: const Text('首选是纠错来的词时换成改正后的读音，改动的字母标红'),
                semanticLabel: '拼音显示改正后的读音',
                value: candidate.preeditLineCorrected,
                onChanged: (value) => _applyCandidate(
                  () => widget.host.setCandidateToggle(
                    'preeditLineCorrected',
                    value,
                  ),
                ),
              ),
            ] else ...[
              const RheinmetallRuleDivider(),
              RheinmetallSettingRow(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                title: const Text('拼音气泡不透明度'),
                subtitle: Text('调低更透明 · ${(opacity * 100).round()}%'),
              ),
              Slider(
                value: opacity,
                min: 0.2,
                max: 1.0,
                divisions: 16,
                onChanged: (value) => setState(() {
                  _preeditOpacityDraft = (value * 20).round() / 20;
                }),
                onChangeEnd: _savePreeditBubbleOpacity,
              ),
            ],
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('拼音显示声调'),
              subtitle: const Text("按首选字标调，如 jiù'shì'zhè'yàng，只改显示"),
              semanticLabel: '拼音显示声调',
              value: candidate.preeditTones,
              onChanged: (value) => _applyCandidate(
                () => widget.host.setCandidateToggle('preeditTones', value),
              ),
            ),
          ],
        ],
        const RheinmetallRuleDivider(),
        RheinmetallSwitchTile(
          title: const Text('显示纠错标记'),
          subtitle: const Text('在纠错候选旁显示改正后的拼音'),
          semanticLabel: '显示纠错标记',
          value: candidate.showCorrectionMarks,
          onChanged: (value) => _applyCandidate(
            () => widget.host.setCandidateToggle('showCorrectionMarks', value),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (_loadError != null ||
        _candidate == null ||
        _keyEffect == null ||
        _gesture == null) {
      return RheinmetallLoadError(message: '加载键盘设置失败', onRetry: _load);
    }
    final candidate = _candidate!;
    final effect = _keyEffect!;
    final gesture = _gesture!;
    final selectedSize = _candidatePresets.reduce(
      (a, b) =>
          (candidate.candidateTextSize - a.$1).abs() <=
              (candidate.candidateTextSize - b.$1).abs()
          ? a
          : b,
    );
    final vibrationOn = effect.hapticMode != 'disabled';
    final spaceCursor = gesture.cursor.spaceHold == 'CURSOR';
    final spaceVoice = gesture.cursor.spaceHold == 'VOICE_TOGGLE';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '尺寸与候选',
          code: 'MODULE // SIZE',
          children: [
            const RheinmetallSettingRow(
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              title: Text('键盘高度'),
              subtitle: Text('紧凑、标准、舒适三档'),
            ),
            const SizedBox(height: 8),
            RheinmetallSegmented<String>(
              values: _heightPresets.map((item) => item.$1).toList(),
              selected: _heightPreset,
              labelOf: (value) =>
                  _heightPresets.firstWhere((item) => item.$1 == value).$2,
              onSelected: _saveHeight,
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('数字行'),
              subtitle: const Text('在键盘顶部显示 1–0 数字键'),
              semanticLabel: '数字行',
              value: _numberRow,
              onChanged: _saveNumberRow,
            ),
            const RheinmetallRuleDivider(),
            const RheinmetallSettingRow(
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              title: Text('候选字号'),
              subtitle: Text('小、中、大三档'),
            ),
            const SizedBox(height: 8),
            RheinmetallSegmented<int>(
              values: _candidatePresets.map((item) => item.$1).toList(),
              selected: selectedSize.$1,
              labelOf: (value) =>
                  _candidatePresets.firstWhere((item) => item.$1 == value).$2,
              onSelected: _saveCandidateSize,
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildPreeditCard(context, candidate),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '输入习惯',
          code: 'MODULE // INPUT',
          children: [
            RheinmetallSwitchTile(
              title: const Text('回车发送'),
              subtitle: Text(
                _enterSends ? '应用支持时点按发送，长按换行' : '回车换行，!@# + 回车发送',
              ),
              semanticLabel: '回车发送',
              value: _enterSends,
              onChanged: _saveEnterSends,
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '按键反馈',
          code: 'MODULE // FEEDBACK',
          children: [
            RheinmetallSwitchTile(
              title: const Text('按键震动'),
              subtitle: const Text('按下按键时轻微震动'),
              semanticLabel: '按键震动',
              value: vibrationOn,
              onChanged: (value) => _applyEffect(
                () => widget.host.setKeyEffectChoice(
                  'hapticMode',
                  value ? 'enabled' : 'disabled',
                ),
              ),
            ),
            const RheinmetallRuleDivider(),
            const RheinmetallSettingRow(
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              title: Text('震动强度'),
              subtitle: Text('从很轻到很强共五档'),
            ),
            const SizedBox(height: 8),
            RheinmetallSegmented<int>(
              values: List<int>.generate(effect.maxLevel + 1, (i) => i),
              selected: effect.pressLevel.clamp(0, effect.maxLevel),
              labelOf: effect.levelLabel,
              enabled: vibrationOn,
              onSelected: (level) => _applyEffect(
                () => widget.host.setKeyEffectVibrationStrength('press', level),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('按键音效'),
              subtitle: const Text('按键时播放按键音'),
              semanticLabel: '按键音效',
              value: effect.soundEnabled,
              onChanged: (value) => _applyEffect(
                () => widget.host.setKeyEffectToggle('soundEnabled', value),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSettingRow(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              title: const Text('按键音量'),
              subtitle: Text('${_soundVolume.round()}%'),
            ),
            Slider(
              value: _soundVolume.clamp(0, 100),
              min: 0,
              max: 100,
              divisions: 20,
              onChanged: effect.soundEnabled
                  ? (value) => setState(() => _soundVolume = value)
                  : null,
              onChangeEnd: effect.soundEnabled
                  ? (value) => _applyEffect(
                      () => widget.host.setKeyEffectNumber(
                        'soundVolume',
                        value.roundToDouble(),
                      ),
                    )
                  : null,
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('按键弹窗气泡'),
              subtitle: const Text('按下按键时弹出放大提示'),
              semanticLabel: '按键弹窗气泡',
              value: effect.showPressBubble,
              onChanged: (value) => _applyEffect(
                () => widget.host.setKeyEffectToggle('showPressBubble', value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '核心手势',
          code: 'MODULE // GESTURES',
          children: [
            RheinmetallSwitchTile(
              title: const Text('长按空格移动光标'),
              subtitle: const Text('关闭后按住空格说话，松手上屏。在键区左右滑动移动光标。'),
              note: spaceVoice && !gesture.cursor.sttEnabled
                  ? '打开「语音转文本」后可用'
                  : null,
              semanticLabel: '长按空格移动光标',
              value: spaceCursor,
              onChanged: (value) => _applyGesture(
                () => widget.host.setGestureChoice(
                  'spaceHold',
                  value ? 'CURSOR' : 'VOICE_TOGGLE',
                ),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('退格左滑删除'),
              subtitle: const Text('按住删除键左右滑动，连续删除文字'),
              semanticLabel: '退格左滑删除',
              value: gesture.delete.swipeDistanceDelete,
              onChanged: (value) => _applyGesture(
                () =>
                    widget.host.setGestureToggle('swipeDistanceDelete', value),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('上滑输数字/符号'),
              subtitle: const Text('在按键上滑动输入角标里的数字和符号'),
              semanticLabel: '上滑输数字/符号',
              value: _cornerOn(gesture),
              onChanged: (value) => _toggleSlide('CORNER', value),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('滑行输入'),
              subtitle: Text(
                spaceVoice ? '键区横滑移动光标时暂停滑行输入' : '一笔划过多个按键输入整词',
              ),
              semanticLabel: '滑行输入',
              value: !spaceVoice && _glideOn(gesture),
              onChanged: spaceVoice ? null : (value) => _toggleSlide('GLIDE', value),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '键帽字母大小写',
          children: [
            RheinmetallSwitchTile(
              title: const Text('中文键帽显示大写'),
              subtitle: const Text('关闭时默认显示小写'),
              semanticLabel: '中文键帽显示大写',
              value: gesture.shared.chineseKeyLabelsUpper,
              onChanged: (value) => _applyGesture(
                () => widget.host.setGestureToggle('chineseKeyLabelsUpper', value),
              ),
            ),
            const RheinmetallRuleDivider(),
            RheinmetallSwitchTile(
              title: const Text('英文键帽显示大写'),
              subtitle: const Text('关闭时默认显示小写'),
              semanticLabel: '英文键帽显示大写',
              value: gesture.shared.englishKeyLabelsUpper,
              onChanged: (value) => _applyGesture(
                () => widget.host.setGestureToggle('englishKeyLabelsUpper', value),
              ),
            ),
            const Text('实际输入大小写仍由 Shift 控制'),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '物理键盘',
          code: 'MODULE // HARDWARE KEYBOARD',
          children: [
            RheinmetallSettingRow(
              key: const ValueKey('layout-hardware-keyboard'),
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              secondary: Icon(
                Icons.keyboard_alt_outlined,
                size: 19,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              title: const Text('物理键盘'),
              subtitle: const Text('语言切换、工具快捷键、候选窗口与悬浮工具栏'),
              trailing: Icon(
                Icons.chevron_right,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      HardwareKeyboardSettingsPage(host: widget.host),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
