// RELAXMET media storage for the Content Studio.
//
// The Firebase project runs on the Spark plan, which cannot create a Cloud
// Storage bucket ("billing account ... disabled in state absent"). Audio and
// cover files therefore live in the existing Cloudflare KV namespace (free
// plan) and are served by this Worker.
//
// Rules that must never regress:
//   * Only active super/content admins (verified Firebase ID token + Firestore
//     adminUsers role) may upload, replace or delete a file.
//   * Premium audio is stored with `public: false`. The key is returned to the
//     signed-in admin only and is never readable by app users; playback goes
//     through the existing signed `/v1/audio/stream` endpoint.
//   * Public files are readable only when their KV metadata says public: true.

const MEDIA_PREFIX = 'media';
const MAX_AUDIO_BYTES = 20 * 1024 * 1024;
const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const MAX_DOCUMENT_BYTES = 25 * 1024 * 1024;

const CONTENT_TYPES = {
  mp3: 'audio/mpeg',
  m4a: 'audio/mp4',
  aac: 'audio/aac',
  wav: 'audio/wav',
  ogg: 'audio/ogg',
  jpg: 'image/jpeg',
  jpeg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
  pdf: 'application/pdf',
  epub: 'application/epub+zip',
  zip: 'application/zip',
};

const MEDIA_KINDS = {
  audio: ['mp3', 'm4a', 'aac', 'wav', 'ogg'],
  image: ['jpg', 'jpeg', 'png', 'webp'],
  document: ['pdf', 'epub', 'zip'],
};

const COLLECTION_KIND = {
  audioContent: 'audio',
  audioEpisodes: 'audio',
  audioEpisodeAssets: 'audio',
  audioSeries: 'image',
  audioPlaylists: 'image',
  categories: 'image',
  banners: 'image',
  articles: 'image',
  medicines: 'image',
  resources: 'document',
  professionals: 'image',
  videoContent: 'document',
};

const SIZE_LIMITS = {
  audio: MAX_AUDIO_BYTES,
  image: MAX_IMAGE_BYTES,
  document: MAX_DOCUMENT_BYTES,
};

const CORS_HEADERS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET,HEAD,POST,OPTIONS',
  'access-control-allow-headers': 'authorization,content-type,x-relaxmet-token',
  'access-control-expose-headers': 'content-length,content-range,accept-ranges',
  'access-control-max-age': '86400',
};

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', ...CORS_HEADERS },
  });
}

function mediaError(code, message, status) {
  const error = new Error(message);
  error.code = code;
  error.status = status;
  return error;
}

function extensionOf(name) {
  const base = String(name || '').replace(/\\/g, '/').split('/').pop() || '';
  const dot = base.lastIndexOf('.');
  return dot < 0 ? '' : base.slice(dot + 1).toLowerCase();
}

function safeName(name) {
  const base = String(name || '').replace(/\\/g, '/').split('/').pop() || 'upload';
  const cleaned = base.replace(/[^A-Za-z0-9._-]/g, '_').replace(/^\.+/, '');
  return (cleaned || 'upload').slice(-96);
}

function uniqueId() {
  return crypto.randomUUID().replace(/-/g, '');
}

function requireScope(value) {
  const scope = typeof value === 'string' ? value.trim() : '';
  if (!Object.prototype.hasOwnProperty.call(COLLECTION_KIND, scope)) {
    throw mediaError('invalidRequest', 'The media scope is not supported.', 400);
  }
  return scope;
}

function requireDocumentId(value) {
  const id = typeof value === 'string' ? value.trim() : '';
  if (!/^[A-Za-z0-9_-]{1,140}$/.test(id)) {
    throw mediaError('invalidRequest', 'A valid document id is required.', 400);
  }
  return id;
}

function validateFile(scope, name, bytes) {
  const kind = COLLECTION_KIND[scope];
  const extension = extensionOf(name);
  if (!MEDIA_KINDS[kind].includes(extension)) {
    throw mediaError(
      'invalidRequest',
      `Allowed ${kind} formats: ${MEDIA_KINDS[kind].join(', ')}.`,
      400,
    );
  }
  if (!bytes || bytes.byteLength === 0) {
    throw mediaError('invalidRequest', 'The selected file is empty.', 400);
  }
  if (bytes.byteLength > SIZE_LIMITS[kind]) {
    throw mediaError(
      'payloadTooLarge',
      `The file is larger than ${SIZE_LIMITS[kind] / (1024 * 1024)} MiB.`,
      413,
    );
  }
  return { kind, extension, contentType: CONTENT_TYPES[extension] };
}

function publicUrlFor(origin, key) {
  return `${origin}/v1/media/file?key=${encodeURIComponent(key)}`;
}

function baseMetadata(metadata) {
  if (!metadata || typeof metadata !== 'object') return {};
  return metadata;
}

async function readBody(request) {
  const declared = Number(request.headers.get('content-length') || 0);
  if (Number.isFinite(declared) && declared > 26 * 1024 * 1024) {
    throw mediaError('payloadTooLarge', 'The upload is too large.', 413);
  }
  return new Uint8Array(await request.arrayBuffer());
}

/**
 * Stores one admin-uploaded file. `visibility=public` returns a permanent
 * HTTPS URL, `visibility=private` returns only the storage key.
 */
export async function uploadMedia(env, request, user, url) {
  if (!env.MEDIA) throw mediaError('setupRequired', 'MEDIA_KV_MISSING: media storage is not bound.', 503);
  const scope = requireScope(url.searchParams.get('scope'));
  const documentId = requireDocumentId(url.searchParams.get('documentId'));
  const name = url.searchParams.get('name') || '';
  const visibility = url.searchParams.get('visibility') === 'private' ? 'private' : 'public';
  const bytes = await readBody(request);
  const file = validateFile(scope, name, bytes);

  const key = `${MEDIA_PREFIX}/${visibility}/${scope}/${documentId}/${uniqueId()}_${safeName(name)}`;
  await env.MEDIA.put(key, bytes, {
    metadata: {
      public: visibility === 'public',
      contentType: file.contentType,
      name: safeName(name),
      size: bytes.byteLength,
      scope,
      documentId,
      uploadedBy: user.uid,
      createdAt: new Date().toISOString(),
    },
  });

  return {
    key,
    url: visibility === 'public' ? publicUrlFor(url.origin, key) : null,
    size: bytes.byteLength,
    contentType: file.contentType,
    name: safeName(name),
    visibility,
  };
}

/**
 * Stores premium audio privately and records its key on
 * `audioEpisodeAssets/{episodeId}` so playback can be server-validated.
 * Replacing audio deletes the previous KV object.
 */
export async function storePremiumAudio(env, request, user, url, writeDocument) {
  if (!env.MEDIA) throw mediaError('setupRequired', 'MEDIA_KV_MISSING: media storage is not bound.', 503);
  const episodeId = requireDocumentId(url.searchParams.get('episodeId'));
  const name = url.searchParams.get('name') || '';
  const bytes = await readBody(request);
  const file = validateFile('audioEpisodeAssets', name, bytes);

  const previous = await writeDocument.readAssetKey();
  const key = `${MEDIA_PREFIX}/private/audioEpisodeAssets/${episodeId}/${uniqueId()}_${safeName(name)}`;
  const createdAt = new Date().toISOString();
  await env.MEDIA.put(key, bytes, {
    metadata: {
      public: false,
      contentType: file.contentType,
      name: safeName(name),
      size: bytes.byteLength,
      scope: 'audioEpisodeAssets',
      documentId: episodeId,
      uploadedBy: user.uid,
      createdAt,
    },
  });
  await writeDocument.commit({
    assetKey: key,
    contentType: file.contentType,
    size: bytes.byteLength,
    originalName: safeName(name),
    updatedAt: new Date(),
    updatedBy: user.uid,
  });
  if (previous && previous !== key) {
    try {
      await env.MEDIA.delete(previous);
    } catch {
      // Replacing the pointer already succeeded; the orphan is harmless.
    }
  }
  return { key, size: bytes.byteLength, contentType: file.contentType, name: safeName(name) };
}

/** Public read path used by the app and the admin preview player. */
export async function serveMedia(env, request, url) {
  if (!env.MEDIA) throw mediaError('setupRequired', 'MEDIA_KV_MISSING: media storage is not bound.', 503);
  const key = url.searchParams.get('key') || '';
  if (!key.startsWith(`${MEDIA_PREFIX}/public/`)) {
    throw mediaError('notFound', 'Media not found.', 404);
  }
  const stored = await env.MEDIA.getWithMetadata(key, 'arrayBuffer');
  if (!stored || !stored.value) throw mediaError('notFound', 'Media not found.', 404);
  const metadata = baseMetadata(stored.metadata);
  if (metadata.public !== true) throw mediaError('notFound', 'Media not found.', 404);

  const bytes = new Uint8Array(stored.value);
  const total = bytes.byteLength;
  const contentType = typeof metadata.contentType === 'string' ? metadata.contentType : 'application/octet-stream';
  const common = {
    ...CORS_HEADERS,
    'content-type': contentType,
    'cache-control': 'public, max-age=31536000, immutable',
    'accept-ranges': 'bytes',
    'x-content-type-options': 'nosniff',
  };

  const rangeHeader = request.headers.get('range') || '';
  const match = /^bytes=(\d*)-(\d*)$/.exec(rangeHeader.trim());
  if (match) {
    let start = match[1] === '' ? null : Number(match[1]);
    let end = match[2] === '' ? null : Number(match[2]);
    if (start === null && end !== null) {
      start = Math.max(0, total - end);
      end = total - 1;
    }
    if (start !== null && start < total) {
      end = end === null ? total - 1 : Math.min(end, total - 1);
      const slice = bytes.subarray(start, end + 1);
      return new Response(slice, {
        status: 206,
        headers: {
          ...common,
          'content-range': `bytes ${start}-${end}/${total}`,
          'content-length': String(slice.byteLength),
        },
      });
    }
    return new Response(null, {
      status: 416,
      headers: { ...common, 'content-range': `bytes */${total}` },
    });
  }

  return new Response(bytes, {
    status: 200,
    headers: { ...common, 'content-length': String(total) },
  });
}

/** Deletes one stored object. Used when an admin removes or replaces media. */
export async function deleteMedia(env, request, keyOverride) {
  if (!env.MEDIA) throw mediaError('setupRequired', 'MEDIA_KV_MISSING: media storage is not bound.', 503);
  let key = typeof keyOverride === 'string' ? keyOverride.trim() : '';
  if (!key) {
    const body = await request.json().catch(() => null);
    key = typeof body?.key === 'string' ? body.key.trim() : '';
  }
  if (!key.startsWith(`${MEDIA_PREFIX}/`)) {
    throw mediaError('invalidRequest', 'A stored media key is required.', 400);
  }
  const stored = await env.MEDIA.getWithMetadata(key, 'arrayBuffer');
  if (!stored) return { deleted: false };
  await env.MEDIA.delete(key);
  return { deleted: true, key };
}

/** Lists the files stored for one content document (admin only). */
export async function listMedia(env, request) {
  if (!env.MEDIA) throw mediaError('setupRequired', 'MEDIA_KV_MISSING: media storage is not bound.', 503);
  const body = await request.json().catch(() => null);
  const scope = requireScope(body?.scope);
  const documentId = requireDocumentId(body?.documentId);
  const prefixes = [`${MEDIA_PREFIX}/public/${scope}/${documentId}/`, `${MEDIA_PREFIX}/private/${scope}/${documentId}/`];
  const files = [];
  for (const prefix of prefixes) {
    const result = await env.MEDIA.list({ prefix, limit: 100 });
    for (const item of result?.keys || []) {
      const metadata = baseMetadata(item.metadata);
      files.push({
        key: item.name,
        name: typeof metadata.name === 'string' ? metadata.name : item.name.split('/').pop(),
        size: typeof metadata.size === 'number' ? metadata.size : null,
        contentType: typeof metadata.contentType === 'string' ? metadata.contentType : null,
        public: metadata.public === true,
        createdAt: typeof metadata.createdAt === 'string' ? metadata.createdAt : null,
      });
    }
  }
  return { files };
}

/** Reads a private/KV object for the existing signed premium stream. */
export async function readStoredObject(env, key) {
  if (!env.MEDIA) throw mediaError('setupRequired', 'MEDIA_KV_MISSING: media storage is not bound.', 503);
  const stored = await env.MEDIA.getWithMetadata(key, 'arrayBuffer');
  if (!stored || !stored.value) return null;
  const metadata = baseMetadata(stored.metadata);
  return {
    bytes: stored.value,
    contentType: typeof metadata.contentType === 'string' ? metadata.contentType : 'audio/wav',
  };
}
