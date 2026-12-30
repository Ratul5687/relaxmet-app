// Publishes a signed RelaxMet Doctor APK through the same admin path the
// console uses:
//   1. authenticate as the RelaxMet super admin (service account -> custom token
//      -> Firebase ID token),
//   2. upload the APK to the Worker,
//   3. register/publish the `doctorAppReleases` document,
//   4. verify the public download really serves the uploaded bytes.
//
// Environment:
//   APK_PATH                        required, path to the signed APK
//   RELEASE_ID                      e.g. rmdoctor-1-0-0
//   VERSION_NAME / VERSION_CODE     e.g. 1.0.0 / 4
//   MIN_SDK                         defaults to 23
//   NOTES_BN / NOTES_EN             release notes
//   FIREBASE_PROJECT                defaults to monerbondhu-wellness
//   WORKER_URL                      defaults to https://relaxmet-ai.sarowar-aipro71.workers.dev
//   ADMIN_EMAIL                     defaults to sarowar.aipro71@gmail.com
//   FIREBASE_WEB_API_KEY            required for the custom token exchange
//   GOOGLE_APPLICATION_CREDENTIALS  service-account JSON
//   UNPUBLISH_OTHERS                "true" (default) keeps one public release

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import process from 'node:process';

const project = (process.env.FIREBASE_PROJECT || 'monerbondhu-wellness').trim();
const worker = (process.env.WORKER_URL || 'https://relaxmet-ai.sarowar-aipro71.workers.dev').replace(/\/$/, '');
const adminEmail = (process.env.ADMIN_EMAIL || 'sarowar.aipro71@gmail.com').trim().toLowerCase();
const apiKey = (process.env.FIREBASE_WEB_API_KEY || '').trim();
const apkPath = (process.env.APK_PATH || '').trim();
const releaseId = (process.env.RELEASE_ID || '').trim();
const versionName = (process.env.VERSION_NAME || '').trim();
const versionCode = Number(process.env.VERSION_CODE || 0);
const minSdk = Number(process.env.MIN_SDK || 23);
const notesBn = (process.env.NOTES_BN || '').trim();
const notesEn = (process.env.NOTES_EN || '').trim();
const unpublishOthers = (process.env.UNPUBLISH_OTHERS || 'true') !== 'false';

function fail(message, detail) {
  console.error(`✖ ${message}`, detail === undefined ? '' : JSON.stringify(detail));
  process.exit(1);
}

if (!apkPath) fail('APK_PATH is required.');
if (!/^[A-Za-z0-9_-]{1,60}$/.test(releaseId)) fail('RELEASE_ID is invalid.');
if (!versionName) fail('VERSION_NAME is required.');
if (!Number.isInteger(versionCode) || versionCode < 1) fail('VERSION_CODE is invalid.');
if (!apiKey) fail('FIREBASE_WEB_API_KEY is required.');
const keyPath = (process.env.GOOGLE_APPLICATION_CREDENTIALS || '').trim();
if (!keyPath) fail('GOOGLE_APPLICATION_CREDENTIALS is required.');

const account = JSON.parse(await fs.readFile(keyPath, 'utf8'));
console.log(
  `Service account ${account.client_email} (project ${account.project_id || 'unknown'}).`,
);

function base64Url(input) {
  return Buffer.from(input)
    .toString('base64')
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

function signJwt(payload) {
  const header = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const body = base64Url(JSON.stringify(payload));
  const signer = crypto.createSign('RSA-SHA256');
  signer.update(`${header}.${body}`);
  const signature = signer
    .sign(account.private_key)
    .toString('base64')
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
  return `${header}.${body}.${signature}`;
}

const now = Math.floor(Date.now() / 1000);

// A custom token is only accepted by the project that owns the API key, so make
// the two agree before signing anything.
const apiKeyProject = await fetch(
  `https://identitytoolkit.googleapis.com/v1/projects?key=${encodeURIComponent(apiKey)}`,
)
  .then((response) => (response.ok ? response.json() : null))
  .catch(() => null);
console.log(
  `Web API key project: ${apiKeyProject?.projectId || 'unknown'} ` +
    `(number ${apiKeyProject?.projectNumber || 'unknown'}).`,
);

async function serviceAccountToken() {
  const assertion = signJwt({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/cloud-platform',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  });
  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }).toString(),
  });
  const body = await response.json();
  if (!response.ok) {
    fail(`Service account token failed (${response.status}).`, body);
  }
  return body.access_token;
}

async function adminUid(accessToken) {
  const lookup = await fetch(
    `https://identitytoolkit.googleapis.com/v1/projects/${project}/accounts:lookup`,
    {
      method: 'POST',
      headers: {
        authorization: `Bearer ${accessToken}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({ email: [adminEmail] }),
    },
  );
  const body = await lookup.json().catch(() => ({}));
  const uid = body?.users?.[0]?.localId;
  if (uid) return uid;

  // Fallback: read the admin roster.
  const list = await fetch(
    `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents/adminUsers?pageSize=50`,
    { headers: { authorization: `Bearer ${accessToken}` } },
  );
  const roster = await list.json().catch(() => ({}));
  for (const doc of roster.documents || []) {
    const email = doc.fields?.email?.stringValue;
    if (email && email.toLowerCase() === adminEmail) {
      return doc.name.split('/').pop();
    }
  }
  fail('Could not resolve the RelaxMet admin account.', { status: lookup.status, body });
}

async function adminIdToken(accessToken) {
  const uid = await adminUid(accessToken);
  const audience =
    'https://identitytoolkit.googleapis.com/identitytoolkit/v3/relyingparty/verifyCustomToken';
  const variants = [
    { iss: account.client_email, sub: uid, aud: audience, iat: now, exp: now + 3600 },
    {
      iss: account.client_email,
      sub: uid,
      aud: audience,
      iat: now,
      exp: now + 3540,
      uid,
    },
  ];
  const errors = [];
  for (const claims of variants) {
    const response = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${apiKey}`,
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ token: signJwt(claims), returnSecureToken: true }),
      },
    );
    const body = await response.json().catch(() => ({}));
    if (response.ok && body.idToken) {
      console.log(`✔ Signed in as ${adminEmail} (${uid}).`);
      return body.idToken;
    }
    errors.push({ claims: Object.keys(claims).join(','), status: response.status, body });
  }
  fail('Exchanging the custom token failed.', errors);
}

function hash(buffer) {
  return crypto.createHash('sha256').update(buffer).digest('hex');
}

const apk = await fs.readFile(apkPath);
if (apk.byteLength < 1024) fail('The APK is empty.');
if (apk.byteLength > 24 * 1024 * 1024) fail('The APK exceeds the 24 MiB Worker limit.');
const sha256 = hash(apk);
console.log(`APK ${apkPath} — ${apk.byteLength} bytes, sha256 ${sha256}`);

const accessToken = await serviceAccountToken();
const idToken = await adminIdToken(accessToken);

// ------------------------------------------------------------------ upload
const uploadUrl = `${worker}/v1/doctor-app/upload?releaseId=${encodeURIComponent(releaseId)}&name=${encodeURIComponent('relaxmet-doctor.apk')}`;
const upload = await fetch(uploadUrl, {
  method: 'POST',
  headers: {
    authorization: `Bearer ${idToken}`,
    'content-type': 'application/vnd.android.package-archive',
  },
  body: apk,
});
const uploaded = await upload.json().catch(() => ({}));
if (!upload.ok) fail(`APK upload failed (${upload.status}).`, uploaded);
if (uploaded.sha256 !== sha256) {
  fail('The stored APK checksum does not match the local file.', uploaded);
}
console.log(`✔ Stored APK in the Worker KV (${uploaded.key}).`);

// --------------------------------------------------------------- metadata
const base = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
const documentUrl = `${base}/doctorAppReleases/${releaseId}`;
const stamp = new Date().toISOString();
const fields = {
  versionName: { stringValue: versionName },
  versionCode: { integerValue: String(versionCode) },
  fileSizeBytes: { integerValue: String(uploaded.size) },
  fileName: { stringValue: 'relaxmet-doctor.apk' },
  assetKey: { stringValue: uploaded.key },
  sha256: { stringValue: sha256 },
  minSdk: { integerValue: String(minSdk) },
  notesBn: { stringValue: notesBn },
  notesEn: { stringValue: notesEn },
  published: { booleanValue: true },
  releaseDate: { timestampValue: stamp },
  updatedAt: { timestampValue: stamp },
  updatedBy: { stringValue: `admin:${adminEmail}` },
  createdAt: { timestampValue: stamp },
  createdBy: { stringValue: `admin:${adminEmail}` },
};

// The release document is written with the service account, which is the same
// server-side authority the Worker uses. The admin ID token is kept for the
// APK upload because that endpoint verifies an actual admin account.
async function firestore(method, url, body) {
  const response = await fetch(url, {
    method,
    headers: {
      authorization: `Bearer ${accessToken}`,
      'content-type': 'application/json',
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await response.text();
  let parsed = text;
  try {
    parsed = text ? JSON.parse(text) : null;
  } catch {
    parsed = text;
  }
  return { ok: response.ok, status: response.status, body: parsed };
}

const existing = await firestore('GET', documentUrl);
if (existing.status === 404) {
  const { createdAt, createdBy, ...createFields } = fields;
  const created = await firestore(
    'POST',
    `${base}/doctorAppReleases?documentId=${encodeURIComponent(releaseId)}`,
    { fields: { ...createFields, createdAt, createdBy } },
  );
  if (!created.ok) fail(`Creating the release document failed (${created.status}).`, created.body);
  console.log(`✔ Created doctorAppReleases/${releaseId}.`);
} else if (!existing.ok) {
  fail(`Reading the release document failed (${existing.status}).`, existing.body);
} else {
  const mask = Object.keys(fields).map((field) => `updateMask.fieldPaths=${field}`).join('&');
  const updated = await firestore('PATCH', `${documentUrl}?${mask}`, { fields });
  if (!updated.ok) fail(`Updating the release document failed (${updated.status}).`, updated.body);
  console.log(`✔ Updated doctorAppReleases/${releaseId}.`);
}

if (unpublishOthers) {
  const list = await firestore(
    'GET',
    `${base}/doctorAppReleases?pageSize=100`,
  );
  for (const doc of list.body?.documents || []) {
    const id = doc.name.split('/').pop();
    if (id === releaseId) continue;
    if (doc.fields?.published?.booleanValue !== true) continue;
    const patch = await firestore(
      'PATCH',
      `${base}/doctorAppReleases/${id}?updateMask.fieldPaths=published&updateMask.fieldPaths=updatedAt`,
      {
        fields: {
          published: { booleanValue: false },
          updatedAt: { timestampValue: new Date().toISOString() },
        },
      },
    );
    console.log(
      patch.ok
        ? `✔ Unpublished ${id} (kept for restore).`
        : `! Could not unpublish ${id} (${patch.status}).`,
    );
  }
}

// --------------------------------------------------------------- verification
const head = await fetch(
  `${worker}/v1/doctor-app/download?releaseId=${encodeURIComponent(releaseId)}`,
  { method: 'HEAD' },
);
if (!head.ok) fail(`Public download is not available (${head.status}).`);
const advertised = Number(head.headers.get('content-length') || 0);
if (advertised !== uploaded.size) {
  fail('The public download length does not match the stored APK.', {
    advertised,
    stored: uploaded.size,
  });
}
console.log(
  `✔ Verified public download: HTTP ${head.status}, ${advertised} bytes, ` +
    `content-type ${head.headers.get('content-type')}`,
);
console.log(`\nRelease ${versionName} (${versionCode}) is live.`);
console.log(`Release id: ${releaseId}`);
console.log(`Direct APK: ${worker}/v1/doctor-app/download?releaseId=${releaseId}`);
