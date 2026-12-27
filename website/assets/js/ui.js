const STRINGS = {
  bn: {
    tagline: 'অনুপ্রেরণা • জ্ঞান • ডিজিটাল রিসোর্স',
    navHome: 'হোম', navInspiration: 'অনুপ্রেরণা', navKnowledge: 'জ্ঞান ও শেখা',
    navResources: 'রিসোর্স লাইব্রেরি', navMedia: 'অডিও ও ভিডিও', navAbout: 'আমাদের সম্পর্কে',
    navDoctors: 'ডাক্তার', navPharmacy: 'ফার্মেসি', navAccount: 'অ্যাকাউন্ট',
    search: 'খুঁজুন', searchPlaceholder: 'লেখা, বই, PDF বা অডিও খুঁজুন…',
    readMore: 'পড়ুন', download: 'ডাউনলোড', downloads: 'ডাউনলোড', views: 'বার পড়া হয়েছে',
    minuteRead: 'মিনিটের পড়া', allCategories: 'সব ক্যাটাগরি', sortNewest: 'নতুন আগে',
    sortPopular: 'জনপ্রিয় আগে', sortTitle: 'নাম অনুযায়ী', noResults: 'কিছু পাওয়া যায়নি',
    noResultsHint: 'অন্য শব্দ দিয়ে খুঁজুন বা ফিল্টার বদলে দেখুন।',
    demoNotice: 'প্রিভিউ মোড: নিচের কনটেন্টটি ডেমো। ফায়ারবেজ সংযুক্ত হলে অ্যাডমিন প্যানেলে প্রকাশিত আসল কনটেন্ট এখানেই দেখা যাবে।',
    liveNotice: 'কনটেন্ট সরাসরি ডেটাবেজ থেকে আসছে।',
    featured: 'নির্বাচিত', latest: 'সাম্প্রতিক', popular: 'জনপ্রিয়',
    listen: 'শুনুন', watch: 'দেখুন', language: 'English',
  },
  en: {
    tagline: 'Inspiration • Knowledge • Digital resources',
    navHome: 'Home', navInspiration: 'Inspiration', navKnowledge: 'Knowledge',
    navResources: 'Resource library', navMedia: 'Audio & video', navAbout: 'About',
    navDoctors: 'Doctors', navPharmacy: 'Pharmacy', navAccount: 'Account',
    search: 'Search', searchPlaceholder: 'Search articles, books, PDFs or audio…',
    readMore: 'Read', download: 'Download', downloads: 'downloads', views: 'reads',
    minuteRead: 'min read', allCategories: 'All categories', sortNewest: 'Newest first',
    sortPopular: 'Most popular', sortTitle: 'By title', noResults: 'Nothing found',
    noResultsHint: 'Try another keyword or change the filters.',
    demoNotice: 'Preview mode: demo content below. Once Firebase is connected, content published from the admin panel appears here.',
    liveNotice: 'Content is served live from the database.',
    featured: 'Featured', latest: 'Latest', popular: 'Popular',
    listen: 'Listen', watch: 'Watch', language: 'বাংলা',
  },
};

export let lang = localStorage.getItem('mb-lang') || 'bn';
export const t = (key) => STRINGS[lang][key] || STRINGS.bn[key] || key;
export const pick = (doc, base) => doc[`${base}${lang === 'bn' ? 'Bn' : 'En'}`] || doc[`${base}Bn`] || doc[`${base}En`] || '';

export function setLang(next) {
  lang = next;
  localStorage.setItem('mb-lang', next);
  document.documentElement.lang = next;
  window.dispatchEvent(new CustomEvent('mb:lang'));
}

const BN_DIGITS = { 0: '০', 1: '১', 2: '২', 3: '৩', 4: '৪', 5: '৫', 6: '৬', 7: '৭', 8: '৮', 9: '৯' };
export function num(value) {
  const text = String(value ?? 0);
  return lang === 'bn' ? text.replace(/[0-9]/g, (d) => BN_DIGITS[d]) : text;
}

export function bytes(size) {
  if (!size) return '—';
  const units = ['B', 'KB', 'MB', 'GB'];
  const index = Math.min(units.length - 1, Math.floor(Math.log(size) / Math.log(1024)));
  return `${num((size / 1024 ** index).toFixed(index ? 1 : 0))} ${units[index]}`;
}

export function dateLabel(value) {
  const date = value?.toDate ? value.toDate() : value ? new Date(value) : null;
  if (!date || Number.isNaN(date.getTime())) return '';
  return new Intl.DateTimeFormat(lang === 'bn' ? 'bn-BD' : 'en-GB', { day: 'numeric', month: 'long', year: 'numeric' }).format(date);
}

export const escapeHtml = (value = '') => String(value).replace(/[&<>"']/g, (char) => (
  { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[char]
));

export function cover(doc, tone = 1) {
  const letter = escapeHtml((pick(doc, 'title') || 'ম').trim().charAt(0));
  const image = doc.coverImageUrl || doc.thumbnailUrl;
  return `<div class="cover tone-${tone}">${image ? `<img src="${escapeHtml(image)}" alt="" loading="lazy">` : ''}<span>${letter}</span></div>`;
}

export function articleCard(article, tone = 1) {
  const href = `/article.html?slug=${encodeURIComponent(article.id || article.slug)}`;
  return `<article class="card reveal">
    <a href="${href}" aria-label="${escapeHtml(pick(article, 'title'))}">${cover(article, tone)}</a>
    <div class="card-body">
      <span class="chip">${escapeHtml(article.category || article.section || '')}</span>
      <h3><a href="${href}">${escapeHtml(pick(article, 'title'))}</a></h3>
      <p>${escapeHtml(pick(article, 'excerpt')).slice(0, 150)}</p>
      <div class="meta"><span>${escapeHtml(article.authorName || '')}</span><span>${num(article.readingMinutes || 4)} ${t('minuteRead')}</span><span>${dateLabel(article.publishedAt || article.createdAt)}</span></div>
    </div>
  </article>`;
}

export function resourceCard(resource) {
  const type = (resource.fileType || 'file').toUpperCase();
  const url = resource.fileUrl || '';
  const usable = /^(https:\/\/|\/)\S+$/.test(url);
  const local = url.startsWith('/');
  const action = usable
    ? `<a class="button small" href="${escapeHtml(url)}" ${local ? `download="${escapeHtml(resource.fileName || '')}"` : 'target="_blank" rel="noopener"'} data-download-id="${escapeHtml(resource.id)}">${t('download')}</a>`
    : `<span class="chip neutral">${lang === 'bn' ? 'ফাইল এখনো যুক্ত হয়নি' : 'File not attached yet'}</span>`;
  return `<article class="card resource-card reveal">
    <div class="card-body">
      <div class="resource-top">
        <div><span class="chip amber">${escapeHtml(resource.category || '')}</span>
        <h3 style="margin-top:10px">${escapeHtml(pick(resource, 'title'))}</h3></div>
        <span class="file-badge">${escapeHtml(type)}</span>
      </div>
      <p>${escapeHtml(pick(resource, 'description')).slice(0, 160)}</p>
      <div class="meta"><span>${bytes(resource.fileSizeBytes)}</span><span>${num(resource.downloads || 0)} ${t('downloads')}</span><span>${escapeHtml(resource.authorSource || '')}</span></div>
      <div class="resource-actions">${action}${resource.demo ? '<span class="chip neutral">Demo</span>' : ''}</div>
    </div>
  </article>`;
}

export function audioCard(item) {
  return `<article class="card media-card reveal"><div class="card-body">
    <span class="chip">${escapeHtml(item.category || '')}</span>
    <h3>${escapeHtml(pick(item, 'title'))}</h3>
    <p>${escapeHtml(pick(item, 'description')).slice(0, 120)}</p>
    <audio controls preload="none" src="${escapeHtml(item.audioUrl || '')}"></audio>
  </div></article>`;
}

export function videoCard(item) {
  return `<article class="card media-card reveal"><div class="card-body">
    <h3>${escapeHtml(pick(item, 'title'))}</h3>
    <video controls preload="none" poster="${escapeHtml(item.thumbnailUrl || '')}" src="${escapeHtml(item.videoUrl || '')}"></video>
    <p>${escapeHtml(pick(item, 'description')).slice(0, 140)}</p>
  </div></article>`;
}

export function toast(message) {
  document.querySelector('.toast')?.remove();
  const node = document.createElement('div');
  node.className = 'toast';
  node.setAttribute('role', 'status');
  node.textContent = message;
  document.body.append(node);
  setTimeout(() => node.remove(), 5000);
}

export function emptyState() {
  return `<div class="empty-state"><h3>${t('noResults')}</h3><p>${t('noResultsHint')}</p></div>`;
}

export const skeletons = (count = 3) => Array.from({ length: count }, () => '<div class="skeleton"></div>').join('');

let revealObserver;

function scanReveals() {
  const nodes = document.querySelectorAll('.reveal:not(.visible)');
  if (!('IntersectionObserver' in window)) { nodes.forEach((n) => n.classList.add('visible')); return; }
  if (!revealObserver) {
    revealObserver = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) { entry.target.classList.add('visible'); revealObserver.unobserve(entry.target); }
      });
    }, { rootMargin: '0px 0px -40px' });
  }
  nodes.forEach((node) => revealObserver.observe(node));
}

export function observeReveal() { scanReveals(); }

// Cards are injected asynchronously after filtering/pagination, so watch the
// DOM instead of relying on each page to re-run the reveal scan.
if (typeof document !== 'undefined') {
  scanReveals();
  new MutationObserver((mutations) => {
    if (mutations.some((mutation) => mutation.addedNodes.length)) scanReveals();
  }).observe(document.body, { childList: true, subtree: true });
}
