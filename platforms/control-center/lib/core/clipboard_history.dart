import 'dart:async';
import 'dart:convert';
import 'dart:io';

const clipboardHistoryEnabledKey = 'zime.multimodal.clipboardHistoryEnabled';
const clipboardHistoryMaxCountKey = 'zime.multimodal.clipboardHistoryMaxCount';
const clipboardHistoryKeepDaysKey = 'zime.multimodal.clipboardHistoryKeepDays';

const clipboardHistoryCountOptions = [100, 300, 1000, 5000, 0];
const clipboardHistoryDayOptions = [1, 7, 30, 90, 0];
const clipboardHistoryDefaultMaxCount = 1000;
const clipboardHistoryDefaultKeepDays = 0;

const _dayMs = 24 * 60 * 60 * 1000;

class ClipboardHistoryEntry {
  const ClipboardHistoryEntry({
    required this.id,
    required this.text,
    required this.pinned,
    required this.updatedAt,
  });

  final String id;
  final String text;
  final bool pinned;
  final int updatedAt;

  ClipboardHistoryEntry copyWith({bool? pinned, int? updatedAt}) {
    return ClipboardHistoryEntry(
      id: id,
      text: text,
      pinned: pinned ?? this.pinned,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'pinned': pinned,
    'updatedAt': updatedAt,
  };

  static ClipboardHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String || text.isEmpty) return null;
    final id = raw['id'];
    final updatedAt = raw['updatedAt'];
    final now = DateTime.now().millisecondsSinceEpoch;
    return ClipboardHistoryEntry(
      id: id is String && id.isNotEmpty ? id : 'loaded-${text.hashCode}-$now',
      text: text,
      pinned: raw['pinned'] == true,
      updatedAt: updatedAt is num ? updatedAt.toInt() : now,
    );
  }
}

/// Local text clipboard history. Pinned entries are never expired or dropped
/// by the count limit, matching the Android ZIME retention rules.
class ClipboardHistoryStore {
  ClipboardHistoryStore({
    required this.filePath,
    this.maxEntries = clipboardHistoryDefaultMaxCount,
    this.keepDays = clipboardHistoryDefaultKeepDays,
  });

  final String filePath;
  int maxEntries;
  int keepDays;

  final List<ClipboardHistoryEntry> _entries = [];
  int _seq = 0;

  List<ClipboardHistoryEntry> get entries =>
      List<ClipboardHistoryEntry>.unmodifiable(_entries);

  int get unpinnedCount => _entries.where((e) => !e.pinned).length;

  void load() {
    _entries.clear();
    final file = File(filePath);
    if (!file.existsSync()) return;
    try {
      final raw = file.readAsStringSync();
      if (raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      final list = decoded is Map ? decoded['entries'] : decoded;
      if (list is! List) return;
      final seen = <String>{};
      for (final item in list) {
        final entry = ClipboardHistoryEntry.fromJson(item);
        if (entry == null || !seen.add(entry.text)) continue;
        _entries.add(entry);
      }
      _sort();
    } catch (_) {
      _entries.clear();
    }
  }

  bool addText(String text, {int? nowMs}) {
    if (text.isEmpty) return false;
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final existingIndex = _entries.indexWhere((e) => e.text == text);
    var pinned = false;
    if (existingIndex >= 0) {
      pinned = _entries.removeAt(existingIndex).pinned;
    }
    final entry = ClipboardHistoryEntry(
      id: '${now}_${_seq++}',
      text: text,
      pinned: pinned,
      updatedAt: now,
    );
    _entries.insert(0, entry);
    _prune(now);
    _sort();
    save();
    return true;
  }

  bool togglePin(String id, {int? nowMs}) {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index < 0) return false;
    _entries[index] = _entries[index].copyWith(
      pinned: !_entries[index].pinned,
    );
    _sort();
    save();
    return true;
  }

  bool remove(String id) {
    final before = _entries.length;
    _entries.removeWhere((e) => e.id == id);
    if (_entries.length == before) return false;
    save();
    return true;
  }

  bool clearUnpinned() {
    final before = _entries.length;
    _entries.removeWhere((e) => !e.pinned);
    if (_entries.length == before) return false;
    save();
    return true;
  }

  bool applyLimits({int? nowMs}) {
    final before = _entries.length;
    _prune(nowMs ?? DateTime.now().millisecondsSinceEpoch);
    _sort();
    final changed = _entries.length != before;
    if (changed) save();
    return changed;
  }

  void save() {
    final file = File(filePath);
    final payload = {
      'version': 1,
      'entries': [for (final entry in _entries) entry.toJson()],
    };
    final tmp = File('$filePath.tmp');
    tmp.parent.createSync(recursive: true);
    tmp.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(payload),
        flush: true);
    if (file.existsSync()) file.deleteSync();
    tmp.renameSync(filePath);
  }

  void _prune(int now) {
    if (keepDays > 0) {
      final cutoff = now - keepDays * _dayMs;
      _entries.removeWhere((e) => !e.pinned && e.updatedAt < cutoff);
    }
    if (maxEntries > 0) {
      final unpinned = _entries.where((e) => !e.pinned).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      if (unpinned.length > maxEntries) {
        final keep = unpinned.take(maxEntries).map((e) => e.id).toSet();
        _entries.removeWhere((e) => !e.pinned && !keep.contains(e.id));
      }
    }
  }

  void _sort() {
    _entries.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
  }
}

/// Polls the system clipboard while enabled and records new text values.
/// The first read after [start] only seeds the baseline so launching the Hub
/// never captures unrelated clipboard contents from earlier.
class ClipboardHistoryMonitor {
  ClipboardHistoryMonitor({
    required this.readClipboard,
    required this.store,
    this.interval = const Duration(milliseconds: 800),
    this.onChanged,
  });

  final Future<String?> Function() readClipboard;
  final ClipboardHistoryStore store;
  final Duration interval;
  final void Function()? onChanged;

  Timer? _timer;
  String? _lastText;
  bool _baselineCaptured = false;
  bool _polling = false;

  bool get isRunning => _timer != null;

  void start() {
    if (_timer != null) return;
    _baselineCaptured = false;
    _lastText = null;
    unawaited(pollOnce());
    _timer = Timer.periodic(interval, (_) => unawaited(pollOnce()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _baselineCaptured = false;
    _lastText = null;
  }

  void resetBaseline() {
    _baselineCaptured = false;
    _lastText = null;
  }

  Future<void> pollOnce() async {
    if (_polling) return;
    _polling = true;
    try {
      final text = await readClipboard();
      if (text == null || text.isEmpty) return;
      if (!_baselineCaptured) {
        _baselineCaptured = true;
        _lastText = text;
        return;
      }
      if (text == _lastText) return;
      _lastText = text;
      if (store.addText(text)) onChanged?.call();
    } catch (_) {
      // Clipboard access is best-effort; browsers/toolkits may deny it.
    } finally {
      _polling = false;
    }
  }
}
