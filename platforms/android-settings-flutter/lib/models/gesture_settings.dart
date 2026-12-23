Map<Object?, Object?> _asMap(Object? raw) =>
    raw is Map ? Map<Object?, Object?>.from(raw) : const {};

String _string(Object? raw, [String fallback = '']) =>
    raw is String ? raw : fallback;

bool _bool(Object? raw, [bool fallback = false]) =>
    raw is bool ? raw : fallback;

double _double(Object? raw, [double fallback = 0]) =>
    raw is num ? raw.toDouble() : fallback;

int _int(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : fallback;

class GesturePlan {
  const GesturePlan({
    required this.tap,
    required this.up,
    required this.down,
    required this.longPress,
    this.left,
    this.right,
  });

  final String tap;
  final String up;
  final String down;
  final String longPress;
  final String? left;
  final String? right;

  static GesturePlan fromMap(Object? raw) {
    final map = _asMap(raw);
    return GesturePlan(
      tap: _string(map['tap'], '无'),
      up: _string(map['up'], '无'),
      down: _string(map['down'], '无'),
      longPress: _string(map['longPress'], '无'),
      left: map['left'] is String ? map['left'] as String : null,
      right: map['right'] is String ? map['right'] as String : null,
    );
  }
}

class GestureSlide {
  const GestureSlide({
    required this.name,
    required this.title,
    required this.subtitle,
    required this.enabled,
  });

  final String name;
  final String title;
  final String subtitle;
  final bool enabled;

  static GestureSlide fromMap(Object? raw) {
    final map = _asMap(raw);
    return GestureSlide(
      name: _string(map['name']),
      title: _string(map['title']),
      subtitle: _string(map['subtitle']),
      enabled: _bool(map['enabled']),
    );
  }
}

class GestureCornerMode {
  const GestureCornerMode({
    required this.name,
    required this.label,
    required this.temporary,
    required this.badge,
    required this.plan,
  });

  final String name;
  final String label;
  final bool temporary;
  final String? badge;
  final GesturePlan plan;

  static GestureCornerMode fromMap(Object? raw) {
    final map = _asMap(raw);
    return GestureCornerMode(
      name: _string(map['name']),
      label: _string(map['label']),
      temporary: _bool(map['temporary']),
      badge: map['badge'] is String ? map['badge'] as String : null,
      plan: GesturePlan.fromMap(map['plan']),
    );
  }
}

class GestureCorner {
  const GestureCorner({
    required this.cornerOn,
    required this.stored,
    required this.effective,
    required this.occupierLabel,
    required this.modes,
    this.temporaryNote,
    this.strokeNote,
  });

  final bool cornerOn;
  final String stored;
  final String effective;
  final String? occupierLabel;
  final List<GestureCornerMode> modes;
  final String? temporaryNote;
  final String? strokeNote;

  static GestureCorner fromMap(Object? raw) {
    final map = _asMap(raw);
    final modes = map['modes'];
    return GestureCorner(
      cornerOn: _bool(map['cornerOn']),
      stored: _string(map['stored']),
      effective: _string(map['effective']),
      occupierLabel: map['occupierLabel'] is String
          ? map['occupierLabel'] as String
          : null,
      modes: modes is List
          ? modes.map(GestureCornerMode.fromMap).toList()
          : const <GestureCornerMode>[],
      temporaryNote: map['temporaryNote'] is String
          ? map['temporaryNote'] as String
          : null,
      strokeNote: map['strokeNote'] is String
          ? map['strokeNote'] as String
          : null,
    );
  }
}

class GestureTryKey {
  const GestureTryKey({
    required this.label,
    required this.plan,
    required this.side,
    this.strokeLongPress,
  });

  final String label;
  final GesturePlan plan;
  final String side;
  final String? strokeLongPress;

  static GestureTryKey fromMap(Object? raw) {
    final map = _asMap(raw);
    return GestureTryKey(
      label: _string(map['label']),
      plan: GesturePlan.fromMap(map['plan']),
      side: _string(map['side'], '无'),
      strokeLongPress: map['strokeLongPress'] is String
          ? map['strokeLongPress'] as String
          : null,
    );
  }
}

class GestureKeyboard {
  const GestureKeyboard({
    required this.name,
    required this.title,
    required this.sampleLabel,
    required this.sampleUpper,
    required this.sampleLower,
    required this.slides,
    required this.corner,
    required this.tryKey,
  });

  final String name;
  final String title;
  final String sampleLabel;
  final String? sampleUpper;
  final String? sampleLower;
  final List<GestureSlide> slides;
  final GestureCorner corner;
  final GestureTryKey tryKey;

  static GestureKeyboard fromMap(Object? raw) {
    final map = _asMap(raw);
    final sample = _asMap(map['sample']);
    final slides = map['slides'];
    return GestureKeyboard(
      name: _string(map['name']),
      title: _string(map['title']),
      sampleLabel: _string(sample['label']),
      sampleUpper: sample['upper'] is String ? sample['upper'] as String : null,
      sampleLower: sample['lower'] is String ? sample['lower'] as String : null,
      slides: slides is List
          ? slides.map(GestureSlide.fromMap).toList()
          : const <GestureSlide>[],
      corner: GestureCorner.fromMap(map['corner']),
      tryKey: GestureTryKey.fromMap(map['tryKey']),
    );
  }
}

class SharedGesture {
  const SharedGesture({
    required this.reverseSymbolSwipe,
    required this.symbolLongPressSeconds,
    required this.symbolLongPressLabel,
    required this.symbolSwipeDp,
    required this.fourteenLetterSwipeDp,
    this.chineseKeyLabelsUpper = false,
    this.englishKeyLabelsUpper = false,
    this.longPressNote,
  });

  final bool reverseSymbolSwipe;
  final double symbolLongPressSeconds;
  final String symbolLongPressLabel;
  final double symbolSwipeDp;
  final double fourteenLetterSwipeDp;
  final bool chineseKeyLabelsUpper;
  final bool englishKeyLabelsUpper;
  final String? longPressNote;

  static SharedGesture fromMap(Object? raw) {
    final map = _asMap(raw);
    return SharedGesture(
      reverseSymbolSwipe: _bool(map['reverseSymbolSwipe']),
      symbolLongPressSeconds: _double(map['symbolLongPressSeconds'], 0.4),
      symbolLongPressLabel: _string(map['symbolLongPressLabel']),
      symbolSwipeDp: _double(map['symbolSwipeDp'], 40),
      fourteenLetterSwipeDp: _double(map['fourteenLetterSwipeDp'], 32),
      chineseKeyLabelsUpper: _bool(map['chineseKeyLabelsUpper']),
      englishKeyLabelsUpper: _bool(map['englishKeyLabelsUpper']),
      longPressNote: map['longPressNote'] is String
          ? map['longPressNote'] as String
          : null,
    );
  }
}

class EnglishLongPressGroup {
  const EnglishLongPressGroup({
    required this.name,
    required this.title,
    required this.sample,
    required this.checked,
  });

  final String name;
  final String title;
  final String sample;
  final bool checked;

  static EnglishLongPressGroup fromMap(Object? raw) {
    final map = _asMap(raw);
    return EnglishLongPressGroup(
      name: _string(map['name']),
      title: _string(map['title']),
      sample: _string(map['sample']),
      checked: _bool(map['checked']),
    );
  }
}

class EnglishLongPressData {
  const EnglishLongPressData({
    required this.groups,
    required this.previewA,
    required this.previewQ,
    this.hint,
  });

  final String? hint;
  final List<EnglishLongPressGroup> groups;
  final String previewA;
  final String previewQ;

  static EnglishLongPressData fromMap(Object? raw) {
    final map = _asMap(raw);
    final groups = map['groups'];
    return EnglishLongPressData(
      hint: map['hint'] is String ? map['hint'] as String : null,
      groups: groups is List
          ? groups.map(EnglishLongPressGroup.fromMap).toList()
          : const <EnglishLongPressGroup>[],
      previewA: _string(map['previewA']),
      previewQ: _string(map['previewQ']),
    );
  }
}

class DeleteGesture {
  const DeleteGesture({
    required this.swipeDistanceDelete,
    required this.deleteRepeatSpeedIndex,
    required this.deleteRepeatSpeedLabels,
    required this.reverseDeleteSwipe,
    required this.clearSwipePercent,
    required this.clearAllWhileComposing,
    required this.clearBeforeCursorOnly,
    required this.deleteSkipsAssociation,
    required this.deleteRecovery,
    required this.predictionOn,
  });

  final bool swipeDistanceDelete;
  final int deleteRepeatSpeedIndex;
  final List<String> deleteRepeatSpeedLabels;
  final bool reverseDeleteSwipe;
  final int clearSwipePercent;
  final bool clearAllWhileComposing;
  final bool clearBeforeCursorOnly;
  final bool deleteSkipsAssociation;
  final bool deleteRecovery;
  final bool predictionOn;

  static DeleteGesture fromMap(Object? raw) {
    final map = _asMap(raw);
    final labels = map['deleteRepeatSpeedLabels'];
    return DeleteGesture(
      swipeDistanceDelete: _bool(map['swipeDistanceDelete']),
      deleteRepeatSpeedIndex: _int(map['deleteRepeatSpeedIndex'], 2),
      deleteRepeatSpeedLabels: labels is List
          ? labels.map((item) => item.toString()).toList()
          : const <String>[],
      reverseDeleteSwipe: _bool(map['reverseDeleteSwipe']),
      clearSwipePercent: _int(map['clearSwipePercent'], 100),
      clearAllWhileComposing: _bool(map['clearAllWhileComposing']),
      clearBeforeCursorOnly: _bool(map['clearBeforeCursorOnly']),
      deleteSkipsAssociation: _bool(map['deleteSkipsAssociation']),
      deleteRecovery: _bool(map['deleteRecovery']),
      predictionOn: _bool(map['predictionOn'], true),
    );
  }
}

class CursorSpaceHoldOption {
  const CursorSpaceHoldOption({
    required this.name,
    required this.label,
    required this.hint,
  });

  final String name;
  final String label;
  final String hint;

  static CursorSpaceHoldOption fromMap(Object? raw) {
    final map = _asMap(raw);
    return CursorSpaceHoldOption(
      name: _string(map['name']),
      label: _string(map['label']),
      hint: _string(map['hint']),
    );
  }
}

class CursorGesture {
  const CursorGesture({
    required this.spaceHold,
    required this.spaceHoldOptions,
    required this.sttEnabled,
    required this.voiceSwipeCancel,
    required this.keyboardSwipeOn,
    required this.bottomLiftCursor,
    required this.showStepHaptics,
    required this.cursorStepHaptic,
    required this.showStepSound,
    required this.cursorStepSound,
    required this.showCursorDistance,
    required this.cursorHoldSeconds,
    required this.spaceHoldActionText,
    required this.cursorSwipeLines,
    required this.cursorStepDp,
    required this.cursorStepMm,
    required this.languageKeyImePicker,
    required this.languageMenuHoldSeconds,
    required this.symbolKeyHoldSeconds,
    this.voiceSwipeCancelLock,
    this.keyboardSwipeLock,
  });

  final String spaceHold;
  final List<CursorSpaceHoldOption> spaceHoldOptions;
  final bool sttEnabled;
  final bool voiceSwipeCancel;
  final String? voiceSwipeCancelLock;
  final bool keyboardSwipeOn;
  final String? keyboardSwipeLock;
  final bool bottomLiftCursor;
  final bool showStepHaptics;
  final bool cursorStepHaptic;
  final bool showStepSound;
  final bool cursorStepSound;
  final bool showCursorDistance;
  final double cursorHoldSeconds;
  final String spaceHoldActionText;
  final double cursorSwipeLines;
  final double cursorStepDp;
  final double cursorStepMm;
  final bool languageKeyImePicker;
  final double languageMenuHoldSeconds;
  final double symbolKeyHoldSeconds;

  static CursorGesture fromMap(Object? raw) {
    final map = _asMap(raw);
    final options = map['spaceHoldOptions'];
    return CursorGesture(
      spaceHold: _string(map['spaceHold'], 'CURSOR'),
      spaceHoldOptions: options is List
          ? options.map(CursorSpaceHoldOption.fromMap).toList()
          : const <CursorSpaceHoldOption>[],
      sttEnabled: _bool(map['sttEnabled'], true),
      voiceSwipeCancel: _bool(map['voiceSwipeCancel']),
      voiceSwipeCancelLock: map['voiceSwipeCancelLock'] is String
          ? map['voiceSwipeCancelLock'] as String
          : null,
      keyboardSwipeOn: _bool(map['keyboardSwipeOn']),
      keyboardSwipeLock: map['keyboardSwipeLock'] is String
          ? map['keyboardSwipeLock'] as String
          : null,
      bottomLiftCursor: _bool(map['bottomLiftCursor']),
      showStepHaptics: _bool(map['showStepHaptics'], true),
      cursorStepHaptic: _bool(map['cursorStepHaptic'], true),
      showStepSound: _bool(map['showStepSound']),
      cursorStepSound: _bool(map['cursorStepSound'], true),
      showCursorDistance: _bool(map['showCursorDistance']),
      cursorHoldSeconds: _double(map['cursorHoldSeconds'], 0.3),
      spaceHoldActionText: _string(map['spaceHoldActionText']),
      cursorSwipeLines: _double(map['cursorSwipeLines'], 1),
      cursorStepDp: _double(map['cursorStepDp'], 12),
      cursorStepMm: _double(map['cursorStepMm'], 2),
      languageKeyImePicker: _bool(map['languageKeyImePicker']),
      languageMenuHoldSeconds: _double(map['languageMenuHoldSeconds'], 0.35),
      symbolKeyHoldSeconds: _double(map['symbolKeyHoldSeconds'], 0.5),
    );
  }
}

class EdgeGesture {
  const EdgeGesture({
    required this.edgeGestureExclusion,
    required this.supported,
    required this.subtitle,
  });

  final bool edgeGestureExclusion;
  final bool supported;
  final String subtitle;

  static EdgeGesture fromMap(Object? raw) {
    final map = _asMap(raw);
    return EdgeGesture(
      edgeGestureExclusion: _bool(map['edgeGestureExclusion']),
      supported: _bool(map['supported'], true),
      subtitle: _string(map['subtitle']),
    );
  }
}

class GestureSettingsData {
  const GestureSettingsData({
    required this.keyboards,
    required this.shared,
    required this.englishLongPress,
    required this.delete,
    required this.cursor,
    required this.edge,
    this.note,
  });

  final String? note;
  final List<GestureKeyboard> keyboards;
  final SharedGesture shared;
  final EnglishLongPressData englishLongPress;
  final DeleteGesture delete;
  final CursorGesture cursor;
  final EdgeGesture edge;

  static GestureSettingsData fromMap(Object? raw) {
    final map = _asMap(raw);
    final keyboards = map['keyboards'];
    return GestureSettingsData(
      note: map['note'] is String ? map['note'] as String : null,
      keyboards: keyboards is List
          ? keyboards.map(GestureKeyboard.fromMap).toList()
          : const <GestureKeyboard>[],
      shared: SharedGesture.fromMap(map['shared']),
      englishLongPress: EnglishLongPressData.fromMap(map['englishLongPress']),
      delete: DeleteGesture.fromMap(map['delete']),
      cursor: CursorGesture.fromMap(map['cursor']),
      edge: EdgeGesture.fromMap(map['edge']),
    );
  }
}
