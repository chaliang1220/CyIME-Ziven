import 'dart:io';

import 'zime_control_client.dart';

/// Bridge for actions handled by the native desktop ZIME input method process
/// (macOS distributed notifications + Windows zime_server.exe loopback control endpoint).
class ZimeNativeBridge {
  ZimeNativeBridge._();

  static const preferencesChangedEvent = 'com.ziven.zime.preferencesChanged';
  static const redeployEvent = 'com.ziven.zime.redeploy';
  static const syncUserDataEvent = 'com.ziven.zime.syncUserData';
  static const voiceInputEvent = 'com.ziven.zime.voiceInput';
  static const textRewriteEvent = 'com.ziven.zime.textRewrite';
  static const screenOcrEvent = 'com.ziven.zime.screenOCR';

  static bool get isSupported => Platform.isMacOS || Platform.isWindows;

  static Future<bool> _sendWindowsControlOp(String op) async {
    if (!Platform.isWindows) return false;
    try {
      final client = ZimeControlClient();
      if (!client.isAvailable) return false;
      final resp = await client.request(op, timeout: const Duration(seconds: 30));
      return resp['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> postDistributedNotification(String name) async {
    if (Platform.isWindows) {
      switch (name) {
        case preferencesChangedEvent:
          return _sendWindowsControlOp('prefs.reload');
        case redeployEvent:
          return _sendWindowsControlOp('rime.redeploy');
        case syncUserDataEvent:
          return _sendWindowsControlOp('rime.sync');
        default:
          return false;
      }
    }
    if (!Platform.isMacOS) return false;
    try {
      final result = await Process.run('/usr/bin/osascript', [
        '-e',
        'use framework "Foundation"',
        '-e',
        'current application\'s NSDistributedNotificationCenter\'s defaultCenter()\'s postNotificationName:("$name") object:(missing value)',
      ]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> notifyPreferencesChanged() =>
      postDistributedNotification(preferencesChangedEvent);

  static Future<bool> redeployRime() =>
      postDistributedNotification(redeployEvent);

  static Future<bool> syncNativeUserData() =>
      postDistributedNotification(syncUserDataEvent);

  static Future<bool> openVoiceInput() =>
      postDistributedNotification(voiceInputEvent);

  static Future<bool> openTextRewriteHud() =>
      postDistributedNotification(textRewriteEvent);

  static Future<bool> startScreenOcr() =>
      postDistributedNotification(screenOcrEvent);

  static Future<bool> openPath(String path) async {
    try {
      if (Platform.isMacOS) {
        final result = await Process.run('/usr/bin/open', [path]);
        return result.exitCode == 0;
      }
      if (Platform.isWindows) {
        // Explorer can hand off to an existing window and return a nonzero code.
        await Process.start('explorer.exe', [path], mode: ProcessStartMode.detached);
        return true;
      }
      final result = await Process.run('xdg-open', [path]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<String> localLanIPv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
      if (interfaces.isEmpty) return '127.0.0.1';
      final preferred = interfaces.where(
        (i) => i.name == 'en0' || i.name == 'en1',
      );
      final target = preferred.isNotEmpty ? preferred.first : interfaces.first;
      if (target.addresses.isEmpty) return '127.0.0.1';
      return target.addresses.first.address;
    } catch (_) {
      return '127.0.0.1';
    }
  }
}
