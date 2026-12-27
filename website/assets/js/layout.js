import { t, lang, setLang, escapeHtml } from './ui.js';

const NAV = [
  ['home', '/', 'navHome'],
  ['inspiration', '/inspiration.html', 'navInspiration'],
  ['knowledge', '/knowledge.html', 'navKnowledge'],
  ['doctors', '/doctors.html', 'navDoctors'],
  ['pharmacy', '/pharmacy.html', 'navPharmacy'],
  ['resources', '/resources.html', 'navResources'],
  ['media', '/media.html', 'navMedia'],
  ['about', '/about.html', 'navAbout'],
];

export function renderLayout(active) {
  const header = document.getElementById('site-header');
  if (header) {
    header.innerHTML = `<a class="skip-link" href="#main">Skip to content</a>
    <header class="site-header"><div class="container header-inner">
      <a class="brand" href="/"><img class="brand-mark" src="/assets/brand/relaxmet-mark.png" alt="" width="40" height="40"><span>RelaxMet<small>${t('tagline')}</small></span></a>
      <nav class="main-nav" id="main-nav" aria-label="Main">${NAV.map(([id, href, key]) => `<a href="${href}" ${id === active ? 'aria-current="page"' : ''}>${t(key)}</a>`).join('')}</nav>
      <div class="header-actions">
        <a class="icon-button" href="/search.html" aria-label="${t('search')}">⌕ <span class="hide-small">${t('search')}</span></a>
        <a class="icon-button" href="/account.html" aria-label="${t('navAccount')}">◍ <span class="hide-small">${t('navAccount')}</span></a>
        <button class="icon-button" id="lang-toggle">${t('language')}</button>
        <button class="icon-button nav-toggle" id="nav-toggle" aria-expanded="false" aria-controls="main-nav" aria-label="Menu">☰</button>
      </div>
    </div></header>`;
    document.getElementById('lang-toggle').onclick = () => setLang(lang === 'bn' ? 'en' : 'bn');
    const toggle = document.getElementById('nav-toggle');
    toggle.onclick = () => {
      const nav = document.getElementById('main-nav');
      const open = nav.classList.toggle('open');
      toggle.setAttribute('aria-expanded', String(open));
    };
  }

  const footer = document.getElementById('site-footer');
  if (footer) {
    footer.innerHTML = `<footer class="site-footer"><div class="container">
      <div class="footer-grid">
        <div><a class="brand" href="/" style="color:#fff"><img class="brand-mark" src="/assets/brand/relaxmet-mark.png" alt="" width="40" height="40"><span>RelaxMet</span></a>
          <p style="margin-top:14px;max-width:38ch">${lang === 'bn' ? 'বাংলাদেশের মানুষের জন্য অনুপ্রেরণা, ব্যক্তিগত বিকাশ, শেখার সামগ্রী ও ফ্রি ডিজিটাল রিসোর্সের একটা নির্ভরযোগ্য ঠিকানা।' : 'A trusted Bengali-first destination for inspiration, personal growth, learning material and free digital resources.'}</p></div>
        <div><h3>${lang === 'bn' ? 'কনটেন্ট' : 'Content'}</h3>
          <a href="/inspiration.html">${t('navInspiration')}</a><a href="/knowledge.html">${t('navKnowledge')}</a><a href="/doctors.html">${t('navDoctors')}</a><a href="/pharmacy.html">${t('navPharmacy')}</a><a href="/media.html">${t('navMedia')}</a></div>
        <div><h3>${lang === 'bn' ? 'রিসোর্স' : 'Resources'}</h3>
          <a href="/resources.html">${t('navResources')}</a><a href="/search.html">${t('search')}</a><a href="/contact.html">${lang === 'bn' ? 'যোগাযোগ' : 'Contact'}</a></div>
        <div><h3>${lang === 'bn' ? 'প্ল্যাটফর্ম' : 'Platform'}</h3>
          <a href="/about.html">${t('navAbout')}</a><a href="/privacy.html">${lang === 'bn' ? 'গোপনীয়তা নীতি' : 'Privacy policy'}</a><a href="/terms.html">${lang === 'bn' ? 'ব্যবহারের শর্ত' : 'Terms of use'}</a></div>
      </div>
      <div class="footer-bottom"><span>© ${new Date().getFullYear()} RelaxMet</span><span>${lang === 'bn' ? 'সব রিসোর্স মূল লেখক বা অনুমতিপ্রাপ্ত উৎস থেকে প্রকাশিত।' : 'All resources are original or published with permission.'}</span></div>
    </div></footer>`;
  }
}

// Downloads are real anchors so the browser handles them natively (no popup
// blocker involvement). This listener only records the counter afterwards.
export function bindDownloads(onDownload) {
  document.addEventListener('click', (event) => {
    const link = event.target.closest('[data-download-id]');
    if (!link) return;
    void onDownload(link.dataset.downloadId);
  });
}

export function currentSlug() {
  const params = new URLSearchParams(location.search);
  if (params.get('slug')) return params.get('slug');
  const match = location.pathname.match(/\/article\/([^/]+)/);
  return match ? decodeURIComponent(match[1]) : '';
}

export { escapeHtml };
