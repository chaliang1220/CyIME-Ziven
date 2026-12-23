import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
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
  CandidateSettingsData? _candidate;
  KeyEffectData? _keyEffect;
  GestureSettingsData? _gesture;
  double _soundVolume = 50;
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
              title: const Text('空格左右滑移光标'),
              subtitle: const Text('按住空格左右滑动移动光标'),
              semanticLabel: '空格左右滑移光标',
              value: spaceCursor,
              onChanged: (value) => _applyGesture(
                () => widget.host.setGestureChoice(
                  'spaceHold',
                  value ? 'CURSOR' : 'REPEAT',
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
              subtitle: const Text('一笔划过多个按键输入整词'),
              semanticLabel: '滑行输入',
              value: _glideOn(gesture),
              onChanged: (value) => _toggleSlide('GLIDE', value),
            ),
          ],
        ),
      ],
    );
  }
}
