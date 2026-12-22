import { boot, mount } from './boot.js';
import { fetchCollection } from './data.js';
import { videoCard, emptyState, t, lang } from './ui.js';
import { renderAudioDiscovery } from './audio-discovery.js';

async function render() {
  const [audio, videos] = await Promise.all([
    fetchCollection('audioContent', { published: true }),
    fetchCollection('videoContent', { published: true }),
  ]);
  mount(`<section class="section"><div class="container">
    <div class="section-head"><div><span class="eyebrow">${t('navMedia')}</span>
      <h1>${lang === 'bn' ? 'অডিও ও ভিডিও লাইব্রেরি' : 'Audio & video library'}</h1>
      <p>${lang === 'bn' ? 'অনুপ্রেরণামূলক অডিও, শেখার আলোচনা আর ভিডিও — ব্রাউজারেই শুনুন ও দেখুন।' : 'Motivational audio, learning talks and videos, playable right in your browser.'}</p></div></div>
    <div id="content-status" class="notice warn"></div>
    <div id="audio-discovery"></div>
    <h2>${lang === 'bn' ? 'ভিডিও' : 'Video'}</h2>
    <div class="grid cols-2" style="margin-top:18px">${videos.map(videoCard).join('') || emptyState()}</div>
  </div></section>`);
  renderAudioDiscovery(document.getElementById('audio-discovery'), audio);
}

await boot();
await render();
window.addEventListener('mb:lang', render);
