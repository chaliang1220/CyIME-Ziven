import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// The LAN listener stays on this computer even when ownership is delegated.
class WindowsMesh {
  WindowsMesh(this.directory, this.host, this.name, {this.changed}) {
    if (_file.existsSync()) {
      final saved = jsonDecode(_file.readAsStringSync()) as Map;
      if (saved['host'] == host) {
        _devices.addAll((saved['devices'] as Map).cast<String, Map>());
        owner = saved['owner'] as String;
        paused.addAll((saved['paused'] as List).cast<String>());
        muted.addAll((saved['muted'] as List).cast<String>());
      }
    }
  }
  final String directory, host;
  final String Function() name;
  final void Function()? changed;
  File get _file => File('$directory/mesh-access-v1.json');
  final _devices = <String, Map>{};
  late String owner = host;
  final paused = <String>{}, muted = <String>{};
  final _seen = <String, int>{};
  int get now => DateTime.now().millisecondsSinceEpoch;
  Set<String> get ids => _devices.keys.toSet();
  Set<String> get online =>
      ids.where((id) => now - (_seen[id] ?? 0) < 10000).toSet();
  String? grant(String id) => _devices[id]?['token'] as String?;
  List<Map<String, dynamic>> get members => [
    for (final id in ids)
      {
        'id': id,
        'name': _devices[id]!['name'],
        'platform': _devices[id]!['platform'],
        'lastSeen': _seen[id] ?? 0,
      },
  ];
  void touch(String id) {
    if (ids.contains(id)) _seen[id] = now;
  }

  void _save() {
    _file.parent.createSync(recursive: true);
    final json = jsonEncode({
      'host': host,
      'owner': owner,
      'devices': _devices,
      'paused': paused.toList(),
      'muted': muted.toList(),
    });
    File('${_file.path}.tmp')
      ..writeAsStringSync(json, flush: true)
      ..renameSync(_file.path);
    changed?.call();
  }

  String issue(String id, String alias, String platform) {
    if (owner != host ||
        id == host ||
        !RegExp(r'^[A-Za-z0-9_.-]{1,128}$').hasMatch(id) ||
        id == '..' ||
        id == '.') {
      throw StateError('无法批准该设备');
    }
    final rng = Random.secure();
    String hex(int n) => List.generate(
      n,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final token = 'zm2-${hex(4)}-${hex(24)}';
    _devices[id] = {
      'name': alias.isEmpty ? id : alias,
      'platform': platform,
      'token': token,
    };
    touch(id);
    _save();
    return token;
  }

  String? proof(String selector, String nonce, String endpoint) {
    if (selector.length != 13 || !RegExp(r'^[0-9a-f]{64}$').hasMatch(nonce)) {
      return null;
    }
    for (final id in ids) {
      final token = grant(id)!;
      if (token.startsWith(selector)) {
        return base64Encode(
          Hmac(
            sha256,
            utf8.encode(token),
          ).convert(utf8.encode('zime-lan-v1\n$nonce\n$endpoint')).bytes,
        );
      }
    }
    return null;
  }

  bool active(String id) =>
      ids.contains(id) && !paused.contains(id) && !paused.contains(host);
  Map<String, dynamic>? command(String actor, String op, String id) {
    if (actor != host && !ids.contains(actor)) return null;
    switch (op) {
      case 'status':
        break;
      case 'mute':
      case 'unmute':
        if (actor == owner) return null;
        op == 'mute' ? muted.add(actor) : muted.remove(actor);
      case 'leave':
        if (actor == owner) return null;
        _remove(actor);
      case 'pause':
      case 'resume':
      case 'kick':
      case 'transfer':
        if (actor != owner || id == owner || (id != host && !ids.contains(id))) {
          return null;
        }
        if (op == 'transfer') {
          if (paused.contains(id)) return null;
          muted.remove(id);
          owner = id;
        } else if (op == 'kick') {
          _remove(id);
        } else {
          op == 'pause' ? paused.add(id) : paused.remove(id);
        }
      default:
        return null;
    }
    if (op != 'status') _save();
    return {
      'host': host,
      'owner': owner,
      'paused': paused.toList(),
      'muted': muted.toList(),
      'removed': actor != host && !ids.contains(actor),
      'members': actor != owner
          ? []
          : [
              for (final m in members)
                if (m['id'] != actor) m,
              if (actor != host)
                {
                  'id': host,
                  'name': name(),
                  'platform': 'windows',
                  'lastSeen': now,
                },
            ],
    };
  }

  void _remove(String id) {
    if (id == host) {
      _devices.clear();
      _seen.clear();
      paused.clear();
      muted.clear();
      owner = host;
    } else {
      _devices.remove(id);
      _seen.remove(id);
      paused.remove(id);
      muted.remove(id);
    }
  }
}
