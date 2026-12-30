// RELAXMET Doctor APK distribution.
//
// The Doctor Android app is built by CI, but the binary cannot live on Firebase
// Hosting (the Spark plan rejects executable files) and the project has no
// Cloud Storage bucket. The APK is therefore stored in the Worker's existing
// KV namespace and streamed from here.
//
// Rules that must never regress:
//   * Uploading requires a verified Firebase ID token for an active
//     super/content admin (enforced by the route, see index.js).
//   * A download is served only while the matching `doctorAppReleases` document
//     says `published: true`, so drafts and unpublished releases have no public
//     URL even if their storage key leaks.
//   * The storage key is never exposed by the public download endpoint.

import { getDocument } from './firestore.js';

const APK_PREFIX = 'doctor-app/apk';
// Cloudflare KV stores at most 25 MiB per value on the free plan.
const MAX_APK_BYTES = 24 * 1024 * 1024;
const MIN_APK_BYTES = 1024;
const APK_CONTENT_TYPE = 'application/vnd.android.package-archive';
const RELEASE_ID = /^[A-Za-z0-9_-]{1,60}$/;

const CORS_HEADERS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET,HEAD,POST,OPTIONS',
  'access-control-allow-headers': 'authorization,content-type',
  'access-control-expose-headers': 'content-length,content-range,accept-ranges,content-disposition',
  'access-control-max-age': '86400',
};

function doctorError(code, message, status) {
  const error = new Error(message);
  error.code = code;
  error.status = status;
  return error;
}

function releaseIdFrom(value) {
  const id = typeof value === 'string' ? value.trim() : '';
  if (!RELEASE_ID.test(id)) {
    throw doctorError('invalidRequest', 'A valid release id is required.', 400);
  }
  return id;
}

function safeName(name) {
  const base = String(name || '').replace(/\\/g, '/').split('/').pop() || '';
  const cleaned = base.replace(/[^A-Za-z0-9._-]/g, '_').replace(/^\.+/, '');
  return (cleaned || 'relaxmet-doctor.apk').slice(-96);
}

function uniqueId() {
  return crypto.randomUUID().replace(/-/g, '').slice(0, 20);
}

function hex(bytes) {
  let value = '';
  for (let i = 0; i < bytes.length; i += 1) value += bytes[i].toString(16).padStart(2, '0');
  return value;
}

function isZipArchive(bytes) {
  // Every APK is a ZIP container; this rejects a renamed file before it can be
  // stored and advertised as an Android installer.
  return bytes.length > 4 && bytes[0] === 0x50 && bytes[1] === 0x4b && bytes[2] === 0x03 && bytes[3] === 0x04;
}

function downloadFileName(versionName) {
  const cleaned = String(versionName || 'latest').replace(/[^0-9A-Za-z._-]/g, '');
  return `relaxmet-doctor-${cleaned || 'latest'}.apk`;
}

/** Stores one admin-uploaded APK and returns its storage key and checksum. */
export async function storeDoctorApk(env, request, user, url) {
  if (!env.MEDIA) throw doctorError('setupRequired', 'MEDIA_KV_MISSING: APK storage is not bound.', 503);
  const releaseId = releaseIdFrom(url.searchParams.get('releaseId'));
  const name = safeName(url.searchParams.get('name'));
  if (!name.toLowerCase().endsWith('.apk')) {
    throw doctorError('invalidRequest', 'Only .apk files can be uploaded.', 400);
  }

  const declared = Number(request.headers.get('content-length') || 0);
  if (Number.isFinite(declared) && declared > MAX_APK_BYTES + 1024) {
    throw doctorError(
      'payloadTooLarge',
      `The APK must be ${MAX_APK_BYTES / (1024 * 1024)} MiB or smaller.`,
      413,
    );
  }

  const bytes = new Uint8Array(await request.arrayBuffer());
  if (bytes.byteLength < MIN_APK_BYTES) {
    throw doctorError('invalidRequest', 'The selected file is not a valid APK.', 400);
  }
  if (bytes.byteLength > MAX_APK_BYTES) {
    throw doctorError(
      'payloadTooLarge',
      `The APK must be ${MAX_APK_BYTES / (1024 * 1024)} MiB or smaller.`,
      413,
    );
  }
  if (!isZipArchive(bytes)) {
    throw doctorError('invalidRequest', 'The selected file is not a valid APK archive.', 400);
  }

  const digest = await crypto.subtle.digest('SHA-256', bytes);
  const sha256 = hex(new Uint8Array(digest));
  const key = `${APK_PREFIX}/${releaseId}/${uniqueId()}_${name}`;
  await env.MEDIA.put(key, bytes, {
    metadata: {
      contentType: APK_CONTENT_TYPE,
      name,
      size: bytes.byteLength,
      releaseId,
      sha256,
      uploadedBy: user.uid,
      createdAt: new Date().toISOString(),
    },
  });

  return {
    key,
    name,
    size: bytes.byteLength,
    sha256,
    contentType: APK_CONTENT_TYPE,
    releaseId,
  };
}

/**
 * Public download path. It re-reads the release document on every request so
 * unpublishing takes effect immediately instead of at the next CDN purge.
 */
export async function serveDoctorApk(env, request, url) {
  if (!env.MEDIA) throw doctorError('setupRequired', 'MEDIA_KV_MISSING: APK storage is not bound.', 503);
  const releaseId = releaseIdFrom(url.searchParams.get('releaseId'));
  const release = await getDocument(env, `doctorAppReleases/${releaseId}`).catch(() => null);
  const data = release && release.data ? release.data : null;
  if (!data || data.published !== true) {
    throw doctorError('notFound', 'This release is not available for download.', 404);
  }
  const key = typeof data.assetKey === 'string' ? data.assetKey.trim() : '';
  if (!key.startsWith(`${APK_PREFIX}/`)) {
    throw doctorError('notFound', 'This release is not available for download.', 404);
  }

  const headers = {
    ...CORS_HEADERS,
    'content-type': APK_CONTENT_TYPE,
    'content-disposition': `attachment; filename="${downloadFileName(data.versionName)}"`,
    'cache-control': 'no-store, max-age=0',
    'x-content-type-options': 'nosniff',
    'accept-ranges': 'bytes',
  };

  const rangeHeader = (request.headers.get('range') || '').trim();
  if (rangeHeader) {
    const stored = await env.MEDIA.getWithMetadata(key, 'arrayBuffer');
    if (!stored || !stored.value) throw doctorError('notFound', 'This release is not available for download.', 404);
    const bytes = new Uint8Array(stored.value);
    const total = bytes.byteLength;
    const match = /^bytes=(\d*)-(\d*)$/.exec(rangeHeader);
    if (!match) {
      return new Response(null, { status: 416, headers: { ...headers, 'content-range': `bytes */${total}` } });
    }
    let start = match[1] === '' ? null : Number(match[1]);
    let end = match[2] === '' ? null : Number(match[2]);
    if (start === null && end !== null) {
      start = Math.max(0, total - end);
      end = total - 1;
    }
    if (start === null || start >= total) {
      return new Response(null, { status: 416, headers: { ...headers, 'content-range': `bytes */${total}` } });
    }
    end = end === null ? total - 1 : Math.min(end, total - 1);
    const slice = bytes.subarray(start, end + 1);
    return new Response(slice, {
      status: 206,
      headers: {
        ...headers,
        'content-range': `bytes ${start}-${end}/${total}`,
        'content-length': String(slice.byteLength),
      },
    });
  }

  const stored = await env.MEDIA.getWithMetadata(key, 'stream');
  if (!stored || !stored.value) throw doctorError('notFound', 'This release is not available for download.', 404);
  const metadata = stored.metadata && typeof stored.metadata === 'object' ? stored.metadata : {};
  const size = typeof metadata.size === 'number' ? metadata.size : null;

  if (request.method === 'HEAD') {
    try {
      await stored.value.cancel();
    } catch {
      // Cancelling the unused stream is best effort.
    }
    return new Response(null, {
      status: 200,
      headers: size === null ? headers : { ...headers, 'content-length': String(size) },
    });
  }

  return new Response(stored.value, {
    status: 200,
    headers: size === null ? headers : { ...headers, 'content-length': String(size) },
  });
}
