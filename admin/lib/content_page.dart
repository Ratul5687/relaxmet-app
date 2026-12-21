// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'content_form.dart';
import 'content_schema.dart';

class ContentPage extends StatefulWidget {
  const ContentPage({super.key, required this.schema});

  final ContentSchema schema;

  @override
  State<ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<ContentPage> {
  final _search = TextEditingController();
  Stream<ContentList>? _stream;

  ContentSchema get _schema => widget.schema;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream ??= context.read<AdminRepository>().watchCollection(_schema);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final canCreate = _schema.canCreate(session.roles);
    final canWrite = _schema.canWrite(session.roles);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _schema.title,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _schema.description,
                      style: const TextStyle(
                        color: AdminColors.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (canCreate)
                FilledButton.icon(
                  key: Key('create-${_schema.id}'),
                  onPressed: () => _openEditor(null),
                  icon: const Icon(Icons.add),
                  label: const Text('Create record'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (!canWrite)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Read-only for your current role.',
                key: Key('role-read-only'),
                style: TextStyle(
                  color: AdminColors.amber,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          TextField(
            key: const Key('content-search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Search loaded records',
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: StreamBuilder<ContentList>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _ContentError(
                    error: snapshot.error.toString(),
                    onRetry: _retry,
                  );
                }
                final result = snapshot.data;
                if (result == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final query = _search.text.trim().toLowerCase();
                final records = result.records.where((record) {
                  if (query.isEmpty) return true;
                  return _schema.searchFields.any((field) {
                    return (record.data[field] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains(query);
                  });
                }).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'Loaded ${result.records.length} record(s), query limit ${_schema.listLimit}. '
                        '${result.isFromCache ? 'Firestore cache; awaiting server confirmation.' : 'Server/cache snapshot received.'} '
                        'This list is not an aggregate total.',
                        style: const TextStyle(
                          color: AdminColors.muted,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ),
                    Expanded(
                      child: records.isEmpty
                          ? _EmptyContent(
                              searched: query.isNotEmpty,
                              collectionEmpty: result.records.isEmpty,
                            )
                          : ListView.separated(
                              key: Key('list-${_schema.id}'),
                              itemCount: records.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final record = records[index];
                                return _RecordCard(
                                  schema: _schema,
                                  record: record,
                                  canWrite: canWrite,
                                  onOpen: () => _openEditor(record),
                                  onDelete: _schema.canDelete(session.roles)
                                      ? () => _confirmDelete(record)
                                      : null,
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _retry() {
    setState(() {
      _stream = context.read<AdminRepository>().watchCollection(_schema);
    });
  }

  Future<void> _openEditor(ContentRecord? record) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ContentEditorDialog(schema: _schema, record: record),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('save-success'),
          content: Text(
            '${_schema.title} and its audit log were committed successfully.',
          ),
        ),
      );
    }
  }
  Future<void> _confirmDelete(ContentRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${_schema.title}?'),
        content: Text(
          'Record "${record.id}" will be permanently removed from Firestore. '
          'This cannot be undone. Published website content disappears immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<AdminRepository>().deleteContent(
        schema: _schema,
        documentId: record.id,
        roles: context.read<AdminSession>().roles,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted ${record.id}.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $error')),
        );
      }
    }
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.schema,
    required this.record,
    required this.canWrite,
    required this.onOpen,
    this.onDelete,
  });

  final ContentSchema schema;
  final ContentRecord record;
  final bool canWrite;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final title = record.data[schema.titleField]?.toString();
    final subtitle = schema.subtitleFields
        .map((key) => record.data[key])
        .where((value) => value != null && value.toString().isNotEmpty)
        .map((value) => value.toString())
        .join(' · ');
    return Card(
      child: ListTile(
        key: Key('record-${record.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AdminColors.elevated,
          child: Icon(schema.icon, color: AdminColors.cyan, size: 20),
        ),
        title: Text(
          title == null || title.isEmpty ? record.id : title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [if (subtitle.isNotEmpty) subtitle, 'ID: ${record.id}'].join('\n'),
          style: const TextStyle(color: AdminColors.muted, height: 1.45),
        ),
        trailing: Wrap(
          spacing: 5,
          children: [
            if (record.data['published'] == true)
              const Chip(
                label: Text('Published'),
                visualDensity: VisualDensity.compact,
              ),
            if (record.data['isPublic'] == true)
              const Chip(
                label: Text('Public'),
                visualDensity: VisualDensity.compact,
              ),
            if (record.data['active'] == false)
              const Chip(
                label: Text('Inactive'),
                visualDensity: VisualDensity.compact,
              ),
            if (onDelete != null)
              IconButton(
                key: Key('delete-${record.id}'),
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: AdminColors.coral),
              ),
            IconButton(
              key: Key('edit-${record.id}'),
              tooltip: canWrite ? 'Edit' : 'View',
              onPressed: onOpen,
              icon: Icon(
                canWrite ? Icons.edit_outlined : Icons.visibility_outlined,
              ),
            ),
          ],
        ),
        onTap: onOpen,
      ),
    );
  }
}

class _EmptyContent extends StatelessWidget {
  const _EmptyContent({required this.searched, required this.collectionEmpty});

  final bool searched;
  final bool collectionEmpty;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        key: const Key('content-empty'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inbox_outlined,
                size: 40,
                color: AdminColors.muted,
              ),
              const SizedBox(height: 10),
              Text(
                searched
                    ? 'No loaded records match this search.'
                    : collectionEmpty
                    ? 'No records were returned by Firestore.'
                    : 'No records to display.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContentError extends StatelessWidget {
  const _ContentError({required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        key: const Key('content-error'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AdminColors.coral),
              const SizedBox(height: 8),
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
