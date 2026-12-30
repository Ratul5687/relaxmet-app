// Publishes backend/firebase/firestore.rules with the Firebase Rules REST API.
//
// The Firebase CLI refuses to deploy from this service account because it tries
// to "ensure" that the Cloud Firestore API is enabled, which needs
// serviceusage.services.get. The Rules API itself is allowed, so the ruleset and
// its release are written directly.
//
// Environment:
//   GOOGLE_APPLICATION_CREDENTIALS  service-account JSON (required)
//   GOOGLE_OAUTH_ACCESS_TOKEN       optional pre-minted token
//   FIREBASE_PROJECT                defaults to monerbondhu-wellness
//   RULES_PATH                      defaults to backend/firebase/firestore.rules

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';

const project = (process.env.FIREBASE_PROJECT || 'monerbondhu-wellness').trim();
const rulesPath =
  process.env.RULES_PATH ||
  path.join('backend', 'firebase', 'firestore.rules');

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
      `Token request failed (${response.status}): ${
        body.error_description || body.error
      }`,
    );
  }
  return body.access_token;
}

const inlineToken = (process.env.GOOGLE_OAUTH_ACCESS_TOKEN || '').trim();
const keyPath = (process.env.GOOGLE_APPLICATION_CREDENTIALS || '').trim();
const token = inlineToken || (keyPath ? await serviceAccountToken(keyPath) : '');
if (!token) {
  console.error('Provide GOOGLE_OAUTH_ACCESS_TOKEN or GOOGLE_APPLICATION_CREDENTIALS.');
  process.exit(1);
}

const content = await fs.readFile(rulesPath, 'utf8');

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

const base = `https://firebaserules.googleapis.com/v1/projects/${project}`;
const source = { files: [{ name: 'firestore.rules', content }] };

// Compile first: creating a ruleset only answers "does not compile", while the
// test endpoint reports the exact line of every syntax or reference error.
const compiled = await call(`${base}/rulesets:test`, {
  method: 'POST',
  body: JSON.stringify({ source }),
});
const issues = Array.isArray(compiled.body?.issues) ? compiled.body.issues : [];
const errors = issues.filter((issue) => (issue.severity || 'ERROR') === 'ERROR');
if (errors.length > 0 || !compiled.ok) {
  for (const issue of errors.length > 0 ? errors : issues) {
    const position = issue.sourcePosition || {};
    console.error(
      `${position.fileName || 'firestore.rules'}:${position.line || '?'}:${
        position.column || '?'
      } ${issue.description}`,
    );
  }
  if (errors.length === 0) {
    console.error(`The compile check failed (${compiled.status}):`, compiled.body);
  }
  process.exit(1);
}
console.log('Rules compile cleanly.');

const created = await call(`${base}/rulesets`, {
  method: 'POST',
  body: JSON.stringify({ source }),
});
if (!created.ok) {
  console.error(`Creating the ruleset failed (${created.status}):`, created.body);
  process.exit(1);
}

const rulesetName = created.body?.name;
if (!rulesetName) {
  console.error('The Rules API did not return a ruleset name.');
  process.exit(1);
}
console.log(`Created ruleset ${rulesetName}.`);

const releaseName = `${base}/releases/cloud.firestore`;
const updated = await call(
  `${releaseName}?updateMask=rulesetName`,
  {
    method: 'PATCH',
    body: JSON.stringify({
      release: {
        name: `projects/${project}/releases/cloud.firestore`,
        rulesetName,
      },
    }),
  },
);

if (!updated.ok) {
  // The release does not exist yet on a brand new project: create it instead.
  const createdRelease = await call(`${base}/releases`, {
    method: 'POST',
    body: JSON.stringify({
      name: `projects/${project}/releases/cloud.firestore`,
      rulesetName,
    }),
  });
  if (!createdRelease.ok) {
    console.error(
      `Updating the ruleset release failed (${updated.status}):`,
      updated.body,
    );
    console.error(
      `Creating the ruleset release failed (${createdRelease.status}):`,
      createdRelease.body,
    );
    process.exit(1);
  }
  console.log(`Created release cloud.firestore -> ${rulesetName}.`);
} else {
  console.log(`Updated release cloud.firestore -> ${rulesetName}.`);
}
