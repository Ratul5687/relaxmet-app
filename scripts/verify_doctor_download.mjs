// Verifies the live download behaviour for the release described by the seed
// file. Runs right after the seed step so a broken download, a truncated file or
// a leaked draft fails the deployment instead of reaching users.

import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import process from 'node:process';

const WORKER = 'https://relaxmet-ai.sarowar-aipro71.workers.dev';
const seedPath = process.env.SEED_PATH || 'scripts/doctor-release-seed.json';
const seed = JSON.parse((await fs.readFile(seedPath, 'utf8')).replace(/^\uFEFF/, ''));
const url = `${WORKER}/v1/doctor-app/download?releaseId=${encodeURIComponent(seed.releaseId)}`;

const response = await fetch(url, { redirect: 'follow' });

if (seed.published === false) {
  if (response.status !== 404) {
    throw new Error(`An unpublished release must return 404, received ${response.status}.`);
  }
  console.log(`Unpublished release ${seed.releaseId} correctly returns 404.`);
  process.exit(0);
}

if (!response.ok) {
  throw new Error(`Download failed with HTTP ${response.status}.`);
}
const bytes = Buffer.from(await response.arrayBuffer());
if (bytes.length !== seed.fileSizeBytes) {
  throw new Error(`Downloaded ${bytes.length} bytes, expected ${seed.fileSizeBytes}.`);
}
const sha256 = crypto.createHash('sha256').update(bytes).digest('hex');
if (sha256 !== seed.sha256) {
  throw new Error(`Downloaded APK SHA-256 ${sha256} does not match ${seed.sha256}.`);
}
console.log(
  `Downloaded ${bytes.length} bytes; SHA-256 ${sha256} matches the verified Doctor build.`,
);
