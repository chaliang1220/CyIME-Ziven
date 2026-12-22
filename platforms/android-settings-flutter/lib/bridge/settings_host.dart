import 'package:flutter/services.dart';

import '../models/candidate.dart';
import '../models/gesture_settings.dart';
import '../models/hardware_keyboard.dart';
import '../models/key_effect.dart';
import '../models/settings_overview.dart';
import '../models/smart_prediction.dart';

abstract class SettingsHost {
  Future<SettingsOverview> getSettingsOverview();

  Future<void> setSttEnabled(bool enabled);

  Future<void> setTypingStatsEnabled(bool enabled);

  Future<void> setAppLanguage(String language);

  Future<void> setHandwritingPauseSeconds(double seconds);

  Future<void> setHandwritingToggle(String name, bool enabled);

  Future<void> setFormulaDelimiter(String delimiter);

  Future<void> setKeyboardLayoutToggle(String name, bool enabled);

  Future<void> setNumberPadTop789(bool enabled);

  Future<void> openLayoutTool(String tool);

  Future<GestureSettingsData> getGestureSettings();

  Future<GestureSettingsData> setKeySlide(
    String keyboard,
    String slide,
    bool enabled,
  );

  Future<GestureSettingsData> setGestureCornerMode(
    String keyboard,
    String mode,
  );

  Future<GestureSettingsData> setGestureToggle(String name, bool enabled);

  Future<GestureSettingsData> setGestureNumber(String name, double value);

  Future<GestureSettingsData> setGestureChoice(String name, String value);

  Future<GestureSettingsData> setEnglishLongPressGroup(
    String group,
    bool checked,
  );

  Future<HardwareKeyboardData> getHardwareKeyboardSettings();

  Future<HardwareKeyboardData> setHardwareKeyboardToggle(
    String name,
    bool enabled,
  );

  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(String value);

  Future<HardwareKeyboardData> setHardwareKeyboardCandidateMode(String value);

  Future<HardwareKeyboardData> setHardwareKeyboardFixedEdge(String? value);

  Future<HardwareKeyboardData> setHardwareKeyboardSymbols(List<String> symbols);

  Future<HardwareKeyboardData> setHardwareKeyboardPassthrough(
    String packageName,
    bool enabled,
  );

  Future<KeyEffectData> getKeyEffectSettings();

  Future<KeyEffectData> setKeyEffectToggle(String name, bool enabled);

  Future<KeyEffectData> setKeyEffectFaceLight(String value);

  Future<KeyEffectData> setKeyEffectNumber(String name, double value);

  Future<KeyEffectData> setKeyEffectChoice(String name, String value);

  Future<KeyEffectData> setKeyEffectVibrationStrength(String target, int level);

  Future<void> previewKeyEffectHaptic(bool longPress, {bool keyUp = false});

  Future<CandidateSettingsData> getCandidateSettings();

  Future<CandidateSettingsData> setCandidateToggle(String name, bool enabled);

  Future<CandidateSettingsData> setCandidateChoice(String name, String value);

  Future<CandidateSettingsData> setCandidateCommentContent(String content);

  Future<CandidateSettingsData> setCandidateNumber(String name, double value);

  Future<CandidateSettingsData> downloadGlossDictionary();

  void setCandidateListener(ValueChanged<CandidateSettingsData>? listener);

  Future<SmartPredictionData> getSmartPredictionSettings();

  Future<SmartPredictionData> setSmartPredictionEnabled(bool enabled);

  Future<SmartPredictionData> setSmartPredictionToggle(
    String name,
    bool enabled,
  );

  Future<SmartPredictionData> setAssociationSingleMode(bool single);

  Future<SmartPredictionData> setLearnedMarkStyle(String style);

  Future<bool> pickLearningImportFile();

  Future<SmartPredictionData> importLearningData(bool merge);

  Future<SmartPredictionData> exportLearningData();

  void setSmartPredictionListener(ValueChanged<SmartPredictionData>? listener);

  Future<void> allowMeteredModelDownload();

  Future<void> startAppUpdate();

  Future<void> openUpdatePage();

  Future<void> skipAppUpdate();

  Future<void> dismissReleaseNotesPrompt();

  Future<ReleaseNotesData> getReleaseNotes();

  Future<void> setReleaseNotesPromptEnabled(bool enabled);

  Future<void> markReleaseNotesSeen();

  Future<void> openReleasePage();

  Future<void> openExternalUrl(String url);

  Future<void> openNativeRoute(String route);

  Future<void> openSystemAction(String action);

  void setOverviewListener(ValueChanged<SettingsOverview>? listener);
}

class MethodChannelSettingsHost implements SettingsHost {
  MethodChannelSettingsHost({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.ziven.zime/settings') {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  final MethodChannel _channel;
  ValueChanged<SettingsOverview>? _listener;
  ValueChanged<SmartPredictionData>? _smartListener;
  ValueChanged<CandidateSettingsData>? _candidateListener;

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'overviewChanged') {
      final listener = _listener;
      if (listener != null) {
        listener(SettingsOverview.fromMap(call.arguments));
      }
    } else if (call.method == 'smartPredictionChanged') {
      final listener = _smartListener;
      if (listener != null) {
        listener(SmartPredictionData.fromMap(call.arguments));
      }
    } else if (call.method == 'candidateSettingsChanged') {
      final listener = _candidateListener;
      if (listener != null) {
        listener(CandidateSettingsData.fromMap(call.arguments));
      }
    }
    return null;
  }

  @override
  void setSmartPredictionListener(ValueChanged<SmartPredictionData>? listener) {
    _smartListener = listener;
  }

  @override
  void setOverviewListener(ValueChanged<SettingsOverview>? listener) {
    _listener = listener;
  }

  @override
  void setCandidateListener(ValueChanged<CandidateSettingsData>? listener) {
    _candidateListener = listener;
  }

  @override
  Future<SettingsOverview> getSettingsOverview() async {
    final raw = await _channel.invokeMethod<Object?>('getSettingsOverview');
    return SettingsOverview.fromMap(raw);
  }

  @override
  Future<void> setSttEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setSttEnabled', {'enabled': enabled});
  }

  @override
  Future<void> setTypingStatsEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setTypingStatsEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> setAppLanguage(String language) {
    return _channel.invokeMethod<void>('setAppLanguage', {
      'language': language,
    });
  }

  @override
  Future<void> setHandwritingPauseSeconds(double seconds) {
    return _channel.invokeMethod<void>('setHandwritingPauseSeconds', {
      'seconds': seconds,
    });
  }

  @override
  Future<void> setHandwritingToggle(String name, bool enabled) {
    return _channel.invokeMethod<void>('setHandwritingToggle', {
      'name': name,
      'enabled': enabled,
    });
  }

  @override
  Future<void> setFormulaDelimiter(String delimiter) {
    return _channel.invokeMethod<void>('setFormulaDelimiter', {
      'delimiter': delimiter,
    });
  }

  @override
  Future<void> setKeyboardLayoutToggle(String name, bool enabled) {
    return _channel.invokeMethod<void>('setKeyboardLayoutToggle', {
      'name': name,
      'enabled': enabled,
    });
  }

  @override
  Future<void> setNumberPadTop789(bool enabled) {
    return _channel.invokeMethod<void>('setNumberPadTop789', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> openLayoutTool(String tool) {
    return _channel.invokeMethod<void>('openLayoutTool', {'tool': tool});
  }

  Future<GestureSettingsData> _gestureCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return GestureSettingsData.fromMap(raw);
  }

  @override
  Future<GestureSettingsData> getGestureSettings() =>
      _gestureCall('getGestureSettings');

  @override
  Future<GestureSettingsData> setKeySlide(
    String keyboard,
    String slide,
    bool enabled,
  ) => _gestureCall('setKeySlide', {
    'keyboard': keyboard,
    'slide': slide,
    'enabled': enabled,
  });

  @override
  Future<GestureSettingsData> setGestureCornerMode(
    String keyboard,
    String mode,
  ) => _gestureCall('setGestureCornerMode', {
    'keyboard': keyboard,
    'mode': mode,
  });

  @override
  Future<GestureSettingsData> setGestureToggle(String name, bool enabled) =>
      _gestureCall('setGestureToggle', {'name': name, 'enabled': enabled});

  @override
  Future<GestureSettingsData> setGestureNumber(String name, double value) =>
      _gestureCall('setGestureNumber', {'name': name, 'value': value});

  @override
  Future<GestureSettingsData> setGestureChoice(String name, String value) =>
      _gestureCall('setGestureChoice', {'name': name, 'value': value});

  @override
  Future<GestureSettingsData> setEnglishLongPressGroup(
    String group,
    bool checked,
  ) => _gestureCall('setEnglishLongPressGroup', {
    'group': group,
    'checked': checked,
  });

  Future<HardwareKeyboardData> _hardwareCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return HardwareKeyboardData.fromMap(raw);
  }

  @override
  Future<HardwareKeyboardData> getHardwareKeyboardSettings() =>
      _hardwareCall('getHardwareKeyboardSettings');

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardToggle(
    String name,
    bool enabled,
  ) => _hardwareCall('setHardwareKeyboardToggle', {
    'name': name,
    'enabled': enabled,
  });

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardArrowKeys(String value) =>
      _hardwareCall('setHardwareKeyboardArrowKeys', {'value': value});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardCandidateMode(String value) =>
      _hardwareCall('setHardwareKeyboardCandidateMode', {'value': value});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardFixedEdge(String? value) =>
      _hardwareCall('setHardwareKeyboardFixedEdge', {'value': value});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardSymbols(
    List<String> symbols,
  ) => _hardwareCall('setHardwareKeyboardSymbols', {'symbols': symbols});

  @override
  Future<HardwareKeyboardData> setHardwareKeyboardPassthrough(
    String packageName,
    bool enabled,
  ) => _hardwareCall('setHardwareKeyboardPassthrough', {
    'packageName': packageName,
    'enabled': enabled,
  });

  Future<KeyEffectData> _keyEffectCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return KeyEffectData.fromMap(raw);
  }

  @override
  Future<KeyEffectData> getKeyEffectSettings() =>
      _keyEffectCall('getKeyEffectSettings');

  @override
  Future<KeyEffectData> setKeyEffectToggle(String name, bool enabled) =>
      _keyEffectCall('setKeyEffectToggle', {'name': name, 'enabled': enabled});

  @override
  Future<KeyEffectData> setKeyEffectFaceLight(String value) =>
      _keyEffectCall('setKeyEffectFaceLight', {'value': value});

  @override
  Future<KeyEffectData> setKeyEffectNumber(String name, double value) =>
      _keyEffectCall('setKeyEffectNumber', {'name': name, 'value': value});

  @override
  Future<KeyEffectData> setKeyEffectChoice(String name, String value) =>
      _keyEffectCall('setKeyEffectChoice', {'name': name, 'value': value});

  @override
  Future<KeyEffectData> setKeyEffectVibrationStrength(
    String target,
    int level,
  ) => _keyEffectCall('setKeyEffectVibrationStrength', {
    'target': target,
    'level': level,
  });

  @override
  Future<void> previewKeyEffectHaptic(bool longPress, {bool keyUp = false}) {
    return _channel.invokeMethod<void>('previewKeyEffectHaptic', {
      'longPress': longPress,
      'keyUp': keyUp,
    });
  }

  Future<CandidateSettingsData> _candidateCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return CandidateSettingsData.fromMap(raw);
  }

  @override
  Future<CandidateSettingsData> getCandidateSettings() =>
      _candidateCall('getCandidateSettings');

  @override
  Future<CandidateSettingsData> setCandidateToggle(String name, bool enabled) =>
      _candidateCall('setCandidateToggle', {'name': name, 'enabled': enabled});

  @override
  Future<CandidateSettingsData> setCandidateChoice(String name, String value) =>
      _candidateCall('setCandidateChoice', {'name': name, 'value': value});

  @override
  Future<CandidateSettingsData> setCandidateCommentContent(String content) =>
      _candidateCall('setCandidateCommentContent', {'content': content});

  @override
  Future<CandidateSettingsData> setCandidateNumber(
    String name,
    double value,
  ) => _candidateCall('setCandidateNumber', {'name': name, 'value': value});

  @override
  Future<CandidateSettingsData> downloadGlossDictionary() =>
      _candidateCall('downloadGlossDictionary');

  Future<SmartPredictionData> _smartCall(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    final raw = await _channel.invokeMethod<Object?>(method, args);
    return SmartPredictionData.fromMap(raw);
  }

  @override
  Future<SmartPredictionData> getSmartPredictionSettings() =>
      _smartCall('getSmartPredictionSettings');

  @override
  Future<SmartPredictionData> setSmartPredictionEnabled(bool enabled) =>
      _smartCall('setSmartPredictionEnabled', {'enabled': enabled});

  @override
  Future<SmartPredictionData> setSmartPredictionToggle(
    String name,
    bool enabled,
  ) => _smartCall('setSmartPredictionToggle', {
    'name': name,
    'enabled': enabled,
  });

  @override
  Future<SmartPredictionData> setAssociationSingleMode(bool single) =>
      _smartCall('setAssociationSingleMode', {'single': single});

  @override
  Future<SmartPredictionData> setLearnedMarkStyle(String style) =>
      _smartCall('setLearnedMarkStyle', {'style': style});

  @override
  Future<bool> pickLearningImportFile() async {
    final picked = await _channel.invokeMethod<bool>('pickLearningImportFile');
    return picked ?? false;
  }

  @override
  Future<SmartPredictionData> importLearningData(bool merge) =>
      _smartCall('importLearningData', {'merge': merge});

  @override
  Future<SmartPredictionData> exportLearningData() =>
      _smartCall('exportLearningData');

  @override
  Future<void> allowMeteredModelDownload() {
    return _channel.invokeMethod<void>('allowMeteredModelDownload');
  }

  @override
  Future<void> startAppUpdate() {
    return _channel.invokeMethod<void>('startAppUpdate');
  }

  @override
  Future<void> openUpdatePage() {
    return _channel.invokeMethod<void>('openUpdatePage');
  }

  @override
  Future<void> skipAppUpdate() {
    return _channel.invokeMethod<void>('skipAppUpdate');
  }

  @override
  Future<void> dismissReleaseNotesPrompt() {
    return _channel.invokeMethod<void>('dismissReleaseNotesPrompt');
  }

  @override
  Future<ReleaseNotesData> getReleaseNotes() async {
    final raw = await _channel.invokeMethod<Object?>('getReleaseNotes');
    return ReleaseNotesData.fromMap(raw);
  }

  @override
  Future<void> setReleaseNotesPromptEnabled(bool enabled) {
    return _channel.invokeMethod<void>('setReleaseNotesPromptEnabled', {
      'enabled': enabled,
    });
  }

  @override
  Future<void> markReleaseNotesSeen() {
    return _channel.invokeMethod<void>('markReleaseNotesSeen');
  }

  @override
  Future<void> openReleasePage() {
    return _channel.invokeMethod<void>('openReleasePage');
  }

  @override
  Future<void> openExternalUrl(String url) {
    return _channel.invokeMethod<void>('openExternalUrl', {'url': url});
  }

  @override
  Future<void> openNativeRoute(String route) {
    return _channel.invokeMethod<void>('openNativeRoute', {'route': route});
  }

  @override
  Future<void> openSystemAction(String action) {
    return _channel.invokeMethod<void>('openSystemAction', {'action': action});
  }
}
