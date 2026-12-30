// RelaxMet Doctor download page.
//
// The page never hardcodes a version or an APK URL. It reads the release that
// the admin panel currently marks as published, then links to the Worker
// download endpoint for that release id. When nothing is published, or when the
// release is unpublished, the download button stays disabled.

const WORKER_BASE = 'https://relaxmet-ai.sarowar-aipro71.workers.dev';
const COLLECTION = 'doctorAppReleases';

const ANDROID_NAMES = {
  21: '5.0',
  22: '5.1',
  23: '6.0',
  24: '7.0',
  25: '7.1',
  26: '8.0',
  27: '8.1',
  28: '9',
  29: '10',
  30: '11',
  31: '12',
  32: '12L',
  33: '13',
  34: '14',
  35: '15',
  36: '16',
};

const el = (id) => document.getElementById(id);

function numberValue(field) {
  if (!field) return 0;
  const raw = field.integerValue ?? field.doubleValue ?? 0;
  const value = Number(raw);
  return Number.isFinite(value) ? value : 0;
}

function stringValue(field) {
  return field && typeof field.stringValue === 'string' ? field.stringValue : '';
}

function formatSize(bytes) {
  if (!bytes) return '—';
  const mb = bytes / (1024 * 1024);
  return `${mb.toFixed(2)} MB (${bytes.toLocaleString('en-US')} bytes)`;
}

function formatDate(timestamp) {
  if (!timestamp) return '—';
  const date = new Date(timestamp);
  if (Number.isNaN(date.getTime())) return '—';
  const day = String(date.getDate()).padStart(2, '0');
  const month = String(date.getMonth() + 1).padStart(2, '0');
  return `${date.getFullYear()}-${month}-${day}`;
}

function androidLabel(minSdk) {
  if (!minSdk) return 'Android 6.0 (API 23)';
  const name = ANDROID_NAMES[minSdk];
  return name ? `Android ${name} (API ${minSdk})` : `API ${minSdk}`;
}

function setStatus(message, isError = false) {
  const node = el('release-status');
  if (!node) return;
  node.textContent = message;
  node.style.color = isError ? '#a5462f' : '';
}

function disableDownload(message) {
  const button = el('download-button');
  if (!button) return;
  button.setAttribute('href', '#');
  button.setAttribute('aria-disabled', 'true');
  button.classList.add('is-disabled');
  button.textContent = 'এখনো প্রকাশিত হয়নি';
  if (message) setStatus(message);
}

async function firebaseConfig() {
  const response = await fetch('/__/firebase/init.json', { cache: 'no-cache' });
  if (!response.ok) throw new Error('Firebase configuration is unavailable.');
  const config = await response.json();
  if (!config || !config.projectId || !config.apiKey) {
    throw new Error('Firebase configuration is incomplete.');
  }
  return config;
}

async function loadPublishedRelease() {
  const config = await firebaseConfig();
  const url = `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(
    config.projectId,
  )}/databases/(default)/documents:runQuery?key=${encodeURIComponent(config.apiKey)}`;
  const body = {
    structuredQuery: {
      from: [{ collectionId: COLLECTION }],
      where: {
        fieldFilter: {
          field: { fieldPath: 'published' },
          op: 'EQUAL',
          value: { booleanValue: true },
        },
      },
      limit: 20,
    },
  };
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (!response.ok) {
    const text = await response.text();
    throw new Error(`Firestore query failed (${response.status}): ${text.slice(0, 160)}`);
  }
  const rows = await response.json();
  let latest = null;
  for (const row of rows) {
    if (!row || !row.document) continue;
    const fields = row.document.fields || {};
    const id = row.document.name.split('/').pop();
    const code = numberValue(fields.versionCode);
    if (!latest || code > latest.versionCode) {
      latest = { id, fields, versionCode: code };
    }
  }
  return latest;
}

function render(release) {
  const versionNode = el('release-version');
  const sizeNode = el('release-size');
  const dateNode = el('release-date');
  const minNode = el('release-min-android');
  const requirementAndroid = el('requirement-android');
  const requirementSize = el('requirement-size');
  const button = el('download-button');
  const checksumNode = el('release-checksum');
  const notesNode = el('release-notes');

  const versionName = stringValue(release.fields.versionName) || '—';
  const versionCode = numberValue(release.fields.versionCode);
  const size = numberValue(release.fields.fileSizeBytes);
  const minSdk = numberValue(release.fields.minSdk) || 23;
  const released = release.fields.releaseDate && release.fields.releaseDate.timestampValue;
  const notesBn = stringValue(release.fields.notesBn);
  const notesEn = stringValue(release.fields.notesEn);
  const sha256 = stringValue(release.fields.sha256);

  if (versionNode) {
    versionNode.textContent = versionCode ? `v${versionName} (${versionCode})` : `v${versionName}`;
  }
  if (sizeNode) sizeNode.textContent = formatSize(size);
  if (dateNode) dateNode.textContent = formatDate(released);
  if (minNode) minNode.textContent = androidLabel(minSdk);
  if (requirementAndroid) requirementAndroid.textContent = `${androidLabel(minSdk)} বা নতুন`;
  if (requirementSize) requirementSize.textContent = formatSize(size);

  if (notesNode) {
    const notes = notesBn || notesEn;
    notesNode.textContent = notes;
    notesNode.hidden = !notes;
  }

  if (checksumNode && sha256) {
    checksumNode.textContent = `SHA-256: ${sha256}`;
    checksumNode.hidden = false;
  }

  if (button) {
    const href = `${WORKER_BASE}/v1/doctor-app/download?releaseId=${encodeURIComponent(release.id)}`;
    button.setAttribute('href', href);
    button.removeAttribute('aria-disabled');
    button.classList.remove('is-disabled');
    button.textContent = `ডাউনলোড করুন · v${versionName} (${(size / (1024 * 1024)).toFixed(1)} MB)`;
    button.setAttribute('download', `relaxmet-doctor-${versionName}.apk`);
  }
  setStatus('এটি অ্যাডমিন প্যানেল থেকে প্রকাশিত সর্বশেষ সংস্করণ।');
}

async function init() {
  const year = el('year');
  if (year) year.textContent = String(new Date().getFullYear());

  try {
    const release = await loadPublishedRelease();
    if (!release) {
      disableDownload('এই মুহূর্তে কোনো সংস্করণ প্রকাশিত নেই। অনুগ্রহ করে পরে আবার দেখুন।');
      return;
    }
    render(release);
  } catch (error) {
    console.error(error);
    disableDownload('সংস্করণের তথ্য লোড করা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করে পেজটি রিফ্রেশ করুন।');
  }
}

init();
