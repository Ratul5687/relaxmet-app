import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'content_schema.dart';

enum MediaKind { image, audio, video, document }

@immutable
class PickedMedia {
  const PickedMedia({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

@immutable
class UploadedMedia {
  const UploadedMedia({required this.downloadUrl, required this.path});

  final String downloadUrl;
  final String path;
}

abstract interface class MediaPicker {
  Future<PickedMedia?> pick(MediaKind kind);
}

abstract interface class MediaUploader {
  Future<UploadedMedia> upload({
    required String collection,
    required String documentId,
    required MediaKind kind,
    required PickedMedia file,
  });

  Future<void> delete(UploadedMedia upload);
}

class FilePickerMediaPicker implements MediaPicker {
  @override
  Future<PickedMedia?> pick(MediaKind kind) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: MediaValidation.extensions(kind),
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      throw const MediaValidationException(
        'The browser did not provide file bytes. Please select the file again.',
      );
    }
    final picked = PickedMedia(name: file.name, bytes: bytes);
    MediaValidation.validate(kind, picked);
    return picked;
  }
}

class FirebaseMediaUploader implements MediaUploader {
  FirebaseMediaUploader(this._storage);

  final FirebaseStorage _storage;

  @override
  Future<UploadedMedia> upload({
    required String collection,
    required String documentId,
    required MediaKind kind,
    required PickedMedia file,
  }) async {
    MediaValidation.validate(kind, file);
    if (!MediaValidation.allowedPublicCollections.contains(collection)) {
      throw const MediaValidationException(
        'This uploader accepts only approved public content, never credentials or private files.',
      );
    }
    if (documentId.isEmpty || documentId.contains('/')) {
      throw const MediaValidationException('A valid document ID is required.');
    }

    final safeName = MediaValidation.safeFileName(file.name);
    final uniqueName = '${DateTime.now().microsecondsSinceEpoch}_$safeName';
    final path = 'public-content/$collection/$documentId/$uniqueName';
    final reference = _storage.ref(path);
    try {
      await reference.putData(
        file.bytes,
        SettableMetadata(
          contentType: MediaValidation.contentType(kind, file.name),
        ),
      );
      final url = await reference.getDownloadURL();
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasAuthority || uri.scheme != 'https') {
        throw const MediaValidationException(
          'Storage did not return a valid HTTPS download URL.',
        );
      }
      return UploadedMedia(downloadUrl: url, path: path);
    } catch (_) {
      try {
        await reference.delete();
      } catch (_) {
        // Compensation is best effort; preserve the original upload failure.
      }
      rethrow;
    }
  }

  @override
  Future<void> delete(UploadedMedia upload) =>
      _storage.ref(upload.path).delete();
}

class MediaValidationException implements Exception {
  const MediaValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract final class MediaValidation {
  static const allowedPublicCollections = <String>{
    'professionals',
    'audioContent',
    'banners',
    'articles',
    'resources',
    'categories',
    'videoContent',
  };

  static const _rules = <MediaKind, _MediaRule>{
    MediaKind.image: _MediaRule(
      maxBytes: 5 * 1024 * 1024,
      extensions: <String>['jpg', 'jpeg', 'png', 'webp'],
      contentTypes: <String, String>{
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      },
    ),
    MediaKind.audio: _MediaRule(
      maxBytes: 20 * 1024 * 1024,
      extensions: <String>['mp3', 'm4a', 'aac', 'wav', 'ogg'],
      contentTypes: <String, String>{
        'mp3': 'audio/mpeg',
        'm4a': 'audio/mp4',
        'aac': 'audio/aac',
        'wav': 'audio/wav',
        'ogg': 'audio/ogg',
      },
    ),
    MediaKind.video: _MediaRule(
      maxBytes: 50 * 1024 * 1024,
      extensions: <String>['mp4', 'webm'],
      contentTypes: <String, String>{'mp4': 'video/mp4', 'webm': 'video/webm'},
    ),
    // Downloadable library documents. Keep in sync with storage.rules.
    MediaKind.document: _MediaRule(
      maxBytes: 25 * 1024 * 1024,
      extensions: <String>[
        'pdf', 'epub', 'zip', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx',
      ],
      contentTypes: <String, String>{
        'pdf': 'application/pdf',
        'epub': 'application/epub+zip',
        'zip': 'application/zip',
        'doc': 'application/msword',
        'docx':
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'ppt': 'application/vnd.ms-powerpoint',
        'pptx':
            'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'xls': 'application/vnd.ms-excel',
        'xlsx':
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      },
    ),
  };

  static List<String> extensions(MediaKind kind) => _rules[kind]!.extensions;

  static int maxBytes(MediaKind kind) => _rules[kind]!.maxBytes;

  static String contentType(MediaKind kind, String name) {
    final extension = _extension(name);
    final contentType = _rules[kind]!.contentTypes[extension];
    if (contentType == null) {
      throw MediaValidationException(
        'Unsupported ${kind.name} extension: $extension.',
      );
    }
    return contentType;
  }

  static void validate(MediaKind kind, PickedMedia file) {
    final rule = _rules[kind]!;
    if (file.bytes.isEmpty) {
      throw const MediaValidationException('The selected file is empty.');
    }
    if (file.bytes.length > rule.maxBytes) {
      throw MediaValidationException(
        '${kind.name} files must be no larger than ${rule.maxBytes ~/ (1024 * 1024)} MiB.',
      );
    }
    final extension = _extension(file.name);
    if (!rule.extensions.contains(extension)) {
      throw MediaValidationException(
        'Allowed ${kind.name} formats: ${rule.extensions.join(', ')}.',
      );
    }
  }

  static String safeFileName(String name) {
    final base = name.replaceAll('\\', '/').split('/').last;
    var safe = base.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    safe = safe.replaceFirst(RegExp(r'^\.+'), '');
    if (safe.isEmpty) safe = 'upload';
    if (safe.length > 96) {
      final extension = _extension(safe);
      safe = '${safe.substring(0, 80)}.$extension';
    }
    return safe;
  }

  static String _extension(String name) {
    final base = name.replaceAll('\\', '/').split('/').last;
    final dot = base.lastIndexOf('.');
    return dot < 0 ? '' : base.substring(dot + 1).toLowerCase();
  }
}

MediaKind mediaKindForField(FieldKind kind) {
  return switch (kind) {
    FieldKind.image => MediaKind.image,
    FieldKind.audio => MediaKind.audio,
    FieldKind.video => MediaKind.video,
    FieldKind.document => MediaKind.document,
    _ => throw ArgumentError('The field is not a media field.'),
  };
}

class _MediaRule {
  const _MediaRule({
    required this.maxBytes,
    required this.extensions,
    required this.contentTypes,
  });

  final int maxBytes;
  final List<String> extensions;
  final Map<String, String> contentTypes;
}
