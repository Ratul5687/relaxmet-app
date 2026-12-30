// Deploys backend/firebase/firestore.rules with the Firebase Rules REST API.
//
// The Firebase CLI aborts before deploying because it first asks Service Usage
// whether firestore.googleapis.com is enabled, and the deployment service
// account has no permission for that call. The Rules API itself only needs
// firebaserules permissions, so this script publishes a new ruleset and points
// the existing `cloud.firestore` release at it.
//
// Environment:
//   GOOGLE_OAUTH_ACCESS_TOKEN  short-lived token from google-github-actions/auth
//   FIREBASE_PROJECT          defaults to monerbondhu-wellness
//   RULES_PATH                defaults to firestore.rules (relative to cwd)

import fs from 'node:fs/promises';
import process from 'node:process';

const project = (process.env.FIREBASE_PROJECT || 'monerbondhu-wellness').trim();
const token = (process.env.GOOGLE_OAUTH_ACCESS_TOKEN || '').trim();
const rulesPath = process.env.RULES_PATH || 'firestore.rules';

if (!token) {
  console.error('GOOGLE_OAUTH_ACCESS_TOKEN is required.');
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
