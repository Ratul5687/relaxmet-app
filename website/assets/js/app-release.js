import { watchPublished, watchSiteSettings } from './live.js';
import { bytes, dateLabel, escapeHtml, lang, num, pick } from './ui.js';

let timer;
let settings = null;
let releases = [];

const validApk = (url) => typeof url === 'string' && /^https:\/\/\S+$/.test(url);

// The Android APK is published to this path by CI (build → release → hosting
// deploy). We probe it first so the download button never points at a missing
// file, and so the site works without any admin-published release document.
const DIRECT_APK = '/assets/downloads/relaxmet.apk';
let directApk = null;

async function directApkReady() {
  if (directApk !== null) return directApk;
  try {
    const response = await fetch(DIRECT_APK, { method: 'HEAD', cache: 'no-store' });
    directApk = response.ok;
  } catch {
    directApk = false;
  }
  return directApk;
}

function downloadButton() {
  return `<div class="resource-actions"><a class="button" href="${DIRECT_APK}" download>${lang === 'bn' ? 'APK ডাউনলোড করুন' : 'Download APK'}</a></div>`;
}

function renderCountdown() {
  const host = document.getElementById('countdown');
  if (!host) return;
  const launch = settings?.launchAt?.toDate ? settings.launchAt.toDate() : settings?.launchAt ? new Date(settings.launchAt) : null;
  if (!launch || Number.isNaN(launch.getTime())) {
    host.innerHTML = `<div class="notice">${lang === 'bn' ? 'লঞ্চের তারিখ শীঘ্রই ঘোষণা করা হবে।' : 'The launch date will be announced soon.'}</div>`;
    return;
  }
  const diff = launch.getTime() - Date.now();
  if (diff <= 0) {
    host.innerHTML = `<div class="quote-panel" style="text-align:center"><blockquote>${lang === 'bn' ? 'আমরা লাইভ হয়েছি!' : 'We are live!'}</blockquote><cite>${lang === 'bn' ? 'লঞ্চ দিবস' : 'Launch day'} — ${dateLabel(launch)}</cite></div>`;
    return;
  }
  const days = Math.floor(diff / 86400000);
  const hours = Math.floor(diff / 3600000) % 24;
  const minutes = Math.floor(diff / 60000) % 60;
  const seconds = Math.floor(diff / 1000) % 60;
  const labels = lang === 'bn' ? ['দিন', 'ঘণ্টা', 'মিনিট', 'সেকেন্ড'] : ['Days', 'Hours', 'Minutes', 'Seconds'];
  host.innerHTML = `<div class="hero-stats" style="border:0;margin-top:18px;padding-top:0">${[days, hours, minutes, seconds]
    .map((value, index) => `<div><strong>${num(String(value).padStart(2, '0'))}</strong><span>${labels[index]}</span></div>`).join('')}</div>
    <p style="color:#b9cfc8;margin:8px 0 0;font-size:0.9rem">${lang === 'bn' ? 'লঞ্চ' : 'Launch'}: ${dateLabel(launch)} (Asia/Dhaka)</p>`;
}

function releaseRow(release) {
  const apk = validApk(release.apkUrl);
  return `<div class="article-footer-box" style="margin-top:12px;display:flex;flex-wrap:wrap;gap:10px;align-items:center;justify-content:space-between">
    <div><strong>v${escapeHtml(release.versionName || '')}</strong> <span style="color:var(--muted)">· ${dateLabel(release.releaseDate)}</span>
    <p style="margin:4px 0 0;color:var(--muted);font-size:0.92rem">${escapeHtml(pick(release, 'notes')).slice(0, 120)}</p></div>
    ${apk ? `<a class="button secondary small" href="${escapeHtml(release.apkUrl)}" target="_blank" rel="noopener">APK</a>` : ''}
  </div>`;
}

async function renderReleases() {
  const host = document.getElementById('app-releases');
  if (!host) return;
  const downloadable = await directApkReady();
  const sorted = [...releases].sort((a, b) => String(b.releaseDate || '').localeCompare(String(a.releaseDate || '')));
  const latest = sorted.find((release) => release.isLatest) || sorted[0];
  if (!latest) {
    host.innerHTML = downloadable
      ? `<div class="card"><div class="card-body">
          <span class="chip">${lang === 'bn' ? 'অ্যান্ড্রয়েড অ্যাপ' : 'Android app'}</span>
          <h3 style="font-size:1.6rem">RelaxMet APK</h3>
          <div class="meta"><span>Android 6.0+</span><span>${lang === 'bn' ? 'ইনস্টল ফাইল' : 'Installer file'}</span></div>
          <p>${lang === 'bn' ? 'ফোনে ডাউনলোড করে সরাসরি ইনস্টল করুন। প্রথমবার "Install unknown apps" অনুমতি দিতে হবে।' : 'Download on your phone and install it directly. Allow "install unknown apps" the first time.'}</p>
          ${downloadButton()}
        </div></div>`
      : `<div class="empty-state"><h3>${lang === 'bn' ? 'এখনো কোনো APK প্রকাশিত হয়নি' : 'No APK has been published yet'}</h3>
      <p>${lang === 'bn' ? 'অ্যাপ প্রস্তুত হলে অ্যাডমিন প্যানেল থেকে রিলিজ যুক্ত হবে এবং ডাউনলোড বাটন এখানে দেখা যাবে।' : 'Releases published from the admin panel will appear here with a download button.'}</p></div>`;
    return;
  }
  const apk = validApk(latest.apkUrl);
  host.innerHTML = `<div class="card"><div class="card-body">
      <span class="chip">${lang === 'bn' ? 'সর্বশেষ সংস্করণ' : 'Latest version'}</span>
      <h3 style="font-size:1.6rem">v${escapeHtml(latest.versionName || '')}</h3>
      <div class="meta"><span>${dateLabel(latest.releaseDate)}</span>${latest.fileSizeBytes ? `<span>${bytes(latest.fileSizeBytes)}</span>` : ''}<span>Android APK</span></div>
      <p>${escapeHtml(pick(latest, 'notes'))}</p>
      ${apk ? `<div class="resource-actions"><a class="button" href="${escapeHtml(latest.apkUrl)}" target="_blank" rel="noopener">${lang === 'bn' ? 'APK ডাউনলোড করুন' : 'Download APK'}</a></div>`
        : downloadable ? downloadButton()
        : `<span class="notice warn" style="margin:0">${lang === 'bn' ? 'এই সংস্করণের APK ফাইল এখনো যুক্ত হয়নি।' : 'The APK file for this version is not attached yet.'}</span>`}
    </div></div>
    ${sorted.length > 1 ? `<h3 style="margin-top:28px">${lang === 'bn' ? 'আগের রিলিজ' : 'Previous releases'}</h3>${sorted.filter((r) => r.id !== latest.id).map(releaseRow).join('')}` : ''}`;
}

function renderSettings() {
  const announcement = document.getElementById('site-announcement');
  if (announcement) {
    const text = pick(settings || {}, 'announcement');
    announcement.innerHTML = text ? `<div class="notice">${escapeHtml(text)}</div>` : '';
  }
  const social = document.getElementById('social-links');
  if (social) {
    const links = [
      [settings?.facebookUrl, 'Facebook'], [settings?.youtubeUrl, 'YouTube'],
      [settings?.telegramUrl, 'Telegram'],
      [settings?.contactEmail ? `mailto:${settings.contactEmail}` : '', lang === 'bn' ? 'ইমেইল' : 'Email'],
    ].filter(([url]) => validApk(url) || String(url).startsWith('mailto:'));
    social.innerHTML = links.length
      ? links.map(([url, label]) => `<a class="button secondary small" href="${escapeHtml(url)}" target="_blank" rel="noopener">${label}</a>`).join('')
      : `<a class="button secondary small" href="/contact.html">${lang === 'bn' ? 'যোগাযোগ' : 'Contact'}</a>`;
  }
}

export async function initAppSections() {
  clearInterval(timer);
  await watchSiteSettings((data) => { settings = data; renderCountdown(); renderSettings(); });
  await watchPublished('appReleases', (data) => { releases = data; renderReleases(); });
  timer = setInterval(renderCountdown, 1000);
  window.addEventListener('mb:lang', () => { renderCountdown(); renderReleases(); renderSettings(); });
}
