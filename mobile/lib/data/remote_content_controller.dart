import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'local_store.dart';
import 'remote_content.dart';
import 'remote_content_parser.dart';

typedef RemoteContentRepositoryLoader =
    Future<RemoteContentRepository> Function();

@immutable
class RemoteCacheMetadata {
  const RemoteCacheMetadata({
    required this.updatedAt,
    required this.fromCache,
    required this.rejectedDocumentCount,
  });

  final DateTime updatedAt;
  final bool fromCache;
  final int rejectedDocumentCount;
}

class RemoteContentController extends ChangeNotifier {
  RemoteContentController({
    required LocalStore store,
    RemoteContentRepository? repository,
    RemoteContentRepositoryLoader? repositoryLoader,
    DateTime Function()? clock,
  }) : _store = store,
       _repository = repository,
       _repositoryLoader = repositoryLoader,
       _clock = clock ?? DateTime.now,
       _enabled = true;

  factory RemoteContentController.disabled() {
    return RemoteContentController._disabled();
  }

  RemoteContentController._disabled()
    : _store = null,
      _repository = null,
      _repositoryLoader = null,
      _clock = DateTime.now,
      _enabled = false;

  final LocalStore? _store;
  final RemoteContentRepositoryLoader? _repositoryLoader;
  final DateTime Function() _clock;
  final bool _enabled;
  final _subscriptions = <String, StreamSubscription<RemoteSnapshot>>{};
  final _metadata = <String, RemoteCacheMetadata>{};
  final _errors = <String, Object>{};
  final _pending = <String>{};

  RemoteContentRepository? _repository;
  RemoteContentData _content = RemoteContentData.empty;
  bool _initialized = false;
  bool _disposed = false;
  int _generation = 0;

  static String cacheKeyFor(String collection) =>
      'remote_public_content_v1_$collection';

  bool get enabled => _enabled;
  bool get isLoading => _enabled && _initialized && _pending.isNotEmpty;
  bool get hasAuthenticatedUser => _repository?.hasAuthenticatedUser ?? false;
  Object? get error => _errors.values.isEmpty ? null : _errors.values.first;
  RemoteContentData get content => _content;

  Map<String, RemoteCacheMetadata> get cacheMetadata =>
      Map.unmodifiable(_metadata);

  DateTime? get lastUpdatedAt {
    DateTime? latest;
    for (final metadata in _metadata.values) {
      if (latest == null || metadata.updatedAt.isAfter(latest)) {
        latest = metadata.updatedAt;
      }
    }
    return latest;
  }

  bool get isUsingCachedContent =>
      _metadata.values.any((metadata) => metadata.fromCache);

  RemoteCacheMetadata? metadataFor(String collection) => _metadata[collection];

  Future<void> initialize() async {
    if (!_enabled || _initialized || _disposed) return;
    _initialized = true;
    _restoreCache();
    notifyListeners();
    await _start();
  }

  Future<void> retry() async {
    if (!_enabled || _disposed) return;
    _initialized = true;
    _errors.clear();
    notifyListeners();
    await _start();
  }

  Future<String> requestAppointment(RemoteAppointmentRequest request) async {
    if (!_enabled || _disposed) {
      throw StateError('Appointment requests are unavailable');
    }
    final repository = _repository ??= await _repositoryLoader?.call();
    if (repository == null) throw StateError('Remote repository unavailable');
    return repository.requestAppointment(request);
  }

  /// The signed-in patient's own appointments. Errors (for example anonymous
  /// sign-in being disabled) are surfaced to the appointment screen instead of
  /// being turned into an empty list, so the UI can stay honest.
  Stream<List<RemoteAppointment>> watchMyAppointments() async* {
    if (!_enabled || _disposed) {
      throw StateError('Appointments are unavailable');
    }
    final repository = _repository ??= await _repositoryLoader?.call();
    if (repository == null) throw StateError('Remote repository unavailable');
    yield* repository.watchMyAppointments();
  }

  Future<void> submitPaymentReference(
    String appointmentId,
    String reference,
  ) async {
    final repository = _repository ??= await _repositoryLoader?.call();
    if (repository == null) throw StateError('Remote repository unavailable');
    await repository.submitPaymentReference(appointmentId, reference);
  }

  Future<void> cancelAppointment(String appointmentId) async {
    final repository = _repository ??= await _repositoryLoader?.call();
    if (repository == null) throw StateError('Remote repository unavailable');
    await repository.cancelAppointment(appointmentId);
  }

  Future<void> _start() async {
    final generation = ++_generation;
    await _cancelSubscriptions();
    _pending
      ..clear()
      ..addAll(RemoteCollections.all);
    if (_disposed || generation != _generation) return;
    notifyListeners();
    try {
      final repository = _repository ??= await _repositoryLoader?.call();
      if (repository == null) throw StateError('Remote repository unavailable');
      if (_disposed || generation != _generation) return;
      for (final collection in RemoteCollections.all) {
        try {
          _subscriptions[collection] = repository
              .watch(collection)
              .listen(
                (snapshot) => _accept(collection, snapshot, generation),
                onError: (Object error) => _fail(collection, error, generation),
              );
        } catch (error) {
          _fail(collection, error, generation);
        }
      }
    } catch (error) {
      if (_disposed || generation != _generation) return;
      for (final collection in RemoteCollections.all) {
        _errors[collection] = error;
      }
      _pending.clear();
      notifyListeners();
    }
  }

  void _accept(String collection, RemoteSnapshot snapshot, int generation) {
    if (_disposed ||
        generation != _generation ||
        snapshot.collection != collection)
      return;
    final parsed = RemoteContentParser.parse(
      collection,
      snapshot.documents,
      now: _clock(),
    );
    final collections = Map<String, List<Object?>>.of(_content.collections);
    collections[collection] = List.unmodifiable(parsed.items);
    _content = RemoteContentData(Map.unmodifiable(collections));
    _metadata[collection] = RemoteCacheMetadata(
      updatedAt: snapshot.receivedAt,
      fromCache: snapshot.fromCache,
      rejectedDocumentCount: parsed.rejectedDocumentCount,
    );
    _errors.remove(collection);
    _pending.remove(collection);
    notifyListeners();
    if (snapshot.documents.isEmpty || parsed.documents.isNotEmpty) {
      unawaited(_writeCache(collection, parsed.documents));
    }
  }

  void _fail(String collection, Object error, int generation) {
    if (_disposed || generation != _generation) return;
    _errors[collection] = error;
    _pending.remove(collection);
    notifyListeners();
  }

  void _restoreCache() {
    final store = _store;
    if (store == null) return;
    final collections = Map<String, List<Object?>>.of(_content.collections);
    for (final collection in RemoteCollections.all) {
      final raw = store.getString(cacheKeyFor(collection));
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) continue;
        final savedAt = DateTime.tryParse(decoded['savedAt'] as String? ?? '');
        final rawDocuments = decoded['documents'];
        if (savedAt == null || rawDocuments is! List) continue;
        final documents = <RemoteDocument>[];
        for (final item in rawDocuments) {
          if (item is! Map || item['id'] is! String || item['data'] is! Map) {
            continue;
          }
          final data = <String, dynamic>{
            for (final entry in (item['data'] as Map).entries)
              if (entry.key is String) entry.key as String: entry.value,
          };
          documents.add(RemoteDocument(item['id'] as String, data));
        }
        final parsed = RemoteContentParser.parse(
          collection,
          documents,
          now: _clock(),
        );
        collections[collection] = List.unmodifiable(parsed.items);
        _metadata[collection] = RemoteCacheMetadata(
          updatedAt: savedAt,
          fromCache: true,
          rejectedDocumentCount: parsed.rejectedDocumentCount,
        );
      } catch (_) {
        // A malformed cache entry is ignored; live listeners still start.
      }
    }
    _content = RemoteContentData(Map.unmodifiable(collections));
  }

  Future<void> _writeCache(
    String collection,
    List<RemoteDocument> documents,
  ) async {
    final store = _store;
    if (store == null) return;
    try {
      await store.setString(
        cacheKeyFor(collection),
        jsonEncode({
          'savedAt': _clock().toUtc().toIso8601String(),
          'documents': [
            for (final document in documents)
              {'id': document.id, 'data': document.data},
          ],
        }),
      );
    } catch (_) {
      // The validated in-memory snapshot remains usable if caching fails.
    }
  }

  Future<void> _cancelSubscriptions() async {
    final subscriptions = _subscriptions.values.toList();
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    for (final subscription in _subscriptions.values) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.dispose();
  }
}
