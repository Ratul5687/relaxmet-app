// Firestore REST access for the RELAXMET AI Worker.
// Uses a service account (stored as a Worker secret) to obtain a short-lived
// OAuth token, then talks to the Firestore v1 REST API directly.

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/datastore';

let cachedAccount = {};
// One cached OAuth token per scope so the datastore and messaging calls never
// overwrite each other's credentials.
const tokenCache = {};

function base64UrlFromBytes(bytes) {
  let binary = '';
  for (let i = 0; i < bytes.length; i += 1) binary += String.fromCharCode(bytes[i]);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlFromString(value) {
  return base64UrlFromBytes(new TextEncoder().encode(value));
}

function pemToBuffer(pem) {
  const body = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

function serviceAccount(env) {
  if (cachedAccount.email) return cachedAccount;
  const raw = (env.FIREBASE_SERVICE_ACCOUNT || '').trim();
  if (!raw) throw new Error('FIREBASE_SERVICE_ACCOUNT is not configured.');
  const parsed = JSON.parse(raw);
  if (!parsed.client_email || !parsed.private_key) {
    throw new Error('FIREBASE_SERVICE_ACCOUNT is missing client_email or private_key.');
  }
  cachedAccount = {
    email: parsed.client_email,
    key: parsed.private_key,
    projectId: parsed.project_id || env.FIREBASE_PROJECT_ID || '',
  };
  return cachedAccount;
}

export async function accessToken(env, scope = SCOPE) {
  const now = Date.now();
  const cached = tokenCache[scope];
  if (cached && cached.value && cached.expiresAt > now + 60000) return cached.value;

  const account = serviceAccount(env);
  const issuedAt = Math.floor(now / 1000);
  const header = base64UrlFromString(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = base64UrlFromString(
    JSON.stringify({
      iss: account.email,
      scope,
      aud: TOKEN_URL,
      iat: issuedAt,
      exp: issuedAt + 3600,
    }),
  );
  const unsigned = `${header}.${claims}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToBuffer(account.key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(unsigned),
  );
  const assertion = `${unsigned}.${base64UrlFromBytes(new Uint8Array(signature))}`;
  const response = await fetch(TOKEN_URL, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }).toString(),
  });
  if (!response.ok) {
    throw new Error(`Google token exchange failed with status ${response.status}.`);
  }
  const payload = await response.json();
  tokenCache[scope] = {
    value: payload.access_token,
    expiresAt: now + (Number(payload.expires_in) || 3600) * 1000,
  };
  return tokenCache[scope].value;
}

export function documentRoot(env) {
  const projectId = env.FIREBASE_PROJECT_ID || serviceAccount(env).projectId;
  return `projects/${projectId}/databases/(default)/documents`;
}

function decodeValue(value) {
  if (!value || typeof value !== 'object') return null;
  if ('stringValue' in value) return value.stringValue;
  if ('booleanValue' in value) return value.booleanValue;
  if ('integerValue' in value) return Number(value.integerValue);
  if ('doubleValue' in value) return Number(value.doubleValue);
  if ('timestampValue' in value) return value.timestampValue;
  if ('nullValue' in value) return null;
  if ('mapValue' in value) return decodeFields(value.mapValue.fields);
  if ('arrayValue' in value) {
    return (value.arrayValue.values || []).map((item) => decodeValue(item));
  }
  return null;
}

function decodeFields(fields) {
  const output = {};
  for (const [key, value] of Object.entries(fields || {})) output[key] = decodeValue(value);
  return output;
}

function encodeValue(value) {
  if (value === null || value === undefined) return { nullValue: null };
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  if (Array.isArray(value)) {
    return { arrayValue: { values: value.map((item) => encodeValue(item)) } };
  }
  if (typeof value === 'object') {
    return { mapValue: { fields: encodeFields(value) } };
  }
  return { nullValue: null };
}

export function encodeFields(document) {
  const fields = {};
  for (const [key, value] of Object.entries(document || {})) {
    if (value === undefined) continue;
    fields[key] = encodeValue(value);
  }
  return fields;
}

function documentPathFromName(name) {
  const index = name.indexOf('/documents/');
  return index === -1 ? name : name.slice(index + '/documents/'.length);
}

async function authorisedFetch(env, url, init) {
  const token = await accessToken(env);
  return fetch(url, {
    ...init,
    headers: {
      ...(init?.headers || {}),
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
    },
  });
}

export async function getDocument(env, path) {
  const url = `https://firestore.googleapis.com/v1/${documentRoot(env)}/${path}`;
  const response = await authorisedFetch(env, url, { method: 'GET' });
  if (response.status === 404) return null;
  if (!response.ok) throw new Error(`Firestore read failed with status ${response.status}.`);
  const payload = await response.json();
  return { id: payload.name.split('/').pop(), data: decodeFields(payload.fields) };
}

export async function patchDocument(env, path, data) {
  // The update mask keeps every field that is not part of this write intact.
  const mask = Object.keys(data || {})
    .map((field) => `updateMask.fieldPaths=${encodeURIComponent(field)}`)
    .join('&');
  const url = `https://firestore.googleapis.com/v1/${documentRoot(env)}/${path}${mask ? `?${mask}` : ''}`;
  const response = await authorisedFetch(env, url, {
    method: 'PATCH',
    body: JSON.stringify({ fields: encodeFields(data) }),
  });
  if (!response.ok) throw new Error(`Firestore write failed with status ${response.status}.`);
  return true;
}

function commitWrite(path, fields, transforms) {
  const write = {
    update: { name: path, fields: encodeFields(fields) },
    updateMask: { fieldPaths: Object.keys(fields || {}) },
  };
  if (transforms && Object.keys(transforms).length > 0) {
    write.updateTransforms = Object.entries(transforms).map(([fieldPath, change]) => ({
      fieldPath,
      ...change,
    }));
  }
  return write;
}

/**
 * Writes one document using Firestore transforms so counters stay atomic.
 * `transforms` maps a field name to an increment amount.
 */
export async function commitWithIncrements(env, entries) {
  const root = documentRoot(env);
  const writes = entries.map((entry) => {
    const increments = entry.increments || {};
    const transforms = {};
    for (const [field, amount] of Object.entries(increments)) {
      if (!Number.isFinite(amount) || amount === 0) continue;
      transforms[field] = { increment: encodeValue(amount) };
    }
    return commitWrite(`${root}/${entry.path}`, entry.data, transforms);
  });
  const response = await authorisedFetch(
    env,
    `https://firestore.googleapis.com/v1/${root}:commit`,
    { method: 'POST', body: JSON.stringify({ writes }) },
  );
  if (!response.ok) throw new Error(`Firestore commit failed with status ${response.status}.`);
  return true;
}

export async function runQuery(env, parentPath, structuredQuery) {
  const root = documentRoot(env);
  const target = parentPath ? `${root}/${parentPath}` : root;
  const response = await authorisedFetch(env, `https://firestore.googleapis.com/v1/${target}:runQuery`, {
    method: 'POST',
    body: JSON.stringify({ structuredQuery }),
  });
  if (!response.ok) throw new Error(`Firestore query failed with status ${response.status}.`);
  const payload = await response.json();
  return (Array.isArray(payload) ? payload : [])
    .filter((item) => item.document)
    .map((item) => ({
      path: documentPathFromName(item.document.name),
      id: item.document.name.split('/').pop(),
      data: decodeFields(item.document.fields),
    }));
}

export function fieldFilter(fieldPath, op, value) {
  return { fieldFilter: { field: { fieldPath }, op, value: encodeValue(value) } };
}
