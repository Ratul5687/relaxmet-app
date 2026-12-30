// Proves that Firebase Cloud Messaging is usable for this project without a
// physical phone.
//
// It sends one message to a token that is deliberately not registered. A
// healthy project answers "not found / unregistered" (or rejects the synthetic
// token as malformed), which means the service account may send messages and
// the FCM API is enabled. Anything else (401, 403 SERVICE_DISABLED, quota
// errors) means push would silently fail in production, so the check fails
// loudly.
//
// Environment:
//   GOOGLE_APPLICATION_CREDENTIALS  service-account JSON (required)
//   FIREBASE_PROJECT                defaults to monerbondhu-wellness
//   FCM_PROBE_TOKEN                 defaults to a synthetic token

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import process from 'node:process';

const project = (process.env.FIREBASE_PROJECT || 'monerbondhu-wellness').trim();
const probeToken = (process.env.FCM_PROBE_TOKEN || 'ci-probe-unregistered-device').trim();
const keyPath = (process.env.GOOGLE_APPLICATION_CREDENTIALS || '').trim();
if (!keyPath) {
  console.error('GOOGLE_APPLICATION_CREDENTIALS is required.');
  process.exit(1);
}

function base64Url(value) {
  return Buffer.from(value)
    .toString('base64')
    .replace(/=+$/, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

const account = JSON.parse(await fs.readFile(keyPath, 'utf8'));
const now = Math.floor(Date.now() / 1000);
const header = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
const payload = base64Url(
  JSON.stringify({
    iss: account.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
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

const tokenResponse = await fetch('https://oauth2.googleapis.com/token', {
  method: 'POST',
  headers: { 'content-type': 'application/x-www-form-urlencoded' },
  body: new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
    assertion: `${header}.${payload}.${signature}`,
  }).toString(),
});
const tokenBody = await tokenResponse.json().catch(() => ({}));
if (!tokenResponse.ok || !tokenBody.access_token) {
  console.error('Could not obtain an FCM access token:', JSON.stringify(tokenBody));
  process.exit(1);
}

const send = await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`, {
  method: 'POST',
  headers: {
    authorization: `Bearer ${tokenBody.access_token}`,
    'content-type': 'application/json',
  },
  body: JSON.stringify({
    message: {
      token: probeToken,
      notification: {
        title: 'RelaxMet Doctor delivery probe',
        body: 'This message is addressed to a token that is not registered.',
      },
    },
  }),
});
const sendBody = await send.json().catch(() => ({}));
const details = Array.isArray(sendBody?.error?.details) ? sendBody.error.details : [];
const reasons = details.map((detail) => detail.reason || detail['@type'] || '');

if (send.status === 404) {
  console.log(`✔ FCM reachable: the probe token is unknown as expected (HTTP ${send.status}).`);
  process.exit(0);
}

// A synthetic string is not a well-formed FCM token, so the service answers
// INVALID_ARGUMENT. Reaching this answer still proves the credentials were
// accepted and the API is enabled, which is exactly what this probe checks.
if (send.status === 400 && String(sendBody?.error?.status || '') === 'INVALID_ARGUMENT') {
  console.log(
    '✔ FCM reachable: the service accepted the credentials and rejected the probe ' +
      'token as malformed (HTTP 400 INVALID_ARGUMENT).',
  );
  process.exit(0);
}

if (send.status === 403 && reasons.some((reason) => String(reason).includes('DISABLED'))) {
  console.error(
    'FCM is disabled for this project. Enable "Firebase Cloud Messaging API" in the ' +
      'Google Cloud console; appointment push cannot work until then.',
    JSON.stringify(sendBody),
  );
  process.exit(1);
}

if (send.ok) {
  console.log('FCM accepted a message for the probe token.');
  process.exit(0);
}

console.error(
  `FCM probe failed (HTTP ${send.status}).`,
  JSON.stringify({ reasons, body: sendBody }),
);
process.exit(1);
