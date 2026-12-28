import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'rheinmetall_theme.dart';

class ZimeSkin {
  final Map<String, dynamic> _json;
  final Map<String, Color> _palette;
  ZimeSkin._(this._json, this._palette);

  String get id => _json['id'];
  String get name => _json['name'];
  String get author => _json['author'];
  bool get pixel => _json['ornament'] == 'pixel';
  bool get gothic => _json['ornament'] == 'gothic';
  String? get fontFamily =>
      gothic ? (Platform.isWindows ? 'SimSun' : 'Songti SC') : null;
  Color color(String key) => _palette[key]!;

  bool get supportsCandidate => _json['version'] >= 2;
  bool get v3 => _json['version'] == 3;
  String? get form => v3 ? _json['shell']['form'] : null;

  ZimeSkin withForm(String value) {
    if (!v3 || value == form) return this;
    if (!['inferno', 'rounded', 'hexagon'].contains(value)) {
      throw const FormatException('无效的预设外形');
    }
    return ZimeSkin._({
      ..._json,
      'shell': {'form': value, 'cap': value == 'inferno' ? 34 : 0, 'inset': 12},
      'images': {
        for (final key in ['selection', 'next', 'previous', 'background'])
          if (_json['images']?[key] != null) key: _json['images'][key],
      },
    }, _palette);
  }

  static void validateShell(dynamic shell) {
    if (shell is! Map ||
        ![
          'inferno',
          'rounded',
          'hexagon',
          'polygon',
          'image',
        ].contains(shell['form']) ||
        shell['cap'] is! int ||
        shell['cap'] < 0 ||
        shell['cap'] > 64 ||
        shell['inset'] is! int ||
        shell['inset'] < 0 ||
        shell['inset'] > 16) {
      throw const FormatException('请检查 shell 的 form、cap 和 inset');
    }
    final points = shell['points'];
    if (shell['form'] == 'polygon' || points != null) {
      if (points is! List ||
          points.length < 3 ||
          points.length > 32 ||
          points.any(
            (p) =>
                p is! List ||
                p.length != 2 ||
                p.any((n) => n is! int || n < 0 || n > 100),
          )) {
        throw const FormatException('轮廓需要 3–32 个百分比坐标点');
      }
    }
  }

  bool get floating => _json['candidate']?['floating'] == true;
  String? get orientation {
    final value = _json['candidate']?['orientation'];
    return value == 'horizontal' || value == 'vertical'
        ? value as String
        : null;
  }

  ZimeSkin withFloating(bool enabled) => ZimeSkin._({
    ..._json,
    'candidate': {
      ...?_json['candidate'] as Map<String, dynamic>?,
      'floating': enabled,
    },
  }, _palette);

  static const slots = ['background', 'frame', 'selection', 'previous', 'next'];
  static const shellSlots = ['left', 'right', 'mask'];
  static const maxSnapshot = 3 * 1024 * 1024;
  Uint8List? image(String slot) {
    final encoded = _json['images']?[slot];
    return encoded == null ? null : base64Decode(encoded);
  }

  static void checkPng(Uint8List bytes) {
    if (bytes.length < 33 ||
        bytes.length > 262144 ||
        !bytes
            .take(8)
            .toList()
            .asMap()
            .entries
            .every(
              (e) => e.value == const [137, 80, 78, 71, 13, 10, 26, 10][e.key],
            ) ||
        ascii.decode(bytes.sublist(12, 16), allowInvalid: true) != 'IHDR') {
      throw const FormatException('素材需要 PNG，单张最多 256 KiB');
    }
    final header = ByteData.sublistView(bytes);
    for (final offset in [16, 20]) {
      final n = header.getUint32(offset);
      if (n < 1 || n > 1024) throw const FormatException('PNG 边长不能超过 1024 像素');
    }
  }

  static void validateV2(Map<String, dynamic> data) {
    final options = data['candidate'];
    if (options is! Map<String, dynamic>) {
      throw const FormatException('缺少 candidate');
    }
    for (final entry in options.entries) {
      final v = entry.value;
      final valid = switch (entry.key) {
        'floating' || 'glow' || 'underline' => v is bool,
        'font' ||
        'preeditFont' => v is String && v.trim().isNotEmpty && v.length <= 64,
        'spacing' => v is int && v >= 0 && v <= 16,
        'padding' => v is int && v >= 4 && v <= 20,
        'opacity' => v is int && v >= 50 && v <= 100,
        'orientation' => ['user', 'horizontal', 'vertical'].contains(v),
        _ => false,
      };
      if (!valid) throw FormatException('candidate.${entry.key} 无效');
    }
    final images = data['images'] ?? {};
    if (images is! Map) throw const FormatException('images 无效');
    for (final e in images.entries) {
      if (!(slots.contains(e.key) ||
              (data['version'] == 3 && shellSlots.contains(e.key))) ||
          e.value is! String) {
        throw const FormatException('图片槽无效');
      }
      checkPng(base64Decode(e.value));
    }
  }

  static const keys = [
    'canvas',
    'panel',
    'well',
    'border',
    'ink',
    'muted',
    'gold',
    'accent',
    'selection',
    'selectionEnd',
    'selectedInk',
    'edge',
  ];

  factory ZimeSkin.parse(String source) {
    final data = jsonDecode(source);
    if (utf8.encode(source).length > maxSnapshot ||
        data is! Map<String, dynamic> ||
        data['version'] is! int ||
        ![1, 2, 3].contains(data['version']) ||
        data['id'] is! String ||
        !RegExp(r'^[a-z0-9][a-z0-9.-]{0,63}$').hasMatch(data['id']) ||
        !['plain', 'gothic', 'pixel'].contains(data['ornament']) ||
        data['cut'] is! int ||
        data['cut'] < 0 ||
        data['cut'] > 10 ||
        data['colors'] is! Map) {
      throw const FormatException('请检查版本、ID、装饰、切角和配色');
    }
    if (data.containsKey('voice')) {
      final voice = data['voice'];
      if (voice is! Map ||
          voice.entries.any(
            (entry) =>
                ![...keys, 'success', 'error'].contains(entry.key) ||
                entry.value is! String ||
                !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(entry.value),
          )) {
        throw const FormatException('voice 需要有效的配色名称和六位 RGB 色值');
      }
    }
    if (data['version'] == 3) {
      validateShell(data['shell']);
    } else {
      data.remove('shell');
    }
    if (data['version'] >= 2) {
      validateV2(data);
    } else {
      data.remove('candidate');
      data.remove('images');
    }
    for (final key in ['name', 'author']) {
      final value = data[key];
      if (value is! String ||
          value.trim().isEmpty ||
          value.length > 40 ||
          value.contains(RegExp(r'[\x00-\x1f]'))) {
        throw FormatException('$key 需要 1–40 个字符');
      }
    }
    final colors = <String, Color>{};
    for (final key in keys) {
      final value = data['colors'][key];
      if (value is! String || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
        throw FormatException('$key 需要六位 RGB 色值');
      }
      colors[key] = Color(0xff000000 | int.parse(value, radix: 16));
    }
    return ZimeSkin._(data, colors);
  }

  ThemeData theme() {
    final tokens = RheinmetallTokens.dark.copyWith(
      gothic: gothic,
      pixel: pixel,
      chassis: color('canvas'),
      chassisPanel: color('well'),
      chassisBorder: color('border'),
      chassisInk: color('ink'),
      chassisMuted: color('muted'),
      chassisActive: color('gold'),
      amber: color('accent'),
      panelTop: color('panel'),
      panelBottom: color('well'),
      panelWell: color('canvas'),
      panelHighlight: color('edge').withValues(alpha: 0.25),
      gridLine: color('border'),
      canvasTop: color('well'),
      canvasBottom: color('canvas'),
    );
    final scheme = ColorScheme.dark(
      primary: color('gold'),
      onPrimary: color('canvas'),
      primaryContainer: color('selection'),
      onPrimaryContainer: color('selectedInk'),
      secondary: color('accent'),
      onSecondary: color('canvas'),
      secondaryContainer: color('selectionEnd'),
      onSecondaryContainer: color('selectedInk'),
      surface: color('canvas'),
      onSurface: color('ink'),
      onSurfaceVariant: color('muted'),
      surfaceContainerLowest: color('canvas'),
      surfaceContainerLow: color('well'),
      surfaceContainer: color('panel'),
      surfaceContainerHigh: color('panel'),
      surfaceContainerHighest: color('selectionEnd'),
      outline: color('edge'),
      outlineVariant: color('border'),
    );
    return buildRheinmetallTheme(
      Brightness.dark,
      customTokens: tokens,
      customScheme: scheme,
      fontFamily: fontFamily,
    );
  }
}

class SkinLibrary {
  final String root;
  SkinLibrary(this.root);
  Directory get folder => Directory('$root${Platform.pathSeparator}Skins');
  File get active => File('$root${Platform.pathSeparator}active-skin.json');

  ZimeSkin read(File file) {
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        file.lengthSync() >
            (file.path == active.path ? ZimeSkin.maxSnapshot : 32768)) {
      throw const FormatException('仅支持不超过 32 KiB 的普通文件');
    }
    return ZimeSkin.parse(file.readAsStringSync());
  }

  ZimeSkin readPackage(Directory dir) {
    final skin = read(File('${dir.path}/skin.json'));
    if (!skin.supportsCandidate) throw const FormatException('目录包需要版本 2 或 3');
    final images = <String, String>{};
    for (final slot in [
      ...ZimeSkin.slots,
      if (skin.v3) ...ZimeSkin.shellSlots,
    ]) {
      final file = File('${dir.path}/$slot.png');
      final type = FileSystemEntity.typeSync(file.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      if (type != FileSystemEntityType.file || file.lengthSync() > 262144) {
        throw FormatException('$slot.png 需要普通文件，最多 256 KiB');
      }
      final bytes = file.readAsBytesSync();
      ZimeSkin.checkPng(bytes);
      images[slot] = base64Encode(bytes);
    }
    return ZimeSkin._({...skin._json, 'images': images}, skin._palette);
  }

  ZimeSkin? restore() {
    try {
      return read(active);
    } on Exception {
      return null;
    }
  }

  void apply(ZimeSkin? skin) {
    if (skin == null) {
      if (active.existsSync()) active.deleteSync();
      return;
    }
    active.parent.createSync(recursive: true);
    final temp = active.parent.createTempSync('.skin-');
    try {
      File('${temp.path}/skin')
        ..writeAsStringSync(jsonEncode(skin._json), flush: true)
        ..renameSync(active.path);
    } finally {
      temp.deleteSync(recursive: true);
    }
  }
}
