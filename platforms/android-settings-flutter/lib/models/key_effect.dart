Map<Object?, Object?> _asMap(Object? raw) =>
    raw is Map ? Map<Object?, Object?>.from(raw) : const {};

String _string(Object? raw, [String fallback = '']) =>
    raw is String ? raw : fallback;

bool _bool(Object? raw, [bool fallback = false]) =>
    raw is bool ? raw : fallback;

int _int(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : fallback;

double _double(Object? raw, [double fallback = 0]) =>
    raw is num ? raw.toDouble() : fallback;

String? _nullableString(Object? raw) => raw is String ? raw : null;

class KeyGapStyleOption {
  const KeyGapStyleOption({required this.id, required this.title});

  final String id;
  final String title;

  static KeyGapStyleOption fromMap(Object? raw) {
    final map = _asMap(raw);
    return KeyGapStyleOption(
      id: _string(map['id']),
      title: _string(map['title']),
    );
  }
}

class KeyEffectData {
  const KeyEffectData({
    required this.soundEnabled,
    required this.soundStyle,
    required this.soundVolume,
    required this.soundCapturable,
    required this.hapticMode,
    required this.hapticOnKeyUp,
    required this.pressLevel,
    required this.longPressLevel,
    required this.vibrationLabels,
    required this.faceLight,
    required this.keyAnimationEnabled,
    required this.candidateMotionEnabled,
    required this.gapLightEnabled,
    required this.gapStyle,
    required this.gapSpeed,
    required this.gapReach,
    required this.gapWidth,
    required this.gapBrightness,
    required this.gapTail,
    required this.gapLayers,
    required this.gapTyping,
    required this.gapDelete,
    required this.gapCommit,
    required this.gapSwitch,
    required this.gapHold,
    required this.gapSpace,
    required this.gapVoice,
    required this.gapStyleOptions,
    required this.perfKeyGlow,
    required this.perfKeyAnimation,
    required this.perfKeyGapLight,
    required this.perfGapTyping,
    required this.perfGapDelete,
    required this.perfGapCommit,
    required this.perfGapSwitch,
    required this.perfGapHold,
    required this.perfGapSpace,
    required this.perfGapVoice,
    this.showPressBubble = true,
  });

  final bool soundEnabled;
  final String soundStyle;
  final int soundVolume;
  final bool soundCapturable;
  final String hapticMode;
  final bool hapticOnKeyUp;
  final int pressLevel;
  final int longPressLevel;
  final List<String> vibrationLabels;
  final String faceLight;
  final bool keyAnimationEnabled;
  final bool candidateMotionEnabled;
  final bool gapLightEnabled;
  final String gapStyle;
  final double gapSpeed;
  final double gapReach;
  final double gapWidth;
  final double gapBrightness;
  final double gapTail;
  final int gapLayers;
  final bool gapTyping;
  final bool gapDelete;
  final bool gapCommit;
  final bool gapSwitch;
  final bool gapHold;
  final bool gapSpace;
  final bool gapVoice;
  final List<KeyGapStyleOption> gapStyleOptions;
  final String? perfKeyGlow;
  final String? perfKeyAnimation;
  final String? perfKeyGapLight;
  final String? perfGapTyping;
  final String? perfGapDelete;
  final String? perfGapCommit;
  final String? perfGapSwitch;
  final String? perfGapHold;
  final String? perfGapSpace;
  final String? perfGapVoice;
  final bool showPressBubble;

  int get maxLevel => vibrationLabels.isEmpty ? 5 : vibrationLabels.length - 1;

  String levelLabel(int level) {
    if (vibrationLabels.isEmpty) return '$level';
    return vibrationLabels[level.clamp(0, vibrationLabels.length - 1)];
  }

  static KeyEffectData fromMap(Object? raw) {
    final map = _asMap(raw);
    final labels = map['vibrationLabels'];
    final styles = map['gapStyleOptions'];
    return KeyEffectData(
      soundEnabled: _bool(map['soundEnabled'], true),
      soundStyle: _string(map['soundStyle'], 'mahjong'),
      soundVolume: _int(map['soundVolume'], 50),
      soundCapturable: _bool(map['soundCapturable']),
      hapticMode: _string(map['hapticMode'], 'following_system'),
      hapticOnKeyUp: _bool(map['hapticOnKeyUp']),
      pressLevel: _int(map['pressLevel']),
      longPressLevel: _int(map['longPressLevel']),
      vibrationLabels: labels is List
          ? labels.map((item) => item.toString()).toList()
          : const <String>['默认', '很轻', '轻', '中', '强', '很强'],
      faceLight: _string(map['faceLight'], 'HIGHLIGHT'),
      keyAnimationEnabled: _bool(map['keyAnimationEnabled']),
      candidateMotionEnabled: _bool(map['candidateMotionEnabled']),
      gapLightEnabled: _bool(map['gapLightEnabled']),
      gapStyle: _string(map['gapStyle'], 'trace'),
      gapSpeed: _double(map['gapSpeed'], 1),
      gapReach: _double(map['gapReach'], 2),
      gapWidth: _double(map['gapWidth'], 2),
      gapBrightness: _double(map['gapBrightness'], 0.9),
      gapTail: _double(map['gapTail'], 0.6),
      gapLayers: _int(map['gapLayers'], 2),
      gapTyping: _bool(map['gapTyping'], true),
      gapDelete: _bool(map['gapDelete'], true),
      gapCommit: _bool(map['gapCommit'], true),
      gapSwitch: _bool(map['gapSwitch'], true),
      gapHold: _bool(map['gapHold'], true),
      gapSpace: _bool(map['gapSpace'], true),
      gapVoice: _bool(map['gapVoice'], true),
      gapStyleOptions: styles is List
          ? styles.map(KeyGapStyleOption.fromMap).toList()
          : const [
              KeyGapStyleOption(id: 'trace', title: '线路'),
              KeyGapStyleOption(id: 'frame', title: '方框'),
              KeyGapStyleOption(id: 'diamond', title: '菱形'),
            ],
      perfKeyGlow: _nullableString(map['perfKeyGlow']),
      perfKeyAnimation: _nullableString(map['perfKeyAnimation']),
      perfKeyGapLight: _nullableString(map['perfKeyGapLight']),
      perfGapTyping: _nullableString(map['perfGapTyping']),
      perfGapDelete: _nullableString(map['perfGapDelete']),
      perfGapCommit: _nullableString(map['perfGapCommit']),
      perfGapSwitch: _nullableString(map['perfGapSwitch']),
      perfGapHold: _nullableString(map['perfGapHold']),
      perfGapSpace: _nullableString(map['perfGapSpace']),
      perfGapVoice: _nullableString(map['perfGapVoice']),
      showPressBubble: _bool(map['showPressBubble'], true),
    );
  }
}
