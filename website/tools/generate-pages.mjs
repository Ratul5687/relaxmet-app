// Generates the static page shells, sitemap and robots.txt for the website.
// Content itself is rendered at runtime from Firestore (or the demo seed).
// Run: node website/tools/generate-pages.mjs
import { writeFileSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const SITE = 'https://relaxmet.web.app';

const pages = [
  { file: 'index.html', page: 'home', script: 'home', title: 'RelaxMet — অনুপ্রেরণা, জ্ঞান ও ফ্রি ডিজিটাল রিসোর্স', desc: 'বাংলাদেশের মানুষের জন্য অনুপ্রেরণামূলক গল্প, ব্যবহারিক জ্ঞান, PDF বই, নোট, অডিও ও ভিডিওর ফ্রি লাইব্রেরি।' },
  { file: 'inspiration.html', page: 'inspiration', script: 'articles', title: 'অনুপ্রেরণা ও মোটিভেশন — RelaxMet', desc: 'সাফল্যের গল্প, মন মজবুত করার ভাবনা, লক্ষ্য নির্ধারণ ও দৈনন্দিন মোটিভেশন।' },
  { file: 'knowledge.html', page: 'knowledge', script: 'articles', title: 'জ্ঞান ও শেখা — RelaxMet', desc: 'পড়াশোনার কৌশল, প্রোডাক্টিভিটি, ক্যারিয়ার, যোগাযোগ দক্ষতা ও ব্যবহারিক জীবনজ্ঞান।' },
  { file: 'article.html', page: 'article', script: 'articles', title: 'লেখা — RelaxMet', desc: 'অনুপ্রেরণা ও জ্ঞানের বিস্তারিত লেখা।' },
  { file: 'resources.html', page: 'resources', script: 'resources', title: 'ডিজিটাল রিসোর্স লাইব্রেরি — RelaxMet', desc: 'ফ্রি PDF, ই-বুক, পড়ার নোট, গাইড, চেকলিস্ট ও টেমপ্লেট ডাউনলোড করুন।' },
  { file: 'media.html', page: 'media', script: 'media', title: 'অডিও ও ভিডিও লাইব্রেরি — RelaxMet', desc: 'অনুপ্রেরণামূলক অডিও ও শেখার ভিডিও, সরাসরি ব্রাউজারে।' },
  { file: 'search.html', page: 'search', script: 'misc', title: 'খুঁজুন — RelaxMet', desc: 'লেখা, রিসোর্স, অডিও ও ভিডিও খুঁজুন।' },
  { file: 'doctors.html', page: 'doctors', script: 'doctors', title: 'ডাক্তার ও অ্যাপয়েন্টমেন্ট — RelaxMet', desc: 'যাচাইকৃত ডাক্তারদের প্রোফাইল, আসল ফাঁকা সময় এবং পেমেন্ট যাচাইয়ের পর নিশ্চিত হওয়া অ্যাপয়েন্টমেন্ট।', styles: ['/assets/css/doctors.css'] },
  { file: 'account.html', page: 'account', script: 'account', title: 'আমার অ্যাকাউন্ট ও অ্যাপয়েন্টমেন্ট — RelaxMet', desc: 'লগইন করুন, নিজের অ্যাপয়েন্টমেন্টের অবস্থা ও নোটিফিকেশন দেখুন।' },
  { file: 'contact.html', page: 'contact', script: 'misc', title: 'যোগাযোগ — RelaxMet', desc: 'মতামত ও যোগাযোগের ফর্ম।' },
  {
    file: 'about.html', page: 'about', script: 'misc', title: 'আমাদের সম্পর্কে — RelaxMet', desc: 'প্ল্যাটফর্মের লক্ষ্য ও পরিকল্পনা।',
    body: `<h1>আমাদের সম্পর্কে</h1>
      <p>RelaxMet বাংলাদেশের মানুষের জন্য একটা বাংলা-প্রথম ডিজিটাল প্ল্যাটফর্ম — যেখানে অনুপ্রেরণা, ব্যক্তিগত বিকাশ, শেখার সামগ্রী আর ফ্রি ডিজিটাল রিসোর্স এক জায়গায় পাওয়া যায়।</p>
      <h2>আমাদের লক্ষ্য</h2>
      <p>শিক্ষার্থী, চাকরিপ্রার্থী ও যেকোনো শেখার মানুষ যেন ভাষার বাধা ছাড়াই ভালো মানের কনটেন্ট পান। আমরা মূল বা অনুমতিপ্রাপ্ত কনটেন্টই প্রকাশ করি।</p>
      <h2>যা যা পাবেন</h2>
      <p>অনুপ্রেরণামূলক লেখা ও সফল মানুষের গল্প, পড়াশোনা ও ক্যারিয়ারের ব্যবহারিক গাইড, ডাউনলোডযোগ্য PDF ও টেমপ্লেট, অডিও ও ভিডিও কনটেন্ট।</p>
      <h2>স্বচ্ছতা</h2>
      <p>কোনো লেখা AI-সহায়তায় তৈরি হলে তা সম্পাদকীয়ভাবে যাচাই করা হয়। ডাউনলোড সংখ্যা ও পাঠকতথ্য কৃত্রিমভাবে বাড়ানো হয় না।</p>`,
  },
  {
    file: 'privacy.html', page: 'privacy', script: 'misc', title: 'গোপনীয়তা নীতি — RelaxMet', desc: 'কোন তথ্য সংগ্রহ করা হয় এবং কেন।',
    body: `<h1>গোপনীয়তা নীতি</h1>
      <p>এই ওয়েবসাইট ব্রাউজ করতে অ্যাকাউন্ট লাগে না। আমরা আপনার ব্যক্তিগত তথ্য বিক্রি করি না।</p>
      <h2>যে তথ্য নেওয়া হয়</h2>
      <p>যোগাযোগ ফর্মে দেওয়া নাম, ইমেইল ও বার্তা; নিউজলেটারে দেওয়া ইমেইল; রিসোর্সের ডাউনলোড সংখ্যার মতো সমষ্টিগত পরিসংখ্যান। ভাষা পছন্দ আপনার ব্রাউজারেই সংরক্ষিত থাকে।</p>
      <h2>যা নেওয়া হয় না</h2>
      <p>মোবাইল অ্যাপের মুড এন্ট্রি, ব্যক্তিগত জার্নাল বা সংলাপ এই ওয়েবসাইটে আসে না এবং প্রশাসকরাও সেগুলো দেখতে পান না।</p>
      <h2>তথ্য মুছতে চাইলে</h2>
      <p>যোগাযোগ ফর্মে লিখলে আপনার বার্তা বা সাবস্ক্রিপশন মুছে দেওয়া হবে।</p>`,
  },
  {
    file: 'terms.html', page: 'terms', script: 'misc', title: 'ব্যবহারের শর্ত ও কপিরাইট — RelaxMet', desc: 'কনটেন্ট ব্যবহারের শর্ত।',
    body: `<h1>ব্যবহারের শর্ত</h1>
      <p>এখানকার লেখা ও রিসোর্স ব্যক্তিগত শেখা ও অনুপ্রেরণার জন্য। কোনো লেখা চিকিৎসা, আইনি বা আর্থিক পরামর্শের বিকল্প নয়।</p>
      <h2>কপিরাইট ও রিসোর্স ব্যবহার</h2>
      <p>রিসোর্সগুলো মূল স্রষ্টা বা অনুমতিপ্রাপ্ত উৎস থেকে প্রকাশিত। ব্যক্তিগত ব্যবহারের জন্য ডাউনলোড করা যাবে; বানিজ্যিক পুনঃপ্রকাশ বা বিক্রির আগে লেখকের অনুমতি নিতে হবে।</p>
      <h2>আপনার রিসোর্স জমা দিতে চাইলে</h2>
      <p>নিজের তৈরি নোট বা গাইড যোগ করাতে চাইলে যোগাযোগ ফর্মে লিখুন। অন্যের কপিরাইটযুক্ত ফাইল অনুমতি ছাড়া আপলোড করা যাবে না।</p>`,
  },
  { file: '404.html', page: '404', script: 'misc', title: 'পাতা পাওয়া যায়নি — RelaxMet', desc: 'পাতা পাওয়া যায়নি।', body: `<div class="empty-state"><h1>পাতাটি খুঁজে পাওয়া যায়নি</h1><p>লিংকটি ভুল হতে পারে বা কনটেন্টটি সরিয়ে নেওয়া হয়েছে।</p><p><a class="button" href="/">হোমে ফিরে যান</a></p></div>` },
];

for (const item of pages) {
  // cleanUrls serves /resources for /resources.html; keep one canonical form.
  const canonical = item.file === 'index.html' ? `${SITE}/` : `${SITE}/${item.file.replace(/\.html$/, '')}`;
  const structuredData = item.page === 'home' ? `
  <script type="application/ld+json">${JSON.stringify({
    '@context': 'https://schema.org',
    '@type': 'WebSite',
    name: 'RelaxMet',
    alternateName: 'RelaxMet',
    url: `${SITE}/`,
    inLanguage: ['bn', 'en'],
    potentialAction: {
      '@type': 'SearchAction',
      target: `${SITE}/search?q={search_term_string}`,
      'query-input': 'required name=search_term_string',
    },
  })}</script>` : '';
  const html = `<!doctype html>
<html lang="bn">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${item.title}</title>
  <meta name="description" content="${item.desc}">
  <meta name="theme-color" content="#0e6e5c">
  <meta property="og:type" content="website">
  <meta property="og:site_name" content="RelaxMet">
  <meta property="og:title" content="${item.title}">
  <meta property="og:description" content="${item.desc}">
  <meta property="og:url" content="${canonical}">
  <meta property="og:locale" content="bn_BD">
  <meta property="og:locale:alternate" content="en_US">
  <meta property="og:image" content="${SITE}/assets/brand/relaxmet-social.jpg">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="800">
  <meta property="og:image:alt" content="RelaxMet — Relax, Heal, Grow, Live Better">
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:image" content="${SITE}/assets/brand/relaxmet-social.jpg">
  <link rel="canonical" href="${canonical}">${structuredData}
  <link rel="icon" href="/assets/favicon.png" type="image/png">
  <link rel="apple-touch-icon" href="/assets/brand/relaxmet-icon-192.png">
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Hind+Siliguri:wght@400;500;600;700&family=Noto+Serif+Bengali:wght@500;600;700&display=swap">
  <link rel="stylesheet" href="/assets/css/site.css">${(item.styles || []).map((href) => `\n  <link rel="stylesheet" href="${href}">`).join('')}
</head>
<body data-page="${item.page}">
  <div id="site-header"></div>
  <main id="main">${item.body ? `<section class="section"><div class="container article-layout prose">${item.body}</div></section>` : '<div id="content"></div>'}</main>
  <div id="site-footer"></div>
  <script type="module" src="/assets/js/${item.script}.js"></script>
</body>
</html>
`;
  writeFileSync(join(root, item.file), html, 'utf8');
}

mkdirSync(join(root, 'assets'), { recursive: true });
writeFileSync(join(root, 'robots.txt'), `User-agent: *\nAllow: /\nDisallow: /assets/seed/\n\nSitemap: ${SITE}/sitemap.xml\n`);
// Demo articles are listed too, so search engines can reach them before the CMS is live.
const seed = JSON.parse(readFileSync(join(root, 'assets/seed/content.json'), 'utf8'));
const articleUrls = (seed.articles || [])
  .filter((article) => article.published !== false)
  .map((article) => `  <url><loc>${SITE}/article?slug=${encodeURIComponent(article.id || article.slug)}</loc></url>`);

writeFileSync(join(root, 'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${pages.filter((p) => p.file !== '404.html').map((p) => `  <url><loc>${p.file === 'index.html' ? `${SITE}/` : `${SITE}/${p.file.replace(/\.html$/, '')}`}</loc></url>`).join('\n')}\n${articleUrls.join('\n')}\n</urlset>\n`);
console.log(`Generated ${pages.length} pages + sitemap.xml + robots.txt`);
