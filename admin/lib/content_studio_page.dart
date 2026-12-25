// ignore: deprecated_member_use
import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'content_form.dart';
import 'content_schema.dart';
import 'studio_insights.dart';
import 'studio_library_tabs.dart';

/// RelaxMet Content Studio: one place to manage the whole audio platform and
/// see what the app will actually read.
class ContentStudioPage extends StatefulWidget {
  const ContentStudioPage({super.key});

  @override
  State<ContentStudioPage> createState() => _ContentStudioPageState();
}

class _ContentStudioPageState extends State<ContentStudioPage>
    with SingleTickerProviderStateMixin {
  static const _tabLabels = <String>[
    'Overview',
    'Categories',
    'Series',
    'Episodes',
    'Playlists',
    'Banners',
    'Analytics',
    'Notifications',
  ];

  static const _studioCollections = <String>[
    'categories',
    'audioSeries',
    'audioEpisodes',
    'audioPlaylists',
    'audioContent',
    'banners',
    'audioEvents',
    'notificationSends',
  ];

  late final TabController _tabs = TabController(
    length: _tabLabels.length,
    vsync: this,
  );
  final Map<String, ContentList> _data = <String, ContentList>{};
  final Map<String, Object> _errors = <String, Object>{};
  final List<StreamSubscription<ContentList>> _subscriptions =
      <StreamSubscription<ContentList>>[];
  Future<Map<String, int>>? _totals;
  String? _episodeSeriesFilter;
  bool _started = false;

  ContentSchema _schema(String id) =>
      adminContentSchemas.firstWhere((schema) => schema.id == id);

  List<ContentRecord> _records(String collection) =>
      _data[collection]?.records ?? const <ContentRecord>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _subscribe();
    _totals = _loadTotals();
  }

  void _subscribe() {
    final repository = context.read<AdminRepository>();
    final roles = context.read<AdminSession>().roles;
    for (final id in _studioCollections) {
      final schema = _schema(id);
      if (!schema.canRead(roles)) continue;
      _subscriptions.add(
        repository.watchCollection(schema).listen(
          (list) {
            if (!mounted) return;
            setState(() {
              _data[schema.collection] = list;
              _errors.remove(schema.collection);
            });
          },
          onError: (Object error) {
            if (!mounted) return;
            setState(() => _errors[schema.collection] = error);
          },
        ),
      );
    }
  }

  Future<Map<String, int>> _loadTotals() async {
    final repository = context.read<AdminRepository>();
    const collections = <String>[
      'categories',
      'audioSeries',
      'audioEpisodes',
      'audioPlaylists',
      'audioContent',
    ];
    final values = await Future.wait(
      collections.map((collection) => repository.count(collection)),
    );
    return <String, int>{
      for (var index = 0; index < collections.length; index++)
        collections[index]: values[index],
    };
  }

  void _refresh() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    setState(() {
      _data.clear();
      _errors.clear();
      _totals = _loadTotals();
    });
    _subscribe();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final categories = _schema('categories');
    final series = _schema('audioSeries');
    final episodes = _schema('audioEpisodes');
    final playlists = _schema('audioPlaylists');
    final banners = _schema('banners');
    final canWriteContent = series.canWrite(session.roles);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const SizedBox(
                width: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RelaxMet Content Studio',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Categories, series, episodes, playlists, banners and analytics in one place. '
                      'Publishing writes straight to Firestore, so the app updates without a new APK.',
                      style: TextStyle(
                        color: AdminColors.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                key: const Key('studio-refresh'),
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
        if (_errors.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Card(
              color: AdminColors.coral.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Some collections could not be loaded: '
                  '${_errors.entries.map((entry) => '${entry.key} (${entry.value})').join(', ')}',
                  style: const TextStyle(color: AdminColors.coral, fontSize: 12),
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          dividerColor: AdminColors.line,
          labelColor: AdminColors.cyan,
          unselectedLabelColor: AdminColors.muted,
          tabs: [for (final label in _tabLabels) Tab(text: label)],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: _overview(canWriteContent),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioCategoriesTab(
                  records: _records('categories'),
                  canWrite: categories.canWrite(session.roles),
                  onCreate: () => _openEditor(categories, null),
                  onEdit: (record) => _openEditor(categories, record),
                  onDelete: (record) => _deleteCategory(record),
                  onPatch: (record, values) => _patch(categories, record, values),
                  onMove: (record, delta) =>
                      _reorder(categories, _sorted(categories), record, delta),
                  onPreview: (record) => _showPreview(categories, record),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioSeriesTab(
                  records: _records('audioSeries'),
                  episodeCounts: _episodeCounts(),
                  canWrite: series.canWrite(session.roles),
                  onCreate: () => _openEditor(series, null),
                  onEdit: (record) => _openEditor(series, record),
                  onDelete: (record) => _deleteSeries(record),
                  onPatch: (record, values) => _patch(series, record, values),
                  onMove: (record, delta) =>
                      _reorder(series, _sorted(series), record, delta),
                  onPreview: (record) => _showPreview(series, record),
                  onOpenEpisodes: (record) {
                    setState(() => _episodeSeriesFilter = record.id);
                    _tabs.animateTo(3);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioEpisodesTab(
                  key: ValueKey<String>(
                    'studio-episodes-${_episodeSeriesFilter ?? 'all'}',
                  ),
                  records: _records('audioEpisodes'),
                  series: _records('audioSeries'),
                  canWrite: episodes.canWrite(session.roles),
                  initialSeriesId: _episodeSeriesFilter,
                  onCreate: () => _openEditor(episodes, null),
                  onEdit: (record) => _openEditor(episodes, record),
                  onDelete: (record) => _deleteEpisode(record),
                  onPatch: (record, values) => _patch(episodes, record, values),
                  onMoveto: (record, delta) =>
                      _reorderEpisodes(_sortedEpisodes(record), record, delta),
                  onBulk: (records, publish) =>
                      _bulkPublish(episodes, records, publish),
                  onPreview: (record) => _showPreview(episodes, record),
                  onPlay: (record) => _playUrl(studioText(record, 'audioUrl')),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioPlaylistsTab(
                  records: _records('audioPlaylists'),
                  canWrite: playlists.canWrite(session.roles),
                  onCreate: () => _openEditor(playlists, null),
                  onEdit: (record) => _openEditor(playlists, record),
                  onDelete: (record) => _deletePlaylist(record),
                  onPatch: (record, values) => _patch(playlists, record, values),
                  onMove: (record, delta) =>
                      _reorder(playlists, _sorted(playlists), record, delta),
                  onPreview: (record) => _showPreview(playlists, record),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioBannersTab(
                  records: _records('banners'),
                  canWrite: banners.canWrite(session.roles),
                  onCreate: () => _openEditor(banners, null),
                  onEdit: (record) => _openEditor(banners, record),
                  onDelete: (record) => _deleteSimple(banners, record),
                  onPatch: (record, values) => _patch(banners, record, values),
                  onMove: (record, delta) =>
                      _reorder(banners, _sorted(banners), record, delta),
                  onPreview: (record) => _showPreview(banners, record),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioAnalyticsTab(
                  events: _records('audioEvents'),
                  series: _records('audioSeries'),
                  episodes: _records('audioEpisodes'),
                  tracks: _records('audioContent'),
                  playlists: _records('audioPlaylists'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: StudioNotificationsTab(
                  schema: _schema('notificationSends'),
                  records: _records('notificationSends'),
                  series: _records('audioSeries'),
                  episodes: _records('audioEpisodes'),
                  playlists: _records('audioPlaylists'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<ContentRecord> _sorted(ContentSchema schema) {
    final items = [..._records(schema.collection)]
      ..sort((a, b) => studioInt(a, 'order').compareTo(studioInt(b, 'order')));
    return items;
  }

  List<ContentRecord> _sortedEpisodes(ContentRecord record) {
    final seriesId = studioText(record, 'seriesId');
    return _records('audioEpisodes')
        .where((item) => studioText(item, 'seriesId') == seriesId)
        .toList()
      ..sort(
        (a, b) => studioInt(a, 'episodeNo').compareTo(studioInt(b, 'episodeNo')),
      );
  }

  Map<String, int> _episodeCounts() {
    final counts = <String, int>{};
    for (final record in _records('audioEpisodes')) {
      final seriesId = studioText(record, 'seriesId');
      if (seriesId.isEmpty) continue;
      counts[seriesId] = (counts[seriesId] ?? 0) + 1;
    }
    return counts;
  }

  Widget _overview(bool canWrite) {
    final episodes = _records('audioEpisodes');
    final series = _records('audioSeries');
    final playlists = _records('audioPlaylists');
    final events = _records('audioEvents');
    final publishedEpisodes =
        episodes.where((record) => studioFlag(record, 'published')).length;
    final archivedEpisodes =
        episodes.where((record) => studioFlag(record, 'archived')).length;
    final draftEpisodes = episodes.length - publishedEpisodes - archivedEpisodes;
    final freeEpisodes = episodes.where((record) => studioFlag(record, 'isFree')).length;
    final premiumEpisodes = episodes.length - freeEpisodes;
    final featuredSeries =
        series.where((record) => studioFlag(record, 'featured')).length;
    final plays =
        events.where((record) => studioText(record, 'eventType') == 'play').length;

    final seriesPlays = <String, int>{};
    for (final record in events.where(
      (record) => studioText(record, 'eventType') == 'play',
    )) {
      final seriesId = studioText(record, 'seriesId');
      if (seriesId.isEmpty) continue;
      seriesPlays[seriesId] = (seriesPlays[seriesId] ?? 0) + 1;
    }
    final topSeries = seriesPlays.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final recentlyUpdated = <ContentRecord>[...series, ...episodes]
      ..sort((a, b) {
        final aDate = studioDate(a, 'updatedAt') ?? studioDate(a, 'createdAt');
        final bDate = studioDate(b, 'updatedAt') ?? studioDate(b, 'createdAt');
        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        FutureBuilder<Map<String, int>>(
          future: _totals,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Aggregate counts failed: ${snapshot.error}',
                    style: const TextStyle(color: AdminColors.coral, fontSize: 12),
                  ),
                ),
              );
            }
            final totals = snapshot.data ?? const <String, int>{};
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _metric('Categories', totals['categories'] ?? 0),
                _metric('Audio series', totals['audioSeries'] ?? 0),
                _metric('Episodes', totals['audioEpisodes'] ?? 0),
                _metric('Playlists', totals['audioPlaylists'] ?? 0),
                _metric('Single tracks', totals['audioContent'] ?? 0),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _metric('Published episodes', publishedEpisodes, small: true),
            _metric('Draft episodes', draftEpisodes < 0 ? 0 : draftEpisodes, small: true),
            _metric('Free / Premium', freeEpisodes, small: true, suffix: ' / $premiumEpisodes'),
            _metric('Featured series', featuredSeries, small: true),
            _metric('Recorded plays', plays, small: true),
            _metric('Playlists loaded', playlists.length, small: true),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Episode figures are computed from the loaded documents; totals above use live Firestore aggregate counts.',
          style: TextStyle(color: AdminColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 16),
        if (canWrite)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                key: const Key('studio-new-category'),
                onPressed: () => _openEditor(_schema('categories'), null),
                icon: const Icon(Icons.add),
                label: const Text('New category'),
              ),
              FilledButton.icon(
                key: const Key('studio-new-series'),
                onPressed: () => _openEditor(_schema('audioSeries'), null),
                icon: const Icon(Icons.add),
                label: const Text('New series'),
              ),
              FilledButton.icon(
                key: const Key('studio-new-episode'),
                onPressed: () => _openEditor(_schema('audioEpisodes'), null),
                icon: const Icon(Icons.add),
                label: const Text('New episode'),
              ),
              OutlinedButton.icon(
                key: const Key('studio-new-playlist'),
                onPressed: () => _openEditor(_schema('audioPlaylists'), null),
                icon: const Icon(Icons.queue_music),
                label: const Text('New playlist'),
              ),
            ],
          ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _rankingCard(
                title: 'Most popular series (recorded plays)',
                empty: 'No play events recorded yet.',
                entries: topSeries.take(5).toList(),
                labelFor: (id) {
                  final match = series.where((record) => record.id == id);
                  if (match.isEmpty) return id;
                  final title = studioText(match.first, 'titleBn');
                  return title.isEmpty ? id : title;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _recentCard(recentlyUpdated.take(6).toList()),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metric(String label, int value, {bool small = false, String suffix = ''}) {
    return SizedBox(
      width: small ? 170 : 190,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AdminColors.muted, fontSize: 11),
              ),
              const SizedBox(height: 6),
              Text(
                '$value$suffix',
                key: Key('studio-metric-$label'),
                style: TextStyle(
                  color: AdminColors.cyan,
                  fontWeight: FontWeight.w800,
                  fontSize: small ? 20 : 26,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rankingCard({
    required String title,
    required String empty,
    required List<MapEntry<String, int>> entries,
    required String Function(String id) labelFor,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              Text(
                empty,
                style: const TextStyle(color: AdminColors.muted, fontSize: 12),
              )
            else
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          labelFor(entry.key),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        '${entry.value}',
                        style: const TextStyle(
                          color: AdminColors.cyan,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _recentCard(List<ContentRecord> records) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Recently updated content',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (records.isEmpty)
              const Text(
                'Nothing has been created yet.',
                style: TextStyle(color: AdminColors.muted, fontSize: 12),
              )
            else
              for (final record in records)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          studioText(record, 'titleBn').isEmpty
                              ? record.id
                              : studioText(record, 'titleBn'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      StudioBadge(
                        studioFlag(record, 'published') ? 'Published' : 'Draft',
                        color: studioFlag(record, 'published')
                            ? AdminColors.green
                            : AdminColors.muted,
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditor(ContentSchema schema, ContentRecord? record) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ContentEditorDialog(schema: schema, record: record),
    );
    if (saved == true && mounted) {
      _snack('${schema.title} saved with an audit log entry.');
    }
  }

  Future<void> _patch(
    ContentSchema schema,
    ContentRecord record,
    Map<String, dynamic> values,
  ) async {
    var patch = <String, dynamic>{...values};
    if (schema.id == 'audioSeries' && patch['published'] == true) {
      final episodes =
          _records('audioEpisodes')
              .where((item) => studioText(item, 'seriesId') == record.id)
              .toList();
      var totalSeconds = 0;
      for (final item in episodes) {
        totalSeconds += studioInt(item, 'durationSeconds');
      }
      patch['episodeCount'] = episodes.length;
      patch['totalDurationSeconds'] = totalSeconds;
    }
    if (patch['published'] == true) {
      patch['archived'] = false;
    }
    if (patch['archived'] == true) {
      patch['published'] = false;
    }
    final repository = context.read<AdminRepository>();
    final session = context.read<AdminSession>();
    try {
      await repository.patchContent(
        schema: schema,
        documentId: record.id,
        patch: patch,
        actorUid: session.account!.uid,
        roles: session.roles,
      );
      if (mounted) _snack('Saved ${record.id}.');
    } catch (error) {
      if (mounted) _snack('Update failed: $error');
    }
  }

  Future<void> _bulkPublish(
    ContentSchema schema,
    List<ContentRecord> records,
    bool publish,
  ) async {
    if (records.isEmpty) return;
    final repository = context.read<AdminRepository>();
    final session = context.read<AdminSession>();
    try {
      await repository.patchContentBatch(
        patches: [
          for (final record in records)
            ContentPatch(
              schema: schema,
              documentId: record.id,
              values: <String, dynamic>{
                'published': publish,
                if (publish) 'archived': false,
              },
            ),
        ],
        actorUid: session.account!.uid,
        roles: session.roles,
      );
      if (mounted) {
        _snack(
          publish
              ? 'Published ${records.length} episode(s).'
              : 'Unpublished ${records.length} episode(s).',
        );
      }
    } catch (error) {
      if (mounted) _snack('Bulk update failed: $error');
    }
  }

  Future<void> _reorder(
    ContentSchema schema,
    List<ContentRecord> ordered,
    ContentRecord record,
    int delta,
  ) async {
    final list = [...ordered];
    final index = list.indexWhere((item) => item.id == record.id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= list.length) return;
    final moved = list.removeAt(index);
    list.insert(target, moved);
    await _writeOrder(
      schema,
      [
        for (var position = 0; position < list.length; position++)
          ContentPatch(
            schema: schema,
            documentId: list[position].id,
            values: <String, dynamic>{'order': position * 10},
          ),
      ],
    );
  }

  Future<void> _reorderEpisodes(
    List<ContentRecord> ordered,
    ContentRecord record,
    int delta,
  ) async {
    final list = [...ordered];
    final index = list.indexWhere((item) => item.id == record.id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= list.length) return;
    final moved = list.removeAt(index);
    list.insert(target, moved);
    final schema = _schema('audioEpisodes');
    await _writeOrder(
      schema,
      [
        for (var position = 0; position < list.length; position++)
          ContentPatch(
            schema: schema,
            documentId: list[position].id,
            values: <String, dynamic>{
              'episodeNo': position + 1,
              'order': position * 10,
            },
          ),
      ],
    );
  }

  Future<void> _writeOrder(ContentSchema schema, List<ContentPatch> patches) async {
    final repository = context.read<AdminRepository>();
    final session = context.read<AdminSession>();
    try {
      await repository.patchContentBatch(
        patches: patches,
        actorUid: session.account!.uid,
        roles: session.roles,
      );
      if (mounted) _snack('Order updated for ${patches.length} item(s).');
    } catch (error) {
      if (mounted) _snack('Reorder failed: $error');
    }
  }

  Future<void> _deleteCategory(ContentRecord record) async {
    final slug = studioText(record, 'slug');
    final dependents = _records('audioSeries').where((series) {
      final categorySlug = studioText(series, 'categorySlug');
      final category = studioText(series, 'category');
      return (categorySlug.isNotEmpty && categorySlug == slug) ||
          category == slug;
    }).length;
    await _confirmDelete(
      _schema('categories'),
      record,
      dependents > 0
          ? '$dependents series still use this category. Reassign them first; no content will be deleted silently.'
          : 'No series reference this category. Website articles are not checked here.',
      blocked: dependents > 0,
    );
  }

  Future<void> _deleteSeries(ContentRecord record) async {
    final dependents =
        _records('audioEpisodes')
            .where((episode) => studioText(episode, 'seriesId') == record.id)
            .length;
    await _confirmDelete(
      _schema('audioSeries'),
      record,
      dependents > 0
          ? '$dependents episode(s) belong to this series. Delete or reassign the episodes first.'
          : 'This series has no episodes.',
      blocked: dependents > 0,
    );
  }

  Future<void> _deleteEpisode(ContentRecord record) async {
    final inPlaylists = _records('audioPlaylists').where((playlist) {
      final items = playlist.data['items'];
      if (items is! List) return false;
      return items.contains('episode:${record.id}');
    }).length;
    await _confirmDelete(
      _schema('audioEpisodes'),
      record,
      inPlaylists > 0
          ? '$inPlaylists playlist(s) contain this episode. Remove it from those playlists first.'
          : 'This episode is not referenced by any playlist.',
      blocked: inPlaylists > 0,
    );
  }

  Future<void> _deletePlaylist(ContentRecord record) =>
      _confirmDelete(_schema('audioPlaylists'), record, 'Playlist items are not content files.');

  Future<void> _deleteSimple(ContentSchema schema, ContentRecord record) =>
      _confirmDelete(schema, record, 'This action is permanent.');

  Future<void> _confirmDelete(
    ContentSchema schema,
    ContentRecord record,
    String detail, {
    bool blocked = false,
  }) async {
    final label = studioText(record, 'titleBn').isEmpty
        ? record.id
        : studioText(record, 'titleBn');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AdminColors.card,
        title: Text('Delete ${schema.title} "$label"?'),
        content: Text(
          blocked
              ? detail
              : '$detail\n\nThis permanently removes the Firestore document. '
                    'Archive instead if you only want to hide it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('studio-confirm-delete'),
            onPressed: blocked
                ? null
                : () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final repository = context.read<AdminRepository>();
    final session = context.read<AdminSession>();
    try {
      await repository.deleteContent(
        schema: schema,
        documentId: record.id,
        roles: session.roles,
      );
      if (mounted) _snack('Deleted ${record.id}.');
    } catch (error) {
      if (mounted) _snack('Delete failed: $error');
    }
  }

  Future<void> _showPreview(ContentSchema schema, ContentRecord record) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final episodes = _records('audioEpisodes')
            .where((episode) => studioText(episode, 'seriesId') == record.id)
            .toList()
          ..sort(
            (a, b) =>
                studioInt(a, 'episodeNo').compareTo(studioInt(b, 'episodeNo')),
          );
        return Dialog(
          backgroundColor: AdminColors.card,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'App preview',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [AdminColors.midnight, AdminColors.navy],
                      ),
                      border: Border.all(color: AdminColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StudioCover(
                          url: studioText(
                            record,
                            schema.id == 'banners' ? 'imageUrl' : 'coverUrl',
                          ),
                          size: 120,
                          icon: Icons.graphic_eq,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          studioText(record, 'titleBn').isEmpty
                              ? record.id
                              : studioText(record, 'titleBn'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          studioText(record, 'titleEn'),
                          style: const TextStyle(
                            color: AdminColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            StudioBadge(
                              studioFlag(record, 'published') ? 'Published' : 'Draft',
                              color: studioFlag(record, 'published')
                                  ? AdminColors.green
                                  : AdminColors.muted,
                            ),
                            if (studioFlag(record, 'archived'))
                              const StudioBadge('Archived', color: AdminColors.coral),
                            if (schema.id == 'audioEpisodes')
                              StudioBadge(
                                studioFlag(record, 'isFree') ? 'Free' : 'Premium',
                                color: studioFlag(record, 'isFree')
                                    ? AdminColors.green
                                    : AdminColors.amber,
                              ),
                            if (studioFlag(record, 'featured'))
                              const StudioBadge('Featured', color: AdminColors.amber),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          studioText(record, 'descriptionBn').isEmpty
                              ? studioText(record, 'bodyBn')
                              : studioText(record, 'descriptionBn'),
                          style: const TextStyle(
                            color: AdminColors.muted,
                            height: 1.5,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (schema.id == 'audioSeries') ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Episodes',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '${episodes.length} loaded',
                          style: const TextStyle(
                            color: AdminColors.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (episodes.isEmpty)
                      const Text(
                        'No episodes yet.',
                        style: TextStyle(color: AdminColors.muted, fontSize: 12),
                      )
                    else
                      for (final episode in episodes)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: AdminColors.elevated,
                            child: Text(
                              '${studioInt(episode, 'episodeNo')}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          title: Text(
                            studioText(episode, 'titleBn'),
                            style: const TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            studioFlag(episode, 'isFree') ? 'Free' : 'Premium',
                            style: TextStyle(
                              fontSize: 10,
                              color: studioFlag(episode, 'isFree')
                                  ? AdminColors.green
                                  : AdminColors.amber,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: studioFlag(episode, 'isFree')
                                ? 'Play preview'
                                : 'Premium audio is protected',
                            onPressed: studioFlag(episode, 'isFree') &&
                                    studioText(episode, 'audioUrl').isNotEmpty
                                ? () => _playUrl(studioText(episode, 'audioUrl'))
                                : null,
                            icon: const Icon(Icons.play_circle_outline),
                          ),
                        ),
                  ],
                  if (schema.id == 'audioPlaylists') ...[
                    const SizedBox(height: 12),
                    for (final item in _playlistItems(record))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            const Icon(Icons.music_note, size: 14),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item,
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (studioText(record, 'imageUrl').isNotEmpty ||
                      studioText(record, 'audioUrl').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (studioText(record, 'audioUrl').isNotEmpty)
                          FilledButton.icon(
                            onPressed: () =>
                                _playUrl(studioText(record, 'audioUrl')),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Play audio'),
                          ),
                        if (studioText(record, 'imageUrl').isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _playUrl(studioText(record, 'imageUrl')),
                            icon: const Icon(Icons.image_outlined),
                            label: const Text('Open image'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<String> _playlistItems(ContentRecord record) {
    final items = record.data['items'];
    if (items is! List) return const <String>[];
    return [
      for (final item in items)
        if (item is String) _resolveItem(item),
    ];
  }

  String _resolveItem(String item) {
    final parts = item.split(':');
    if (parts.length != 2) return item;
    final type = parts.first;
    final id = parts.last;
    final source = type == 'track' ? _records('audioContent') : _records('audioEpisodes');
    final match = source.where((record) => record.id == id);
    if (match.isEmpty) return '$type: $id (missing)';
    final title = studioText(match.first, 'titleBn');
    return title.isEmpty ? id : title;
  }

  Future<void> _playUrl(String rawUrl) async {
    final url = rawUrl.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !url.startsWith('https://')) {
      _snack('No public HTTPS audio file is stored for this item.');
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _snack('The browser refused to open the audio link.');
      }
    } catch (error) {
      if (mounted) _snack('Could not open the audio link: $error');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
