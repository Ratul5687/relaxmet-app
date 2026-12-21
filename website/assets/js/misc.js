import { boot, mount } from './boot.js';
import { searchContent, submitForm } from './data.js';
import { articleCard, resourceCard, audioCard, videoCard, emptyState, num, t, lang, escapeHtml, toast } from './ui.js';
import { bindDownloads } from './layout.js';
import { downloadResource, cacheResources } from './resources.js';

const page = document.body.dataset.page;

async function renderSearch(initial = '') {
  mount(`<section class="section"><div class="container">
    <div class="section-head"><div><h1>${t('search')}</h1><p>${lang === 'bn' ? 'লেখা, PDF, বই, অডিও ও ভিডিও — সব জায়গায় একসাথে খুঁজুন।' : 'Search articles, PDFs, books, audio and video at once.'}</p></div></div>
    <form id="search-form" class="filter-bar"><input type="search" id="q" name="q" value="${escapeHtml(initial)}" placeholder="${t('searchPlaceholder')}" aria-label="${t('search')}"><button class="button" type="submit">${t('search')}</button></form>
    <div class="chip-row" id="popular"></div>
    <h2 class="visually-hidden">${lang === 'bn' ? 'অনুসন্ধানের ফলাফল' : 'Search results'}</h2>
    <div id="results"></div></div></section>`);
  const popular = lang === 'bn' ? ['মোটিভেশন', 'পড়াশোনা', 'সময় ব্যবস্থাপনা', 'PDF'] : ['motivation', 'study', 'time management', 'PDF'];
  document.getElementById('popular').innerHTML = popular.map((word) => `<button type="button">${word}</button>`).join('');
  document.querySelectorAll('#popular button').forEach((button) => {
    button.onclick = () => { document.getElementById('q').value = button.textContent; run(button.textContent); };
  });
  document.getElementById('search-form').onsubmit = (event) => {
    event.preventDefault();
    run(document.getElementById('q').value);
  };
  async function run(term) {
    const data = await searchContent(term);
    cacheResources(data.resources);
    const total = data.articles.length + data.resources.length + data.audioContent.length + data.videoContent.length;
    const block = (title, items, card) => items.length
      ? `<h2 style="margin-top:34px">${title} <span style="color:var(--muted);font-size:0.9rem">(${num(items.length)})</span></h2><div class="grid cols-3" style="margin-top:16px">${items.map(card).join('')}</div>` : '';
    document.getElementById('results').innerHTML = !term.trim()
      ? `<div class="empty-state">${lang === 'bn' ? 'কী খুঁজতে চান লিখুন — যেমন “সময় ব্যবস্থাপনা”।' : 'Type what you need, for example “time management”.'}</div>`
      : (total === 0 ? emptyState() : block(lang === 'bn' ? 'লেখা' : 'Articles', data.articles, (a) => articleCard(a, 1))
        + block(t('navResources'), data.resources, resourceCard)
        + block(lang === 'bn' ? 'অডিও' : 'Audio', data.audioContent, audioCard)
        + block(lang === 'bn' ? 'ভিডিও' : 'Video', data.videoContent, videoCard));
  }
  if (initial) await run(initial);
}

function renderContact() {
  mount(`<section class="section"><div class="container" style="max-width:720px">
    <h1>${lang === 'bn' ? 'যোগাযোগ করুন' : 'Contact us'}</h1>
    <h2 class="visually-hidden">${lang === 'bn' ? 'যোগাযোগের ফর্ম' : 'Contact form'}</h2>
    <p style="color:var(--muted)">${lang === 'bn' ? 'মতামত, ভুল সংশোধন, রিসোর্স জমা দেওয়ার অনুরোধ বা সহযোগিতার প্রস্তাব — লিখে পাঠান।' : 'Feedback, corrections, resource submissions or collaboration proposals.'}</p>
    <div id="content-status" class="notice warn"></div>
    <form id="contact-form">
      <div class="field"><label for="name">${lang === 'bn' ? 'নাম' : 'Name'}</label><input id="name" name="name" type="text" required maxlength="120"></div>
      <div class="field"><label for="email">${lang === 'bn' ? 'ইমেইল' : 'Email'}</label><input id="email" name="email" type="email" required maxlength="160"></div>
      <div class="field"><label for="subject">${lang === 'bn' ? 'বিষয়' : 'Subject'}</label><input id="subject" name="subject" type="text" required maxlength="160"></div>
      <div class="field"><label for="message">${lang === 'bn' ? 'বার্তা' : 'Message'}</label><textarea id="message" name="message" required maxlength="4000"></textarea></div>
      <button class="button" type="submit">${lang === 'bn' ? 'বার্তা পাঠান' : 'Send message'}</button>
    </form></div></section>`);
  document.getElementById('contact-form').onsubmit = async (event) => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(event.target).entries());
    const result = await submitForm('contactMessages', { ...data, status: 'new' });
    toast(result.ok
      ? (lang === 'bn' ? 'আপনার বার্তা পৌঁছেছে। ধন্যবাদ!' : 'Your message has been received. Thank you!')
      : (lang === 'bn' ? 'প্রিভিউ মোডে বার্তা সংরক্ষিত হয়নি। লাইভ ডেটাবেজ সংযুক্ত হলে এই ফর্ম কাজ করবে।' : 'Message not stored in preview mode; it works once the live database is connected.'));
    if (result.ok) event.target.reset();
  };
}

bindDownloads(downloadResource);
await boot();
if (page === 'search') {
  const initial = new URLSearchParams(location.search).get('q') || '';
  await renderSearch(initial);
  window.addEventListener('mb:lang', () => renderSearch(initial));
} else if (page === 'contact') {
  renderContact();
  window.addEventListener('mb:lang', renderContact);
} else {
  // Static informational pages still get the shared header, footer and demo notice.
}
