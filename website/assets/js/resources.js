import { boot, mount } from './boot.js';
import { fetchCollection, registerDownload } from './data.js';
import { resourceCard, emptyState, skeletons, num, t, lang, pick, toast, escapeHtml } from './ui.js';
import { bindDownloads } from './layout.js';

const registry = new Map();
export function cacheResources(list) { list.forEach((item) => registry.set(item.id, item)); }

export async function downloadResource(id) {
  if (!registry.size) cacheResources(await fetchCollection('resources', { published: true }));
  const resource = registry.get(id);
  if (!resource) return;
  const counted = await registerDownload(resource);
  if (resource.demo) return;
  resource.downloads = (resource.downloads || 0) + 1;
  if (!counted) {
    toast(lang === 'bn' ? 'ডাউনলোড হয়েছে; প্রিভিউ মোডে গণনা সংরক্ষিত হয়নি।' : 'Downloaded; the counter is not saved in preview mode.');
  }
}

const state = { term: '', category: '', type: '', sort: 'newest' };

function applyFilters(resources) {
  const needle = state.term.trim().toLowerCase();
  let list = resources.filter((item) => {
    const text = [item.titleBn, item.titleEn, item.descriptionBn, item.descriptionEn, item.authorSource]
      .filter(Boolean).join(' ').toLowerCase();
    return (!needle || text.includes(needle))
      && (!state.category || item.category === state.category)
      && (!state.type || item.fileType === state.type);
  });
  if (state.sort === 'popular') list = list.sort((a, b) => (b.downloads || 0) - (a.downloads || 0));
  else if (state.sort === 'title') list = list.sort((a, b) => pick(a, 'title').localeCompare(pick(b, 'title')));
  return list;
}

async function renderLibrary() {
  const resources = await fetchCollection('resources', { published: true });
  cacheResources(resources);
  const categories = [...new Set(resources.map((r) => r.category).filter(Boolean))];
  const types = [...new Set(resources.map((r) => r.fileType).filter(Boolean))];
  mount(`
    <section class="section"><div class="container">
      <div class="section-head"><div><span class="eyebrow">${t('navResources')}</span>
        <h1>${lang === 'bn' ? 'ডিজিটাল রিসোর্স লাইব্রেরি' : 'Digital resource library'}</h1>
        <p>${lang === 'bn' ? 'PDF, ই-বুক, পড়ার নোট, গাইড, চেকলিস্ট ও টেমপ্লেট — খুঁজে নিন, ডাউনলোড করুন।' : 'Search and download PDFs, e-books, study notes, guides, checklists and templates.'}</p></div></div>
      <div id="content-status" class="notice warn"></div>
      <div class="filter-bar">
        <input type="search" id="q" value="${escapeHtml(state.term)}" placeholder="${t('searchPlaceholder')}" aria-label="${t('search')}">
        <select id="cat" aria-label="${t('allCategories')}"><option value="">${t('allCategories')}</option>${categories.map((c) => `<option ${c === state.category ? 'selected' : ''}>${escapeHtml(c)}</option>`).join('')}</select>
        <select id="type" aria-label="File type"><option value="">${lang === 'bn' ? 'সব ফাইল' : 'All file types'}</option>${types.map((c) => `<option ${c === state.type ? 'selected' : ''}>${escapeHtml(c.toUpperCase())}</option>`).join('')}</select>
        <select id="sort" aria-label="Sort"><option value="newest">${t('sortNewest')}</option><option value="popular" ${state.sort === 'popular' ? 'selected' : ''}>${t('sortPopular')}</option><option value="title" ${state.sort === 'title' ? 'selected' : ''}>${t('sortTitle')}</option></select>
      </div>
      <p id="result-count" style="color:var(--muted)"></p>
      <h2 class="visually-hidden">${lang === 'bn' ? 'সব রিসোর্স' : 'All resources'}</h2>
      <div class="grid cols-3" id="results"></div>
    </div></section>`);
  const draw = () => {
    const list = applyFilters(resources);
    document.getElementById('result-count').textContent = `${num(list.length)} ${lang === 'bn' ? 'টি রিসোর্স' : 'resources'}`;
    document.getElementById('results').innerHTML = list.map(resourceCard).join('') || emptyState();
  };
  document.getElementById('q').oninput = (e) => { state.term = e.target.value; draw(); };
  document.getElementById('cat').onchange = (e) => { state.category = e.target.value; draw(); };
  document.getElementById('type').onchange = (e) => { state.type = e.target.value.toLowerCase(); draw(); };
  document.getElementById('sort').onchange = (e) => { state.sort = e.target.value; draw(); };
  draw();
}

if (document.body.dataset.page === 'resources') {
  bindDownloads(downloadResource);
  mount(`<div class="section"><div class="container"><div class="grid cols-3">${skeletons(3)}</div></div></div>`);
  await boot();
  await renderLibrary();
  window.addEventListener('mb:lang', renderLibrary);
}
