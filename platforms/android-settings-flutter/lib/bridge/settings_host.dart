import 'package:flutter/services.dart';

import '../models/settings_overview.dart';

abstract class SettingsHost {
  Future<SettingsOverview> getSettingsOverview();

  Future<void> setSttEnabled(bool enabled);

  Future<void> setAppLanguage(String language);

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
  Future<void> setAppLanguage(String language) {
    return _channel.invokeMethod<void>('setAppLanguage', {
      'language': language,
    });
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
