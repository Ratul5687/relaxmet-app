import { accessToken, documentRoot, getDocument } from './firestore.js';
import { AiError } from './gemini.js';
import { readStoredObject } from './media_store.js';

const MAX_TOKEN_TTL_SECONDS = 300;
const DEFAULT_TOKEN_TTL_SECONDS = 300;
const NONCE_COLLECTION = 'mediaNonces';

const MediaError = AiError;

const CORS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET,POST,OPTIONS',
  'access-control-allow-headers': 'authorization,content-type',
};

function base64UrlEncode(bytes) {
  let binary = '';
  for (const byte of new Uint8Array(bytes)) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlDecode(value) {
  const padded = value.replace(/-/g, '+').replace(/_/g, '/');
  const binary = atob(padded.padEnd(Math.ceil(padded.length / 4) * 4, '='));
  const bytes = new Uint8Array(binary.length);
  for (let index = 0; index < binary.length; index += 1) bytes[index] = binary.charCodeAt(index);
  return bytes;
}

function signingSecret(env) {
  const secret = env.AUDIO_SIGNING_KEY;
  if (typeof secret !== 'string' || secret.length < 32) {
    throw new MediaError(
      'setupRequired',
      'AI_MEDIA_SETUP: The audio signing key is not configured on the server.',
      500,
    );
  }
  return secret;
}

async function signingKey(env) {
  return crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(signingSecret(env)),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign', 'verify'],
  );
}

async function signToken(env, payload) {
  const key = await signingKey(env);
  const body = base64UrlEncode(new TextEncoder().encode(JSON.stringify(payload)));
  const signature = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(body));
  return `${body}.${base64UrlEncode(signature)}`;
}

async function verifyToken(env, token) {
  if (typeof token !== 'string' || token.length > 2048 || !token.includes('.')) {
    throw new MediaError('unauthenticated', 'The audio token is invalid.', 401);
  }
  const [body, signature] = token.split('.');
  const key = await signingKey(env);
  const valid = await crypto.subtle.verify(
    'HMAC',
    key,
    base64UrlDecode(signature),
    new TextEncoder().encode(body),
  );
  if (!valid) throw new MediaError('unauthenticated', 'The audio token is invalid.', 401);
  let payload;
  try {
    payload = JSON.parse(new TextDecoder().decode(base64UrlDecode(body)));
  } catch {
    throw new MediaError('unauthenticated', 'The audio token is invalid.', 401);
  }
  if (!payload || typeof payload.exp !== 'number' || payload.exp * 1000 <= Date.now()) {
    throw new MediaError('tokenExpired', 'The audio link has expired. Please try again.', 403);
  }
  return payload;
}

function timestampMillis(value) {
  if (typeof value === 'string') {
    const parsed = Date.parse(value);
    return Number.isFinite(parsed) ? parsed : 0;
  }
  if (value instanceof Date) return value.getTime();
  if (typeof value === 'number') return value;
  return 0;
}

export async function subscriptionFor(env, uid) {
  let document;
  try {
    document = await getDocument(env, `subscriptions/${uid}`);
  } catch {
    return { state: 'unknown', status: 'unknown', expiryAt: null };
  }
  if (!document) return { state: 'none', status: 'free', expiryAt: null };
  const data = document.data || {};
  const status = typeof data.status === 'string' ? data.status : 'free';
  const expiryAt = timestampMillis(data.expiryAt);
  const active = status === 'active' && expiryAt > Date.now();
  return {
    state: active ? 'active' : status === 'active' ? 'expired' : status,
    status,
    expiryAt: expiryAt || null,
    planId: typeof data.planId === 'string' ? data.planId : null,
  };
}

async function consumeNonce(env, nonce, uid, episodeId) {
  const token = await accessToken(env);
  const response = await fetch(
    `https://firestore.googleapis.com/v1/${documentRoot(env)}/${NONCE_COLLECTION}?documentId=${encodeURIComponent(nonce)}`,
    {
      method: 'POST',
      headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
      body: JSON.stringify({
        fields: {
          uid: { stringValue: uid },
          episodeId: { stringValue: episodeId },
          createdAt: { timestampValue: new Date().toISOString() },
        },
      }),
    },
  );
  if (response.status === 409) {
    throw new MediaError('tokenReused', 'This audio link was already used. Please request a new one.', 403);
  }
  if (!response.ok) {
    throw new MediaError('unavailable', 'The audio service is unavailable.', 503);
  }
}

/**
 * Issues playback information for one episode.
 * Free episodes return their public URL; premium episodes require an active
 * subscription and receive only a short-lived signed link.
 */
export async function resolveEpisodeAccess(env, user, body) {
  const episodeId = typeof body?.episodeId === 'string' ? body.episodeId.trim() : '';
  if (!episodeId || episodeId.length > 128 || !/^[A-Za-z0-9_-]+$/.test(episodeId)) {
    throw new MediaError('invalidRequest', 'A valid episodeId is required.', 400);
  }
  const requestedTtl = Number(body?.ttlSeconds);
  const ttl = Number.isFinite(requestedTtl) && requestedTtl > 0
    ? Math.min(Math.max(Math.round(requestedTtl), 1), MAX_TOKEN_TTL_SECONDS)
    : DEFAULT_TOKEN_TTL_SECONDS;

  const episode = await getDocument(env, `audioEpisodes/${episodeId}`).catch(() => null);
  if (!episode) throw new MediaError('notFound', 'Episode not found.', 404);
  const data = episode.data || {};
  if (data.published !== true) throw new MediaError('notFound', 'Episode not found.', 404);

  if (data.isFree === true) {
    const url = typeof data.audioUrl === 'string' ? data.audioUrl : '';
    if (!url) throw new MediaError('unavailable', 'This episode has no audio yet.', 503);
    return { kind: 'free', url, expiresAt: null };
  }

  const subscription = await subscriptionFor(env, user.uid);
  if (subscription.state !== 'active') {
    throw new MediaError(
      'subscriptionRequired',
      subscription.state === 'expired'
        ? 'AI_SUBSCRIPTION_EXPIRED: Your premium subscription has expired.'
        : 'AI_SUBSCRIPTION_REQUIRED: This episode needs an active premium subscription.',
      403,
    );
  }

  // The storage key never leaves the server: it is embedded in the signed token.
  const asset = await getDocument(env, `audioEpisodeAssets/${episodeId}`).catch(() => null);
  const assetKey = asset?.data?.assetKey;
  if (typeof assetKey !== 'string' || !assetKey) {
    throw new MediaError('unavailable', 'This premium episode has no audio file yet.', 503);
  }

  const expiresAt = Date.now() + ttl * 1000;
  const nonce = base64UrlEncode(crypto.getRandomValues(new Uint8Array(16)));
  const token = await signToken(env, {
    sub: user.uid,
    ep: episodeId,
    key: assetKey,
    exp: Math.floor(expiresAt / 1000),
    n: nonce,
  });
  return {
    kind: 'premium',
    url: `/v1/audio/stream?t=${token}`,
    expiresAt: new Date(expiresAt).toISOString(),
    ttlSeconds: ttl,
  };
}

/** Streams a signed premium asset; single-use and short-lived. */
export async function buildStreamResponse(env, requestUrl) {
  const token = requestUrl.searchParams.get('t') || '';
  const payload = await verifyToken(env, token);
  const assetKey = typeof payload.key === 'string' ? payload.key : '';
  if (!assetKey) throw new MediaError('unauthenticated', 'The audio token is invalid.', 401);

  const subscription = await subscriptionFor(env, String(payload.sub || ''));
  if (subscription.state !== 'active') {
    throw new MediaError('subscriptionRequired', 'AI_SUBSCRIPTION_REQUIRED: This episode needs an active premium subscription.', 403);
  }

  await consumeNonce(env, String(payload.n || ''), String(payload.sub || ''), String(payload.ep || ''));

  const stored = await readStoredObject(env, assetKey);
  if (!stored) throw new MediaError('unavailable', 'The audio file is unavailable.', 503);
  const bytes = stored.bytes;

  return new Response(bytes, {
    status: 200,
    headers: {
      ...CORS,
      'content-type': stored.contentType,
      'content-length': String(bytes.byteLength),
      'cache-control': 'private, no-store',
      'content-disposition': 'inline',
      'x-content-type-options': 'nosniff',
    },
  });
}
