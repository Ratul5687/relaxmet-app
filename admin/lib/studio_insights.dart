// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'content_schema.dart';
import 'studio_library_tabs.dart';

class StudioAnalyticsRange {
  const StudioAnalyticsRange(this.id, this.label, this.days);

  final String id;
  final String label;
  final int? days;
}

const studioAnalyticsRanges = <StudioAnalyticsRange>[
  StudioAnalyticsRange('today', 'Today', 0),
  StudioAnalyticsRange('7d', 'Last 7 days', 7),
  StudioAnalyticsRange('30d', 'Last 30 days', 30),
  StudioAnalyticsRange('all', 'All loaded events', null),
];

class StudioAnalyticsTab extends StatefulWidget {
  const StudioAnalyticsTab({
    super.key,
    required this.events,
    required this.series,
    required this.episodes,
    required this.tracks,
    required this.playlists,
  });

  final List<ContentRecord> events;
  final List<ContentRecord> series;
  final List<ContentRecord> episodes;
  final List<ContentRecord> tracks;
  final List<ContentRecord> playlists;

  @override
  State<StudioAnalyticsTab> createState() => _StudioAnalyticsTabState();
}

class _StudioAnalyticsTabState extends State<StudioAnalyticsTab> {
  String _range = '7d';

  DateTime? get _cutoff {
    final selected = studioAnalyticsRanges.firstWhere((item) => item.id == _range);
    final days = selected.days;
    if (days == null) return null;
    if (days == 0) {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day);
    }
    return DateTime.now().subtract(Duration(days: days));
  }

  String _nameFor(String contentId, String contentType) {
    if (contentType == 'episode') {
      final match = widget.episodes.where((record) => record.id == contentId);
      if (match.isNotEmpty) {
        return studioText(match.first, 'titleBn');
      }
    }
    if (contentType == 'series') {
      final match = widget.series.where((record) => record.id == contentId);
      if (match.isNotEmpty) {
        return studioText(match.first, 'titleBn');
      }
    }
    if (contentType == 'playlist') {
      final match = widget.playlists.where((record) => record.id == contentId);
      if (match.isNotEmpty) {
        return studioText(match.first, 'titleBn');
      }
    }
    final track = widget.tracks.where((record) => record.id == contentId);
    if (track.isNotEmpty) return studioText(track.first, 'titleBn');
    return contentId;
  }

  String _seriesNameFor(String seriesId) {
    final match = widget.series.where((record) => record.id == seriesId);
    if (match.isEmpty) return seriesId;
    final title = studioText(match.first, 'titleBn');
    return title.isEmpty ? seriesId : title;
  }

  @override
  Widget build(BuildContext context) {
    final cutoff = _cutoff;
    final events = widget.events.where((record) {
      if (cutoff == null) return true;
      final createdAt = studioDate(record, 'createdAt');
      if (createdAt == null) return false;
      return !createdAt.isBefore(cutoff);
    }).toList();

    final plays =
        events.where((record) => studioText(record, 'eventType') == 'play').toList();
    final completes =
        events.where((record) => studioText(record, 'eventType') == 'complete').toList();
    final listeners = <String>{};
    for (final record in plays) {
      final uid = studioText(record, 'userId');
      if (uid.isNotEmpty) listeners.add(uid);
    }
    final freePlays = plays.where((record) => studioFlag(record, 'free')).length;
    final premiumPlays = plays.length - freePlays;
    var positionTotal = 0;
    for (final record in plays) {
      positionTotal += studioInt(record, 'positionSeconds');
    }
    final averagePosition = plays.isEmpty ? 0 : positionTotal ~/ plays.length;
    final completionRate =
        plays.isEmpty ? 0.0 : (completes.length * 100 / plays.length);

    final contentCounts = <String, int>{};
    final contentMeta = <String, Map<String, dynamic>>{};
    for (final record in plays) {
      final id = studioText(record, 'contentId');
      if (id.isEmpty) continue;
      contentCounts[id] = (contentCounts[id] ?? 0) + 1;
      contentMeta[id] = <String, dynamic>{
        'type': studioText(record, 'contentType'),
        'free': studioFlag(record, 'free'),
      };
    }
    final topContent = contentCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxContentPlays = topContent.isEmpty ? 1 : topContent.first.value;

    final seriesCounts = <String, int>{};
    for (final record in plays) {
      final seriesId = studioText(record, 'seriesId');
      if (seriesId.isEmpty) continue;
      seriesCounts[seriesId] = (seriesCounts[seriesId] ?? 0) + 1;
    }
    final topSeries = seriesCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxSeriesPlays = topSeries.isEmpty ? 1 : topSeries.first.value;

    final recent = [...plays]..sort((a, b) {
        final aDate = studioDate(a, 'createdAt');
        final bDate = studioDate(b, 'createdAt');
        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        return bDate.compareTo(aDate);
      });

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const StudioSectionTitle(
              title: 'Listening analytics · শ্রবণ বিশ্লেষণ',
              body:
                  'Real playback events written by the app. Nothing here is estimated or generated.',
            ),
            StudioFilterDropdown(
              label: 'Range',
              value: _range,
              options: {
                for (final range in studioAnalyticsRanges) range.id: range.label,
              },
              onChanged: (value) => setState(() => _range = value),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${events.length} event(s) in range, from ${widget.events.length} loaded event(s). '
          'Events are append-only and limited by the console query limit.',
          style: const TextStyle(color: AdminColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 14),
        if (events.isEmpty)
          const StudioEmptyState(
            title: 'No listening events in this range',
            body:
                'Analytics starts filling after listeners play audio in the released app. '
                'No sample or placeholder numbers are shown.',
          )
        else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _metric('Total plays', '${plays.length}'),
              _metric('Unique listeners', '${listeners.length}'),
              _metric('Completions', '${completes.length}'),
              _metric('Completion rate', '${completionRate.toStringAsFixed(1)}%'),
              _metric('Average position', studioDurationLabel(averagePosition)),
              _metric('Free / Premium plays', '$freePlays / $premiumPlays'),
            ],
          ),
          const SizedBox(height: 16),
          _ranking(
            title: 'Most played content',
            entries: topContent.take(8).toList(),
            maxValue: maxContentPlays,
            labelFor: (id) => _nameFor(
              id,
              (contentMeta[id]?['type'] ?? '').toString(),
            ),
          ),
          const SizedBox(height: 12),
          _ranking(
            title: 'Most popular series',
            entries: topSeries.take(8).toList(),
            maxValue: maxSeriesPlays,
            labelFor: _seriesNameFor,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recently played',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  if (recent.isEmpty)
                    const Text(
                      'No play events yet.',
                      style: TextStyle(color: AdminColors.muted, fontSize: 12),
                    )
                  else
                    for (final record in recent.take(8))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            StudioBadge(
                              studioFlag(record, 'free') ? 'Free' : 'Premium',
                              color: studioFlag(record, 'free')
                                  ? AdminColors.green
                                  : AdminColors.amber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _nameFor(
                                  studioText(record, 'contentId'),
                                  studioText(record, 'contentType'),
                                ),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            Text(
                              studioDateLabel(studioDate(record, 'createdAt')),
                              style: const TextStyle(
                                color: AdminColors.muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _metric(String label, String value) {
    return SizedBox(
      width: 190,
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
                value,
                style: const TextStyle(
                  color: AdminColors.cyan,
                  fontWeight: FontWeight.w800,
                  fontSize: 24,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ranking({
    required String title,
    required List<MapEntry<String, int>> entries,
    required int maxValue,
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
              const Text(
                'Nothing recorded yet.',
                style: TextStyle(color: AdminColors.muted, fontSize: 12),
              )
            else
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: entry.value / maxValue,
                          minHeight: 6,
                          backgroundColor: AdminColors.elevated,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AdminColors.cyan,
                          ),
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
}

class StudioNotificationsTab extends StatefulWidget {
  const StudioNotificationsTab({
    super.key,
    required this.schema,
    required this.records,
    required this.series,
    required this.episodes,
    required this.playlists,
  });

  final ContentSchema schema;
  final List<ContentRecord> records;
  final List<ContentRecord> series;
  final List<ContentRecord> episodes;
  final List<ContentRecord> playlists;

  @override
  State<StudioNotificationsTab> createState() => _StudioNotificationsTabState();
}

class _StudioNotificationsTabState extends State<StudioNotificationsTab> {
  final _titleBn = TextEditingController();
  final _titleEn = TextEditingController();
  final _bodyBn = TextEditingController();
  final _bodyEn = TextEditingController();
  String _topic = 'allUsers';
  String _relatedType = '';
  String _relatedId = '';
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();
    _titleBn.addListener(_refreshPreview);
    _bodyBn.addListener(_refreshPreview);
  }

  void _refreshPreview() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleBn.dispose();
    _titleEn.dispose();
    _bodyBn.dispose();
    _bodyEn.dispose();
    super.dispose();
  }

  Map<String, String> get _relatedOptions {
    final options = <String, String>{'': 'None'};
    if (_relatedType == 'series') {
      for (final record in widget.series) {
        final title = studioText(record, 'titleBn');
        options[record.id] = title.isEmpty ? record.id : title;
      }
    } else if (_relatedType == 'episode') {
      for (final record in widget.episodes) {
        final title = studioText(record, 'titleBn');
        options[record.id] = title.isEmpty ? record.id : title;
      }
    } else if (_relatedType == 'playlist') {
      for (final record in widget.playlists) {
        final title = studioText(record, 'titleBn');
        options[record.id] = title.isEmpty ? record.id : title;
      }
    }
    return options;
  }

  Future<void> _record() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _error = null;
      _success = null;
    });
    if (_titleBn.text.trim().isEmpty || _bodyBn.text.trim().isEmpty) {
      setState(() => _error = 'Bangla title and Bangla message are required.');
      return;
    }
    final repository = context.read<AdminRepository>();
    final session = context.read<AdminSession>();
    final documentId = repository.newDocumentId(widget.schema.collection);
    setState(() => _busy = true);
    try {
      await repository.saveContent(
        ContentWrite(
          schema: widget.schema,
          documentId: documentId,
          values: <String, dynamic>{
            'topic': _topic,
            'titleBn': _titleBn.text.trim(),
            'titleEn': _titleEn.text.trim(),
            'bodyBn': _bodyBn.text.trim(),
            'bodyEn': _bodyEn.text.trim(),
            'relatedType': _relatedType,
            'relatedId': _relatedId,
            'deliveryStatus': 'recordedOnly',
          },
          actorUid: session.account!.uid,
          roles: session.roles,
          isNew: true,
        ),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _success =
            'Notification request $documentId was recorded. No push delivery is configured, so nothing was sent.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const StudioSectionTitle(
          title: 'Notification composer · বিজ্ঞপ্তি',
          body:
              'Prepare Bengali and English notification text and record an explicit admin request. '
              'Push delivery is not configured on this project, so the console never claims a delivery.',
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 220,
                      child: StudioFilterDropdown(
                        label: 'Audience',
                        value: _topic,
                        options: const {
                          'allUsers': 'All app users',
                          'freeUsers': 'Free users',
                          'premiumSubscribers': 'Premium subscribers',
                        },
                        onChanged: (value) => setState(() => _topic = value),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: StudioFilterDropdown(
                        label: 'Related',
                        value: _relatedType,
                        options: const {
                          '': 'None',
                          'series': 'Series',
                          'episode': 'Episode',
                          'playlist': 'Playlist',
                        },
                        onChanged: (value) => setState(() {
                          _relatedType = value;
                          _relatedId = '';
                        }),
                      ),
                    ),
                    if (_relatedType.isNotEmpty)
                      SizedBox(
                        width: 260,
                        child: StudioFilterDropdown(
                          label: 'Content',
                          value: _relatedId,
                          options: _relatedOptions,
                          onChanged: (value) => setState(() => _relatedId = value),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleBn,
                  decoration: const InputDecoration(labelText: 'Title (Bangla) *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleEn,
                  decoration: const InputDecoration(labelText: 'Title (English)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyBn,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Message (Bangla) *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyEn,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Message (English)'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Preview',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminColors.elevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _titleBn.text.isEmpty ? 'শিরোনাম' : _titleBn.text,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _bodyBn.text.isEmpty
                            ? 'বাংলা বার্তার প্রিভিউ এখানে দেখা যাবে।'
                            : _bodyBn.text,
                        style: const TextStyle(
                          color: AdminColors.muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    key: const Key('studio-notification-error'),
                    style: const TextStyle(color: AdminColors.coral),
                  ),
                ],
                if (_success != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _success!,
                    key: const Key('studio-notification-success'),
                    style: const TextStyle(color: AdminColors.green),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FilledButton.icon(
                      key: const Key('studio-notification-record'),
                      onPressed: _busy ? null : _record,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.edit_note),
                      label: Text(_busy ? 'Recording…' : 'Record notification request'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Recorded requests',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (widget.records.isEmpty)
                  const Text(
                    'No notification requests recorded yet.',
                    style: TextStyle(color: AdminColors.muted, fontSize: 12),
                  )
                else
                  for (final record in widget.records.take(20))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          StudioBadge(
                            studioText(record, 'deliveryStatus'),
                            color: AdminColors.amber,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              studioText(record, 'titleBn'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Text(
                            studioText(record, 'topic'),
                            style: const TextStyle(
                              color: AdminColors.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
