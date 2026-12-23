class SmartPredictionData {
  const SmartPredictionData({
    required this.isEnabled,
    required this.isLoading,
    required this.isSaving,
    required this.learningStatus,
    required this.cacheSize,
    required this.observations,
    required this.phrasePairs,
    required this.profileSize,
    required this.spaceCommitAssociation,
    required this.singleAssociationMode,
    required this.incognito,
    required this.unlearnRejectedCommit,
    required this.lockWordOrder,
    required this.learnedMarkStyle,
    required this.directWordCompletion,
    required this.englishNextWord,
    this.smartCorrection = true,
    this.toastMessage,
  });

  final bool isEnabled;
  final bool isLoading;
  final bool isSaving;
  final String learningStatus;
  final String? toastMessage;
  final int cacheSize;
  final int observations;
  final int phrasePairs;
  final int profileSize;
  final bool spaceCommitAssociation;
  final bool singleAssociationMode;
  final bool incognito;
  final bool unlearnRejectedCommit;
  final bool lockWordOrder;
  final String learnedMarkStyle;
  final bool directWordCompletion;
  final bool englishNextWord;
  final bool smartCorrection;

  SmartPredictionData copyWith({
    bool? isEnabled,
    bool? isLoading,
    bool? isSaving,
    String? learningStatus,
    String? toastMessage,
    bool clearToast = false,
    int? cacheSize,
    int? observations,
    int? phrasePairs,
    int? profileSize,
    bool? spaceCommitAssociation,
    bool? singleAssociationMode,
    bool? incognito,
    bool? unlearnRejectedCommit,
    bool? lockWordOrder,
    String? learnedMarkStyle,
    bool? directWordCompletion,
    bool? englishNextWord,
    bool? smartCorrection,
  }) {
    return SmartPredictionData(
      isEnabled: isEnabled ?? this.isEnabled,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      learningStatus: learningStatus ?? this.learningStatus,
      toastMessage: clearToast ? null : (toastMessage ?? this.toastMessage),
      cacheSize: cacheSize ?? this.cacheSize,
      observations: observations ?? this.observations,
      phrasePairs: phrasePairs ?? this.phrasePairs,
      profileSize: profileSize ?? this.profileSize,
      spaceCommitAssociation:
          spaceCommitAssociation ?? this.spaceCommitAssociation,
      singleAssociationMode:
          singleAssociationMode ?? this.singleAssociationMode,
      incognito: incognito ?? this.incognito,
      unlearnRejectedCommit:
          unlearnRejectedCommit ?? this.unlearnRejectedCommit,
      lockWordOrder: lockWordOrder ?? this.lockWordOrder,
      learnedMarkStyle: learnedMarkStyle ?? this.learnedMarkStyle,
      directWordCompletion: directWordCompletion ?? this.directWordCompletion,
      englishNextWord: englishNextWord ?? this.englishNextWord,
      smartCorrection: smartCorrection ?? this.smartCorrection,
    );
  }

  static SmartPredictionData fromMap(Object? raw) {
    final map = raw is Map ? Map<Object?, Object?>.from(raw) : const {};
    bool boolValue(String key, [bool fallback = false]) {
      final value = map[key];
      return value is bool ? value : fallback;
    }

    int intValue(String key, [int fallback = 0]) {
      final value = map[key];
      return value is num ? value.toInt() : fallback;
    }

    String stringValue(String key, [String fallback = '']) {
      final value = map[key];
      return value is String ? value : fallback;
    }

    return SmartPredictionData(
      isEnabled: boolValue('isEnabled', true),
      isLoading: boolValue('isLoading'),
      isSaving: boolValue('isSaving'),
      learningStatus: stringValue('learningStatus'),
      toastMessage: map['toastMessage'] is String
          ? map['toastMessage'] as String
          : null,
      cacheSize: intValue('cacheSize'),
      observations: intValue('observations'),
      phrasePairs: intValue('phrasePairs'),
      profileSize: intValue('profileSize'),
      spaceCommitAssociation: boolValue('spaceCommitAssociation'),
      singleAssociationMode: boolValue('singleAssociationMode', true),
      incognito: boolValue('incognito'),
      unlearnRejectedCommit: boolValue('unlearnRejectedCommit'),
      lockWordOrder: boolValue('lockWordOrder'),
      learnedMarkStyle: stringValue('learnedMarkStyle', 'DOT'),
      directWordCompletion: boolValue('directWordCompletion', true),
      englishNextWord: boolValue('englishNextWord', true),
      smartCorrection: boolValue('smartCorrection', true),
    );
  }
}
