import 'dart:async';
import 'dart:io';

import 'native_bridge.dart';
import 'zime_rust_ffi.dart';

class WindowsMemory {
  WindowsMemory(
    this.directory, {
    this.sync = ZimeNativeBridge.syncNativeUserData,
  });
  final String directory;
  final Future<bool> Function() sync;
  Future<void> _queue = Future.value();

  // Serialize local edits, incoming merges and acknowledgements.
  Future<Map<String, dynamic>> request(Map<String, dynamic> command) {
    final result = _queue.then((_) => _apply(command));
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  void _write(File f, String data) {
    f.parent.createSync(recursive: true);
    File('${f.path}.tmp')
      ..writeAsStringSync(data, flush: true)
      ..renameSync(f.path);
  }

  Future<Map<String, dynamic>> _apply(Map<String, dynamic> command) async {
    final file = File('$directory/voice-memory-v1.json');
    final raw = file.existsSync() ? file.readAsStringSync() : '{}';
    final result = ZimeRustCore.instance.voice(raw, command);
    if (raw != result['state']) _write(file, result['state'] as String);
    final view = result['view'] as Map<String, dynamic>;
    final rows = view['rows'] as String;
    view['pending'] = rows.isNotEmpty;
    if (rows.isNotEmpty && command['op'] != 'ack') {
      final input = File(
        '$directory/sync/peer_voice_memory/rime_ice.userdb.txt',
      );
      const header =
          '# Rime user dictionary\n#@/db_name\trime_ice\n#@/db_type\tuserdb\n#@/tick\t1\n#@/user_id\tpeer_voice_memory\n';
      _write(input, header + rows);
      if (await sync()) return _apply({'op': 'ack'});
    }
    return view;
  }
}

String applyVoiceRules(String text, Map rules) {
  if (rules.isEmpty) return text;
  final keys = rules.keys.cast<String>().toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return text.replaceAllMapped(
    RegExp(keys.map(RegExp.escape).join('|')),
    (m) => rules[m[0]] as String,
  );
}
