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

class CandidateGlossState {
  const CandidateGlossState({
    required this.installed,
    required this.downloading,
    required this.progress,
    required this.error,
    required this.size,
  });

  final bool installed;
  final bool downloading;
  final double progress;
  final String? error;
  final String size;

  static CandidateGlossState fromMap(Object? raw) {
    final map = _asMap(raw);
    return CandidateGlossState(
      installed: _bool(map['installed']),
      downloading: _bool(map['downloading']),
      progress: _double(map['progress']),
      error: map['error'] is String ? map['error'] as String : null,
      size: _string(map['size']),
    );
  }
}

class CandidateSettingsData {
  const CandidateSettingsData({
    required this.inputTextLocation,
    required this.showPreeditPreview,
    required this.preeditStyle,
    required this.preeditAlign,
    required this.preeditLineCorrected,
    required this.preeditBubbleOpacity,
    required this.preeditTones,
    required this.doublePinyinExpand,
    required this.showCorrectionMarks,
    required this.candidateTextSize,
    required this.emphasizeSelected,
    required this.wideCandidateSpacing,
    required this.pageSize,
    required this.swipeExpand,
    required this.rightKey,
    required this.pullThresholdDp,
    required this.sentenceDragEdit,
    required this.showCandidateCancel,
    required this.associationCancelCross,
    required this.commentMode,
    required this.handwritingWubiHints,
    required this.commentContent,
    required this.shapeCodeTitle,
    required this.gloss,
  });

  final String inputTextLocation;
  final bool showPreeditPreview;
  final String preeditStyle;
  final String preeditAlign;
  final bool preeditLineCorrected;
  final double preeditBubbleOpacity;
  final bool preeditTones;
  final bool doublePinyinExpand;
  final bool showCorrectionMarks;
  final int candidateTextSize;
  final bool emphasizeSelected;
  final bool wideCandidateSpacing;
  final int pageSize;
  final bool swipeExpand;
  final String rightKey;
  final double pullThresholdDp;
  final bool sentenceDragEdit;
  final bool showCandidateCancel;
  final bool associationCancelCross;
  final String commentMode;
  final bool handwritingWubiHints;
  final String commentContent;
  final String? shapeCodeTitle;
  final CandidateGlossState gloss;

  CandidateSettingsData copyWith({
    String? inputTextLocation,
    bool? showPreeditPreview,
    String? preeditStyle,
    String? preeditAlign,
    bool? preeditLineCorrected,
    double? preeditBubbleOpacity,
    bool? preeditTones,
    bool? doublePinyinExpand,
    bool? showCorrectionMarks,
    int? candidateTextSize,
    bool? emphasizeSelected,
    bool? wideCandidateSpacing,
    int? pageSize,
    bool? swipeExpand,
    String? rightKey,
    double? pullThresholdDp,
    bool? sentenceDragEdit,
    bool? showCandidateCancel,
    bool? associationCancelCross,
    String? commentMode,
    bool? handwritingWubiHints,
    String? commentContent,
    String? shapeCodeTitle,
    CandidateGlossState? gloss,
  }) {
    return CandidateSettingsData(
      inputTextLocation: inputTextLocation ?? this.inputTextLocation,
      showPreeditPreview: showPreeditPreview ?? this.showPreeditPreview,
      preeditStyle: preeditStyle ?? this.preeditStyle,
      preeditAlign: preeditAlign ?? this.preeditAlign,
      preeditLineCorrected:
          preeditLineCorrected ?? this.preeditLineCorrected,
      preeditBubbleOpacity:
          preeditBubbleOpacity ?? this.preeditBubbleOpacity,
      preeditTones: preeditTones ?? this.preeditTones,
      doublePinyinExpand: doublePinyinExpand ?? this.doublePinyinExpand,
      showCorrectionMarks: showCorrectionMarks ?? this.showCorrectionMarks,
      candidateTextSize: candidateTextSize ?? this.candidateTextSize,
      emphasizeSelected: emphasizeSelected ?? this.emphasizeSelected,
      wideCandidateSpacing: wideCandidateSpacing ?? this.wideCandidateSpacing,
      pageSize: pageSize ?? this.pageSize,
      swipeExpand: swipeExpand ?? this.swipeExpand,
      rightKey: rightKey ?? this.rightKey,
      pullThresholdDp: pullThresholdDp ?? this.pullThresholdDp,
      sentenceDragEdit: sentenceDragEdit ?? this.sentenceDragEdit,
      showCandidateCancel: showCandidateCancel ?? this.showCandidateCancel,
      associationCancelCross:
          associationCancelCross ?? this.associationCancelCross,
      commentMode: commentMode ?? this.commentMode,
      handwritingWubiHints: handwritingWubiHints ?? this.handwritingWubiHints,
      commentContent: commentContent ?? this.commentContent,
      shapeCodeTitle: shapeCodeTitle ?? this.shapeCodeTitle,
      gloss: gloss ?? this.gloss,
    );
  }

  static CandidateSettingsData fromMap(Object? raw) {
    final map = _asMap(raw);
    return CandidateSettingsData(
      inputTextLocation: _string(map['inputTextLocation'], 'candidate_bar'),
      showPreeditPreview: _bool(map['showPreeditPreview'], true),
      preeditStyle: _string(map['preeditStyle'], 'bubble'),
      preeditAlign: _string(map['preeditAlign'], 'left'),
      preeditLineCorrected: _bool(map['preeditLineCorrected'], true),
      preeditBubbleOpacity: _double(map['preeditBubbleOpacity'], 0.8),
      preeditTones: _bool(map['preeditTones']),
      doublePinyinExpand: _bool(map['doublePinyinExpand'], true),
      showCorrectionMarks: _bool(map['showCorrectionMarks']),
      candidateTextSize: _int(map['candidateTextSize'], 19),
      emphasizeSelected: _bool(map['emphasizeSelected'], true),
      wideCandidateSpacing: _bool(map['wideCandidateSpacing']),
      pageSize: _int(map['pageSize'], 20),
      swipeExpand: _bool(map['swipeExpand']),
      rightKey: _string(map['rightKey'], 'EXPAND'),
      pullThresholdDp: _double(map['pullThresholdDp'], 48),
      sentenceDragEdit: _bool(map['sentenceDragEdit'], true),
      showCandidateCancel: _bool(map['showCandidateCancel'], true),
      associationCancelCross: _bool(map['associationCancelCross']),
      commentMode: _string(map['commentMode'], 'AUTO'),
      handwritingWubiHints: _bool(map['handwritingWubiHints']),
      commentContent: _string(map['commentContent'], 'PINYIN'),
      shapeCodeTitle: map['shapeCodeTitle'] is String
          ? map['shapeCodeTitle'] as String
          : null,
      gloss: CandidateGlossState.fromMap(map['gloss']),
    );
  }
}
