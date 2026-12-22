import 'package:flutter/services.dart';

import '../models/settings_overview.dart';

abstract class SettingsHost {
  Future<SettingsOverview> getSettingsOverview();

  Future<void> setSttEnabled(bool enabled);

  Future<void> setTypingStatsEnabled(bool enabled);

  Future<void> setAppLanguage(String language);

  Future<void> setHandwritingPauseSeconds(double seconds);

  Future<void> setHandwritingToggle(String name, bool enabled);

  Future<void> setFormulaDelimiter(String delimiter);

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

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'overviewChanged') {
      final listener = _listener;
      if (listener != null) {
        listener(SettingsOverview.fromMap(call.arguments));
      }
    }
    return null;
  }

  @override
  void setOverviewListener(ValueChanged<SettingsOverview>? listener) {
    _listener = listener;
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
