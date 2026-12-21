import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/l10n.dart';
import 'local_store.dart';
import 'wellness_catalog.dart';

@immutable
class WellnessRecord {
  const WellnessRecord({
    required this.activityId,
    required this.completedAt,
    required this.seconds,
  });

  final String activityId;
  final DateTime completedAt;
  final int seconds;

  Map<String, dynamic> toJson() => {
    'activity': activityId,
    'completedAt': completedAt.toIso8601String(),
    'seconds': seconds,
  };

  static WellnessRecord? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final activity = value['activity'];
    if (activity is! String) return null;
    final seconds = value['seconds'];
    return WellnessRecord(
      activityId: activity,
      completedAt:
          DateTime.tryParse(value['completedAt'] as String? ?? '') ??
          DateTime.now(),
      seconds: seconds is int && seconds > 0 ? seconds : 0,
    );
  }
}

class WellnessController extends ChangeNotifier {
  WellnessController({required LocalStore store, DateTime Function()? clock})
    : _store = store,
      _clock = clock ?? DateTime.now;

  factory WellnessController.preview({
    LocalStore? store,
    DateTime Function()? clock,
  }) {
    final controller = WellnessController(
      store: store ?? MemoryStore(),
      clock: clock,
    );
    controller._isLoading = false;
    return controller;
  }

  static const storageKey = 'wellness_records_v1';

  final LocalStore _store;
  final DateTime Function() _clock;
  final List<WellnessRecord> _records = [];
  List<WellnessActivity> _remoteActivities = const [];
  String _remoteSignature = '';

  bool _isLoading = true;

  List<WellnessActivity> get activities {
    final merged = <String, WellnessActivity>{
      for (final activity in demoWellnessCatalog) activity.id: activity,
    };
    for (final activity in _remoteActivities) {
      merged[activity.id] = activity;
    }
    return List.unmodifiable(merged.values);
  }

  WellnessActivity? activityById(String id) {
    for (final activity in activities) {
      if (activity.id == id) return activity;
    }
    return null;
  }

  void setRemoteActivities(Iterable<WellnessActivity> remoteActivities) {
    final next = List<WellnessActivity>.unmodifiable(remoteActivities);
    final signature = next
        .map(
          (activity) => Object.hash(
            activity.id,
            activity.titleBn,
            activity.titleEn,
            activity.descriptionBn,
            activity.descriptionEn,
            activity.kind,
            activity.cycles,
            activity.totalSeconds,
            Object.hashAll(
              activity.phases.map(
                (phase) => Object.hash(
                  phase.labelBn,
                  phase.labelEn,
                  phase.hintBn,
                  phase.hintEn,
                  phase.seconds,
                  phase.breathScale,
                ),
              ),
            ),
          ),
        )
        .join('|');
    if (signature == _remoteSignature) return;
    _remoteActivities = next;
    _remoteSignature = signature;
    notifyListeners();
  }

  bool get isLoading => _isLoading;

  List<WellnessRecord> get records => List.unmodifiable(_records);

  int get totalSessions => _records.length;

  int get totalSeconds =>
      _records.fold(0, (total, record) => total + record.seconds);

  int get totalMinutes => (totalSeconds / 60).ceil();

  int countFor(String activityId) =>
      _records.where((record) => record.activityId == activityId).length;

  int get activeDays =>
      _records.map((record) => dateKey(record.completedAt)).toSet().length;

  int get streak {
    if (_records.isEmpty) return 0;
    final keys = _records.map((record) => dateKey(record.completedAt)).toSet();
    final now = _clock();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!keys.contains(dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!keys.contains(dateKey(cursor))) return 0;
    }
    var days = 0;
    while (keys.contains(dateKey(cursor))) {
      days++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return days;
  }

  Future<void> initialize() async {
    final raw = _store.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _records
            ..clear()
            ..addAll(
              decoded.map(WellnessRecord.fromJson).whereType<WellnessRecord>(),
            );
        }
      } catch (_) {
        _records.clear();
      }
    }
    _records.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    _isLoading = false;
    notifyListeners();
  }

  Future<void> record(WellnessActivity activity) async {
    if (activity.totalSeconds <= 0) return;
    _records.insert(
      0,
      WellnessRecord(
        activityId: activity.id,
        completedAt: _clock(),
        seconds: activity.totalSeconds,
      ),
    );
    notifyListeners();
    await _persist();
  }

  Future<void> clearHistory() async {
    _records.clear();
    notifyListeners();
    await _store.remove(storageKey);
  }

  Future<void> _persist() async {
    try {
      await _store.setString(
        storageKey,
        jsonEncode(_records.map((record) => record.toJson()).toList()),
      );
    } catch (_) {
      // A local write failure keeps the session visible but unsaved.
    }
  }
}
