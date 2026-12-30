// Deploys backend/firebase/firestore.rules with the Firebase Rules REST API.
//
// The Firebase CLI aborts before deploying because it first asks Service Usage
// whether firestore.googleapis.com is enabled, and the deployment service
// account has no permission for that call. The Rules API itself only needs
// firebaserules permissions, so this script publishes a new ruleset and points
// the existing `cloud.firestore` release at it.
//
// Environment:
//   GOOGLE_OAUTH_ACCESS_TOKEN  optional pre-minted token
//   GOOGLE_APPLICATION_CREDENTIALS  service-account JSON used to mint a token
//   FIREBASE_PROJECT          defaults to monerbondhu-wellness
//   RULES_PATH                defaults to firestore.rules (relative to cwd)

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import process from 'node:process';

const project = (process.env.FIREBASE_PROJECT || 'monerbondhu-wellness').trim();
const rulesPath = process.env.RULES_PATH || 'firestore.rules';

function base64Url(value) {
  return Buffer.from(value)
    .toString('base64')
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

// Mints an OAuth token from a service-account key so the workflow does not
// depend on gcloud or on any action output.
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

const inlineToken = (process.env.GOOGLE_OAUTH_ACCESS_TOKEN || '').trim();
const keyPath = (process.env.GOOGLE_APPLICATION_CREDENTIALS || '').trim();
const token = inlineToken || (keyPath ? await serviceAccountToken(keyPath) : '');

if (!token) {
  console.error(
    'Provide GOOGLE_OAUTH_ACCESS_TOKEN or GOOGLE_APPLICATION_CREDENTIALS.',
  );
  process.exit(1);
}

const rules = await fs.readFile(rulesPath, 'utf8');
if (!rules.includes('service cloud.firestore')) {
  console.error(`${rulesPath} does not look like a Firestore rules file.`);
  process.exit(1);
}

const base = `https://firebaserules.googleapis.com/v1/projects/${project}`;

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
  if (!response.ok) {
    const message = (body && body.error && body.error.message) || text || response.statusText;
    throw new Error(`${options.method || 'GET'} ${url} failed (${response.status}): ${message}`);
  }
  return body;
}

const created = await call(`${base}/rulesets`, {
  method: 'POST',
  body: JSON.stringify({
    source: { files: [{ name: 'firestore.rules', content: rules }] },
  }),
});

const rulesetName = created && created.name;
if (!rulesetName) {
  console.error('The Rules API did not return a ruleset name.');
  process.exit(1);
}
console.log(`Created ruleset ${rulesetName}`);

const releaseName = 'cloud.firestore';
await call(`${base}/releases/${releaseName}`, {
  method: 'PATCH',
  body: JSON.stringify({
    release: {
      name: `projects/${project}/releases/${releaseName}`,
      rulesetName,
    },
  }),
});

const release = await call(`${base}/releases/${releaseName}`);
const activeRuleset = (release && release.rulesetName) || '';
console.log(`Released ${releaseName} -> ${activeRuleset}`);

if (activeRuleset !== rulesetName) {
  console.error('The release does not point at the new ruleset.');
  process.exit(1);
}

console.log('Firestore rules are live.');
