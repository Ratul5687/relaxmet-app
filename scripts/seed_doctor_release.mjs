// Seeds one Doctor App release document from doctor-site/seed-release.json.
//
// The admin panel owns everyday publishing, but the very first release has to be
// registered once, before any admin can open the console. This script writes the
// metadata document that the public download page reads; the APK itself is
// already stored in the Worker KV namespace (see the seed file for its key).
//
// It is idempotent: an existing document keeps its createdAt/createdBy fields,
// and only the metadata listed in the seed file is updated.
//
// Environment:
//   GOOGLE_APPLICATION_CREDENTIALS  service-account JSON
//   GOOGLE_OAUTH_ACCESS_TOKEN       optional pre-minted token
//   FIREBASE_PROJECT                defaults to monerbondhu-wellness
//   SEED_PATH                       defaults to doctor-site/seed-release.json

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import process from 'node:process';

const project = (process.env.FIREBASE_PROJECT || 'monerbondhu-wellness').trim();
const seedPath = process.env.SEED_PATH || 'doctor-site/seed-release.json';
const COLLECTION = 'doctorAppReleases';

function base64Url(value) {
  return Buffer.from(value)
    .toString('base64')
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

async function serviceAccountToken(keyPath) {
  const account = JSON.parse(await fs.readFile(keyPath, 'utf8'));
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const payload = base64Url(
    JSON.stringify({
      iss: account.client_email,
      scope: 'https://www.googleapis.com/auth/cloud-platform',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }),
  );
  const signer = crypto.createSign('RSA-SHA256');
  signer.update(`${header}.${payload}`);
  const signature = signer
    .sign(account.private_key)
    .toString('base64')
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${header}.${payload}.${signature}`,
    }).toString(),
  });
  const body = await response.json();
  if (!response.ok) {
    throw new Error(
      `Token request failed (${response.status}): ${body.error_description || body.error}`,
    );
  }
  return body.access_token;
}

function string(value) {
  return { stringValue: String(value ?? '') };
}

function integer(value) {
  return { integerValue: String(Math.trunc(Number(value) || 0)) };
}

function timestamp(value) {
  return { timestampValue: new Date(value).toISOString() };
}

function required(seed, field) {
  const value = seed[field];
  if (value === undefined || value === null || `${value}`.trim() === '') {
    throw new Error(`The seed file is missing "${field}".`);
  }
  return value;
}

const inlineToken = (process.env.GOOGLE_OAUTH_ACCESS_TOKEN || '').trim();
const keyPath = (process.env.GOOGLE_APPLICATION_CREDENTIALS || '').trim();
const token = inlineToken || (keyPath ? await serviceAccountToken(keyPath) : '');
if (!token) {
  console.error('Provide GOOGLE_OAUTH_ACCESS_TOKEN or GOOGLE_APPLICATION_CREDENTIALS.');
  process.exit(1);
}

const seed = JSON.parse((await fs.readFile(seedPath, 'utf8')).replace(/^\uFEFF/, ''));
const releaseId = String(required(seed, 'releaseId')).trim();
if (!/^[A-Za-z0-9_-]{1,60}$/.test(releaseId)) {
  console.error('releaseId must be 1-60 characters of A-Z, a-z, 0-9, - or _.');
  process.exit(1);
}
const assetKey = String(required(seed, 'assetKey')).trim();
if (!assetKey.startsWith(`doctor-app/apk/${releaseId}/`)) {
  console.error('assetKey must start with doctor-app/apk/<releaseId>/.');
  process.exit(1);
}

const now = new Date().toISOString();
const fields = {
  versionName: string(required(seed, 'versionName')),
  versionCode: integer(required(seed, 'versionCode')),
  fileSizeBytes: integer(required(seed, 'fileSizeBytes')),
  fileName: string(seed.fileName || 'app-release.apk'),
  assetKey: string(assetKey),
  sha256: string(seed.sha256 || ''),
  minSdk: integer(seed.minSdk ?? 23),
  notesBn: string(seed.notesBn || ''),
  notesEn: string(seed.notesEn || ''),
  published: { booleanValue: seed.published !== false },
  releaseDate: timestamp(seed.releaseDate || now),
  updatedAt: timestamp(now),
  updatedBy: string('relaxmet-seed'),
};

const base = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
const documentUrl = `${base}/${COLLECTION}/${releaseId}`;

async function call(url, options = {}) {
  const response = await fetch(url, {
    ...options,
    headers: {
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
      ...(options.headers || {}),
    },
  });
  const text = await response.text();
  let body = text;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    body = text;
  }
  return { ok: response.ok, status: response.status, body };
}

const existing = await call(documentUrl);
if (existing.status === 404) {
  const created = await call(`${base}/${COLLECTION}?documentId=${encodeURIComponent(releaseId)}`, {
    method: 'POST',
    body: JSON.stringify({
      fields: {
        ...fields,
        createdAt: timestamp(now),
        createdBy: string('relaxmet-seed'),
      },
    }),
  });
  if (!created.ok) {
    console.error(`Creating the release failed (${created.status}):`, created.body);
    process.exit(1);
  }
  console.log(`Created ${COLLECTION}/${releaseId} (v${seed.versionName}).`);
} else if (!existing.ok) {
  console.error(`Reading the release failed (${existing.status}):`, existing.body);
  process.exit(1);
} else {
  const mask = Object.keys(fields)
    .map((field) => `updateMask.fieldPaths=${encodeURIComponent(field)}`)
    .join('&');
  const updated = await call(`${documentUrl}?${mask}`, {
    method: 'PATCH',
    body: JSON.stringify({ fields }),
  });
  if (!updated.ok) {
    console.error(`Updating the release failed (${updated.status}):`, updated.body);
    process.exit(1);
  }
  console.log(
    `Updated ${COLLECTION}/${releaseId} (v${seed.versionName}, published=${seed.published !== false}).`,
  );
}
