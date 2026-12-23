import 'models/dictionary_settings.dart';

abstract class DictionaryHost {
  Future<DictionaryPhrasesData> getDictionaryPhrases();
  Future<DictionaryPhrasesData> addPhrase({
    required String word,
    required String code,
    int? weight,
    int? place,
  });
  Future<DictionaryPhrasesData> updatePhrase({
    required int index,
    required String word,
    required String code,
    int? weight,
    int? place,
  });
  Future<DictionaryPhrasesData> deletePhrase(int index);
  Future<DictionaryPhrasesData> unpinPins(List<DictionaryPin> pins);
  Future<DictionaryPhrasesData> importPhrases();
  Future<DictionaryPhrasesData> exportPhrases();

  Future<CellDictionaryData> getCellDictionaries();
  Future<CellDictionaryData> cellDictionaryDownload(String id);
  Future<CellDictionaryData> cellDictionaryImport();
  Future<CellDictionaryData> cellDictionarySelect(String id, bool selected);
  Future<CellDictionaryData> cellDictionarySelectEnglish(bool enabled);
  Future<CellDictionaryData> cellDictionaryApply();
  Future<CellDictionaryData> cellDictionaryRemove(String id);
  Future<CellDictionaryData> cellDictionaryCheckUpdates();
  Future<CellDictionaryData> cellDictionarySetAutoUpdate(bool enabled);
  Future<CellDictionaryData> cellDictionaryExport({
    required String? source,
    required String name,
    required String format,
  });

  Future<List<DeletedCandidate>> getDeletedCandidates();
  Future<bool> restoreDeletedCandidate(String word);

  Future<LookupResponse> lookupWord(String word, {String? reading});
  Future<bool> lookupDelete(String word);
  Future<bool> lookupRestore(String word);
  Future<bool> lookupLearn(String word, List<LookupKeyboard> keyboards);
  Future<bool> lookupAddPhrase(String word, String reading);
  Future<bool> lookupSetPinned(
    LookupKeyboard keyboard,
    String text,
    bool pinned,
  );
  Future<void> openExternalUrl(String url);
}
