import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/key_effect.dart';

class KeyEffectPage extends StatefulWidget {
  const KeyEffectPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<KeyEffectPage> createState() => _KeyEffectPageState();
}

class _KeyEffectPageState extends State<KeyEffectPage> {
  KeyEffectData? _data;
  Object? _loadError;
  final Map<String, double> _drafts = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.host.getKeyEffectSettings();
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

  Future<void> _apply(Future<KeyEffectData> Function() action) async {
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

  void _persistNumber(String name, double value) {
    setState(() => _drafts[name] = value);
    _apply(() => widget.host.setKeyEffectNumber(name, value));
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
                          '按键效果',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: cs.onSurface,
                          ),
                        ),
                        Text(
                          'ZIME // KEY EFFECTS',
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
                                ? const CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '加载按键效果设置失败',
                                        style: TextStyle(
                                          color: cs.onSurfaceVariant,
                                        ),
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

  Widget _buildList(BuildContext context, KeyEffectData data) {
    final cs = Theme.of(context).colorScheme;
    final volume = _value('soundVolume', data.soundVolume.toDouble());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        RheinmetallCard(
          title: '按键音效',
          code: 'ZIME // KEY SOUND',
          children: [
            _ToggleRow(
              title: '启用按键音',
              subtitle: '按键时播放音效',
              value: data.soundEnabled,
              onChanged: (value) => _apply(
                () => widget.host.setKeyEffectToggle('soundEnabled', value),
              ),
            ),
            if (data.soundEnabled) ...[
              _divider(cs),
              Text(
                '按键音色',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '选好立即生效',
                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ArtChoiceCard(
                      title: 'Rain75 紫薇轴',
                      art: '▣',
                      artCaption: '默认 · 线性轴',
                      selected: data.soundStyle == 'mahjong',
                      onTap: () => _apply(
                        () => widget.host.setKeyEffectChoice(
                          'soundStyle',
                          'mahjong',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ArtChoiceCard(
                      title: '经典音色',
                      art: '♪',
                      artCaption: '屏幕键盘原音',
                      selected: data.soundStyle == 'default',
                      onTap: () => _apply(
                        () => widget.host.setKeyEffectChoice(
                          'soundStyle',
                          'default',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              _divider(cs),
              Row(
                children: [
                  Text(
                    '音量大小',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${volume.round()}%',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Slider(
                value: volume.clamp(0, 100),
                min: 0,
                max: 100,
                divisions: 20,
                onChanged: (next) =>
                    setState(() => _drafts['soundVolume'] = next),
                onChangeEnd: (next) =>
                    _persistNumber('soundVolume', next.roundToDouble()),
              ),
              _divider(cs),
              _ToggleRow(
                title: '录屏时包含按键音',
                subtitle: '录屏时能录到按键音',
                value: data.soundCapturable,
                onChanged: (value) => _apply(
                  () => widget.host.setKeyEffectToggle(
                    'keySoundCapturable',
                    value,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '振动反馈',
          code: 'ZIME // HAPTICS',
          children: [
            Text(
              '触觉反馈模式',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '跟随系统：强弱在系统设置里调',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ModeCard(
                    title: '跟随系统',
                    icon: Icons.phone_android,
                    selected: data.hapticMode == 'following_system',
                    onTap: () => _apply(
                      () => widget.host.setKeyEffectChoice(
                        'hapticMode',
                        'following_system',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ModeCard(
                    title: '启用',
                    icon: Icons.vibration,
                    selected: data.hapticMode == 'enabled',
                    onTap: () => _apply(
                      () => widget.host.setKeyEffectChoice(
                        'hapticMode',
                        'enabled',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ModeCard(
                    title: '关闭',
                    icon: Icons.do_not_disturb_on_outlined,
                    selected: data.hapticMode == 'disabled',
                    onTap: () => _apply(
                      () => widget.host.setKeyEffectChoice(
                        'hapticMode',
                        'disabled',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (data.hapticMode != 'disabled') ...[
              _divider(cs),
              _ToggleRow(
                title: '按键抬起振动',
                subtitle: '手指抬起时也振动一下',
                value: data.hapticOnKeyUp,
                onChanged: (value) => _apply(
                  () => widget.host.setKeyEffectToggle('hapticOnKeyUp', value),
                ),
              ),
            ],
            if (data.hapticMode == 'enabled') ...[
              _divider(cs),
              _StrengthRow(
                title: '点按振动',
                detail: '打字时每个键的振动',
                value: _value(
                  'pressLevel',
                  data.pressLevel.toDouble(),
                ).round().clamp(0, data.maxLevel),
                maxLevel: data.maxLevel,
                label: data.levelLabel(
                  _value(
                    'pressLevel',
                    data.pressLevel.toDouble(),
                  ).round().clamp(0, data.maxLevel),
                ),
                onChanged: (next) =>
                    setState(() => _drafts['pressLevel'] = next),
                onCommit: (next) => _apply(
                  () => widget.host.setKeyEffectVibrationStrength(
                    'press',
                    next.round(),
                  ),
                ),
              ),
              _StrengthRow(
                title: '长按振动',
                detail: '长按出符号、连删时的振动',
                value: _value(
                  'longPressLevel',
                  data.longPressLevel.toDouble(),
                ).round().clamp(0, data.maxLevel),
                maxLevel: data.maxLevel,
                label: data.levelLabel(
                  _value(
                    'longPressLevel',
                    data.longPressLevel.toDouble(),
                  ).round().clamp(0, data.maxLevel),
                ),
                onChanged: (next) =>
                    setState(() => _drafts['longPressLevel'] = next),
                onCommit: (next) => _apply(
                  () => widget.host.setKeyEffectVibrationStrength(
                    'longPress',
                    next.round(),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '键面光效',
          code: 'ZIME // FACE LIGHT',
          children: [
            _LightTierRow(
              title: '关闭',
              detail: '按下时键面颜色不变。',
              selected: data.faceLight == 'OFF',
              onTap: () =>
                  _apply(() => widget.host.setKeyEffectFaceLight('OFF')),
            ),
            _divider(cs),
            _LightTierRow(
              title: '仅亮灭',
              detail: '按下变色，松手立即恢复。',
              selected: data.faceLight == 'HIGHLIGHT',
              onTap: () =>
                  _apply(() => widget.host.setKeyEffectFaceLight('HIGHLIGHT')),
            ),
            _divider(cs),
            _LightTierRow(
              title: '炫光',
              detail: '按住发光，松手后逐渐淡出。',
              selected: data.faceLight == 'GLOW',
              onTap: () =>
                  _apply(() => widget.host.setKeyEffectFaceLight('GLOW')),
            ),
            if (data.perfKeyGlow != null)
              Padding(
                padding: const EdgeInsets.only(left: 32, top: 4),
                child: _PerfNote(data.perfKeyGlow!),
              ),
          ],
        ),
        const SizedBox(height: 14),
        RheinmetallCard(
          title: '其他动效',
          code: 'ZIME // MOTION',
          children: [
            _ToggleRow(
              title: '键帽回弹',
              subtitle: '点按时键帽缩放回弹。',
              value: data.keyAnimationEnabled,
              perfNote: data.perfKeyAnimation,
              onChanged: (value) => _apply(
                () => widget.host.setKeyEffectToggle(
                  'keyAnimationEnabled',
                  value,
                ),
              ),
            ),
            _divider(cs),
            _ToggleRow(
              title: '键缝动效',
              subtitle: '点按时光沿键缝扩散',
              value: data.gapLightEnabled,
              perfNote: data.perfKeyGapLight,
              onChanged: (value) => _apply(
                () => widget.host.setKeyEffectToggle('gapLightEnabled', value),
              ),
            ),
            if (data.gapLightEnabled) _buildGapLightDetails(context, data),
            _divider(cs),
            _ToggleRow(
              title: '候选出现动效',
              subtitle: '开始打字、候选换一批时，候选从下方滑上来淡入。关着时直接出现，不晃。',
              value: data.candidateMotionEnabled,
              onChanged: (value) => _apply(
                () => widget.host.setKeyEffectToggle(
                  'candidateMotionEnabled',
                  value,
                ),
              ),
            ),
            _divider(cs),
            Text(
              '点按下方按键预览。',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            _KeyPreview(host: widget.host, data: data),
          ],
        ),
      ],
    );
  }

  Widget _buildGapLightDetails(BuildContext context, KeyEffectData data) {
    final cs = Theme.of(context).colorScheme;
    final speed = _value('gapSpeed', data.gapSpeed);
    final reach = _value('gapReach', data.gapReach);
    final width = _value('gapWidth', data.gapWidth);
    final brightness = _value('gapBrightness', data.gapBrightness);
    final tail = _value('gapTail', data.gapTail);
    final layers = _value('gapLayers', data.gapLayers.toDouble());
    const arts = {
      'trace': ('┼', '沿键缝走'),
      'frame': ('□', '方框扩开'),
      'diamond': ('◇', '菱形扩开'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          '样式',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < data.gapStyleOptions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _ArtChoiceCard(
                  title: data.gapStyleOptions[i].title,
                  art: arts[data.gapStyleOptions[i].id]?.$1 ?? '◇',
                  artCaption: arts[data.gapStyleOptions[i].id]?.$2 ?? '',
                  selected: data.gapStyle == data.gapStyleOptions[i].id,
                  onTap: () => _apply(
                    () => widget.host.setKeyEffectChoice(
                      'gapStyle',
                      data.gapStyleOptions[i].id,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        _GapSlider(
          title: '速度',
          display: '${speed.toStringAsFixed(2)} 倍',
          value: speed,
          min: 0.5,
          max: 2,
          divisions: 5,
          onChanged: (next) => setState(() => _drafts['gapSpeed'] = next),
          onCommit: (next) => _persistNumber('gapSpeed', next),
        ),
        _GapSlider(
          title: '范围',
          display: '${reach.toStringAsFixed(1)} 个键',
          value: reach,
          min: 1,
          max: 4,
          divisions: 5,
          onChanged: (next) => setState(() => _drafts['gapReach'] = next),
          onCommit: (next) => _persistNumber('gapReach', next),
        ),
        _GapSlider(
          title: '线宽',
          display: width.toStringAsFixed(1),
          value: width,
          min: 1,
          max: 4,
          divisions: 5,
          onChanged: (next) => setState(() => _drafts['gapWidth'] = next),
          onCommit: (next) => _persistNumber('gapWidth', next),
        ),
        _GapSlider(
          title: '亮度',
          display: '${(brightness * 100).round()}%',
          value: brightness,
          min: 0.3,
          max: 1,
          divisions: 6,
          onChanged: (next) => setState(() => _drafts['gapBrightness'] = next),
          onCommit: (next) => _persistNumber('gapBrightness', next),
        ),
        _GapSlider(
          title: '拖尾',
          display: '${(tail * 100).round()}%',
          value: tail,
          min: 0,
          max: 1,
          divisions: 9,
          onChanged: (next) => setState(() => _drafts['gapTail'] = next),
          onCommit: (next) => _persistNumber('gapTail', next),
        ),
        _GapSlider(
          title: '层数',
          display: '${layers.round()} 道',
          value: layers,
          min: 1,
          max: 3,
          divisions: 1,
          onChanged: (next) => setState(() => _drafts['gapLayers'] = next),
          onCommit: (next) => _persistNumber('gapLayers', next.roundToDouble()),
        ),
        Text(
          '调大更耗电。',
          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        _ToggleRow(
          title: '打字',
          subtitle: '按键时光线往四周走。',
          value: data.gapTyping,
          perfNote: data.perfGapTyping,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapTyping', value)),
        ),
        _ToggleRow(
          title: '删除',
          subtitle: '删除时光线往回收。',
          value: data.gapDelete,
          perfNote: data.perfGapDelete,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapDelete', value)),
        ),
        _ToggleRow(
          title: '上屏和发送',
          subtitle: '点空格、回车时的光效',
          value: data.gapCommit,
          perfNote: data.perfGapCommit,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapCommit', value)),
        ),
        _ToggleRow(
          title: '切换大小写',
          subtitle: '切换大小写、中英、语言和符号页时整块键盘的光效',
          value: data.gapSwitch,
          perfNote: data.perfGapSwitch,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapSwitch', value)),
        ),
        _ToggleRow(
          title: '长按进度',
          subtitle: '按住时沿键边显示进度',
          value: data.gapHold,
          perfNote: data.perfGapHold,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapHold', value)),
        ),
        _ToggleRow(
          title: '空格移光标',
          subtitle: '滑动空格移动光标时的光效',
          value: data.gapSpace,
          perfNote: data.perfGapSpace,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapSpace', value)),
        ),
        _ToggleRow(
          title: '语音音量',
          subtitle: '说话时键缝显示音量',
          value: data.gapVoice,
          perfNote: data.perfGapVoice,
          onChanged: (value) =>
              _apply(() => widget.host.setKeyEffectToggle('gapVoice', value)),
        ),
      ],
    );
  }
}

class _KeyPreview extends StatefulWidget {
  const _KeyPreview({required this.host, required this.data});

  final SettingsHost host;
  final KeyEffectData data;

  @override
  State<_KeyPreview> createState() => _KeyPreviewState();
}

class _KeyPreviewState extends State<_KeyPreview> {
  int? _pressed;
  bool _longPressActive = false;

  Future<void> _haptic({bool longPress = false, bool keyUp = false}) async {
    try {
      await widget.host.previewKeyEffectHaptic(longPress, keyUp: keyUp);
    } catch (_) {}
  }

  void _release(int index) {
    _longPressActive = false;
    if (_pressed == index) setState(() => _pressed = null);
    if (widget.data.hapticOnKeyUp) unawaited(_haptic(keyUp: true));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = widget.data;
    const labels = ['A', 'あ', '123', '删除'];
    final highlight = data.faceLight != 'OFF';
    final glow = data.faceLight == 'GLOW';
    final duration = data.keyAnimationEnabled
        ? const Duration(milliseconds: 90)
        : Duration.zero;
    final glowDuration = glow
        ? const Duration(milliseconds: 420)
        : const Duration(milliseconds: 90);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: data.gapLightEnabled
            ? cs.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: data.gapLightEnabled
              ? cs.primary.withValues(alpha: 0.35)
              : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) {
                  _longPressActive = false;
                  setState(() => _pressed = i);
                  unawaited(_haptic());
                },
                onTapUp: (_) => _release(i),
                onTapCancel: () {
                  if (!_longPressActive && _pressed == i) {
                    setState(() => _pressed = null);
                  }
                },
                onLongPressStart: (_) {
                  _longPressActive = true;
                  setState(() => _pressed = i);
                  unawaited(_haptic(longPress: true));
                },
                onLongPressEnd: (_) => _release(i),
                child: AnimatedScale(
                  scale: data.keyAnimationEnabled && _pressed == i ? 0.9 : 1.0,
                  duration: duration,
                  child: AnimatedContainer(
                    duration: _pressed == i
                        ? const Duration(milliseconds: 40)
                        : glowDuration,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: highlight && _pressed == i
                          ? (glow ? cs.primary : cs.secondaryContainer)
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: glow && _pressed == i
                          ? [
                              BoxShadow(
                                color: cs.primary.withValues(alpha: 0.7),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                            ]
                          : const [],
                    ),
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: highlight && _pressed == i && glow
                            ? cs.onPrimary
                            : cs.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GapSlider extends StatelessWidget {
  const _GapSlider({
    required this.title,
    required this.display,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onCommit,
  });

  final String title;
  final String display;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onCommit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              display,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
          onChangeEnd: onCommit,
        ),
      ],
    );
  }
}

class _StrengthRow extends StatelessWidget {
  const _StrengthRow({
    required this.title,
    required this.detail,
    required this.value,
    required this.maxLevel,
    required this.label,
    required this.onChanged,
    required this.onCommit,
  });

  final String title;
  final String detail;
  final int value;
  final int maxLevel;
  final String label;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onCommit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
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
            detail,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
          Slider(
            value: value.toDouble(),
            min: 0,
            max: maxLevel.toDouble(),
            divisions: maxLevel,
            onChanged: onChanged,
            onChangeEnd: onCommit,
          ),
        ],
      ),
    );
  }
}

class _ArtChoiceCard extends StatelessWidget {
  const _ArtChoiceCard({
    required this.title,
    required this.art,
    required this.artCaption,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String art;
  final String artCaption;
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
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
          children: [
            Text(
              art,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              artCaption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: cs.primary),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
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

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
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
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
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
          children: [
            Icon(icon, size: 22, color: cs.primary),
            const SizedBox(height: 6),
            Text(
              title,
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

class _LightTierRow extends StatelessWidget {
  const _LightTierRow({
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 18,
              color: cs.primary,
            ),
            const SizedBox(width: 10),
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
                    detail,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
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

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.perfNote,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? perfNote;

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
                if (perfNote != null) _PerfNote(perfNote!),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RheinmetallSwitch(
            value: value,
            onChanged: onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _PerfNote extends StatelessWidget {
  const _PerfNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          height: 1.35,
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }
}
