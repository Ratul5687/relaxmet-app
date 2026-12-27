import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin_repository.dart';
import 'app_theme.dart';
import 'audio_probe.dart';
import 'auth.dart';
import 'content_schema.dart';
import 'media_service.dart';

class ContentEditorDialog extends StatefulWidget {
  const ContentEditorDialog({
    super.key,
    required this.schema,
    required this.record,
  });

  final ContentSchema schema;
  final ContentRecord? record;

  @override
  State<ContentEditorDialog> createState() => _ContentEditorDialogState();
}

class _ContentEditorDialogState extends State<ContentEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _booleans = <String, bool>{};
  final _selections = <String, String?>{};
  final _dates = <String, DateTime?>{};
  final _pendingUploads = <String, PickedMedia>{};
  late final TextEditingController _documentId;
  bool _busy = false;
  double? _uploadProgress;
  String? _uploadNotice;
  String? _error;

  ContentSchema get _schema => widget.schema;
  bool get _isNew => widget.record == null;

  @override
  void initState() {
    super.initState();
    _documentId = TextEditingController(text: widget.record?.id ?? '');
    for (final field in _schema.fields) {
      final value = widget.record?.data[field.key] ?? field.defaultValue;
      switch (field.kind) {
        case FieldKind.boolean:
          _booleans[field.key] = value == true;
        case FieldKind.select:
          _selections[field.key] = value?.toString();
        case FieldKind.timestamp:
          _dates[field.key] = value is DateTime ? value : null;
        case FieldKind.text:
        case FieldKind.multiline:
        case FieldKind.integer:
        case FieldKind.image:
        case FieldKind.audio:
        case FieldKind.video:
        case FieldKind.document:
          _controllers[field.key] = TextEditingController(
            text: value?.toString() ?? '',
          );
        case FieldKind.json:
          _controllers[field.key] = TextEditingController(
            text: value == null
                ? ''
                : const JsonEncoder.withIndent('  ').convert(value),
          );
      }
    }
  }

  @override
  void dispose() {
    _documentId.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final canWrite = _schema.canWrite(session.roles);
    final height = math.min(820.0, MediaQuery.sizeOf(context).height - 24);
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        backgroundColor: AdminColors.card,
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: SizedBox(
            height: height,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isNew
                                  ? 'New ${_schema.title}'
                                  : canWrite
                                  ? 'Edit ${_schema.title}'
                                  : 'View ${_schema.title}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (!_isNew)
                              Text(
                                widget.record!.id,
                                style: const TextStyle(
                                  color: AdminColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                if (_busy) LinearProgressIndicator(minHeight: 2, value: _uploadProgress),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 8,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_schema.documentIdRequired || !_isNew) ...[
                            TextFormField(
                              key: const Key('field-document-id'),
                              controller: _documentId,
                              enabled: _isNew && canWrite && !_busy,
                              decoration: InputDecoration(
                                labelText: _isNew
                                    ? _schema.documentIdLabel
                                    : 'Document ID',
                              ),
                              validator: (value) {
                                if (!_schema.documentIdRequired) return null;
                                final id = value?.trim() ?? '';
                                if (id.isEmpty) {
                                  return '${_schema.documentIdLabel} is required.';
                                }
                                if (id.contains('/')) {
                                  return 'Document ID cannot contain a slash.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          ..._schema.fields
                              .where(
                                (field) => field.key != _schema.documentIdField,
                              )
                              .map(
                                (field) => Padding(
                                  padding: const EdgeInsets.only(bottom: 15),
                                  child: _buildField(field, session.roles),
                                ),
                              ),
                          if (_uploadNotice != null)
                            Container(
                              key: const Key('editor-upload-notice'),
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AdminColors.cyan.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  if (_busy)
                                    const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.cloud_done_outlined,
                                      size: 18,
                                      color: AdminColors.cyan,
                                    ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _uploadProgress == null
                                          ? _uploadNotice!
                                          : '${_uploadNotice!} ${(_uploadProgress! * 100).round()}%',
                                      style: const TextStyle(height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (_error != null)
                            Container(
                              key: const Key('editor-error'),
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AdminColors.coral.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: AdminColors.coral,
                                ),
                              ),
                            ),
                          const Text(
                            'Writes commit atomically with an audit log. Use active/published controls to deactivate content; records are not destructively deleted.',
                            style: TextStyle(
                              color: AdminColors.muted,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: AdminColors.navy,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                        child: const Text('Close'),
                      ),
                      const SizedBox(width: 8),
                      if (canWrite)
                        FilledButton.icon(
                          key: const Key('save-content'),
                          onPressed: _busy ? null : _save,
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(_busy ? 'Committing…' : 'Save changes'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(FieldSpec field, Set<AdminRole> roles) {
    final enabled = _schema.canEditField(field, roles) && !_busy;
    if (field.kind == FieldKind.boolean) {
      return SwitchListTile(
        key: Key('field-${field.key}'),
        value: _booleans[field.key] ?? false,
        onChanged: enabled
            ? (value) => setState(() => _booleans[field.key] = value)
            : null,
        title: Text(field.label),
        subtitle: field.help == null ? null : Text(field.help!),
        contentPadding: EdgeInsets.zero,
      );
    }
    if (field.kind == FieldKind.select) {
      final current = _selections[field.key];
      final options = <String>{...field.options, ?current};
      return DropdownButtonFormField<String>(
        key: Key('field-${field.key}'),
        initialValue: current,
        decoration: InputDecoration(
          labelText: field.required ? '${field.label} *' : field.label,
          helperText: field.help,
        ),
        items: options
            .map(
              (option) =>
                  DropdownMenuItem<String>(value: option, child: Text(option)),
            )
            .toList(),
        onChanged: enabled
            ? (value) => setState(() => _selections[field.key] = value)
            : null,
        validator: (value) {
          if (field.required && (value == null || value.isEmpty)) {
            return '${field.label} is required.';
          }
          if (value != null &&
              field.options.isNotEmpty &&
              !field.options.contains(value)) {
            return '${field.label} has an unsupported value.';
          }
          return null;
        },
      );
    }
    if (field.kind == FieldKind.timestamp) {
      return FormField<DateTime>(
        key: Key('field-${field.key}'),
        initialValue: _dates[field.key],
        validator: (_) => field.required && _dates[field.key] == null
            ? '${field.label} is required.'
            : null,
        builder: (state) {
          final value = _dates[field.key];
          return InputDecorator(
            decoration: InputDecoration(
              labelText: field.required ? '${field.label} *' : field.label,
              errorText: state.errorText,
              helperText: field.help,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value == null
                        ? 'Not set'
                        : value.toLocal().toString().substring(0, 16),
                  ),
                ),
                TextButton.icon(
                  onPressed: enabled ? () => _pickDate(field) : null,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: const Text('Choose'),
                ),
                if (value != null && enabled)
                  IconButton(
                    tooltip: 'Clear date',
                    onPressed: () => setState(() {
                      _dates[field.key] = null;
                      state.didChange(null);
                    }),
                    icon: const Icon(Icons.clear, size: 18),
                  ),
              ],
            ),
          );
        },
      );
    }

    final media = field.isMedia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: Key('field-${field.key}'),
          controller: _controllers[field.key],
          enabled: enabled,
          keyboardType: field.kind == FieldKind.integer
              ? TextInputType.number
              : TextInputType.text,
          maxLines: field.kind == FieldKind.multiline
              ? 4
              : field.kind == FieldKind.json
              ? 7
              : 1,
          decoration: InputDecoration(
            labelText: field.required ? '${field.label} *' : field.label,
            helperText:
                field.help ??
                (media
                    ? 'Existing HTTPS URL, or choose a validated public file below.'
                    : null),
            alignLabelWithHint: true,
          ),
          validator: (value) => _validateTextField(field, value),
        ),
        if (media) ...[
          const SizedBox(height: 9),
          if (field.kind == FieldKind.image && _previewUrl(field) != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    _previewUrl(field)!,
                    key: Key('image-preview-${field.key}'),
                    width: 96,
                    height: 96,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 96,
                      height: 96,
                      color: AdminColors.elevated,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: AdminColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                key: Key('upload-${field.key}'),
                onPressed: enabled ? () => _pickMedia(field) : null,
                icon: const Icon(Icons.upload_file_outlined, size: 18),
                label: Text(
                  _pendingUploads[field.key] == null
                      ? 'Choose ${field.kind.name}'
                      : 'Replace ${field.kind.name}',
                ),
              ),
              if (_pendingUploads[field.key] != null)
                Text(
                  '${_pendingUploads[field.key]!.name} · ${_formatBytes(_pendingUploads[field.key]!.bytes.length)}',
                  style: const TextStyle(color: AdminColors.cyan, fontSize: 12),
                )
              else if (_previewUrl(field) != null)
                TextButton.icon(
                  key: Key('preview-${field.key}'),
                  onPressed: () => _openPreview(field),
                  icon: const Icon(Icons.play_circle_outline, size: 18),
                  label: Text(
                    field.kind == FieldKind.audio
                        ? 'Preview audio'
                        : 'View file',
                  ),
                ),
              if (enabled &&
                  (_pendingUploads.containsKey(field.key) ||
                      (_controllers[field.key]?.text.trim().isNotEmpty ??
                          false)))
                TextButton.icon(
                  key: Key('remove-${field.key}'),
                  onPressed: () => _removeMedia(field),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Remove'),
                ),
              if (_isPremiumEpisodeAudio(field))
                const Text(
                  'Stored privately: premium audio never receives a public link.',
                  style: TextStyle(color: AdminColors.amber, fontSize: 12),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// Clears the field and, when the file lives in RelaxMet media storage,
  /// removes the stored object so replacements do not leave orphans behind.
  Future<void> _removeMedia(FieldSpec field) async {
    final current = _controllers[field.key]?.text.trim() ?? '';
    setState(() {
      _controllers[field.key]?.clear();
      _pendingUploads.remove(field.key);
      _error = null;
      _uploadNotice = 'File removed. Save the record to apply the change.';
    });
    if (current.isEmpty) return;
    final uri = Uri.tryParse(current);
    final key = uri?.queryParameters['key'] ?? '';
    if (!key.startsWith('media/')) return;
    final uploader = context.read<MediaUploader?>();
    if (uploader == null) return;
    try {
      await uploader.delete(
        UploadedMedia(downloadUrl: current, path: key),
      );
    } catch (_) {
      // The record no longer references the file; an orphan is harmless.
    }
  }

  String? _validateTextField(FieldSpec field, String? raw) {
    final value = raw?.trim() ?? '';
    if (field.required &&
        value.isEmpty &&
        !_pendingUploads.containsKey(field.key)) {
      return '${field.label} is required.';
    }
    if (value.isEmpty) return null;
    if (field.kind == FieldKind.integer) {
      final number = int.tryParse(value);
      if (number == null) return '${field.label} must be a whole number.';
      if (field.minimum != null && number < field.minimum!) {
        return '${field.label} must be at least ${field.minimum}.';
      }
    }
    if (field.kind == FieldKind.json) {
      try {
        final decoded = jsonDecode(value);
        if (field.jsonMustBeList && decoded is! List) {
          return '${field.label} must be a JSON list.';
        }
        if (field.jsonMustBeObject && decoded is! Map) {
          return '${field.label} must be a JSON object.';
        }
      } on FormatException {
        return '${field.label} must contain valid JSON.';
      }
    }
    if (field.isMedia) {
      final uri = Uri.tryParse(value);
      if (uri == null || !uri.hasAuthority || uri.scheme != 'https') {
        return '${field.label} must be a valid HTTPS URL.';
      }
    }
    return null;
  }

  Future<void> _pickDate(FieldSpec field) async {
    final current = _dates[field.key] ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2200),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    setState(() {
      _dates[field.key] = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _pickMedia(FieldSpec field) async {
    setState(() {
      _error = null;
      _uploadNotice = null;
    });
    try {
      final kind = mediaKindForField(field.kind);
      final picked = await context.read<MediaPicker>().pick(kind);
      if (picked == null || !mounted) return;
      setState(() => _pendingUploads[field.key] = picked);
      if (kind != MediaKind.audio) return;
      final seconds = await probeAudioDuration(
        bytes: picked.bytes,
        name: picked.name,
      );
      if (!mounted || seconds == null) return;
      final durationField = _schema.field('durationSeconds');
      final controller = _controllers['durationSeconds'];
      if (durationField == null || controller == null) return;
      controller.text = '$seconds';
      setState(
        () => _uploadNotice =
            'Detected duration: $seconds seconds. Save to store the file.',
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  bool _isPremiumEpisodeAudio(FieldSpec field) =>
      _schema.collection == 'audioEpisodes' &&
      field.key == 'audioUrl' &&
      _booleans['isFree'] == false;

  String? _previewUrl(FieldSpec field) {
    final value = _controllers[field.key]?.text.trim() ?? '';
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || !uri.hasAuthority) return null;
    return value;
  }

  Future<void> _openPreview(FieldSpec field) async {
    final url = _previewUrl(field);
    if (url == null) return;
    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      setState(() => _error = 'The browser blocked the preview. Open $url manually.');
    }
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '$bytes bytes';
  }

  void _reportProgress(double progress) {
    if (!mounted) return;
    setState(() => _uploadProgress = progress);
  }

  Map<String, dynamic> _values() {
    final values = <String, dynamic>{};
    for (final field in _schema.fields) {
      if (field.key == _schema.documentIdField) continue;
      switch (field.kind) {
        case FieldKind.boolean:
          values[field.key] = _booleans[field.key] ?? false;
        case FieldKind.select:
          values[field.key] = _selections[field.key];
        case FieldKind.timestamp:
          values[field.key] = _dates[field.key];
        case FieldKind.integer:
          final text = _controllers[field.key]!.text.trim();
          values[field.key] = text.isEmpty ? null : int.parse(text);
        case FieldKind.json:
          final text = _controllers[field.key]!.text.trim();
          values[field.key] = text.isEmpty ? null : jsonDecode(text);
        case FieldKind.text:
        case FieldKind.multiline:
        case FieldKind.image:
        case FieldKind.audio:
        case FieldKind.video:
        case FieldKind.document:
          final text = _controllers[field.key]!.text.trim();
          values[field.key] = text.isEmpty ? null : text;
      }
      // Premium episodes must not carry a public URL. The security rules accept
      // an empty string only, so never send null for this field.
      if (_schema.collection == 'audioEpisodes' &&
          field.key == 'audioUrl' &&
          _booleans['isFree'] == false) {
        values[field.key] = '';
      }
    }
    return values;
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final repository = context.read<AdminRepository>();
    final uploader = context.read<MediaUploader?>();
    final session = context.read<AdminSession>();
    final values = _values();
    final documentId = _isNew
        ? _documentId.text.trim().isEmpty
              ? repository.newDocumentId(_schema.collection)
              : _documentId.text.trim()
        : widget.record!.id;
    setState(() {
      _busy = true;
      _error = null;
      _uploadProgress = null;
    });
    final completedUploads = <UploadedMedia>[];
    try {
      for (final entry in _pendingUploads.entries) {
        if (uploader == null) {
          throw StateError('Media upload is not configured.');
        }
        final field = _schema.field(entry.key)!;
        if (_isPremiumEpisodeAudio(field)) {
          final premium = uploader is PremiumAudioUploader
              ? uploader as PremiumAudioUploader
              : null;
          if (premium == null) {
            throw StateError('Premium audio storage is not configured.');
          }
          setState(() {
            _uploadProgress = 0;
            _uploadNotice = 'Uploading premium audio…';
          });
          await premium.uploadPremiumAudio(
            episodeId: documentId,
            file: entry.value,
            onProgress: _reportProgress,
          );
          values['audioUrl'] = '';
          if (mounted) {
            setState(() {
              _uploadProgress = null;
              _uploadNotice =
                  'Premium audio stored privately. Only subscribers can stream it.';
            });
          }
          continue;
        }
        setState(() {
          _uploadProgress = 0;
          _uploadNotice = 'Uploading ${entry.value.name}…';
        });
        final uploaded = await uploader.upload(
          collection: _schema.collection,
          documentId: documentId,
          kind: mediaKindForField(field.kind),
          file: entry.value,
          onProgress: _reportProgress,
        );
        completedUploads.add(uploaded);
        values[entry.key] = uploaded.downloadUrl;
        if (_schema.collection == 'resources' && entry.key == 'fileUrl') {
          values['fileSizeBytes'] = entry.value.bytes.length;
          final existingName = values['fileName'] as String?;
          if (existingName == null || existingName.isEmpty) {
            values['fileName'] = MediaValidation.safeFileName(entry.value.name);
          }
        }
        if (mounted) {
          setState(() {
            _uploadProgress = null;
            _uploadNotice = 'Uploaded ${entry.value.name}.';
          });
        }
      }
      _validatePublication(values);
      await repository.saveContent(
        ContentWrite(
          schema: _schema,
          documentId: documentId,
          values: values,
          actorUid: session.account!.uid,
          roles: session.roles,
          isNew: _isNew,
          original: widget.record?.data ?? const <String, dynamic>{},
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      for (final upload in completedUploads.reversed) {
        try {
          await uploader?.delete(upload);
        } catch (_) {
          // Best-effort rollback preserves the original save error.
        }
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _uploadProgress = null;
          _error = error.toString();
        });
      }
    }
  }

  void _validatePublication(Map<String, dynamic> values) {
    final merged = <String, dynamic>{...?widget.record?.data, ...values};
    if (_schema.collection == 'professionals' &&
        merged['isPublic'] == true &&
        (merged['verificationStatus'] != 'verified' ||
            merged['verified'] != true)) {
      throw StateError(
        'Set verificationStatus=verified and verified=true before making a professional public.',
      );
    }
  }
}
