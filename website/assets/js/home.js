import { boot, mount } from './boot.js';
import { fetchCollection, submitForm } from './data.js';
import { articleCard, resourceCard, audioCard, videoCard, num, t, lang, pick, escapeHtml, toast } from './ui.js';
import { bindDownloads } from './layout.js';
import { downloadResource } from './resources.js';
import { initAppSections } from './app-release.js';

const QUOTES = [
  { bn: 'যে মানুষ নিজের ওপর বিশ্বাস রাখে, সে-ই একদিন অন্যের অনুপ্রেরণা হয়ে ওঠে।', en: 'The person who believes in themselves becomes someone else’s inspiration.', authorBn: 'মনের বন্ধু', authorEn: 'Moner Bondhu' },
  { bn: 'ছোট ছোট অভ্যাসই একদিন বড় পরিবর্তনের ভিত্তি তৈরি করে।', en: 'Small daily habits build the foundation of big change.', authorBn: 'মনের বন্ধু', authorEn: 'Moner Bondhu' },
  { bn: 'ব্যর্থতা থামার নাম নয়, শেখার আরেকটা ধাপ।', en: 'Failure is not the end; it is another step of learning.', authorBn: 'মনের বন্ধু', authorEn: 'Moner Bondhu' },
];

function section(title, subtitle, link, linkLabel, inner) {
  return `<section class="section"><div class="container">
    <div class="section-head"><div><h2>${title}</h2><p>${subtitle}</p></div>
    ${link ? `<a class="button secondary small" href="${link}">${linkLabel}</a>` : ''}</div>${inner}</div></section>`;
}

async function render() {
  const [articles, resources, audio, videos] = await Promise.all([
    fetchCollection('articles', { published: true }),
    fetchCollection('resources', { published: true }),
    fetchCollection('audioContent', { published: true }),
    fetchCollection('videoContent', { published: true }),
  ]);
  const featured = articles.filter((a) => a.featured);
  const latest = [...articles].sort((a, b) => String(b.publishedAt || '').localeCompare(String(a.publishedAt || '')));
  const popularResources = [...resources].sort((a, b) => (b.downloads || 0) - (a.downloads || 0));
  const quote = QUOTES[new Date().getDate() % QUOTES.length];

  mount(`
    <section class="hero"><div class="container">
      <div id="site-announcement"></div>
      <span class="hero-eyebrow">${lang === 'bn' ? 'বাংলাদেশের মানুষের জন্য বাংলায়' : 'Bengali-first, made for Bangladesh'}</span>
      <h1>${lang === 'bn' ? 'প্রতিদিন একটু ভালো হওয়ার যাত্রা শুরু হোক এখানেই' : 'Your journey of becoming a little better every day starts here'}</h1>
      <p class="lead">${lang === 'bn' ? 'অনুপ্রেরণামূলক গল্প, ব্যবহারিক জ্ঞান, পড়ার নোট, গাইড, অডিও আর ভিডিও — সব এক জায়গায়, একদম ফ্রি।' : 'Inspirational stories, practical knowledge, study notes, guides, audio and video — all in one place, free.'}</p>
      <div class="hero-actions">
        <a class="button" href="/resources.html">${lang === 'bn' ? 'ফ্রি রিসোর্স ডাউনলোড করুন' : 'Browse free resources'}</a>
        <a class="button ghost" href="/inspiration.html">${lang === 'bn' ? 'আজকের অনুপ্রেরণা পড়ুন' : 'Read today’s inspiration'}</a>
      </div>
      <div class="hero-stats">
        <div><strong>${num(articles.length)}</strong><span>${lang === 'bn' ? 'প্রকাশিত লেখা' : 'Published articles'}</span></div>
        <div><strong>${num(resources.length)}</strong><span>${lang === 'bn' ? 'ডাউনলোডযোগ্য রিসোর্স' : 'Downloadable resources'}</span></div>
        <div><strong>${num(audio.length + videos.length)}</strong><span>${lang === 'bn' ? 'অডিও ও ভিডিও' : 'Audio & video items'}</span></div>
      </div>
      <div style="margin-top:34px">
        <span class="hero-eyebrow">${lang === 'bn' ? 'লঞ্চ কাউন্টডাউন' : 'Launch countdown'}</span>
        <div id="countdown"></div>
      </div>
    </div></section>

    <section class="section tight"><div class="container">
      <div class="section-head"><div><span class="eyebrow">${lang === 'bn' ? 'অ্যাপ আপডেট' : 'App updates'}</span>
        <h2>${lang === 'bn' ? 'অ্যান্ড্রয়েড অ্যাপ ও রিলিজ' : 'Android app & releases'}</h2>
        <p>${lang === 'bn' ? 'সর্বশেষ সংস্করণ, আপডেটের বিবরণ ও আগের রিলিজের তালিকা।' : 'Latest version, update notes and previous release history.'}</p></div></div>
      <div id="app-releases"></div>
      <div class="share-row" id="social-links" style="margin-top:20px"></div>
    </div></section>

    <section class="section tight"><div class="container"><div class="quote-panel reveal">
      <blockquote>“${lang === 'bn' ? quote.bn : quote.en}”</blockquote>
      <cite>— ${lang === 'bn' ? quote.authorBn : quote.authorEn}</cite><br>
      <a class="button ghost small" href="/inspiration.html">${lang === 'bn' ? 'আরও অনুপ্রেরণা' : 'More inspiration'}</a>
    </div></div></section>

    ${section(lang === 'bn' ? 'নির্বাচিত লেখা' : 'Featured articles', lang === 'bn' ? 'মন ভালো করে এমন গল্প আর গভীর ভাবনার লেখা।' : 'Stories and reflections chosen by our editors.', '/inspiration.html', lang === 'bn' ? 'সব লেখা' : 'All articles',
      `<div class="grid cols-3">${(featured.length ? featured : latest).slice(0, 3).map((a, i) => articleCard(a, i + 1)).join('') || '<div class="empty-state">No articles yet.</div>'}</div>`)}

    ${section(lang === 'bn' ? 'জনপ্রিয় ডাউনলোড' : 'Popular downloads', lang === 'bn' ? 'PDF, ই-বুক, নোট, টেমপ্লেট ও চেকলিস্ট — ফ্রি ডাউনলোড।' : 'PDFs, e-books, notes, templates and checklists.', '/resources.html', lang === 'bn' ? 'পুরো লাইব্রেরি' : 'Full library',
      `<div class="grid cols-3">${popularResources.slice(0, 3).map(resourceCard).join('') || '<div class="empty-state">No resources yet.</div>'}</div>`)}

    ${section(lang === 'bn' ? 'শুনুন ও দেখুন' : 'Listen & watch', lang === 'bn' ? 'অনুপ্রেরণামূলক অডিও আর শেখার ভিডিও।' : 'Motivational audio and learning videos.', '/media.html', lang === 'bn' ? 'মিডিয়া লাইব্রেরি' : 'Media library',
      `<div class="grid cols-2">${audio.slice(0, 2).map(audioCard).join('')}${videos.slice(0, 2).map(videoCard).join('')}</div>`)}

    ${section(t('latest'), lang === 'bn' ? 'নতুন যা যোগ হয়েছে।' : 'Recently added to the platform.', '/knowledge.html', lang === 'bn' ? 'জ্ঞান ও শেখা' : 'Knowledge & learning',
      `<div class="grid cols-3">${latest.slice(0, 3).map((a, i) => articleCard(a, i + 2)).join('')}</div>`)}

    <section class="section tight"><div class="container"><div class="newsletter reveal">
      <div><h2>${lang === 'bn' ? 'নতুন লেখা ও রিসোর্সের খবর পান' : 'Get new articles and resources'}</h2>
      <p style="color:var(--muted);margin:0">${lang === 'bn' ? 'সপ্তাহে একবার, শুধু কাজের কনটেন্ট। কোনো স্প্যাম নয়।' : 'Once a week, only useful content. No spam.'}</p></div>
      <form id="newsletter-form"><input type="email" required name="email" placeholder="${lang === 'bn' ? 'আপনার ইমেইল' : 'Your email'}" aria-label="Email"><button class="button" type="submit">${lang === 'bn' ? 'সাবস্ক্রাইব' : 'Subscribe'}</button></form>
    </div></div></section>`);

  document.getElementById('newsletter-form').onsubmit = async (event) => {
    event.preventDefault();
    const email = new FormData(event.target).get('email');
    const result = await submitForm('newsletterSubscribers', { email, language: lang });
    toast(result.ok
      ? (lang === 'bn' ? 'ধন্যবাদ! সাবস্ক্রিপশন সংরক্ষিত হয়েছে।' : 'Thanks! Your subscription is saved.')
      : (lang === 'bn' ? 'এই প্রিভিউতে সাবস্ক্রিপশন সংরক্ষণ করা যায়নি। লাইভ ডেটাবেজ সংযুক্ত হলে কাজ করবে।' : 'Subscription could not be saved in this preview. It works once the live database is connected.'));
    if (result.ok) event.target.reset();
  };
}

bindDownloads(downloadResource);
await boot();
await render();
await initAppSections();
window.addEventListener('mb:lang', render);
