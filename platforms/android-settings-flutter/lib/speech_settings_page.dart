import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:zime_hub_ui/zime_hub_ui.dart';

import 'bridge/settings_host.dart';
import 'models/speech_settings.dart';

const _refineModelId = 'qwen3-asr-0.6b-int8';
const _qwenOn = 'qwen3';
const _qwenOff = 'off';

class SpeechSettingsPage extends StatefulWidget {
  const SpeechSettingsPage({super.key, required this.host});

  final SettingsHost host;

  @override
  State<SpeechSettingsPage> createState() => _SpeechSettingsPageState();
}

class _SpeechSettingsPageState extends State<SpeechSettingsPage>
    with WidgetsBindingObserver {
  SpeechSettingsData? _data;
  Object? _loadError;
  Timer? _pollTimer;
  int _warmPolls = 0;
  bool _busy = false;
  bool _testingCorrection = false;
  bool _testingOnline = false;
  bool _testingPolish = false;
  String? _correctionStatusOverride;
  String? _onlineStatusOverride;
  String? _polishResult;
  bool? _correctionExpanded;
  bool? _onlineExpanded;
  bool? _correctionCustom;
  bool? _onlineCustom;

  final _correctionsController = TextEditingController();
  final _correctionUrlController = TextEditingController();
  final _correctionKeyController = TextEditingController();
  final _correctionModelController = TextEditingController();
  final _onlineUrlController = TextEditingController();
  final _onlineKeyController = TextEditingController();
  final _onlineModelController = TextEditingController();
  final _onlineAppIdController = TextEditingController();
  final _onlineBodyController = TextEditingController();
  final _onlinePathController = TextEditingController();
  final _polishUrlController = TextEditingController();
  final _polishKeyController = TextEditingController();
  final _polishModelController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    for (final controller in [
      _correctionsController,
      _correctionUrlController,
      _correctionKeyController,
      _correctionModelController,
      _onlineUrlController,
      _onlineKeyController,
      _onlineModelController,
      _onlineAppIdController,
      _onlineBodyController,
      _onlinePathController,
      _polishUrlController,
      _polishKeyController,
      _polishModelController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _data != null) {
      _refresh();
    }
  }

  void _setText(TextEditingController controller, String value) {
    if (controller.text == value) return;
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _syncControllers(SpeechSettingsData data) {
    _setText(_correctionsController, data.corrections.text);
    _setText(_correctionUrlController, data.onlineCorrection.baseUrl);
    _setText(_correctionKeyController, data.onlineCorrection.apiKey);
    _setText(_correctionModelController, data.onlineCorrection.model);
    _setText(_onlineUrlController, data.onlineSpeech.baseUrl);
    _setText(_onlineKeyController, data.onlineSpeech.apiKey);
    _setText(_onlineModelController, data.onlineSpeech.model);
    _setText(_onlineAppIdController, data.onlineSpeech.appId);
    _setText(_onlineBodyController, data.onlineSpeech.bodyTemplate);
    _setText(_onlinePathController, data.onlineSpeech.textPath);
    _setText(_polishUrlController, data.voicePolish.baseUrl);
    _setText(_polishKeyController, data.voicePolish.apiKey);
    _setText(_polishModelController, data.voicePolish.model);
  }

  void _initExpansion(SpeechSettingsData data) {
    final correction = data.onlineCorrection;
    _correctionExpanded ??= correction.presets.every(
      (preset) =>
          preset.url != correction.baseUrl || preset.model != correction.model,
    );
    _correctionCustom ??= correction.presets.every(
      (preset) => preset.url != correction.baseUrl,
    );
    final online = data.onlineSpeech;
    _onlineExpanded ??=
        online.bodyTemplate.trim().isNotEmpty ||
        online.presets.every(
          (preset) => preset.url != online.baseUrl || preset.model != online.model,
        );
    _onlineCustom ??= online.presets.every(
      (preset) => preset.url != online.baseUrl,
    );
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final data = await widget.host.getSpeechToTextSettings();
      if (!mounted) return;
      _applyData(data, initial: true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  Future<void> _refresh() async {
    try {
      final data = await widget.host.getSpeechToTextSettings();
      if (!mounted) return;
      _applyData(data);
    } catch (_) {
      // 保留上次快照，轮询失败不打断当前操作。
    }
  }

  void _applyData(
    SpeechSettingsData data, {
    bool initial = false,
    bool clearBusy = false,
  }) {
    _syncControllers(data);
    setState(() {
      _data = data;
      _loadError = null;
      if (clearBusy) _busy = false;
      if (initial) {
        _initExpansion(data);
        _correctionStatusOverride = null;
        _onlineStatusOverride = null;
      } else {
        _initExpansion(data);
      }
    });
    _schedulePoll();
  }

  void _schedulePoll() {
    _pollTimer?.cancel();
    _pollTimer = null;
    final data = _data;
    if (!mounted || data == null) return;
    if (!data.needsPolling && _warmPolls <= 0) return;
    _pollTimer = Timer(const Duration(seconds: 1), _pollOnce);
  }

  Future<void> _pollOnce() async {
    if (!mounted) return;
    if (_warmPolls > 0) _warmPolls--;
    await _refresh();
    if (!mounted) return;
    _schedulePoll();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _showFailure(Object error, String fallback) {
    if (error is PlatformException &&
        error.message != null &&
        error.message!.isNotEmpty) {
      _showMessage(error.message!);
    } else {
      _showMessage(fallback);
    }
  }

  Future<void> _mutate(
    Future<SpeechSettingsData> Function() action, {
    bool guard = true,
    String fallback = '操作失败，请稍后再试',
  }) async {
    if (guard && _busy) return;
    if (guard) setState(() => _busy = true);
    try {
      final data = await action();
      if (!mounted) return;
      _applyData(data, clearBusy: guard);
    } catch (error) {
      if (!mounted) return;
      if (guard) setState(() => _busy = false);
      _showFailure(error, fallback);
    }
  }

  Future<void> _setToggle(String name, bool enabled) {
    return _mutate(
      () => widget.host.setSpeechToggle(name, enabled),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _selectOtherAudio(String currentMode) async {
    final data = _data;
    if (data == null) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final cs = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: const Text('屏蔽外放音'),
          content: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final mode in data.otherAudioModes)
                  InkWell(
                    key: ValueKey('voice-other-audio-${mode.id}'),
                    onTap: () => Navigator.of(dialogContext).pop(mode.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            mode.id == currentMode
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            mode.label,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: mode.id == currentMode
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  '暂停播放：有的应用说完后不会接着放，这时选「压低音量」。',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
    if (picked == null || picked == currentMode) return;
    await _mutate(
      () => widget.host.setSpeechOtherAudio(picked),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _openTranscribe() async {
    try {
      await widget.host.openTranscribe();
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      _schedulePoll();
    } catch (error) {
      if (!mounted) return;
      _showFailure(error, '无法打开录音转文字');
    }
  }

  Future<void> _downloadModel(String id) async {
    try {
      await widget.host.downloadSpeechModel(id);
      if (!mounted) return;
      _warmPolls = 60;
      await _refresh();
      if (!mounted) return;
      _schedulePoll();
    } catch (error) {
      if (!mounted) return;
      _showFailure(error, '下载失败，请稍后再试');
    }
  }

  Future<void> _selectModelChoice(String languageId, String? choiceId) {
    return _mutate(
      () => widget.host.selectSpeechModelChoice(languageId, choiceId),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _selectQwenChoice(String scenarioId, String? value) {
    return _mutate(
      () => widget.host.selectSpeechQwenChoice(scenarioId, value),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _saveCorrectionsText() {
    return _mutate(
      () => widget.host.setSpeechCorrectionsText(_correctionsController.text),
      guard: false,
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _saveCorrectionConfig() async {
    if (_data == null) return;
    setState(() => _correctionStatusOverride = null);
    await _mutate(
      () => widget.host.setSpeechOnlineCorrectionConfig(
        baseUrl: _correctionUrlController.text,
        apiKey: _correctionKeyController.text,
        model: _correctionModelController.text,
      ),
      guard: false,
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _pickCorrectionPreset() async {
    final correction = _data?.onlineCorrection;
    if (correction == null) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('校正接口'),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < correction.presets.length; i++)
                    _dialogChoice(
                      dialogContext,
                      key: ValueKey('speech-correction-preset-$i'),
                      label: correction.presets[i].name,
                      onTap: () => Navigator.of(dialogContext).pop('preset:$i'),
                    ),
                  _dialogChoice(
                    dialogContext,
                    key: const ValueKey('speech-correction-preset-custom'),
                    label: '自定义接口',
                    onTap: () => Navigator.of(dialogContext).pop('custom'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
    if (picked == null) return;
    if (picked == 'custom') {
      setState(() {
        _correctionCustom = true;
        _correctionExpanded = true;
      });
      return;
    }
    final index = int.tryParse(picked.split(':').last);
    if (index == null || index < 0 || index >= correction.presets.length) return;
    final preset = correction.presets[index];
    final baseChanged = correction.baseUrl != preset.url;
    setState(() {
      _correctionCustom = false;
      _correctionExpanded = false;
    });
    _setText(_correctionUrlController, preset.url);
    _setText(_correctionModelController, preset.model);
    if (baseChanged) _setText(_correctionKeyController, '');
    await _saveCorrectionConfig();
  }

  Future<void> _testCorrectionConnection() async {
    if (_testingCorrection) return;
    await _saveCorrectionConfig();
    if (!mounted) return;
    setState(() {
      _testingCorrection = true;
      _correctionStatusOverride = '测试中…';
    });
    try {
      final status = await widget.host.testSpeechOnlineCorrection();
      if (!mounted) return;
      setState(() {
        _testingCorrection = false;
        _correctionStatusOverride = status;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testingCorrection = false;
        _correctionStatusOverride = null;
      });
      _showFailure(error, '检测失败');
    }
  }

  Future<void> _saveOnlineConfig() async {
    if (_data == null) return;
    setState(() => _onlineStatusOverride = null);
    await _mutate(
      () => widget.host.setSpeechOnlineConfig(
        baseUrl: _onlineUrlController.text,
        apiKey: _onlineKeyController.text,
        model: _onlineModelController.text,
        appId: _onlineAppIdController.text,
        bodyTemplate: _onlineBodyController.text,
        textPath: _onlinePathController.text,
      ),
      guard: false,
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _pickOnlinePreset() async {
    final online = _data?.onlineSpeech;
    if (online == null) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('在线语音接口'),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < online.presets.length; i++)
                    _dialogChoice(
                      dialogContext,
                      key: ValueKey('speech-online-preset-$i'),
                      label: online.presets[i].name,
                      onTap: () => Navigator.of(dialogContext).pop('preset:$i'),
                    ),
                  _dialogChoice(
                    dialogContext,
                    key: const ValueKey('speech-online-preset-custom'),
                    label: '自定义接口',
                    onTap: () => Navigator.of(dialogContext).pop('custom'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
    if (picked == null) return;
    if (picked == 'custom') {
      setState(() {
        _onlineCustom = true;
        _onlineExpanded = true;
      });
      return;
    }
    final index = int.tryParse(picked.split(':').last);
    if (index == null || index < 0 || index >= online.presets.length) return;
    final preset = online.presets[index];
    final baseChanged = online.baseUrl != preset.url;
    setState(() {
      _onlineCustom = false;
      _onlineExpanded = false;
    });
    _setText(_onlineUrlController, preset.url);
    _setText(_onlineModelController, preset.model);
    _setText(_onlineBodyController, '');
    _setText(_onlinePathController, '');
    if (baseChanged) {
      _setText(_onlineKeyController, '');
      _setText(_onlineAppIdController, '');
    }
    await _saveOnlineConfig();
  }

  Future<void> _testOnlineConnection() async {
    if (_testingOnline) return;
    await _saveOnlineConfig();
    if (!mounted) return;
    setState(() {
      _testingOnline = true;
      _onlineStatusOverride = '测试中…';
    });
    try {
      final status = await widget.host.testSpeechOnlineApi();
      if (!mounted) return;
      setState(() {
        _testingOnline = false;
        _onlineStatusOverride = status;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testingOnline = false;
        _onlineStatusOverride = null;
      });
      _showFailure(error, '检测失败');
    }
  }

  Future<void> _selectOnlineRoute(String routeId) {
    return _mutate(
      () => widget.host.selectSpeechOnlineRoute(routeId),
      fallback: '切换失败，请重试',
    );
  }

  Future<void> _setPreferOnline(bool enabled) {
    return _mutate(
      () => widget.host.setSpeechPreferOnline(enabled),
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _savePolishConfig({
    bool? enabled,
    String? styleId,
  }) async {
    final polish = _data?.voicePolish;
    if (polish == null) return;
    await _mutate(
      () => widget.host.setSpeechVoicePolishConfig(
        enabled: enabled ?? polish.enabled,
        baseUrl: _polishUrlController.text,
        apiKey: _polishKeyController.text,
        model: _polishModelController.text,
        styleId: styleId ?? polish.style,
      ),
      guard: false,
      fallback: '保存失败，请重试',
    );
  }

  Future<void> _testPolish() async {
    if (_testingPolish) return;
    setState(() {
      _testingPolish = true;
      _polishResult = null;
    });
    try {
      final message = await widget.host.testSpeechVoicePolish();
      if (!mounted) return;
      setState(() {
        _testingPolish = false;
        _polishResult = message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _testingPolish = false;
        _polishResult = '测试失败：$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return RheinmetallPageScaffold(
      title: '语音转文本',
      code: 'ZIME // SPEECH TO TEXT',
      onBack: () => Navigator.of(context).pop(),
      child: data == null
          ? (_loadError == null
                ? const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : RheinmetallLoadError(message: '加载语音设置失败', onRetry: _load))
          : _buildList(context, data),
    );
  }

  Widget _buildList(BuildContext context, SpeechSettingsData data) {
    final children = <Widget>[
      _voiceInputCard(context, data),
      const SizedBox(height: 14),
      _transcribeCard(context, data),
      const SizedBox(height: 14),
      _setupGuideCard(context),
      const SizedBox(height: 14),
      _punctuationCard(context, data),
      const SizedBox(height: 14),
      _numberCard(context, data),
      const SizedBox(height: 14),
      _correctionsCard(context, data),
      if (data.debugTools) ...[
        const SizedBox(height: 14),
        _debugCard(context, data),
      ],
      ..._modelCards(context, data.models),
      if (data.onlineCorrection.supported) ...[
        const SizedBox(height: 14),
        _onlineCorrectionCard(context, data),
        const SizedBox(height: 14),
        _onlineSpeechCard(context, data),
      ],
      const SizedBox(height: 14),
      _polishCard(context, data),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: children,
    );
  }

  Widget _switchRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
    String? semanticLabel,
    String? note,
    Key? key,
  }) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSwitchTile(
      key: key,
      secondary: Icon(icon, size: 19, color: cs.onSurfaceVariant),
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      note: note,
      semanticLabel: semanticLabel ?? title,
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _voiceInputCard(BuildContext context, SpeechSettingsData data) {
    final currentModeLabel = data.otherAudioModes
        .where((mode) => mode.id == data.otherAudio)
        .map((mode) => mode.label)
        .firstOrNull;
    return RheinmetallCard(
      title: '语音输入',
      code: 'MODULE // SPEECH INPUT',
      children: [
        _switchRow(
          context,
          icon: Icons.graphic_eq,
          title: '语音转文本',
          subtitle: data.sttEnabled
              ? '点工具栏麦克风说话，转成文字'
              : '关着时不显示麦克风，也不下载语音模型',
          value: data.sttEnabled,
          onChanged: _busy
              ? null
              : (value) => _setToggle('sttEnabled', value),
        ),
        if (data.sttEnabled) ...[
          const RheinmetallRuleDivider(),
          _tapRow(
            context,
            icon: Icons.volume_off_outlined,
            title: '屏蔽外放音',
            subtitle: '说话时压低或暂停正在放的音乐、视频',
            trailingLabel: currentModeLabel ?? data.otherAudio,
            onTap: _busy ? null : () => _selectOtherAudio(data.otherAudio),
          ),
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.record_voice_over_outlined,
            title: '连续语音',
            subtitle: '发完消息后在同一个输入框里接着听',
            value: data.pillResume,
            onChanged: _busy
                ? null
                : (value) => _setToggle('pillResume', value),
          ),
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.bluetooth_audio,
            title: '用蓝牙耳机的麦克风',
            subtitle: '连着蓝牙耳机时用耳机收音；说话时耳机里的音乐会暂时变成通话音质',
            value: data.bluetoothMic,
            onChanged: _busy
                ? null
                : (value) => _setToggle('bluetoothMic', value),
          ),
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.computer,
            title: '隔空输入',
            subtitle: data.hasComputers
                ? '说的话发到电脑上，不在手机上屏'
                : '说的话发到电脑上，需先在「剪贴板同步」连上电脑',
            value: data.remoteTyping,
            onChanged: _busy
                ? null
                : (value) => _setToggle('remoteTyping', value),
          ),
        ],
      ],
    );
  }

  Widget _transcribeCard(BuildContext context, SpeechSettingsData data) {
    return RheinmetallCard(
      title: '录音和音视频',
      code: 'MODULE // TRANSCRIBE',
      children: [
        _tapRow(
          context,
          key: const ValueKey('speech-transcribe-entry'),
          icon: Icons.graphic_eq,
          title: '录音转文字',
          subtitle: data.transcribeActive
              ? '会议、课堂边录边转，也能导入音频、视频文件，全部在本机完成'
              : '会议、课堂边录边转，也能导入音频、视频文件。点一下启用，不用联网',
          onTap: _busy ? null : _openTranscribe,
        ),
      ],
    );
  }

  Widget _setupGuideCard(BuildContext context) {
    return RheinmetallCard(
      title: '不知道怎么选',
      code: 'MODULE // RECOMMEND',
      children: [
        _tapRow(
          context,
          icon: Icons.tune,
          title: '按设备推荐配置',
          subtitle: '回答几个问题，选好语音模型',
          onTap: () {},
        ),
      ],
    );
  }

  Widget _punctuationCard(BuildContext context, SpeechSettingsData data) {
    final punctuation = data.punctuation;
    return RheinmetallCard(
      title: '语音标点',
      code: 'MODULE // PUNCTUATION',
      children: [
        _switchRow(
          context,
          icon: Icons.short_text,
          title: '自动加标点',
          subtitle: '按意思自动加标点',
          value: data.autoPunctuation,
          onChanged: _busy
              ? null
              : (value) => _setToggle('autoPunctuation', value),
        ),
        if (data.autoPunctuation) ...[
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.format_list_bulleted,
            title: '逗号、顿号、分号',
            subtitle: (punctuation['comma'] ?? false)
                ? '保留模型打的逗号、顿号、分号。'
                : '不带逗号、顿号、分号。',
            value: punctuation['comma'] ?? false,
            onChanged: _busy
                ? null
                : (value) => _setToggle('punctuationComma', value),
          ),
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.radio_button_unchecked,
            title: '句号',
            subtitle: (punctuation['period'] ?? false)
                ? '保留模型打的句号。'
                : '不带句号。',
            value: punctuation['period'] ?? false,
            onChanged: _busy
                ? null
                : (value) => _setToggle('punctuationPeriod', value),
          ),
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.help_outline,
            title: '问号、感叹号',
            subtitle: (punctuation['question'] ?? false)
                ? '保留模型打的问号、感叹号。'
                : '不带问号、感叹号。',
            value: punctuation['question'] ?? false,
            onChanged: _busy
                ? null
                : (value) => _setToggle('punctuationQuestion', value),
          ),
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.chevron_right,
            title: '末尾的标点',
            subtitle: (punctuation['trailing'] ?? false)
                ? '整段话最后保留句号、问号等标点。'
                : '整段话最后不带标点，中间的保留。',
            value: punctuation['trailing'] ?? false,
            onChanged: _busy
                ? null
                : (value) => _setToggle('punctuationTrailing', value),
          ),
        ],
        const RheinmetallRuleDivider(),
        _switchRow(
          context,
          icon: Icons.space_bar,
          title: '停顿处加空格',
          subtitle: data.pauseSpace
              ? '说话停顿、没加标点的地方空一格。'
              : '中文里不加空格；英文单词之间照常空一格。',
          value: data.pauseSpace,
          onChanged: _busy
              ? null
              : (value) => _setToggle('pauseSpace', value),
        ),
      ],
    );
  }

  Widget _numberCard(BuildContext context, SpeechSettingsData data) {
    return RheinmetallCard(
      title: '数字',
      code: 'MODULE // NUMBERS',
      children: [
        _switchRow(
          context,
          icon: Icons.pin_outlined,
          title: '数字转阿拉伯数字',
          subtitle: '将口述数字转换为阿拉伯数字，例如 325、3.5、50%',
          value: data.arabicNumbers,
          onChanged: _busy
              ? null
              : (value) => _setToggle('arabicNumbers', value),
        ),
      ],
    );
  }

  Widget _correctionsCard(BuildContext context, SpeechSettingsData data) {
    return RheinmetallCard(
      title: '纠错',
      code: 'MODULE // CORRECTIONS',
      children: [
        _switchRow(
          context,
          icon: Icons.spellcheck,
          title: '语音纠错',
          subtitle: '每行一条：错词 空格 正词。',
          value: data.corrections.enabled,
          onChanged: _busy
              ? null
              : (value) => _setToggle('corrections', value),
        ),
        if (data.corrections.enabled) ...[
          const RheinmetallRuleDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
            child: TextField(
              key: const ValueKey('speech-corrections-text'),
              controller: _correctionsController,
              minLines: 3,
              maxLines: 10,
              decoration: InputDecoration(
                labelText: '纠错词表',
                hintText: '南崩 难绷\n塞伯朋克 赛博朋克',
                helperText: '${data.corrections.count} 条',
              ),
              onChanged: (_) => _saveCorrectionsText(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _debugCard(BuildContext context, SpeechSettingsData data) {
    return RheinmetallCard(
      title: '本地识别',
      code: 'MODULE // DEBUG',
      children: [
        _switchRow(
          context,
          icon: Icons.mic_none,
          title: '保存语音调优录音',
          subtitle: '录音只存在本机，用来改进断句和模型；最多留 300 段或 500 MB，不会上传。',
          value: data.debugRecord,
          onChanged: _busy
              ? null
              : (value) => _setToggle('debugRecord', value),
        ),
      ],
    );
  }

  List<Widget> _modelCards(BuildContext context, SpeechModelsData models) {
    final widgets = <Widget>[];
    for (final language in models.languages) {
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 14));
      widgets.add(_languageModelCard(context, language));
    }
    widgets.add(const SizedBox(height: 14));
    widgets.add(_refineCard(context, models));
    widgets.add(const SizedBox(height: 14));
    widgets.add(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          '默认按已下载的语音包和实测效果自动安排；也可以在每种语言下自己指定，指定了就照它用。下次说话时生效。',
          style: TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
    return widgets;
  }

  Widget _languageModelCard(
    BuildContext context,
    SpeechLanguageModelRow language,
  ) {
    return RheinmetallCard(
      title: '${language.name}语音',
      code: 'MODULE // ${language.id.toUpperCase()} SPEECH',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '现在怎么认',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              Text(
                language.planSummary,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (language.choices.isNotEmpty) ...[
          const RheinmetallRuleDivider(),
          _radioChoice(
            key: ValueKey('speech-choice-${language.id}-auto'),
            title: '自动（按实测）',
            detail: language.autoDetail,
            selected: language.manualChoice == null,
            onTap: _busy || language.manualChoice == null
                ? null
                : () => _selectModelChoice(language.id, null),
          ),
          for (final choice in language.choices)
            _radioChoice(
              key: ValueKey('speech-choice-${language.id}-${choice.id}'),
              title:
                  choice.label + (choice.downloaded ? '' : '（未下载）'),
              detail: choice.numbers,
              selected: language.manualChoice == choice.id,
              onTap: _busy || language.manualChoice == choice.id
                  ? null
                  : () => _selectModelChoice(language.id, choice.id),
            ),
        ],
        if (language.missingPacks.isNotEmpty) ...[
          const RheinmetallRuleDivider(),
          for (final pack in language.missingPacks)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: _downloadAction(
                context,
                id: pack.id,
                name: pack.name,
                sizeLabel: pack.sizeLabel,
                download: pack.download,
              ),
            ),
        ],
      ],
    );
  }

  Widget _refineCard(BuildContext context, SpeechModelsData models) {
    final ready = models.refineReady;
    return RheinmetallCard(
      title: '录音转文字',
      code: 'MODULE // TRANSCRIBE REFINE',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '精修',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              Text(
                ready
                    ? '已下载：录音转文字会整段再听一遍、改掉错字。'
                    : '录音转文字先出初稿，下载后再整段听一遍、改掉错字。不影响平时语音输入',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (!ready)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: _downloadAction(
              context,
              id: _refineModelId,
              name: '精修',
              sizeLabel: '838 MB',
              download: models.refineDownload,
            ),
          ),
        for (final group in models.qwenRows) ...[
          const RheinmetallRuleDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
            child: Text(
              group.title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _radioChoice(
            key: ValueKey('speech-qwen-${group.scenarioId}-auto'),
            title: '自动（按实测）',
            detail: '这种语言千问更准、手机算得过来、又已下载才用',
            selected: group.value == null,
            onTap: _busy || group.value == null
                ? null
                : () => _selectQwenChoice(group.scenarioId, null),
          ),
          _radioChoice(
            key: ValueKey('speech-qwen-${group.scenarioId}-off'),
            title: '不用',
            detail: group.offNumbers,
            selected: group.value == _qwenOff,
            onTap: _busy || group.value == _qwenOff
                ? null
                : () => _selectQwenChoice(group.scenarioId, _qwenOff),
          ),
          _radioChoice(
            key: ValueKey('speech-qwen-${group.scenarioId}-on'),
            title: group.ready ? '千问再听一遍' : '千问再听一遍（未下载）',
            detail: group.onNumbers,
            selected: group.value == _qwenOn,
            onTap: _busy || group.value == _qwenOn
                ? null
                : () => _selectQwenChoice(group.scenarioId, _qwenOn),
          ),
        ],
      ],
    );
  }

  Widget _downloadAction(
    BuildContext context, {
    required String id,
    required String name,
    required String sizeLabel,
    required SpeechDownloadState? download,
  }) {
    final cs = Theme.of(context).colorScheme;
    if (download?.isDownloading == true) {
      final progress = download!.progress.clamp(0.0, 1.0);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 4),
          Text(
            '「$name」语音包下载中 ${(progress * 100).toInt()}%',
            style: const TextStyle(fontSize: 11),
          ),
        ],
      );
    }
    final failed = download?.isError == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          key: ValueKey('speech-download-$id'),
          onPressed: _busy ? null : () => _downloadModel(id),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            failed
                ? '重试下载「$name」语音包'
                : '下载「$name」语音包 ($sizeLabel)',
          ),
        ),
        if (failed && download!.message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 4),
            child: Text(
              download.message,
              style: TextStyle(fontSize: 11.5, color: cs.error),
            ),
          ),
      ],
    );
  }

  Widget _onlineCorrectionCard(
    BuildContext context,
    SpeechSettingsData data,
  ) {
    final cs = Theme.of(context).colorScheme;
    final correction = data.onlineCorrection;
    final lockReason = !correction.useLocal
        ? '已被『优先使用在线语音』锁定：仅在本地识别启用时生效'
        : !correction.configured
        ? '请先在下方填写 API 密钥'
        : null;
    final checked =
        correction.enabled && correction.useLocal && correction.configured;
    final expanded = _correctionExpanded ?? false;
    final custom = _correctionCustom ?? false;
    final presetName = correction.presets
        .where((preset) => preset.url == correction.baseUrl)
        .map((preset) => preset.name)
        .firstOrNull;
    final status = _correctionStatusOverride ?? correction.status;
    final statusOk = status.startsWith('可用');
    return RheinmetallCard(
      title: '在线文本校正',
      code: 'MODULE // ONLINE CORRECTION',
      children: [
        _switchRow(
          context,
          icon: Icons.tune,
          title: '本地识别后在线校正',
          subtitle:
              '本地边说边出字，松手后将识别文字发给在线模型校正同音字（服务商：${correction.providerLabel}）；不上传录音，无痕模式、密码框及超时自动用本地结果',
          note: lockReason,
          value: checked,
          onChanged: _busy || lockReason != null
              ? null
              : (value) => _mutate(
                  () => widget.host.setSpeechOnlineCorrectionEnabled(value),
                  fallback: '保存失败，请重试',
                ),
        ),
        const RheinmetallRuleDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '校正等待上限',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '超过 ${_formatTimeout(correction.timeoutMs)} 仍未返回时立即上屏本地结果，不阻塞打字',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              RheinmetallSegmented<int>(
                values: correction.timeouts,
                selected: correction.timeoutMs,
                labelOf: _formatTimeout,
                enabled: correction.useLocal && !_busy,
                onSelected: (next) => _mutate(
                  () => widget.host.setSpeechOnlineCorrectionTimeout(next),
                  fallback: '保存失败，请重试',
                ),
              ),
            ],
          ),
        ),
        const RheinmetallRuleDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  key: const ValueKey('speech-correction-preset'),
                  onPressed: _testingCorrection
                      ? null
                      : _pickCorrectionPreset,
                  child: Text(
                    custom
                        ? '自定义接口'
                        : (presetName ?? '自定义接口'),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _correctionExpanded = !expanded;
                }),
                child: Text(expanded ? '收起校正接口配置' : '修改校正接口配置'),
              ),
              if (expanded) ...[
                TextField(
                  key: const ValueKey('speech-correction-api-url'),
                  controller: _correctionUrlController,
                  decoration: const InputDecoration(labelText: '接口地址'),
                  onChanged: (_) => _saveCorrectionConfig(),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                key: const ValueKey('speech-correction-api-key'),
                controller: _correctionKeyController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'API 密钥'),
                onChanged: (_) => _saveCorrectionConfig(),
              ),
              if (expanded) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('speech-correction-api-model'),
                  controller: _correctionModelController,
                  decoration: const InputDecoration(labelText: '校正模型'),
                  onChanged: (_) => _saveCorrectionConfig(),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '状态：$status',
                      key: const ValueKey('speech-correction-api-status'),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: statusOk ? cs.primary : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const ValueKey('speech-correction-api-test'),
                    onPressed: !_testingCorrection && correction.configured
                        ? _testCorrectionConnection
                        : null,
                    child: const Text('检测连接'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '密钥仅保存在本机，不随备份导出。仅发送当次识别文本与语种，不上传原始音频、输入框上下文或剪贴板；第三方接口的数据留存受所选服务商约束。',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _onlineSpeechCard(BuildContext context, SpeechSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final online = data.onlineSpeech;
    final expanded = _onlineExpanded ?? false;
    final custom = _onlineCustom ?? false;
    final presetName = online.presets
        .where((preset) => preset.url == online.baseUrl)
        .map((preset) => preset.name)
        .firstOrNull;
    final status = _onlineStatusOverride ?? online.status;
    final statusOk = status.startsWith('可用');
    final volcengine = online.volcengine;
    final appIdBlank = _onlineAppIdController.text.trim().isEmpty;
    final apiKeyLabel = !volcengine
        ? 'API 密钥'
        : (appIdBlank ? 'API Key' : 'Access Token');
    final selectedRoute = online.routes
        .where((route) => route.selected)
        .firstOrNull;
    final toggleRoutes = online.hasPluginRoutes;
    return RheinmetallCard(
      title: '在线语音',
      code: 'MODULE // ONLINE SPEECH',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  key: const ValueKey('speech-online-preset'),
                  onPressed: _testingOnline ? null : _pickOnlinePreset,
                  child: Text(
                    custom ? '自定义接口' : (presetName ?? '自定义接口'),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _onlineExpanded = !expanded;
                }),
                child: Text(expanded ? '收起接口配置' : '修改接口配置'),
              ),
              if (expanded) ...[
                TextField(
                  key: const ValueKey('speech-api-url'),
                  controller: _onlineUrlController,
                  decoration: const InputDecoration(labelText: '接口地址'),
                  onChanged: (_) => _saveOnlineConfig(),
                ),
                const SizedBox(height: 8),
              ],
              if (volcengine && (expanded || !appIdBlank)) ...[
                TextField(
                  key: const ValueKey('speech-api-app-id'),
                  controller: _onlineAppIdController,
                  decoration: const InputDecoration(labelText: 'App ID'),
                  onChanged: (_) => _saveOnlineConfig(),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                key: const ValueKey('speech-api-key'),
                controller: _onlineKeyController,
                obscureText: true,
                decoration: InputDecoration(labelText: apiKeyLabel),
                onChanged: (_) => _saveOnlineConfig(),
              ),
              if (expanded) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('speech-api-model'),
                  controller: _onlineModelController,
                  decoration: InputDecoration(
                    labelText: volcengine ? '资源 ID' : '模型',
                  ),
                  onChanged: (_) => _saveOnlineConfig(),
                ),
              ],
              if (expanded && !volcengine) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _onlineBodyController,
                  decoration: const InputDecoration(
                    labelText: '自定义 POST 请求体（可选）',
                    helperText:
                        '留空沿用服务商格式。自定义时填完整地址，JSON 可用 {{audio}}、{{model}} 和 {{language}} 作为字符串值。',
                    helperMaxLines: 3,
                  ),
                  onChanged: (_) => _saveOnlineConfig(),
                ),
                if (_onlineBodyController.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _onlinePathController,
                    decoration: const InputDecoration(
                      labelText: '响应文字路径（可选）',
                      hintText: '例如 data.text',
                    ),
                    onChanged: (_) => _saveOnlineConfig(),
                  ),
                ],
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '状态：$status',
                      key: const ValueKey('speech-api-status'),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: statusOk ? cs.primary : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const ValueKey('speech-api-test'),
                    onPressed: !_testingOnline && online.configured
                        ? _testOnlineConnection
                        : null,
                    child: const Text('检测连接'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                volcengine
                    ? '新版填 API Key。旧版在接口配置里填写 App ID 和 Access Token。'
                    : '密钥保存在本机。检测连接会向所选服务发送一秒测试静音。',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (toggleRoutes) ...[
          for (final route in online.routes) ...[
            const RheinmetallRuleDivider(),
            _tapRow(
              context,
              key: ValueKey('speech-route-${route.id}'),
              icon: Icons.graphic_eq,
              title: route.name,
              subtitle: !route.plugin
                  ? (route.selected ? '在线语音用这一路' : '点击切换语音服务')
                  : !route.selected
                  ? '点击切换到此插件'
                  : route.ready
                  ? '当前在线语音插件'
                  : '请先在「扩展 › 插件」中打开插件设置，配置服务接口',
              statusLabel: route.selected ? '正在用' : null,
              onTap: _busy || route.selected
                  ? null
                  : () => _selectOnlineRoute(route.id),
            ),
          ],
        ],
        if (selectedRoute?.ready == true) ...[
          const RheinmetallRuleDivider(),
          _switchRow(
            context,
            icon: Icons.graphic_eq,
            title: '优先使用在线语音',
            subtitle: '在线识别失败时改用本地模型',
            value: online.preferOnline,
            onChanged: _busy ? null : _setPreferOnline,
          ),
        ],
      ],
    );
  }

  Widget _polishCard(BuildContext context, SpeechSettingsData data) {
    final cs = Theme.of(context).colorScheme;
    final polish = data.voicePolish;
    final keyBlank = _polishKeyController.text.trim().isEmpty;
    final result = _polishResult;
    final resultOk = result?.startsWith('润色成功') ?? false;
    return RheinmetallCard(
      title: 'AI 自动调整表述与润色',
      code: 'MODULE // AI POLISH',
      children: [
        _switchRow(
          context,
          icon: Icons.graphic_eq,
          title: '语音识别后自动 AI 润色',
          subtitle: '自动去除口水词（嗯/呃/就是说）、补全标点并按选定风格优化表述',
          value: polish.enabled,
          onChanged: _busy
              ? null
              : (value) => _savePolishConfig(enabled: value),
        ),
        const RheinmetallRuleDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '润色风格',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              if (polish.styles.isNotEmpty)
                RheinmetallSegmented<String>(
                  values: polish.styles.map((style) => style.id).toList(),
                  selected: polish.style,
                  labelOf: (id) => polish.styles
                      .where((style) => style.id == id)
                      .map((style) => style.label)
                      .firstOrNull ?? id,
                  enabled: !_busy,
                  onSelected: (id) => _savePolishConfig(styleId: id),
                ),
              const SizedBox(height: 12),
              Text(
                '快捷厂商预设',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in polish.presets)
                    _choiceChip(
                      context,
                      label: preset.name,
                      selected: polish.baseUrl == preset.baseUrl,
                      onTap: _busy
                          ? null
                          : () {
                              _setText(_polishUrlController, preset.baseUrl);
                              _setText(_polishModelController, preset.model);
                              _savePolishConfig();
                            },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _polishUrlController,
                decoration: const InputDecoration(
                  labelText: '接口地址 (OpenAI 兼容)',
                ),
                onChanged: (_) => _savePolishConfig(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _polishKeyController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'API Key'),
                onChanged: (_) => _savePolishConfig(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _polishModelController,
                decoration: const InputDecoration(labelText: '模型名称'),
                onChanged: (_) => _savePolishConfig(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  FilledButton(
                    onPressed: !_testingPolish && !keyBlank
                        ? _testPolish
                        : null,
                    child: Text(_testingPolish ? '测试中…' : '测试 AI 润色'),
                  ),
                ],
              ),
              if (result != null) ...[
                const SizedBox(height: 8),
                Text(
                  result,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: resultOk ? cs.primary : cs.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _choiceChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tokens = RheinmetallTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.12)
              : tokens.panelWell,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected
                ? cs.primary
                : cs.outlineVariant.withValues(alpha: 0.65),
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _tapRow(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String title,
    required String subtitle,
    String? trailingLabel,
    String? statusLabel,
    required VoidCallback? onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return RheinmetallSettingRow(
      key: key,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      secondary: Icon(icon, size: 19, color: cs.onSurfaceVariant),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingLabel != null && trailingLabel.isNotEmpty)
            Text(
              trailingLabel,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
          if (statusLabel != null)
            RheinmetallStatusTag(label: statusLabel),
          const SizedBox(width: 2),
          Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
        ],
      ),
    );
  }

  Widget _radioChoice({
    Key? key,
    required String title,
    required String detail,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return Builder(
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        return InkWell(
          key: key,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 19,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: cs.onSurface,
                        ),
                      ),
                      if (detail.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            detail,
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
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _dialogChoice(
    BuildContext context, {
    Key? key,
    required String label,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(Icons.chevron_right, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 14.5)),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatTimeout(int ms) {
  if (ms == 1000) return '1 秒';
  return '$ms 毫秒';
}
