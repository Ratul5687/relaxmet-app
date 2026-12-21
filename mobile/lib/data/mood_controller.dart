import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/l10n.dart';
import 'local_store.dart';

@immutable
class MoodEntry {
  const MoodEntry({
    required this.dateKey,
    required this.level,
    required this.note,
    required this.updatedAt,
  });

  final String dateKey;
  final int level;
  final String note;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() => {
    'date': dateKey,
    'level': level,
    'note': note,
    'updatedAt': updatedAt.toIso8601String(),
  };

  static MoodEntry? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final date = value['date'];
    final level = value['level'];
    if (date is! String || level is! int || level < 1 || level > 5) return null;
    return MoodEntry(
      dateKey: date,
      level: level,
      note: value['note'] as String? ?? '',
      updatedAt:
          DateTime.tryParse(value['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class MoodController extends ChangeNotifier {
  MoodController({required LocalStore store, DateTime Function()? clock})
    : _store = store,
      _clock = clock ?? DateTime.now;

  factory MoodController.preview({
    LocalStore? store,
    DateTime Function()? clock,
  }) {
    final controller = MoodController(
      store: store ?? MemoryStore(),
      clock: clock,
    );
    controller._isLoading = false;
    return controller;
  }

  static const _storageKey = 'mood_entries_v1';

  final LocalStore _store;
  final DateTime Function() _clock;
  final List<MoodEntry> _entries = [];

  bool _isLoading = true;
  bool _persistenceFailed = false;

  bool get isLoading => _isLoading;
  bool get persistenceFailed => _persistenceFailed;

  List<MoodEntry> get entries => List.unmodifiable(_entries);

  MoodEntry? get today => _entryOn(_clock());

  int get totalEntries => _entries.length;

  Future<void> initialize() async {
    final raw = _store.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _entries
            ..clear()
            ..addAll(decoded.map(MoodEntry.fromJson).whereType<MoodEntry>());
        }
      } catch (_) {
        _entries.clear();
      }
    }
    _sort();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> saveMood(int level, {String note = ''}) async {
    if (level < 1 || level > 5) return;
    final now = _clock();
    final key = dateKey(now);
    _entries.removeWhere((entry) => entry.dateKey == key);
    _entries.add(
      MoodEntry(dateKey: key, level: level, note: note.trim(), updatedAt: now),
    );
    _sort();
    notifyListeners();
    await _persist();
  }

  Future<void> clearHistory() async {
    _entries.clear();
    notifyListeners();
    try {
      await _store.remove(_storageKey);
      _persistenceFailed = false;
    } catch (_) {
      _persistenceFailed = true;
    }
    notifyListeners();
  }

  int get streak {
    if (_entries.isEmpty) return 0;
    final keys = _entries.map((entry) => entry.dateKey).toSet();
    final now = _clock();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!keys.contains(dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!keys.contains(dateKey(cursor))) return 0;
    }
    var count = 0;
    while (keys.contains(dateKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// Levels for the last [days] days, oldest first; null means no check-in.
  List<int?> levelsForLast(int days) {
    final levels = <int?>[];
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    for (var offset = days - 1; offset >= 0; offset--) {
      levels.add(_entryOn(today.subtract(Duration(days: offset)))?.level);
    }
    return levels;
  }

  List<DateTime> daysForLast(int days) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(
      days,
      (index) => today.subtract(Duration(days: days - 1 - index)),
    );
  }

  double? averageForLast(int days) {
    final levels = levelsForLast(days).whereType<int>().toList();
    if (levels.isEmpty) return null;
    return levels.reduce((a, b) => a + b) / levels.length;
  }

  Map<int, int> distributionForLast(int days) {
    final result = {for (var level = 1; level <= 5; level++) level: 0};
    for (final level in levelsForLast(days).whereType<int>()) {
      result[level] = (result[level] ?? 0) + 1;
    }
    return result;
  }

  int countForLast(int days) => levelsForLast(days).whereType<int>().length;

  MoodEntry? _entryOn(DateTime day) {
    final key = dateKey(day);
    for (final entry in _entries) {
      if (entry.dateKey == key) return entry;
    }
    return null;
  }

  void _sort() {
    _entries.sort((a, b) => b.dateKey.compareTo(a.dateKey));
  }

  Future<void> _persist() async {
    try {
      await _store.setString(
        _storageKey,
        jsonEncode(_entries.map((entry) => entry.toJson()).toList()),
      );
      _persistenceFailed = false;
    } catch (_) {
      // The check-in stays visible in this session but must not look saved.
      _persistenceFailed = true;
    }
    notifyListeners();
  }
}
