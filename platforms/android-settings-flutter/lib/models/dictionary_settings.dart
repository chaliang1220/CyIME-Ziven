import 'dart:math' as math;

Map<Object?, Object?> _asMap(Object? raw) =>
    raw is Map ? Map<Object?, Object?>.from(raw) : const {};

String _string(Object? raw, [String fallback = '']) =>
    raw is String ? raw : fallback;

bool _bool(Object? raw, [bool fallback = false]) =>
    raw is bool ? raw : fallback;

int _int(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : fallback;

int? _nullableInt(Object? raw) => raw is num ? raw.toInt() : null;

String? _nullableString(Object? raw) => raw is String ? raw : null;

List<Object?> _list(Object? raw) => raw is List ? raw : const [];

class DictionaryPhraseEntry {
  const DictionaryPhraseEntry({
    required this.word,
    required this.shownWord,
    required this.typedWord,
    required this.code,
    this.weight,
  });

  final String word;
  final String shownWord;
  final String typedWord;
  final String code;
  final int? weight;

  static DictionaryPhraseEntry fromMap(Object? raw) {
    final map = _asMap(raw);
    final word = _string(map['word']);
    return DictionaryPhraseEntry(
      word: word,
      shownWord: _string(map['shown'], word.replaceAll('\u2028', '↵')),
      typedWord: _string(map['typed'], word.replaceAll('\u2028', '\n')),
      code: _string(map['code']),
      weight: _nullableInt(map['weight']),
    );
  }
}

class DictionaryPin {
  const DictionaryPin({
    required this.code,
    required this.word,
    required this.place,
    required this.schema,
  });

  final String code;
  final String word;
  final int place;
  final String schema;

  static DictionaryPin fromMap(Object? raw) {
    final map = _asMap(raw);
    return DictionaryPin(
      code: _string(map['code']),
      word: _string(map['word']),
      place: _int(map['place']),
      schema: _string(map['schema']),
    );
  }

  Map<String, Object?> toMap() => {
    'code': code,
    'word': word,
    'place': place,
    'schema': schema,
  };
}

class DictionaryPinRow {
  const DictionaryPinRow({
    required this.word,
    required this.shownWord,
    required this.codes,
    required this.place,
    required this.group,
    required this.detail,
    required this.pins,
  });

  final String word;
  final String shownWord;
  final List<String> codes;
  final int place;
  final String group;
  final String detail;
  final List<DictionaryPin> pins;

  static DictionaryPinRow fromMap(Object? raw) {
    final map = _asMap(raw);
    final word = _string(map['word']);
    return DictionaryPinRow(
      word: word,
      shownWord: _string(map['shown'], word.replaceAll('\u2028', '↵')),
      codes: _list(map['codes']).map((e) => _string(e)).toList(),
      place: _int(map['place']),
      group: _string(map['group']),
      detail: _string(map['detail']),
      pins: _list(map['pins']).map(DictionaryPin.fromMap).toList(),
    );
  }
}

class DictionaryPhrasesData {
  const DictionaryPhrasesData({
    required this.entries,
    required this.pinRows,
    required this.pinGroups,
    required this.currentPinGroup,
    this.importMessage,
  });

  final List<DictionaryPhraseEntry> entries;
  final List<DictionaryPinRow> pinRows;
  final List<String> pinGroups;
  final String currentPinGroup;
  final String? importMessage;

  static DictionaryPhrasesData fromMap(Object? raw) {
    final map = _asMap(raw);
    return DictionaryPhrasesData(
      entries: _list(map['entries'])
          .map(DictionaryPhraseEntry.fromMap)
          .toList(),
      pinRows: _list(map['pinRows']).map(DictionaryPinRow.fromMap).toList(),
      pinGroups: _list(map['pinGroups']).map((e) => _string(e)).toList(),
      currentPinGroup: _string(map['currentPinGroup']),
      importMessage: _nullableString(map['importMessage']),
    );
  }
}

class DictionaryCostPoint {
  const DictionaryCostPoint(this.count, this.percent);

  final int count;
  final double percent;
}

enum DictionaryCostLevel { normal, noticeable, heavy }

class DictionaryCostCurve {
  const DictionaryCostCurve({
    required this.points,
    required this.measuredOnDevice,
  });

  final List<DictionaryCostPoint> points;
  final bool measuredOnDevice;

  static const DictionaryCostCurve desktop = DictionaryCostCurve(
    points: [
      DictionaryCostPoint(0, 0),
      DictionaryCostPoint(50000, 14),
      DictionaryCostPoint(100000, 21),
      DictionaryCostPoint(250000, 35),
    ],
    measuredOnDevice: false,
  );

  static DictionaryCostCurve fromMap(Object? raw) {
    final map = _asMap(raw);
    final points = <DictionaryCostPoint>[];
    for (final item in _list(map['points'])) {
      final pair = _list(item);
      if (pair.length >= 2) {
        points.add(
          DictionaryCostPoint(
            _int(pair[0]),
            pair[1] is num ? (pair[1] as num).toDouble() : 0,
          ),
        );
      }
    }
    if (points.length < 2) return desktop;
    return DictionaryCostCurve(
      points: points,
      measuredOnDevice: _bool(map['measuredOnDevice']),
    );
  }

  double slowdown(int entries) {
    if (entries <= 0 || points.length < 2) return 0;
    final last = points.last;
    if (entries >= last.count) {
      return last.percent * entries / last.count;
    }
    for (var i = 1; i < points.length; i++) {
      if (points[i].count >= entries) {
        final previous = points[i - 1];
        final current = points[i];
        final span = current.count - previous.count;
        if (span <= 0) return current.percent;
        return previous.percent +
            (current.percent - previous.percent) *
                (entries - previous.count) /
                span;
      }
    }
    return last.percent;
  }

  double share(int others, int entries) {
    return slowdown(others + entries) - slowdown(math.max(0, others));
  }

  static String format(double percent) {
    if (percent < 0.05) return '<0.1%';
    if (percent < 10) {
      return '${percent.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%';
    }
    return '${percent.round()}%';
  }

  static DictionaryCostLevel level(double percent) {
    if (percent > 14) return DictionaryCostLevel.heavy;
    if (percent >= 5) return DictionaryCostLevel.noticeable;
    return DictionaryCostLevel.normal;
  }
}

class InstalledCellDictionary {
  const InstalledCellDictionary({
    required this.id,
    required this.name,
    required this.category,
    required this.count,
    required this.skipped,
    required this.sourceUrl,
    required this.sha256,
    required this.english,
    required this.stroke,
    required this.annotated,
    required this.known,
    required this.readingsChecked,
    required this.weightsKept,
    required this.weightFormat,
  });

  final String id;
  final String name;
  final String category;
  final int count;
  final int skipped;
  final String sourceUrl;
  final String sha256;
  final int english;
  final int stroke;
  final int annotated;
  final int known;
  final bool readingsChecked;
  final bool weightsKept;
  final int weightFormat;

  int get totalWords => count + english + stroke;

  static InstalledCellDictionary fromMap(Object? raw) {
    final map = _asMap(raw);
    return InstalledCellDictionary(
      id: _string(map['id']),
      name: _string(map['name']),
      category: _string(map['category']),
      count: _int(map['count']),
      skipped: _int(map['skipped']),
      sourceUrl: _string(map['sourceUrl']),
      sha256: _string(map['sha256']),
      english: _int(map['english']),
      stroke: _int(map['stroke']),
      annotated: _int(map['annotated']),
      known: _int(map['known']),
      readingsChecked: _bool(map['readingsChecked']),
      weightsKept: _bool(map['weightsKept']),
      weightFormat: _int(map['weightFormat']),
    );
  }
}

class BuiltinCellDictionary {
  const BuiltinCellDictionary({
    required this.id,
    required this.name,
    required this.category,
    required this.sourceUrl,
    required this.defaultOn,
  });

  final String id;
  final String name;
  final String category;
  final String sourceUrl;
  final bool defaultOn;

  static BuiltinCellDictionary fromMap(Object? raw) {
    final map = _asMap(raw);
    return BuiltinCellDictionary(
      id: _string(map['id']),
      name: _string(map['name']),
      category: _string(map['category']),
      sourceUrl: _string(map['sourceUrl']),
      defaultOn: _bool(map['defaultOn']),
    );
  }
}

class CellDictionaryOffer {
  const CellDictionaryOffer({
    required this.id,
    required this.sourceId,
    required this.name,
    required this.category,
    required this.entryCount,
    required this.downloadBytes,
    required this.sourceUrl,
    required this.aliases,
  });

  final String id;
  final int sourceId;
  final String name;
  final String category;
  final int entryCount;
  final int downloadBytes;
  final String sourceUrl;
  final String aliases;

  static CellDictionaryOffer fromMap(Object? raw) {
    final map = _asMap(raw);
    return CellDictionaryOffer(
      id: _string(map['id']),
      sourceId: _int(map['sourceId']),
      name: _string(map['name']),
      category: _string(map['category']),
      entryCount: _int(map['entryCount']),
      downloadBytes: _int(map['downloadBytes']),
      sourceUrl: _string(map['sourceUrl']),
      aliases: _string(map['aliases']),
    );
  }
}

class DictionaryExportFormatOption {
  const DictionaryExportFormatOption({
    required this.name,
    required this.label,
    required this.note,
    required this.extension,
  });

  final String name;
  final String label;
  final String note;
  final String extension;

  static DictionaryExportFormatOption fromMap(Object? raw) {
    final map = _asMap(raw);
    return DictionaryExportFormatOption(
      name: _string(map['name']),
      label: _string(map['label']),
      note: _string(map['note']),
      extension: _string(map['extension']),
    );
  }
}

class CellDictionaryStateData {
  const CellDictionaryStateData({
    required this.installed,
    required this.selected,
    required this.applied,
    required this.selectedEnglish,
    required this.appliedEnglish,
    required this.pending,
  });

  final List<InstalledCellDictionary> installed;
  final Set<String> selected;
  final Set<String> applied;
  final bool selectedEnglish;
  final bool appliedEnglish;
  final bool pending;

  static CellDictionaryStateData fromMap(Object? raw) {
    final map = _asMap(raw);
    return CellDictionaryStateData(
      installed: _list(map['installed'])
          .map(InstalledCellDictionary.fromMap)
          .toList(),
      selected: _list(map['selected']).map((e) => _string(e)).toSet(),
      applied: _list(map['applied']).map((e) => _string(e)).toSet(),
      selectedEnglish: _bool(map['selectedEnglish']),
      appliedEnglish: _bool(map['appliedEnglish']),
      pending: _bool(map['pending']),
    );
  }

  CellDictionaryStateData copyWith({
    Set<String>? selected,
    bool? selectedEnglish,
    bool? pending,
  }) {
    return CellDictionaryStateData(
      installed: installed,
      selected: selected ?? this.selected,
      applied: applied,
      selectedEnglish: selectedEnglish ?? this.selectedEnglish,
      appliedEnglish: appliedEnglish,
      pending: pending ?? this.pending,
    );
  }
}

class CellDictionaryData {
  const CellDictionaryData({
    required this.dictionaries,
    required this.autoUpdate,
    required this.builtins,
    required this.offers,
    required this.exportFormats,
    required this.sourceUrl,
    required this.costCurve,
    this.message,
    this.error = false,
  });

  final CellDictionaryStateData dictionaries;
  final bool autoUpdate;
  final List<BuiltinCellDictionary> builtins;
  final List<CellDictionaryOffer> offers;
  final List<DictionaryExportFormatOption> exportFormats;
  final String sourceUrl;
  final DictionaryCostCurve costCurve;
  final String? message;
  final bool error;

  static CellDictionaryData fromMap(Object? raw) {
    final map = _asMap(raw);
    final catalog = _asMap(map['catalog']);
    return CellDictionaryData(
      dictionaries: CellDictionaryStateData.fromMap(map['dictionaries']),
      autoUpdate: _bool(map['autoUpdate']),
      builtins: _list(catalog['builtins'])
          .map(BuiltinCellDictionary.fromMap)
          .toList(),
      offers: _list(catalog['offers'])
          .map(CellDictionaryOffer.fromMap)
          .toList(),
      exportFormats: _list(catalog['exportFormats'])
          .map(DictionaryExportFormatOption.fromMap)
          .toList(),
      sourceUrl: _string(catalog['sourceUrl']),
      costCurve: DictionaryCostCurve.fromMap(map['costCurve']),
      message: _nullableString(map['message']),
      error: _bool(map['error']),
    );
  }
}

class DeletedCandidate {
  const DeletedCandidate({required this.word, required this.t9});

  final String word;
  final bool t9;

  static DeletedCandidate fromMap(Object? raw) {
    final map = _asMap(raw);
    return DeletedCandidate(word: _string(map['word']), t9: _bool(map['t9']));
  }
}

class LookupSource {
  const LookupSource({required this.name, required this.detail});

  final String name;
  final String detail;

  static LookupSource fromMap(Object? raw) {
    final map = _asMap(raw);
    return LookupSource(
      name: _string(map['name']),
      detail: _string(map['detail']),
    );
  }
}

class LookupKeyboard {
  const LookupKeyboard({
    required this.label,
    required this.schemaId,
    required this.code,
  });

  final String label;
  final String schemaId;
  final String code;

  static LookupKeyboard fromMap(Object? raw) {
    final map = _asMap(raw);
    return LookupKeyboard(
      label: _string(map['label']),
      schemaId: _string(map['schemaId']),
      code: _string(map['code']),
    );
  }

  Map<String, Object?> toMap() => {
    'label': label,
    'schemaId': schemaId,
    'code': code,
  };
}

class LookupCandidate {
  const LookupCandidate({
    required this.text,
    required this.rank,
    required this.weight,
    required this.single,
    required this.builtIn,
    required this.imported,
    required this.phrase,
    required this.learned,
    required this.pinned,
    required this.deleted,
  });

  final String text;
  final int? rank;
  final int? weight;
  final bool single;
  final bool builtIn;
  final bool imported;
  final bool phrase;
  final bool learned;
  final bool pinned;
  final bool deleted;

  static LookupCandidate fromMap(Object? raw) {
    final map = _asMap(raw);
    return LookupCandidate(
      text: _string(map['text']),
      rank: _nullableInt(map['rank']),
      weight: _nullableInt(map['weight']),
      single: _bool(map['single']),
      builtIn: _bool(map['builtIn']),
      imported: _bool(map['imported']),
      phrase: _bool(map['phrase']),
      learned: _bool(map['learned']),
      pinned: _bool(map['pinned']),
      deleted: _bool(map['deleted']),
    );
  }
}

class WordLookupData {
  const WordLookupData({
    required this.word,
    required this.reading,
    required this.readingGuessed,
    required this.sources,
    required this.builtInWeight,
    required this.inPhrases,
    required this.learned,
    required this.deleted,
    required this.unlisted,
    required this.ranks,
    required this.keyboards,
    required this.candidates,
  });

  final String word;
  final String reading;
  final bool readingGuessed;
  final List<LookupSource> sources;
  final int? builtInWeight;
  final bool inPhrases;
  final bool learned;
  final bool deleted;
  final bool unlisted;
  final String ranks;
  final List<LookupKeyboard> keyboards;
  final List<List<LookupCandidate>> candidates;

  static WordLookupData fromMap(Object? raw) {
    final map = _asMap(raw);
    return WordLookupData(
      word: _string(map['word']),
      reading: _string(map['reading']),
      readingGuessed: _bool(map['readingGuessed']),
      sources: _list(map['sources']).map(LookupSource.fromMap).toList(),
      builtInWeight: _nullableInt(map['builtInWeight']),
      inPhrases: _bool(map['inPhrases']),
      learned: _bool(map['learned']),
      deleted: _bool(map['deleted']),
      unlisted: _bool(map['unlisted']),
      ranks: _string(map['ranks']),
      keyboards: _list(map['keyboards']).map(LookupKeyboard.fromMap).toList(),
      candidates: _list(map['candidates']).map((list) {
        return _list(list).map(LookupCandidate.fromMap).toList();
      }).toList(),
    );
  }
}

class JapaneseRelatedWord {
  const JapaneseRelatedWord({required this.surface, required this.reading});

  final String surface;
  final String reading;

  static JapaneseRelatedWord fromMap(Object? raw) {
    final map = _asMap(raw);
    return JapaneseRelatedWord(
      surface: _string(map['surface']),
      reading: _string(map['reading']),
    );
  }
}

class JapaneseKanjiEntry {
  const JapaneseKanjiEntry({
    required this.kanji,
    required this.onReadings,
    required this.kunReadings,
    required this.strokes,
    required this.jlpt,
    required this.meaning,
  });

  final String kanji;
  final String onReadings;
  final String kunReadings;
  final int strokes;
  final String jlpt;
  final String meaning;

  static JapaneseKanjiEntry fromMap(Object? raw) {
    final map = _asMap(raw);
    return JapaneseKanjiEntry(
      kanji: _string(map['kanji']),
      onReadings: _string(map['onReadings']),
      kunReadings: _string(map['kunReadings']),
      strokes: _int(map['strokes']),
      jlpt: _string(map['jlpt']),
      meaning: _string(map['meaning']),
    );
  }
}

class JapaneseLookupData {
  const JapaneseLookupData({
    required this.query,
    required this.exactReading,
    required this.hasContent,
    required this.readingMatches,
    required this.prefixMatches,
    required this.suffixMatches,
    required this.kanjiEntries,
  });

  final String query;
  final String? exactReading;
  final bool hasContent;
  final List<JapaneseRelatedWord> readingMatches;
  final List<JapaneseRelatedWord> prefixMatches;
  final List<JapaneseRelatedWord> suffixMatches;
  final List<JapaneseKanjiEntry> kanjiEntries;

  static JapaneseLookupData fromMap(Object? raw) {
    final map = _asMap(raw);
    return JapaneseLookupData(
      query: _string(map['query']),
      exactReading: _nullableString(map['exactReading']),
      hasContent: _bool(map['hasContent']),
      readingMatches: _list(map['readingMatches'])
          .map(JapaneseRelatedWord.fromMap)
          .toList(),
      prefixMatches: _list(map['prefixMatches'])
          .map(JapaneseRelatedWord.fromMap)
          .toList(),
      suffixMatches: _list(map['suffixMatches'])
          .map(JapaneseRelatedWord.fromMap)
          .toList(),
      kanjiEntries: _list(map['kanjiEntries'])
          .map(JapaneseKanjiEntry.fromMap)
          .toList(),
    );
  }
}

class LookupResponse {
  const LookupResponse({
    required this.word,
    required this.japanese,
    required this.error,
  });

  final WordLookupData? word;
  final JapaneseLookupData? japanese;
  final bool error;

  static LookupResponse fromMap(Object? raw) {
    final map = _asMap(raw);
    return LookupResponse(
      word: map['word'] == null ? null : WordLookupData.fromMap(map['word']),
      japanese: map['japanese'] == null
          ? null
          : JapaneseLookupData.fromMap(map['japanese']),
      error: _bool(map['error']),
    );
  }
}
