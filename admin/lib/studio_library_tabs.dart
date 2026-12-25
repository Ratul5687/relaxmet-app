// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'admin_repository.dart';
import 'app_theme.dart';

/// Shared callbacks used by every Content Studio library tab.
typedef StudioRecordAction = Future<void> Function(ContentRecord record);
typedef StudioRecordPatch =
    Future<void> Function(ContentRecord record, Map<String, dynamic> values);
typedef StudioRecordMove = Future<void> Function(ContentRecord record, int delta);
typedef StudioBulkAction =
    Future<void> Function(List<ContentRecord> records, bool publish);

String studioText(ContentRecord record, String key) =>
    (record.data[key] ?? '').toString();

bool studioFlag(ContentRecord record, String key) => record.data[key] == true;

int studioInt(ContentRecord record, String key) {
  final value = record.data[key];
  return value is int ? value : 0;
}

DateTime? studioDate(ContentRecord record, String key) {
  final value = record.data[key];
  return value is DateTime ? value : null;
}

String studioDateLabel(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

String studioDurationLabel(int seconds) {
  if (seconds <= 0) return '—';
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

class StudioBadge extends StatelessWidget {
  const StudioBadge(this.label, {super.key, this.color = AdminColors.muted});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class StudioCover extends StatelessWidget {
  const StudioCover({
    super.key,
    required this.url,
    this.size = 56,
    this.icon = Icons.graphic_eq,
  });

  final String? url;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final value = url?.trim() ?? '';
    final usable = value.startsWith('https://') || value.startsWith('http://');
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: size,
        child: usable
            ? Image.network(
                value,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) =>
                    _placeholder(AdminColors.elevated),
              )
            : _placeholder(AdminColors.elevated),
      ),
    );
  }

  Widget _placeholder(Color color) {
    return Container(
      color: color,
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.42, color: AdminColors.cyan),
    );
  }
}

class StudioToolbar extends StatelessWidget {
  const StudioToolbar({
    super.key,
    required this.searchHint,
    required this.searchController,
    required this.onSearchChanged,
    this.filters = const <Widget>[],
    this.onCreate,
    this.createLabel = 'Create',
  });

  final String searchHint;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<Widget> filters;
  final VoidCallback? onCreate;
  final String createLabel;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 280,
          child: TextField(
            key: Key('studio-search-$searchHint'),
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 18),
              hintText: searchHint,
            ),
          ),
        ),
        ...filters,
        if (onCreate != null)
          FilledButton.icon(
            key: const Key('studio-create'),
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 18),
            label: Text(createLabel),
          ),
      ],
    );
  }
}

class StudioFilterDropdown extends StatelessWidget {
  const StudioFilterDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final safeValue = options.containsKey(value) ? value : options.keys.first;
    return DropdownButton<String>(
      value: safeValue,
      underline: const SizedBox.shrink(),
      dropdownColor: AdminColors.elevated,
      style: const TextStyle(color: AdminColors.ink, fontSize: 12),
      items: [
        for (final entry in options.entries)
          DropdownMenuItem<String>(
            value: entry.key,
            child: Text('$label: ${entry.value}'),
          ),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

class StudioEmptyState extends StatelessWidget {
  const StudioEmptyState({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.inbox_outlined, size: 38, color: AdminColors.muted),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AdminColors.muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StudioList extends StatelessWidget {
  const StudioList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: children.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => children[index],
    );
  }
}

class StudioMoveButtons extends StatelessWidget {
  const StudioMoveButtons({
    super.key,
    required this.onMove,
    this.canMoveUp = true,
    this.canMoveDown = true,
  });

  final ValueChanged<int> onMove;
  final bool canMoveUp;
  final bool canMoveDown;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Move up',
          visualDensity: VisualDensity.compact,
          onPressed: canMoveUp ? () => onMove(-1) : null,
          icon: const Icon(Icons.arrow_upward, size: 18),
        ),
        IconButton(
          tooltip: 'Move down',
          visualDensity: VisualDensity.compact,
          onPressed: canMoveDown ? () => onMove(1) : null,
          icon: const Icon(Icons.arrow_downward, size: 18),
        ),
      ],
    );
  }
}

class StudioSectionTitle extends StatelessWidget {
  const StudioSectionTitle({
    super.key,
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          body,
          style: const TextStyle(
            color: AdminColors.muted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class StudioRowActions extends StatelessWidget {
  const StudioRowActions({
    super.key,
    required this.published,
    required this.featured,
    required this.archived,
    required this.canWrite,
    required this.onPatch,
    required this.record,
    required this.onPreview,
    required this.onEdit,
    required this.onDelete,
    this.canFeature = true,
    this.extra = const <Widget>[],
  });

  final bool published;
  final bool featured;
  final bool archived;
  final bool canWrite;
  final bool canFeature;
  final StudioRecordPatch onPatch;
  final ContentRecord record;
  final VoidCallback onPreview;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 2,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...extra,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: published,
              onChanged: canWrite
                  ? (value) => onPatch(record, <String, dynamic>{'published': value})
                  : null,
            ),
            Text(
              published ? 'Published' : 'Draft',
              style: TextStyle(
                fontSize: 11,
                color: published ? AdminColors.green : AdminColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (canFeature)
          IconButton(
            tooltip: featured ? 'Remove from featured' : 'Mark as featured',
            visualDensity: VisualDensity.compact,
            onPressed: canWrite
                ? () => onPatch(record, <String, dynamic>{'featured': !featured})
                : null,
            icon: Icon(
              featured ? Icons.star : Icons.star_border,
              size: 20,
              color: featured ? AdminColors.amber : AdminColors.muted,
            ),
          ),
        IconButton(
          tooltip: archived ? 'Restore from archive' : 'Archive (hides and unpublishes)',
          visualDensity: VisualDensity.compact,
          onPressed: canWrite
              ? () => onPatch(record, <String, dynamic>{'archived': !archived})
              : null,
          icon: Icon(
            archived ? Icons.unarchive_outlined : Icons.archive_outlined,
            size: 20,
            color: archived ? AdminColors.amber : AdminColors.muted,
          ),
        ),
        IconButton(
          tooltip: 'Preview',
          visualDensity: VisualDensity.compact,
          onPressed: onPreview,
          icon: const Icon(Icons.visibility_outlined, size: 20),
        ),
        IconButton(
          tooltip: canWrite ? 'Edit' : 'View',
          visualDensity: VisualDensity.compact,
          onPressed: onEdit,
          icon: Icon(
            canWrite ? Icons.edit_outlined : Icons.remove_red_eye_outlined,
            size: 20,
          ),
        ),
        IconButton(
          tooltip: 'Delete permanently',
          visualDensity: VisualDensity.compact,
          onPressed: canWrite ? onDelete : null,
          icon: const Icon(
            Icons.delete_outline,
            size: 20,
            color: AdminColors.coral,
          ),
        ),
      ],
    );
  }
}

class StudioCategoriesTab extends StatefulWidget {
  const StudioCategoriesTab({
    super.key,
    required this.records,
    required this.canWrite,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onPatch,
    required this.onMove,
    required this.onPreview,
  });

  final List<ContentRecord> records;
  final bool canWrite;
  final VoidCallback onCreate;
  final ValueChanged<ContentRecord> onEdit;
  final ValueChanged<ContentRecord> onDelete;
  final StudioRecordPatch onPatch;
  final StudioRecordMove onMove;
  final ValueChanged<ContentRecord> onPreview;

  @override
  State<StudioCategoriesTab> createState() => _StudioCategoriesTabState();
}

class _StudioCategoriesTabState extends State<StudioCategoriesTab> {
  final _search = TextEditingController();
  String _status = 'all';
  String _kind = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final items = widget.records.where((record) {
      final published = studioFlag(record, 'published');
      final archived = studioFlag(record, 'archived');
      if (_status == 'published' && !published) return false;
      if (_status == 'draft' && (published || archived)) return false;
      if (_status == 'archived' && !archived) return false;
      if (_kind != 'all' && studioText(record, 'kind') != _kind) return false;
      if (query.isEmpty) return true;
      return [
        studioText(record, 'nameBn'),
        studioText(record, 'nameEn'),
        studioText(record, 'slug'),
      ].any((value) => value.toLowerCase().contains(query));
    }).toList()
      ..sort((a, b) => studioInt(a, 'order').compareTo(studioInt(b, 'order')));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioToolbar(
          searchHint: 'শ্রেণি খুঁজুন / Search categories',
          searchController: _search,
          onSearchChanged: (_) => setState(() {}),
          filters: [
            StudioFilterDropdown(
              label: 'Status',
              value: _status,
              options: const {
                'all': 'All',
                'published': 'Published',
                'draft': 'Draft',
                'archived': 'Archived',
              },
              onChanged: (value) => setState(() => _status = value),
            ),
            StudioFilterDropdown(
              label: 'Kind',
              value: _kind,
              options: const {
                'all': 'All',
                'audio': 'Audio',
                'article': 'Article',
                'resource': 'Resource',
                'media': 'Media',
              },
              onChanged: (value) => setState(() => _kind = value),
            ),
          ],
          onCreate: widget.canWrite ? widget.onCreate : null,
          createLabel: 'New category',
        ),
        const SizedBox(height: 8),
        Text(
          '${items.length} of ${widget.records.length} loaded categories. '
          'Deleting a category never deletes series or episodes.',
          style: const TextStyle(color: AdminColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: items.isEmpty
              ? const StudioEmptyState(
                  title: 'No categories yet',
                  body:
                      'Create your first listening category. It appears in the app only after you publish it.',
                )
              : StudioList(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _card(items, index),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _card(List<ContentRecord> items, int index) {
    final record = items[index];
    final published = studioFlag(record, 'published');
    final archived = studioFlag(record, 'archived');
    final featured = studioFlag(record, 'featured');
    final active = record.data.containsKey('active')
        ? studioFlag(record, 'active')
        : true;
    final nameBn = studioText(record, 'nameBn');
    final nameEn = studioText(record, 'nameEn');
    return Card(
      key: Key('category-${record.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioCover(
                  url: studioText(record, 'imageUrl'),
                  icon: Icons.category_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nameBn.isEmpty ? record.id : nameBn,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (nameEn.isNotEmpty)
                        Text(
                          nameEn,
                          style: const TextStyle(
                            color: AdminColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StudioBadge(studioText(record, 'slug'), color: AdminColors.purple),
                          StudioBadge(studioText(record, 'kind')),
                          if (featured)
                            const StudioBadge('Featured', color: AdminColors.amber),
                          if (archived)
                            const StudioBadge('Archived', color: AdminColors.coral),
                          if (!active)
                            const StudioBadge('Inactive', color: AdminColors.coral),
                          if (!published && !archived)
                            const StudioBadge('Draft'),
                        ],
                      ),
                    ],
                  ),
                ),
                StudioMoveButtons(
                  onMove: (delta) => widget.onMove(record, delta),
                  canMoveUp: index > 0 && widget.canWrite,
                  canMoveDown: index < items.length - 1 && widget.canWrite,
                ),
              ],
            ),
            const SizedBox(height: 4),
            StudioRowActions(
              record: record,
              published: published,
              featured: featured,
              archived: archived,
              canWrite: widget.canWrite,
              onPatch: widget.onPatch,
              onPreview: () => widget.onPreview(record),
              onEdit: () => widget.onEdit(record),
              onDelete: () => widget.onDelete(record),
            ),
          ],
        ),
      ),
    );
  }
}

class StudioSeriesTab extends StatefulWidget {
  const StudioSeriesTab({
    super.key,
    required this.records,
    required this.episodeCounts,
    required this.canWrite,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onPatch,
    required this.onMove,
    required this.onPreview,
    required this.onOpenEpisodes,
  });

  final List<ContentRecord> records;
  final Map<String, int> episodeCounts;
  final bool canWrite;
  final VoidCallback onCreate;
  final ValueChanged<ContentRecord> onEdit;
  final ValueChanged<ContentRecord> onDelete;
  final StudioRecordPatch onPatch;
  final StudioRecordMove onMove;
  final ValueChanged<ContentRecord> onPreview;
  final ValueChanged<ContentRecord> onOpenEpisodes;

  @override
  State<StudioSeriesTab> createState() => _StudioSeriesTabState();
}

class _StudioSeriesTabState extends State<StudioSeriesTab> {
  final _search = TextEditingController();
  String _status = 'all';
  String _access = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final items = widget.records.where((record) {
      final published = studioFlag(record, 'published');
      final archived = studioFlag(record, 'archived');
      if (_status == 'published' && !published) return false;
      if (_status == 'draft' && (published || archived)) return false;
      if (_status == 'archived' && !archived) return false;
      if (_status == 'featured' && !studioFlag(record, 'featured')) return false;
      final premiumOnly = studioFlag(record, 'premiumOnly');
      if (_access == 'free' && premiumOnly) return false;
      if (_access == 'premium' && !premiumOnly) return false;
      if (query.isEmpty) return true;
      return [
        studioText(record, 'titleBn'),
        studioText(record, 'titleEn'),
        studioText(record, 'narratorBn'),
        studioText(record, 'category'),
      ].any((value) => value.toLowerCase().contains(query));
    }).toList()
      ..sort((a, b) => studioInt(a, 'order').compareTo(studioInt(b, 'order')));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioToolbar(
          searchHint: 'সিরিজ খুঁজুন / Search series',
          searchController: _search,
          onSearchChanged: (_) => setState(() {}),
          filters: [
            StudioFilterDropdown(
              label: 'Status',
              value: _status,
              options: const {
                'all': 'All',
                'published': 'Published',
                'draft': 'Draft',
                'archived': 'Archived',
                'featured': 'Featured',
              },
              onChanged: (value) => setState(() => _status = value),
            ),
            StudioFilterDropdown(
              label: 'Access',
              value: _access,
              options: const {
                'all': 'All',
                'free': 'Free series',
                'premium': 'Premium series',
              },
              onChanged: (value) => setState(() => _access = value),
            ),
          ],
          onCreate: widget.canWrite ? widget.onCreate : null,
          createLabel: 'New series',
        ),
        const SizedBox(height: 8),
        Text(
          '${items.length} of ${widget.records.length} loaded series. '
          'Publishing a series also refreshes its episode count and total duration.',
          style: const TextStyle(color: AdminColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: items.isEmpty
              ? const StudioEmptyState(
                  title: 'No series yet',
                  body:
                      'Create a series, then add episodes inside it. Only published series appear in the app.',
                )
              : StudioList(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _card(items, index),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _card(List<ContentRecord> items, int index) {
    final record = items[index];
    final published = studioFlag(record, 'published');
    final archived = studioFlag(record, 'archived');
    final featured = studioFlag(record, 'featured');
    final premiumOnly = studioFlag(record, 'premiumOnly');
    final loadedEpisodes = widget.episodeCounts[record.id] ?? 0;
    final declaredEpisodes = studioInt(record, 'episodeCount');
    return Card(
      key: Key('series-${record.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioCover(
                  url: studioText(record, 'coverUrl'),
                  icon: Icons.library_music_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        studioText(record, 'titleBn').isEmpty
                            ? record.id
                            : studioText(record, 'titleBn'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        studioText(record, 'titleEn'),
                        style: const TextStyle(
                          color: AdminColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StudioBadge(studioText(record, 'category')),
                          StudioBadge(
                            premiumOnly ? 'Premium only' : 'Free access',
                            color: premiumOnly ? AdminColors.amber : AdminColors.green,
                          ),
                          StudioBadge(
                            '$loadedEpisodes loaded / $declaredEpisodes declared',
                            color: AdminColors.purple,
                          ),
                          StudioBadge(
                            studioDurationLabel(studioInt(record, 'totalDurationSeconds')),
                          ),
                          if (featured)
                            const StudioBadge('Featured', color: AdminColors.amber),
                          if (archived)
                            const StudioBadge('Archived', color: AdminColors.coral),
                          if (!published && !archived) const StudioBadge('Draft'),
                        ],
                      ),
                    ],
                  ),
                ),
                StudioMoveButtons(
                  onMove: (delta) => widget.onMove(record, delta),
                  canMoveUp: index > 0 && widget.canWrite,
                  canMoveDown: index < items.length - 1 && widget.canWrite,
                ),
              ],
            ),
            const SizedBox(height: 4),
            StudioRowActions(
              record: record,
              published: published,
              featured: featured,
              archived: archived,
              canWrite: widget.canWrite,
              onPatch: widget.onPatch,
              onPreview: () => widget.onPreview(record),
              onEdit: () => widget.onEdit(record),
              onDelete: () => widget.onDelete(record),
              extra: [
                TextButton.icon(
                  key: Key('series-episodes-${record.id}'),
                  onPressed: () => widget.onOpenEpisodes(record),
                  icon: const Icon(Icons.playlist_play, size: 18),
                  label: const Text('Episodes'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class StudioEpisodesTab extends StatefulWidget {
  const StudioEpisodesTab({
    super.key,
    required this.records,
    required this.series,
    required this.canWrite,
    required this.initialSeriesId,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onPatch,
    required this.onMoveto,
    required this.onBulk,
    required this.onPreview,
    required this.onPlay,
  });

  final List<ContentRecord> records;
  final List<ContentRecord> series;
  final bool canWrite;
  final String? initialSeriesId;
  final VoidCallback onCreate;
  final ValueChanged<ContentRecord> onEdit;
  final ValueChanged<ContentRecord> onDelete;
  final StudioRecordPatch onPatch;
  final StudioRecordMove onMoveto;
  final StudioBulkAction onBulk;
  final ValueChanged<ContentRecord> onPreview;
  final ValueChanged<ContentRecord> onPlay;

  @override
  State<StudioEpisodesTab> createState() => _StudioEpisodesTabState();
}

class _StudioEpisodesTabState extends State<StudioEpisodesTab> {
  final _search = TextEditingController();
  final _selected = <String>{};
  String _series = 'all';
  String _access = 'all';
  String _status = 'all';

  @override
  void initState() {
    super.initState();
    _series = widget.initialSeriesId ?? 'all';
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Map<String, String> get _seriesOptions {
    final options = <String, String>{'all': 'All series'};
    for (final record in widget.series) {
      final title = studioText(record, 'titleBn');
      options[record.id] = title.isEmpty ? record.id : title;
    }
    return options;
  }

  List<ContentRecord> get _visible {
    final query = _search.text.trim().toLowerCase();
    final items = widget.records.where((record) {
      if (_series != 'all' && studioText(record, 'seriesId') != _series) {
        return false;
      }
      final published = studioFlag(record, 'published');
      final archived = studioFlag(record, 'archived');
      if (_status == 'published' && !published) return false;
      if (_status == 'draft' && (published || archived)) return false;
      if (_status == 'archived' && !archived) return false;
      final isFree = studioFlag(record, 'isFree');
      if (_access == 'free' && !isFree) return false;
      if (_access == 'premium' && isFree) return false;
      if (query.isEmpty) return true;
      return [
        studioText(record, 'titleBn'),
        studioText(record, 'titleEn'),
        studioText(record, 'seriesId'),
      ].any((value) => value.toLowerCase().contains(query));
    }).toList()
      ..sort((a, b) {
        final seriesCompare =
            studioText(a, 'seriesId').compareTo(studioText(b, 'seriesId'));
        if (seriesCompare != 0) return seriesCompare;
        return studioInt(a, 'episodeNo').compareTo(studioInt(b, 'episodeNo'));
      });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _visible;
    final selectedRecords =
        items.where((record) => _selected.contains(record.id)).toList();
    final canReorder = widget.canWrite && _series != 'all';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioToolbar(
          searchHint: 'এপিসোড খুঁজুন / Search episodes',
          searchController: _search,
          onSearchChanged: (_) => setState(() {}),
          filters: [
            StudioFilterDropdown(
              label: 'Series',
              value: _series,
              options: _seriesOptions,
              onChanged: (value) => setState(() {
                _series = value;
                _selected.clear();
              }),
            ),
            StudioFilterDropdown(
              label: 'Access',
              value: _access,
              options: const {
                'all': 'All',
                'free': 'Free',
                'premium': 'Premium',
              },
              onChanged: (value) => setState(() => _access = value),
            ),
            StudioFilterDropdown(
              label: 'Status',
              value: _status,
              options: const {
                'all': 'All',
                'published': 'Published',
                'draft': 'Draft',
                'archived': 'Archived',
              },
              onChanged: (value) => setState(() => _status = value),
            ),
          ],
          onCreate: widget.canWrite ? widget.onCreate : null,
          createLabel: 'New episode',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${items.length} of ${widget.records.length} loaded episodes. '
              'Select rows for bulk publish.',
              style: const TextStyle(color: AdminColors.muted, fontSize: 11),
            ),
            if (items.isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  if (_selected.length == items.length) {
                    _selected.clear();
                  } else {
                    _selected
                      ..clear()
                      ..addAll(items.map((record) => record.id));
                  }
                }),
                child: Text(
                  _selected.length == items.length ? 'Clear selection' : 'Select all loaded',
                ),
              ),
          ],
        ),
        if (selectedRecords.isNotEmpty && widget.canWrite) ...[
          const SizedBox(height: 8),
          Card(
            color: AdminColors.elevated,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${selectedRecords.length} episode(s) selected',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  FilledButton.tonal(
                    key: const Key('studio-bulk-publish'),
                    onPressed: () => widget.onBulk(selectedRecords, true),
                    child: const Text('Publish selected'),
                  ),
                  OutlinedButton(
                    key: const Key('studio-bulk-unpublish'),
                    onPressed: () => widget.onBulk(selectedRecords, false),
                    child: const Text('Unpublish selected'),
                  ),
                  TextButton(
                    onPressed: () => setState(_selected.clear),
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: items.isEmpty
              ? const StudioEmptyState(
                  title: 'No episodes match this view',
                  body:
                      'Add an episode to a series, or clear the filters. Premium episodes never store a public audio file.',
                )
              : StudioList(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _card(items, index, canReorder),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _card(List<ContentRecord> items, int index, bool canReorder) {
    final record = items[index];
    final published = studioFlag(record, 'published');
    final archived = studioFlag(record, 'archived');
    final isFree = studioFlag(record, 'isFree');
    final audioUrl = studioText(record, 'audioUrl');
    final seriesTitle = _seriesOptions[studioText(record, 'seriesId')] ??
        studioText(record, 'seriesId');
    final selected = _selected.contains(record.id);
    return Card(
      key: Key('episode-${record.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: selected,
                  onChanged: widget.canWrite
                      ? (value) => setState(() {
                            if (value == true) {
                              _selected.add(record.id);
                            } else {
                              _selected.remove(record.id);
                            }
                          })
                      : null,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'EP ${studioInt(record, 'episodeNo')} · '
                        '${studioText(record, 'titleBn').isEmpty ? record.id : studioText(record, 'titleBn')}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${studioText(record, 'titleEn')} · $seriesTitle',
                        style: const TextStyle(
                          color: AdminColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StudioBadge(
                            isFree ? 'Free' : 'Premium',
                            color: isFree ? AdminColors.green : AdminColors.amber,
                          ),
                          StudioBadge(studioDurationLabel(studioInt(record, 'durationSeconds'))),
                          if (studioFlag(record, 'featured'))
                            const StudioBadge('Featured', color: AdminColors.amber),
                          if (archived)
                            const StudioBadge('Archived', color: AdminColors.coral),
                          if (!published && !archived) const StudioBadge('Draft'),
                        ],
                      ),
                    ],
                  ),
                ),
                if (canReorder)
                  StudioMoveButtons(
                    onMove: (delta) => widget.onMoveto(record, delta),
                    canMoveUp: index > 0,
                    canMoveDown: index < items.length - 1,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            StudioRowActions(
              record: record,
              published: published,
              featured: studioFlag(record, 'featured'),
              archived: archived,
              canWrite: widget.canWrite,
              onPatch: widget.onPatch,
              onPreview: () => widget.onPreview(record),
              onEdit: () => widget.onEdit(record),
              onDelete: () => widget.onDelete(record),
              extra: [
                IconButton(
                  tooltip: isFree && audioUrl.isNotEmpty
                      ? 'Play this episode'
                      : 'Premium audio is never exposed in the console',
                  visualDensity: VisualDensity.compact,
                  onPressed: isFree && audioUrl.isNotEmpty
                      ? () => widget.onPlay(record)
                      : null,
                  icon: const Icon(Icons.play_circle_outline, size: 22),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class StudioPlaylistsTab extends StatefulWidget {
  const StudioPlaylistsTab({
    super.key,
    required this.records,
    required this.canWrite,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onPatch,
    required this.onMove,
    required this.onPreview,
  });

  final List<ContentRecord> records;
  final bool canWrite;
  final VoidCallback onCreate;
  final ValueChanged<ContentRecord> onEdit;
  final ValueChanged<ContentRecord> onDelete;
  final StudioRecordPatch onPatch;
  final StudioRecordMove onMove;
  final ValueChanged<ContentRecord> onPreview;

  @override
  State<StudioPlaylistsTab> createState() => _StudioPlaylistsTabState();
}

class _StudioPlaylistsTabState extends State<StudioPlaylistsTab> {
  final _search = TextEditingController();
  String _status = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final items = widget.records.where((record) {
      final published = studioFlag(record, 'published');
      final archived = studioFlag(record, 'archived');
      if (_status == 'published' && !published) return false;
      if (_status == 'draft' && (published || archived)) return false;
      if (_status == 'archived' && !archived) return false;
      if (_status == 'featured' && !studioFlag(record, 'featured')) return false;
      if (query.isEmpty) return true;
      return [studioText(record, 'titleBn'), studioText(record, 'titleEn')]
          .any((value) => value.toLowerCase().contains(query));
    }).toList()
      ..sort((a, b) => studioInt(a, 'order').compareTo(studioInt(b, 'order')));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioToolbar(
          searchHint: 'প্লেলিস্ট খুঁজুন / Search playlists',
          searchController: _search,
          onSearchChanged: (_) => setState(() {}),
          filters: [
            StudioFilterDropdown(
              label: 'Status',
              value: _status,
              options: const {
                'all': 'All',
                'published': 'Published',
                'draft': 'Draft',
                'archived': 'Archived',
                'featured': 'Featured',
              },
              onChanged: (value) => setState(() => _status = value),
            ),
          ],
          onCreate: widget.canWrite ? widget.onCreate : null,
          createLabel: 'New playlist',
        ),
        const SizedBox(height: 8),
        Text(
          '${items.length} of ${widget.records.length} loaded playlists. '
          'Items are "track:<id>" or "episode:<id>" entries in playback order.',
          style: const TextStyle(color: AdminColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: items.isEmpty
              ? const StudioEmptyState(
                  title: 'No playlists yet',
                  body:
                      'Create a playlist and add existing tracks or episodes by ID. Published playlists are read by the app.',
                )
              : StudioList(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _card(items, index),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _card(List<ContentRecord> items, int index) {
    final record = items[index];
    final published = studioFlag(record, 'published');
    final archived = studioFlag(record, 'archived');
    final premiumOnly = studioFlag(record, 'premiumOnly');
    final itemsList = record.data['items'];
    final itemCount = itemsList is List ? itemsList.length : studioInt(record, 'itemCount');
    return Card(
      key: Key('playlist-${record.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioCover(
                  url: studioText(record, 'coverUrl'),
                  icon: Icons.queue_music_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        studioText(record, 'titleBn').isEmpty
                            ? record.id
                            : studioText(record, 'titleBn'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        studioText(record, 'titleEn'),
                        style: const TextStyle(
                          color: AdminColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StudioBadge('$itemCount items', color: AdminColors.purple),
                          if (premiumOnly)
                            const StudioBadge('Premium only', color: AdminColors.amber),
                          if (studioFlag(record, 'featured'))
                            const StudioBadge('Featured', color: AdminColors.amber),
                          if (archived)
                            const StudioBadge('Archived', color: AdminColors.coral),
                          if (!published && !archived) const StudioBadge('Draft'),
                        ],
                      ),
                    ],
                  ),
                ),
                StudioMoveButtons(
                  onMove: (delta) => widget.onMove(record, delta),
                  canMoveUp: index > 0 && widget.canWrite,
                  canMoveDown: index < items.length - 1 && widget.canWrite,
                ),
              ],
            ),
            const SizedBox(height: 4),
            StudioRowActions(
              record: record,
              published: published,
              featured: studioFlag(record, 'featured'),
              archived: archived,
              canWrite: widget.canWrite,
              onPatch: widget.onPatch,
              onPreview: () => widget.onPreview(record),
              onEdit: () => widget.onEdit(record),
              onDelete: () => widget.onDelete(record),
            ),
          ],
        ),
      ),
    );
  }
}

class StudioBannersTab extends StatefulWidget {
  const StudioBannersTab({
    super.key,
    required this.records,
    required this.canWrite,
    required this.onCreate,
    required this.onEdit,
    required this.onDelete,
    required this.onPatch,
    required this.onMove,
    required this.onPreview,
  });

  final List<ContentRecord> records;
  final bool canWrite;
  final VoidCallback onCreate;
  final ValueChanged<ContentRecord> onEdit;
  final ValueChanged<ContentRecord> onDelete;
  final StudioRecordPatch onPatch;
  final StudioRecordMove onMove;
  final ValueChanged<ContentRecord> onPreview;

  @override
  State<StudioBannersTab> createState() => _StudioBannersTabState();
}

class _StudioBannersTabState extends State<StudioBannersTab> {
  final _search = TextEditingController();
  String _status = 'all';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final items = widget.records.where((record) {
      final published = studioFlag(record, 'published');
      final archived = studioFlag(record, 'archived');
      if (_status == 'published' && !published) return false;
      if (_status == 'draft' && (published || archived)) return false;
      if (_status == 'archived' && !archived) return false;
      if (query.isEmpty) return true;
      return [
        studioText(record, 'titleBn'),
        studioText(record, 'titleEn'),
        studioText(record, 'actionRoute'),
      ].any((value) => value.toLowerCase().contains(query));
    }).toList()
      ..sort((a, b) => studioInt(a, 'order').compareTo(studioInt(b, 'order')));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioToolbar(
          searchHint: 'ব্যানার খুঁজুন / Search banners',
          searchController: _search,
          onSearchChanged: (_) => setState(() {}),
          filters: [
            StudioFilterDropdown(
              label: 'Status',
              value: _status,
              options: const {
                'all': 'All',
                'published': 'Published',
                'draft': 'Draft',
                'archived': 'Archived',
              },
              onChanged: (value) => setState(() => _status = value),
            ),
          ],
          onCreate: widget.canWrite ? widget.onCreate : null,
          createLabel: 'New banner',
        ),
        const SizedBox(height: 8),
        Text(
          '${items.length} of ${widget.records.length} loaded banners. '
          'A banner is public only when it is published, inside its schedule, and not archived.',
          style: const TextStyle(color: AdminColors.muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: items.isEmpty
              ? const StudioEmptyState(
                  title: 'No banners yet',
                  body: 'Upload a banner image, set a destination and publish it when ready.',
                )
              : StudioList(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _card(items, index),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _card(List<ContentRecord> items, int index) {
    final record = items[index];
    final published = studioFlag(record, 'published');
    final archived = studioFlag(record, 'archived');
    final start = studioDate(record, 'startAt');
    final end = studioDate(record, 'endAt');
    return Card(
      key: Key('banner-${record.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioCover(
                  url: studioText(record, 'imageUrl'),
                  icon: Icons.campaign_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        studioText(record, 'titleBn').isEmpty
                            ? record.id
                            : studioText(record, 'titleBn'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        studioText(record, 'titleEn'),
                        style: const TextStyle(
                          color: AdminColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StudioBadge(studioText(record, 'actionRoute'), color: AdminColors.purple),
                          if (studioText(record, 'destinationId').isNotEmpty)
                            StudioBadge('→ ${studioText(record, 'destinationId')}'),
                          StudioBadge('${studioDateLabel(start)} → ${studioDateLabel(end)}'),
                          if (archived)
                            const StudioBadge('Archived', color: AdminColors.coral),
                          if (!published && !archived) const StudioBadge('Draft'),
                        ],
                      ),
                    ],
                  ),
                ),
                StudioMoveButtons(
                  onMove: (delta) => widget.onMove(record, delta),
                  canMoveUp: index > 0 && widget.canWrite,
                  canMoveDown: index < items.length - 1 && widget.canWrite,
                ),
              ],
            ),
            const SizedBox(height: 4),
            StudioRowActions(
              record: record,
              published: published,
              featured: false,
              archived: archived,
              canWrite: widget.canWrite,
              canFeature: false,
              onPatch: widget.onPatch,
              onPreview: () => widget.onPreview(record),
              onEdit: () => widget.onEdit(record),
              onDelete: () => widget.onDelete(record),
            ),
          ],
        ),
      ),
    );
  }
}
