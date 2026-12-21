import { boot, mount } from './boot.js';
import { fetchCollection, fetchArticle } from './data.js';
import { articleCard, emptyState, skeletons, num, t, lang, pick, escapeHtml, dateLabel, toast } from './ui.js';
import { currentSlug } from './layout.js';

const state = { term: '', category: '', tag: '' };

async function renderList(section) {
  const articles = (await fetchCollection('articles', { published: true }))
    .filter((article) => !section || article.section === section);
  const categories = [...new Set(articles.map((a) => a.category).filter(Boolean))];
  const titles = {
    inspiration: lang === 'bn' ? 'অনুপ্রেরণা ও মোটিভেশন' : 'Inspiration & motivation',
    knowledge: lang === 'bn' ? 'জ্ঞান ও শেখা' : 'Knowledge & learning',
  };
  const subtitles = {
    inspiration: lang === 'bn' ? 'সত্যিকারের সাফল্যের গল্প, মন মজবুত করার ভাবনা, লক্ষ্য ঠিক করা আর এগিয়ে যাওয়ার প্রেরণা।' : 'Real success stories, mindset, goals and the drive to keep moving.',
    knowledge: lang === 'bn' ? 'পড়াশোনার কৌশল, প্রোডাক্টিভিটি, ক্যারিয়ার, যোগাযোগ, অর্থ ও প্রযুক্তি — ব্যবহারিক জ্ঞান।' : 'Study techniques, productivity, career, communication, finance and technology.',
  };
  mount(`<section class="section"><div class="container">
    <div class="section-head"><div><span class="eyebrow">${t(section === 'knowledge' ? 'navKnowledge' : 'navInspiration')}</span>
      <h1>${titles[section] || titles.inspiration}</h1><p>${subtitles[section] || subtitles.inspiration}</p></div></div>
    <div id="content-status" class="notice warn"></div>
    <div class="filter-bar"><input type="search" id="q" placeholder="${t('searchPlaceholder')}" value="${escapeHtml(state.term)}" aria-label="${t('search')}"></div>
    <div class="chip-row" id="cats"><button data-cat="" aria-pressed="${!state.category}">${t('allCategories')}</button>${categories.map((c) => `<button data-cat="${escapeHtml(c)}" aria-pressed="${c === state.category}">${escapeHtml(c)}</button>`).join('')}</div>
    <h2 class="visually-hidden">${lang === 'bn' ? 'সব লেখা' : 'All articles'}</h2>
    <div class="grid cols-3" id="results"></div></div></section>`);
  const draw = () => {
    const needle = state.term.trim().toLowerCase();
    const list = articles.filter((article) => {
      const text = [article.titleBn, article.titleEn, article.excerptBn, article.bodyBn, article.authorName]
        .filter(Boolean).join(' ').toLowerCase();
      return (!needle || text.includes(needle)) && (!state.category || article.category === state.category);
    });
    document.getElementById('results').innerHTML = list.map((a, i) => articleCard(a, (i % 4) + 1)).join('') || emptyState();
    document.querySelectorAll('#cats button').forEach((button) => {
      button.onclick = () => {
        state.category = button.dataset.cat;
        document.querySelectorAll('#cats button').forEach((b) => b.setAttribute('aria-pressed', String(b === button)));
        draw();
      };
    });
  };
  document.getElementById('q').oninput = (e) => { state.term = e.target.value; draw(); };
  draw();
}

async function renderDetail() {
  const slug = currentSlug();
  const article = await fetchArticle(slug);
  if (!article) {
    mount(`<section class="section"><div class="container article-layout">${emptyState()}<p style="text-align:center;margin-top:20px"><a class="button secondary" href="/inspiration.html">${t('navInspiration')}</a></p></div></section>`);
    return;
  }
  const body = pick(article, 'body').split(/\n{2,}/).map((p) => `<p>${escapeHtml(p).replace(/\n/g, '<br>')}</p>`).join('');
  const all = await fetchCollection('articles', { published: true });
  const related = all.filter((a) => a.id !== article.id && (a.category === article.category || a.section === article.section)).slice(0, 3);
  document.title = `${pick(article, 'title')} — মনের বন্ধু`;
  document.querySelector('meta[name="description"]')?.setAttribute('content', pick(article, 'excerpt'));
  mount(`<section class="article-hero"><div class="container article-layout">
      <span class="chip">${escapeHtml(article.category || '')}</span>
      <h1>${escapeHtml(pick(article, 'title'))}</h1>
      <div class="meta" style="font-size:0.95rem"><span>${escapeHtml(article.authorName || '')}</span><span>${dateLabel(article.publishedAt || article.createdAt)}</span><span>${num(article.readingMinutes || 4)} ${t('minuteRead')}</span><span>${num(article.views || 0)} ${t('views')}</span></div>
    </div></section>
    <section class="section tight"><div class="container article-layout">
      <div class="prose">${body}</div>
      <div class="article-footer-box">
        <strong>${lang === 'bn' ? 'লেখাটি ভালো লেগেছে?' : 'Found this useful?'}</strong>
        <div class="share-row">
          <button class="button secondary small" id="share">${lang === 'bn' ? 'শেয়ার করুন' : 'Share'}</button>
          <button class="button secondary small" id="copy">${lang === 'bn' ? 'লিংক কপি' : 'Copy link'}</button>
          <a class="button secondary small" href="/resources.html">${t('navResources')}</a>
        </div>
      </div>
    </div></section>
    ${related.length ? `<section class="section alt"><div class="container"><div class="section-head"><h2>${lang === 'bn' ? 'আরও পড়ুন' : 'Related reading'}</h2></div><div class="grid cols-3">${related.map((a, i) => articleCard(a, i + 1)).join('')}</div></div></section>` : ''}`);
  const url = `${location.origin}/article?slug=${encodeURIComponent(article.id || article.slug)}`;
  document.querySelector('link[rel="canonical"]')?.setAttribute('href', url);
  document.querySelector('meta[property="og:url"]')?.setAttribute('content', url);
  document.getElementById('copy').onclick = async () => {
    await navigator.clipboard.writeText(url);
    toast(lang === 'bn' ? 'লিংক কপি হয়েছে' : 'Link copied');
  };
  document.getElementById('share').onclick = async () => {
    if (navigator.share) await navigator.share({ title: pick(article, 'title'), url });
    else { await navigator.clipboard.writeText(url); toast(lang === 'bn' ? 'লিংক কপি হয়েছে' : 'Link copied'); }
  };
}

const page = document.body.dataset.page;
mount(`<div class="section"><div class="container"><div class="grid cols-3">${skeletons(3)}</div></div></div>`);
await boot();
if (page === 'article') await renderDetail();
else {
  const section = page === 'knowledge' ? 'knowledge' : 'inspiration';
  await renderList(section);
  window.addEventListener('mb:lang', () => renderList(section));
}
