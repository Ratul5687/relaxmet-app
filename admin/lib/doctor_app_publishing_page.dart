// Doctor App Publishing: the single place where the official RelaxMet Doctor
// APK is uploaded, reviewed, published and unpublished.
//
// The public download page never hardcodes a version or an APK URL: it reads
// the same `doctorAppReleases` collection and asks the Worker for the file of
// the release that is published right now. Drafts are therefore invisible and
// undownloadable, and re-publishing an older release is a one-click rollback.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'auth.dart';
import 'content_schema.dart';
import 'doctor_apk_uploader.dart';
import 'media_service.dart';
import 'worker_media.dart';

const doctorReleaseSchema = ContentSchema(
  id: 'doctorAppReleases',
  collection: 'doctorAppReleases',
  title: 'Doctor App releases',
  description: 'Metadata for the official Doctor APK. The binary is stored by '
      'the RelaxMet Worker and is served only while a release is published.',
  icon: Icons.system_update_alt_rounded,
  readRoles: <AdminRole>[AdminRole.contentAdmin],
  writeRoles: <AdminRole>[AdminRole.contentAdmin],
  titleField: 'versionName',
  subtitleFields: <String>['versionCode', 'published'],
  searchFields: <String>['versionName', 'notesBn', 'notesEn'],
  fields: <FieldSpec>[
    FieldSpec('versionName', 'Version name', required: true, help: 'Example: 0.1.0'),
    FieldSpec('versionCode', 'Version code', kind: FieldKind.integer, minimum: 1, defaultValue: 1),
    FieldSpec('fileSizeBytes', 'APK file size (bytes)', kind: FieldKind.integer, minimum: 0, defaultValue: 0),
    FieldSpec('fileName', 'APK file name'),
    FieldSpec('assetKey', 'Private storage key (assigned by the upload server)'),
    FieldSpec('sha256', 'SHA-256 checksum'),
    FieldSpec('minSdk', 'Minimum Android API level', kind: FieldKind.integer, minimum: 0, defaultValue: 23),
    FieldSpec('releaseDate', 'Release date', kind: FieldKind.timestamp),
    FieldSpec('notesBn', 'Release notes (Bangla)', kind: FieldKind.multiline),
    FieldSpec('notesEn', 'Release notes (English)', kind: FieldKind.multiline),
    FieldSpec('published', 'Published on the download website', kind: FieldKind.boolean, defaultValue: false),
  ],
);

class DoctorAppPublishingPage extends StatefulWidget {
  const DoctorAppPublishingPage({super.key});

  @override
  State<DoctorAppPublishingPage> createState() =>
      _DoctorAppPublishingPageState();
}

class _DoctorAppPublishingPageState extends State<DoctorAppPublishingPage> {
  static const downloadSiteUrl = 'https://relaxmet-doctor.web.app';

  final _versionName = TextEditingController();
  final _versionCode = TextEditingController(text: '1');
  final _minSdk = TextEditingController(text: '23');
  final _notesBn = TextEditingController();
  final _notesEn = TextEditingController();

  late final DoctorApkUploader _uploader = DoctorApkUploader(
    baseUrl: DoctorApkUploader.defaultBaseUrl,
    idTokenProvider: currentFirebaseIdToken,
  );

  PickedMedia? _picked;
  bool _busy = false;
  double _progress = 0;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _versionName.dispose();
    _versionCode.dispose();
    _minSdk.dispose();
    _notesBn.dispose();
    _notesEn.dispose();
    super.dispose();
  }

  String _downloadUrl(String releaseId) =>
      '${DoctorApkUploader.defaultBaseUrl}/v1/doctor-app/download?releaseId=$releaseId';

  String _bytes(int value) {
    if (value <= 0) return '—';
    final mb = value / (1024 * 1024);
    return '${mb.toStringAsFixed(2)} MB · ${_thousands(value)} bytes';
  }

  String _thousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i += 1) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  String _date(Object? value) {
    if (value is DateTime) {
      final local = value.toLocal();
      final month = local.month.toString().padLeft(2, '0');
      final day = local.day.toString().padLeft(2, '0');
      return '${local.year}-$month-$day';
    }
    return '—';
  }

  int _asInt(Object? value) => value is int ? value : 0;

  Future<void> _pickFile() async {
    try {
      final picked = await context.read<MediaPicker>().pick(MediaKind.apk);
      if (picked == null) return;
      setState(() {
        _picked = picked;
        _error = null;
      });
    } on MediaValidationException catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'The file could not be selected: $error');
    }
  }

  Future<void> _uploadDraft() async {
    final session = context.read<AdminSession>();
    final repository = context.read<AdminRepository>();
    final actorUid = session.account?.uid;
    final versionName = _versionName.text.trim();
    final versionCode = int.tryParse(_versionCode.text.trim());
    final minSdk = int.tryParse(_minSdk.text.trim()) ?? 23;
    final file = _picked;

    if (actorUid == null) {
      setState(() => _error = 'Your admin session is not available.');
      return;
    }
    if (versionName.isEmpty) {
      setState(() => _error = 'Enter the version name, for example 0.2.0.');
      return;
    }
    if (versionCode == null || versionCode < 1) {
      setState(() => _error = 'Enter a version code of 1 or higher.');
      return;
    }
    if (file == null) {
      setState(() => _error = 'Select the Doctor APK file first.');
      return;
    }

    setState(() {
      _busy = true;
      _progress = 0;
      _error = null;
      _notice = null;
    });
    try {
      final documentId = repository.newDocumentId('doctorAppReleases');
      final uploaded = await _uploader.upload(
        releaseId: documentId,
        file: file,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      await repository.saveContent(
        ContentWrite(
          schema: doctorReleaseSchema,
          documentId: documentId,
          values: <String, dynamic>{
            'versionName': versionName,
            'versionCode': versionCode,
            'fileSizeBytes': uploaded.size,
            'fileName': uploaded.name,
            'assetKey': uploaded.key,
            'sha256': uploaded.sha256,
            'minSdk': minSdk,
            'notesBn': _notesBn.text.trim(),
            'notesEn': _notesEn.text.trim(),
            'releaseDate': DateTime.now(),
            'published': false,
          },
          actorUid: actorUid,
          roles: session.roles,
          isNew: true,
        ),
      );
      if (!mounted) return;
      setState(() {
        _picked = null;
        _versionName.clear();
        _versionCode.text = '${versionCode + 1}';
        _notesBn.clear();
        _notesEn.clear();
        _notice = 'Draft $versionName was uploaded. Preview it, then publish it '
            'to make it the download on the official page.';
      });
    } on MediaValidationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'The release could not be saved: $error');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = 0;
        });
      }
    }
  }

  Future<void> _setPublished(ContentRecord record, bool published) async {
    final session = context.read<AdminSession>();
    final repository = context.read<AdminRepository>();
    final actorUid = session.account?.uid;
    if (actorUid == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await repository.patchContent(
        schema: doctorReleaseSchema,
        documentId: record.id,
        patch: <String, dynamic>{'published': published},
        actorUid: actorUid,
        roles: session.roles,
      );
      if (!mounted) return;
      setState(() {
        _notice = published
            ? 'v${record.data['versionName']} is live on the Doctor download page.'
            : 'v${record.data['versionName']} is unpublished and no longer downloadable.';
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'The release could not be updated: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _preview(ContentRecord record) async {
    final data = record.data;
    final published = data['published'] == true;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Preview v${data['versionName']}'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _previewRow('Version code', '${data['versionCode']}'),
                _previewRow('Uploaded APK', '${data['fileName'] ?? '—'}'),
                _previewRow('File size', _bytes(_asInt(data['fileSizeBytes']))),
                _previewRow('Release date', _date(data['releaseDate'])),
                _previewRow('Minimum Android API', '${data['minSdk'] ?? '—'}'),
                _previewRow('SHA-256', '${data['sha256'] ?? '—'}'),
                _previewRow('Status', published ? 'Published' : 'Draft — not public'),
                _previewRow(
                  'Download link',
                  published ? _downloadUrl(record.id) : 'Available only after publishing',
                ),
                if ((data['notesBn'] as String? ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Release notes (Bangla)', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${data['notesBn']}'),
                ],
                if ((data['notesEn'] as String? ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Release notes (English)', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${data['notesEn']}'),
                ],
                const SizedBox(height: 14),
                const Text(
                  'Draft releases never appear on the public website and their APK cannot be downloaded until you publish them.',
                  style: TextStyle(color: AdminColors.muted, fontSize: 12, height: 1.4),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          if (!published)
            FilledButton(
              key: const Key('doctor-release-publish-from-preview'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _setPublished(record, true);
              },
              child: const Text('Publish this release'),
            ),
        ],
      ),
    );
  }

  Widget _previewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(label, style: const TextStyle(color: AdminColors.muted, fontSize: 12)),
          ),
          Expanded(
            child: SelectableText(value, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<AdminRepository>();
    final session = context.watch<AdminSession>();
    final canWrite = session.roles.contains(AdminRole.superAdmin) ||
        session.roles.contains(AdminRole.contentAdmin);
    return StreamBuilder<ContentList>(
      stream: repository.watchCollection(doctorReleaseSchema),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Doctor releases could not be loaded: ${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final releases = [...snapshot.data!.records]..sort(
            (a, b) => _asInt(b.data['versionCode'])
                .compareTo(_asInt(a.data['versionCode'])),
          );
        final published = releases
            .where((release) => release.data['published'] == true)
            .fold<ContentRecord?>(null, (best, release) {
          if (best == null) return release;
          return _asInt(release.data['versionCode']) >
                  _asInt(best.data['versionCode'])
              ? release
              : best;
        });
        return ListView(
          key: const Key('doctor-app-publishing-page'),
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Doctor App Publishing',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Upload the official RelaxMet Doctor APK, review it, then publish. '
              'The download website always shows the highest-numbered published '
              'release, so a newer publish replaces the old download without '
              'changing any link.',
              style: TextStyle(color: AdminColors.muted, height: 1.45),
            ),
            const SizedBox(height: 18),
            if (_error != null) ...[
              Text(
                _error!,
                key: const Key('doctor-release-error'),
                style: const TextStyle(color: AdminColors.amber, fontSize: 13),
              ),
              const SizedBox(height: 10),
            ],
            if (_notice != null) ...[
              Text(
                _notice!,
                key: const Key('doctor-release-notice'),
                style: const TextStyle(color: AdminColors.cyan, fontSize: 13),
              ),
              const SizedBox(height: 10),
            ],
            _statusCard(published),
            const SizedBox(height: 18),
            if (canWrite) _uploadCard() else _readOnlyNotice(),
            const SizedBox(height: 18),
            Row(
              children: [
                const Text(
                  'Releases',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 10),
                Chip(
                  backgroundColor: AdminColors.cyan.withValues(alpha: 0.12),
                  label: Text(
                    '${releases.length} total',
                    style: const TextStyle(color: AdminColors.cyan, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (releases.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No Doctor release has been uploaded yet. Upload the verified '
                    'APK to create the first draft.',
                  ),
                ),
              ),
            ...releases.map(
              (release) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _releaseCard(release, canWrite),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statusCard(ContentRecord? published) {
    if (published == null) {
      return Card(
        key: const Key('doctor-release-status-empty'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'No release is published',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'The public page shows a “coming soon” state until a release is '
                'published. Uploaded drafts are never visible to visitors.',
                style: TextStyle(color: AdminColors.muted, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }
    final data = published.data;
    return Card(
      key: const Key('doctor-release-status-published'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AdminColors.cyan, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Currently published: v${data['versionName']} '
                  '(code ${data['versionCode']})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_bytes(_asInt(data['fileSizeBytes']))} · released ${_date(data['releaseDate'])}',
              style: const TextStyle(color: AdminColors.muted),
            ),
            const SizedBox(height: 12),
            SelectableText(
              _downloadUrl(published.id),
              style: const TextStyle(fontSize: 12, color: AdminColors.cyan),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('doctor-release-copy-link'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _downloadUrl(published.id)));
                    if (!mounted) return;
                    setState(() => _notice = 'Direct APK link copied.');
                  },
                  icon: const Icon(Icons.link_rounded, size: 16),
                  label: const Text('Copy direct APK link'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(const ClipboardData(text: downloadSiteUrl));
                    if (!mounted) return;
                    setState(() => _notice = 'Download page URL copied.');
                  },
                  icon: const Icon(Icons.public_rounded, size: 16),
                  label: const Text('Copy download page URL'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _readOnlyNotice() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Text(
          'Your role can review releases but cannot upload or publish them. '
          'Only a super admin or a content admin can change Doctor releases.',
        ),
      ),
    );
  }

  Widget _uploadCard() {
    return Card(
      key: const Key('doctor-release-upload-card'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Upload a new release',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'APK only, up to 24 MiB. The file is validated, stored privately '
              'and checksummed before the draft is created.',
              style: TextStyle(color: AdminColors.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 620;
                final fields = <Widget>[
                  _field(_versionName, 'Version name', 'Example: 0.2.0',
                      key: const Key('doctor-release-version-name')),
                  _field(_versionCode, 'Version code', 'Integer, must increase',
                      key: const Key('doctor-release-version-code'),
                      keyboardType: TextInputType.number),
                  _field(_minSdk, 'Minimum Android API', 'For example 23',
                      key: const Key('doctor-release-min-sdk'),
                      keyboardType: TextInputType.number),
                ];
                if (!wide) {
                  return Column(
                    children: [
                      for (final field in fields)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: field,
                        ),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final field in fields)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: field,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            _field(_notesBn, 'Release notes (Bangla)', 'What changed in this build?',
                key: const Key('doctor-release-notes-bn'), lines: 2),
            const SizedBox(height: 10),
            _field(_notesEn, 'Release notes (English)', 'Optional English notes',
                key: const Key('doctor-release-notes-en'), lines: 2),
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton.icon(
                  key: const Key('doctor-release-pick-apk'),
                  onPressed: _busy ? null : _pickFile,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Select APK'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _picked == null
                        ? 'No file selected'
                        : '${_picked!.name} · ${_bytes(_picked!.bytes.length)}',
                    key: const Key('doctor-release-selected-file'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_busy)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(value: _progress == 0 ? null : _progress),
                  const SizedBox(height: 6),
                  Text(
                    _progress > 0
                        ? 'Uploading ${(_progress * 100).toStringAsFixed(0)}%'
                        : 'Working…',
                    style: const TextStyle(color: AdminColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            FilledButton.icon(
              key: const Key('doctor-release-upload'),
              onPressed: _busy ? null : _uploadDraft,
              icon: const Icon(Icons.cloud_upload_rounded, size: 18),
              label: const Text('Upload as draft'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    Key? key,
    int lines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      key: key,
      controller: controller,
      minLines: lines,
      maxLines: lines,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }

  Widget _releaseCard(ContentRecord record, bool canWrite) {
    final data = record.data;
    final published = data['published'] == true;
    final notes = (data['notesBn'] as String? ?? '').isNotEmpty
        ? data['notesBn'] as String
        : (data['notesEn'] as String? ?? '');
    return Card(
      key: Key('doctor-release-${record.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'v${data['versionName']} (code ${data['versionCode']})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Chip(
                  backgroundColor: (published
                          ? AdminColors.cyan
                          : AdminColors.muted)
                      .withValues(alpha: 0.14),
                  label: Text(
                    published ? 'Published' : 'Draft',
                    style: TextStyle(
                      color: published ? AdminColors.cyan : AdminColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${_bytes(_asInt(data['fileSizeBytes']))} · ${_date(data['releaseDate'])}'
              '${(data['sha256'] as String? ?? '').isNotEmpty ? ' · sha256 ${(data['sha256'] as String).substring(0, 12)}…' : ''}',
              style: const TextStyle(color: AdminColors.muted, fontSize: 12),
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(notes, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: Key('doctor-release-preview-${record.id}'),
                  onPressed: _busy ? null : () => _preview(record),
                  child: const Text('Preview'),
                ),
                if (canWrite)
                  published
                      ? TextButton(
                          key: Key('doctor-release-unpublish-${record.id}'),
                          onPressed: _busy ? null : () => _setPublished(record, false),
                          child: const Text('Unpublish'),
                        )
                      : FilledButton(
                          key: Key('doctor-release-publish-${record.id}'),
                          onPressed: _busy ? null : () => _setPublished(record, true),
                          child: const Text('Publish'),
                        ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
