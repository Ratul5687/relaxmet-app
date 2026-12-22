// RelaxMet — Audio Discovery experience for the public media page.
// This module owns the audio section only. It reads the existing
// `audioContent` collection (same audioUrl / category / premium fields used by
// the admin panel) and never touches video, navigation, auth or backend data.
import { pick, escapeHtml, num, lang, toast } from './ui.js';
import { authState, bootstrapAuth } from './auth.js';

const KEYS = {
  favorites: 'relaxmet-audio-favorites',
  history: 'relaxmet-audio-history',
  progress: 'relaxmet-audio-progress',
  seed: 'relaxmet-audio-seed',
  featured: 'relaxmet-audio-featured',
  mood: 'relaxmet-audio-mood',
};

const MOODS = [
  { key: 'low', bn: 'মন খারাপ', en: 'Feeling low', forBn: 'মন খারাপের', categories: ['motivation', 'relaxation'], tone: 'mood-low' },
  { key: 'anxious', bn: 'দুশ্চিন্তা', en: 'Overthinking', forBn: 'দুশ্চিন্তার', categories: ['overthinking', 'relaxation', 'focus'], tone: 'mood-anxious' },
  { key: 'inspire', bn: 'অনুপ্রেরণা', en: 'Motivation', forBn: 'অনুপ্রেরণার', categories: ['motivation'], tone: 'mood-inspire' },
  { key: 'sleep', bn: 'ঘুম', en: 'Sleep', forBn: 'ঘুমের', categories: ['sleep', 'relaxation'], tone: 'mood-sleep' },
  { key: 'calm', bn: 'শান্তি', en: 'Calm', forBn: 'শান্তির', categories: ['relaxation', 'focus'], tone: 'mood-calm' },
  { key: 'confidence', bn: 'আত্মবিশ্বাস', en: 'Confidence', forBn: 'আত্মবিশ্বাসের', categories: ['motivation', 'focus'], tone: 'mood-confidence' },
];

const CATEGORY_BN = {
  motivation: 'অনুপ্রেরণা',
  sleep: 'ঘুম',
  relaxation: 'শিথিলতা',
  focus: 'মনোযোগ',
  overthinking: 'দুশ্চিন্তা',
};

const TONES = ['tone-1', 'tone-2', 'tone-3', 'tone-4', 'tone-5'];

const bn = () => lang === 'bn';
const label = (pair) => (bn() ? pair.bn : pair.en);

function safeRead(key, fallback) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
}

function safeWrite(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // Storage can be unavailable in private modes; discovery still works.
  }
}

function toMillis(value) {
  if (!value) return 0;
  if (typeof value.toDate === 'function') return value.toDate().getTime();
  if (typeof value.seconds === 'number') return value.seconds * 1000;
  const parsed = new Date(value).getTime();
  return Number.isNaN(parsed) ? 0 : parsed;
}

function hash(text) {
  let value = 2166136261;
  for (let index = 0; index < text.length; index += 1) {
    value ^= text.charCodeAt(index);
    value = Math.imul(value, 16777619);
  }
  return value >>> 0;
}

// Small deterministic PRNG so one refresh keeps a stable order but the next
// refresh (a new seed) produces a different arrangement.
function rngFrom(seed) {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let value = state;
    value = Math.imul(value ^ (value >>> 15), value | 1);
    value ^= value + Math.imul(value ^ (value >>> 7), value | 61);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
}

function normalize(item) {
  const createdAt = toMillis(item.createdAt || item.publishedAt || item.updatedAt);
  return {
    id: String(item.id || item.slug || item.audioUrl || ''),
    title: pick(item, 'title') || item.title || '',
    description: pick(item, 'description') || '',
    category: String(item.category || '').toLowerCase(),
    audioUrl: String(item.audioUrl || ''),
    duration: Number(item.durationSeconds) || 0,
    premium: item.premium === true,
    narrator: pick(item, 'narrator') || item.authorName || item.narratorName || '',
    cover: item.coverImageUrl || item.thumbnailUrl || '',
    order: Number(item.order) || 0,
    createdAt,
    demo: item.demo === true,
  };
}

const state = {
  root: null,
  items: [],
  mood: safeRead(KEYS.mood, '') || '',
  category: '',
  query: '',
  seed: 0,
  booted: false,
  favorites: new Set(safeRead(KEYS.favorites, [])),
  history: safeRead(KEYS.history, []),
  progress: safeRead(KEYS.progress, {}) || {},
  current: null,
  playing: false,
  speed: 1,
  sleepEnd: 0,
  upgradeFor: '',
  lastFeatured: safeRead(KEYS.featured, '') || '',
};

let engine = null;
let sleepTicker = null;

function categoryTone(category) {
  return TONES[hash(category || 'audio') % TONES.length];
}

function categoryLabel(key) {
  if (!key) return '';
  if (bn()) return CATEGORY_BN[key] || key;
  return key.charAt(0).toUpperCase() + key.slice(1);
}

function durationLabel(seconds) {
  if (!seconds || seconds < 1) return '';
  const minutes = Math.floor(seconds / 60);
  const rest = Math.round(seconds % 60);
  return `${num(minutes)}:${num(String(rest).padStart(2, '0'))}`;
}

function clockLabel(seconds) {
  const safe = Number.isFinite(seconds) && seconds > 0 ? Math.floor(seconds) : 0;
  return `${num(Math.floor(safe / 60))}:${num(String(safe % 60).padStart(2, '0'))}`;
}

function timeGreeting() {
  const hour = new Date().getHours();
  if (hour < 5) return bn() ? 'শুভ রাত্রি' : 'Good night';
  if (hour < 12) return bn() ? 'শুভ সকাল' : 'Good morning';
  if (hour < 16) return bn() ? 'শুভ দুপুর' : 'Good afternoon';
  if (hour < 19) return bn() ? 'শুভ বিকেল' : 'Good evening';
  return bn() ? 'শুভ সন্ধ্যা' : 'Good evening';
}

function listenerName() {
  const user = authState.user;
  if (!user) return '';
  if (user.displayName) return user.displayName.split(' ')[0];
  if (user.email) return user.email.split('@')[0];
  return '';
}

function greetingText() {
  const name = listenerName();
  if (!name) return timeGreeting();
  return bn() ? `${timeGreeting()}, ${name}` : `${timeGreeting()}, ${name}`;
}

function byId(id) {
  return state.items.find((item) => item.id === id) || null;
}

function playCounts() {
  const counts = {};
  state.history.forEach((entry) => {
    if (!entry?.id) return;
    counts[entry.id] = (counts[entry.id] || 0) + 1;
  });
  return counts;
}

function categoryAffinity() {
  const totals = {};
  state.history.forEach((entry) => {
    if (!entry?.category) return;
    totals[entry.category] = (totals[entry.category] || 0) + 1;
  });
  const max = Math.max(1, ...Object.values(totals));
  Object.keys(totals).forEach((key) => { totals[key] /= max; });
  return totals;
}

function selectedMood() {
  return MOODS.find((mood) => mood.key === state.mood) || null;
}

function recentIds() {
  return new Set(state.history.slice(0, 4).map((entry) => entry.id));
}

function scoreItem(item, context) {
  let score = context.rng() * 2.6;
  if (state.favorites.has(item.id)) score += 3.2;
  score += 1.8 * (context.affinity[item.category] || 0);
  if (context.mood && context.mood.categories.includes(item.category)) score += 2.6;
  if (item.createdAt && Date.now() - item.createdAt < 1000 * 60 * 60 * 24 * 21) score += 1.5;
  if (context.recent.has(item.id)) score -= 2.2;
  if (item.id === state.lastFeatured) score -= 4;
  return score;
}

function buildContext() {
  return {
    rng: rngFrom(state.seed),
    affinity: categoryAffinity(),
    mood: selectedMood(),
    recent: recentIds(),
  };
}

function filteredItems() {
  const mood = selectedMood();
  const query = state.query.trim().toLowerCase();
  return state.items.filter((item) => {
    if (state.category && item.category !== state.category) return false;
    if (mood && !mood.categories.includes(item.category)) return false;
    if (!query) return true;
    const haystack = [item.title, item.description, categoryLabel(item.category), item.narrator]
      .join(' ').toLowerCase();
    return haystack.includes(query);
  });
}

function artMarkup(item, extraClass = '') {
  const letter = escapeHtml((item.title || 'র').trim().charAt(0));
  const image = item.cover
    ? `<img src="${escapeHtml(item.cover)}" alt="" loading="lazy">`
    : '';
  return `<span class="ad-art ${categoryTone(item.category)} ${extraClass}">
      ${image}<span class="ad-art-letter" aria-hidden="true">${letter}</span>
      <span class="ad-wave" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></span>
    </span>`;
}

function badgeMarkup(item) {
  return item.premium
    ? `<span class="ad-badge premium">${bn() ? 'প্রিমিয়াম' : 'Premium'}</span>`
    : `<span class="ad-badge free">${bn() ? 'ফ্রি' : 'Free'}</span>`;
}

function favoriteMarkup(item, size = '') {
  const active = state.favorites.has(item.id);
  return `<button class="ad-fav ${active ? 'is-active' : ''} ${size}" type="button"
    data-action="favorite" data-id="${escapeHtml(item.id)}"
    aria-pressed="${active}" aria-label="${active
      ? (bn() ? 'প্রিয় থেকে সরান' : 'Remove from favourites')
      : (bn() ? 'প্রিয় তালিকায় রাখুন' : 'Add to favourites')}">${active ? '♥' : '♡'}</button>`;
}

function audioCard(item) {
  return `<article class="ad-card" data-card="${escapeHtml(item.id)}">
    <button class="ad-card-art" type="button" data-action="play" data-id="${escapeHtml(item.id)}"
      aria-label="${bn() ? 'চালান' : 'Play'}: ${escapeHtml(item.title)}">
      ${artMarkup(item)}
      <span class="ad-play-glyph" aria-hidden="true">▶</span>
    </button>
    <div class="ad-card-body">
      <div class="ad-card-tags">${badgeMarkup(item)}<span class="ad-cat">${escapeHtml(categoryLabel(item.category))}</span></div>
      <h3>${escapeHtml(item.title)}</h3>
      <p>${escapeHtml(item.description).slice(0, 110)}</p>
      <div class="ad-card-foot">
        <span class="ad-narrator">${escapeHtml(item.narrator || (bn() ? 'RelaxMet অডিও' : 'RelaxMet audio'))}</span>
        <span class="ad-duration">${durationLabel(item.duration)}</span>
        ${favoriteMarkup(item)}
      </div>
    </div>
  </article>`;
}

function row(title, subtitle, items, className = '') {
  if (!items.length) return '';
  return `<section class="ad-row ${className}">
    <div class="ad-row-head"><div><h3>${title}</h3>${subtitle ? `<p>${subtitle}</p>` : ''}</div></div>
    <div class="ad-grid">${items.map(audioCard).join('')}</div>
  </section>`;
}

function featuredMarkup(item) {
  if (!item) return '';
  const progress = state.progress[item.id] || 0;
  return `<div class="ad-featured ${categoryTone(item.category)}">
    <div class="ad-featured-art">${artMarkup(item, 'ad-art-hero')}</div>
    <div class="ad-featured-body">
      <span class="ad-eyebrow">${bn() ? 'নির্বাচিত অডিও' : 'Featured audio'}</span>
      <h2>${escapeHtml(item.title)}</h2>
      <p>${escapeHtml(item.description).slice(0, 220)}</p>
      <div class="ad-featured-meta">
        ${badgeMarkup(item)}
        <span>${escapeHtml(categoryLabel(item.category))}</span>
        <span>${escapeHtml(item.narrator || (bn() ? 'RelaxMet অডিও' : 'RelaxMet audio'))}</span>
        ${item.duration ? `<span>${durationLabel(item.duration)}</span>` : ''}
      </div>
      <div class="ad-featured-actions">
        <button class="ad-primary" type="button" data-action="play" data-id="${escapeHtml(item.id)}">
          ▶ ${progress > 2 ? (bn() ? 'চালিয়ে যান' : 'Continue') : (bn() ? 'শুনুন' : 'Listen now')}
        </button>
        ${favoriteMarkup(item, 'ad-fav-lg')}
      </div>
    </div>
  </div>`;
}

function moodChips() {
  return `<div class="ad-moods" role="group" aria-label="${bn() ? 'আজ কেমন লাগছে' : 'How are you feeling'}">
    ${MOODS.map((mood) => `<button type="button" class="ad-mood ${mood.tone} ${state.mood === mood.key ? 'is-active' : ''}"
      data-action="mood" data-mood="${mood.key}" aria-pressed="${state.mood === mood.key}">
      <span class="ad-mood-dot" aria-hidden="true"></span>${label(mood)}
    </button>`).join('')}
    ${state.mood ? `<button type="button" class="ad-mood ad-mood-clear" data-action="mood-clear">${bn() ? 'সব মেজাজ' : 'All moods'} ✕</button>` : ''}
  </div>`;
}

function categoryChips() {
  const counts = {};
  state.items.forEach((item) => {
    if (!item.category) return;
    counts[item.category] = (counts[item.category] || 0) + 1;
  });
  const keys = Object.keys(counts).sort((a, b) => counts[b] - counts[a] || a.localeCompare(b));
  if (!keys.length) return '';
  return `<div class="ad-categories" role="group" aria-label="${bn() ? 'ক্যাটাগরি' : 'Categories'}">
    <button type="button" class="ad-category ${state.category ? '' : 'is-active'}" data-action="category" data-category="">${bn() ? 'সব' : 'All'}</button>
    ${keys.map((key) => `<button type="button" class="ad-category ${state.category === key ? 'is-active' : ''}"
      data-action="category" data-category="${escapeHtml(key)}">${escapeHtml(categoryLabel(key))}
      <small>${num(counts[key])}</small></button>`).join('')}
  </div>`;
}

function resultsMarkup() {
  const items = filteredItems();
  const mood = selectedMood();
  const heading = state.query
    ? (bn() ? `“${escapeHtml(state.query)}” এর ফল` : `Results for “${escapeHtml(state.query)}”`)
    : (mood ? `${label({ bn: mood.forBn, en: mood.en })} ${bn() ? 'জন্য অডিও' : 'audio'}` : (bn() ? 'সব অডিও' : 'All audio'));
  return `<div class="ad-results-head"><h3>${heading}</h3><span>${num(items.length)} ${bn() ? 'টি অডিও' : 'tracks'}</span></div>
    <div class="ad-grid">${items.map(audioCard).join('')}</div>
    ${items.length ? '' : `<div class="ad-empty"><strong>${bn() ? 'এই মুহূর্তে কিছু পাওয়া যায়নি' : 'Nothing here yet'}</strong>
      <p>${bn() ? 'অন্য মেজাজ বা ক্যাটাগরি বেছে দেখুন।' : 'Try another mood or category.'}</p></div>`}`;
}

function nowPlayingMarkup() {
  const item = state.current;
  if (!item) return '';
  const progress = state.progress[item.id] || 0;
  return `<div class="ad-player" data-player>
    <div class="ad-player-art">${artMarkup(item, 'ad-art-sm')}</div>
    <div class="ad-player-meta">
      <strong>${escapeHtml(item.title)}</strong>
      <span>${escapeHtml(item.narrator || (bn() ? 'RelaxMet অডিও' : 'RelaxMet audio'))} • ${escapeHtml(categoryLabel(item.category))}</span>
      <div class="ad-player-progress">
        <input type="range" min="0" max="${Math.max(1, Math.round(item.duration || 0))}" step="1" value="${Math.round(progress)}"
          data-seek aria-label="${bn() ? 'অডিও অগ্রগতি' : 'Audio progress'}">
        <div class="ad-player-times"><span data-time-current>${clockLabel(progress)}</span><span data-time-total>${durationLabel(item.duration) || '--:--'}</span></div>
      </div>
    </div>
    <div class="ad-player-controls">
      <button type="button" class="ad-ctrl" data-action="back15" aria-label="${bn() ? '১৫ সেকেন্ড পেছনে' : 'Back 15 seconds'}">↺<small>${num(15)}</small></button>
      <button type="button" class="ad-ctrl ad-ctrl-main" data-action="toggle" aria-label="${state.playing ? (bn() ? 'বিরতি' : 'Pause') : (bn() ? 'চালান' : 'Play')}">
        ${state.playing ? '❚❚' : '▶'}
      </button>
      <button type="button" class="ad-ctrl" data-action="forward15" aria-label="${bn() ? '১৫ সেকেন্ড সামনে' : 'Forward 15 seconds'}"><small>${num(15)}</small>↻</button>
    </div>
    <div class="ad-player-extra">
      <button type="button" class="ad-chip-btn" data-action="speed" aria-label="${bn() ? 'গতিবেগ' : 'Playback speed'}">${state.speed}×</button>
      <div class="ad-sleep">
        <button type="button" class="ad-chip-btn" data-action="sleep-toggle" aria-expanded="false" aria-label="${bn() ? 'ঘুম টাইমার' : 'Sleep timer'}">⏱ <span data-sleep-label>${state.sleepEnd ? (bn() ? 'চালু' : 'On') : (bn() ? 'টাইমার' : 'Timer')}</span></button>
        <div class="ad-sleep-menu" data-sleep-menu hidden>
          ${[5, 10, 15, 30].map((minutes) => `<button type="button" data-action="sleep" data-minutes="${minutes}">${num(minutes)} ${bn() ? 'মিনিট' : 'min'}</button>`).join('')}
          <button type="button" data-action="sleep" data-minutes="0">${bn() ? 'বন্ধ' : 'Off'}</button>
        </div>
      </div>
      ${favoriteMarkup(item)}
    </div>
  </div>`;
}

function upgradeMarkup() {
  if (!state.upgradeFor) return '';
  const item = byId(state.upgradeFor);
  return `<div class="ad-upgrade" role="dialog" aria-label="${bn() ? 'প্রিমিয়াম অডিও' : 'Premium audio'}">
    <div>
      <strong>${bn() ? 'প্রিমিয়াম অডিও' : 'Premium audio'}</strong>
      <p>${escapeHtml(item?.title || '')} ${bn()
        ? '— এই ট্র্যাকটি প্রিমিয়াম সদস্যদের জন্য সংরক্ষিত। কোনো পেমেন্ট এখনই নেওয়া হচ্ছে না।'
        : '— this track is reserved for premium members. No payment is taken here.'}</p>
    </div>
    <button type="button" data-action="upgrade-close">${bn() ? 'ঠিক আছে' : 'Got it'}</button>
  </div>`;
}

function sectionMarkup() {
  const context = buildContext();
  const scored = state.items
    .map((item) => ({ item, score: scoreItem(item, context) }))
    .sort((a, b) => b.score - a.score)
    .map((entry) => entry.item);

  const featured = scored[0] || null;
  if (featured && featured.id !== state.lastFeatured) {
    state.lastFeatured = featured.id;
    safeWrite(KEYS.featured, state.lastFeatured);
  }

  const used = new Set(featured ? [featured.id] : []);
  const take = (list, count) => {
    const picked = [];
    list.forEach((item) => {
      if (picked.length >= count) return;
      if (used.has(item.id)) return;
      used.add(item.id);
      picked.push(item);
    });
    return picked;
  };

  const recommended = take(scored.slice(1), 4);

  const counts = playCounts();
  const jitter = {};
  state.items.forEach((item) => { jitter[item.id] = rngFrom(hash(item.id + state.seed))(); });
  const popularOrder = [...state.items].sort((a, b) => {
    const diff = (counts[b.id] || 0) - (counts[a.id] || 0);
    if (diff !== 0) return diff;
    return jitter[b.id] - jitter[a.id];
  });
  const popular = popularOrder.slice(0, 4);

  const recentOrder = [...state.items].sort((a, b) => (b.createdAt - a.createdAt) || (b.order - a.order));
  const recent = recentOrder.slice(0, 4);

  // Favourites are personal, so they stay visible even in a small catalogue.
  const favorites = state.items.filter((item) => state.favorites.has(item.id)).slice(0, 4);

  return `<section class="audio-studio" aria-labelledby="ad-title">
    <div class="ad-glow" aria-hidden="true"></div>
    <header class="ad-head">
      <div class="ad-head-copy">
        <span class="ad-eyebrow">RelaxMet Audio</span>
        <h2 id="ad-title" data-greeting>${escapeHtml(greetingText())}</h2>
        <p>${bn() ? 'আজকের মেজাজ অনুযায়ী শুনুন — শান্ত, অনুপ্রেরণা আর ঘুমের অডিও, সব এক জায়গায়।' : 'Find audio that fits how you feel today — calm, motivation and sleep, all in one place.'}</p>
      </div>
      <div class="ad-head-tools">
        <label class="ad-search">
          <span aria-hidden="true">⌕</span>
          <input type="search" id="ad-search" value="${escapeHtml(state.query)}"
            placeholder="${bn() ? 'অডিও, ক্যাটাগরি বা বর্ণনা খুঁজুন…' : 'Search audio, categories or descriptions…'}"
            aria-label="${bn() ? 'অডিও খুঁজুন' : 'Search audio'}">
        </label>
        <button type="button" class="ad-refresh" data-action="refresh">
          ↻ ${bn() ? 'নতুন করে সাজান' : 'Refresh picks'}
        </button>
      </div>
    </header>
    ${moodChips()}
    ${categoryChips()}
    ${upgradeMarkup()}
    ${featuredMarkup(featured)}
    ${row(bn() ? 'আপনার জন্য' : 'Recommended for you', bn() ? 'আপনার পছন্দ ও শোনার ইতিহাস অনুযায়ী।' : 'Based on your taste and listening history.', recommended, 'ad-row-recommended')}
    ${row(bn() ? 'জনপ্রিয় অডিও' : 'Popular audio', '', popular, 'ad-row-popular')}
    ${row(bn() ? 'নতুন যোগ হয়েছে' : 'Recently added', '', recent, 'ad-row-recent')}
    ${row(bn() ? 'আপনার প্রিয়' : 'Your favourites', '', favorites, 'ad-row-favorites')}
    <section class="ad-results" data-results>${state.items.length ? resultsMarkup() : `<div class="ad-empty"><strong>${bn() ? 'এখনো কোনো অডিও প্রকাশিত হয়নি' : 'No audio published yet'}</strong><p>${bn() ? 'অ্যাডমিন প্যানেল থেকে অডিও প্রকাশ করলে এখানে দেখা যাবে।' : 'Published audio from the admin panel will appear here.'}</p></div>`}</section>
    ${nowPlayingMarkup()}
  </section>`;
}

function currentProgressInput() {
  return state.root?.querySelector('[data-seek]') || null;
}

function syncPlayerUi() {
  const bar = state.root?.querySelector('[data-player]');
  if (!bar) return;
  const toggle = bar.querySelector('[data-action="toggle"]');
  if (toggle) {
    toggle.textContent = state.playing ? '❚❚' : '▶';
    toggle.setAttribute('aria-label', state.playing ? (bn() ? 'বিরতি' : 'Pause') : (bn() ? 'চালান' : 'Play'));
  }
  const speed = bar.querySelector('[data-action="speed"]');
  if (speed) speed.textContent = `${state.speed}×`;
  const sleepLabel = bar.querySelector('[data-sleep-label]');
  if (sleepLabel) sleepLabel.textContent = state.sleepEnd ? (bn() ? 'চালু' : 'On') : (bn() ? 'টাইমার' : 'Timer');
  state.root.querySelectorAll('[data-card]').forEach((card) => {
    card.classList.toggle('is-playing', state.playing && card.dataset.card === state.current?.id);
  });
}

function syncTime() {
  const input = currentProgressInput();
  if (!input || !engine) return;
  const duration = Number.isFinite(engine.duration) && engine.duration > 0
    ? engine.duration
    : (state.current?.duration || 0);
  if (duration > 0 && Number(input.max) !== Math.round(duration)) input.max = String(Math.round(duration));
  if (!input.dataset.seeking) input.value = String(Math.floor(engine.currentTime || 0));
  const current = state.root?.querySelector('[data-time-current]');
  if (current) current.textContent = clockLabel(engine.currentTime || 0);
  const total = state.root?.querySelector('[data-time-total]');
  if (total) total.textContent = duration ? clockLabel(duration) : '--:--';
}

function rememberProgress(id, seconds) {
  if (!id) return;
  if (!Number.isFinite(seconds) || seconds < 1) return;
  state.progress[id] = Math.round(seconds);
  safeWrite(KEYS.progress, state.progress);
}

function recordHistory(item) {
  if (!item) return;
  state.history = [{ id: item.id, category: item.category, at: Date.now() },
    ...state.history.filter((entry) => entry.id !== item.id)].slice(0, 40);
  safeWrite(KEYS.history, state.history);
}

function getEngine() {
  if (engine) return engine;
  engine = document.createElement('audio');
  engine.preload = 'metadata';
  engine.setAttribute('aria-hidden', 'true');
  engine.addEventListener('play', () => { state.playing = true; syncPlayerUi(); });
  engine.addEventListener('pause', () => { state.playing = false; syncPlayerUi(); });
  engine.addEventListener('timeupdate', () => {
    syncTime();
    if (state.current && Math.abs((engine.currentTime || 0) % 5) < 0.4) {
      rememberProgress(state.current.id, engine.currentTime);
    }
  });
  engine.addEventListener('ended', () => {
    if (state.current) {
      rememberProgress(state.current.id, 0);
      state.progress[state.current.id] = 0;
      safeWrite(KEYS.progress, state.progress);
    }
    state.playing = false;
    syncPlayerUi();
  });
  engine.addEventListener('error', () => {
    state.playing = false;
    syncPlayerUi();
    toast(bn() ? 'অডিও ফাইলটি এই মুহূর্তে চালানো যাচ্ছে না।' : 'This audio file cannot be played right now.');
  });
  document.body.append(engine);
  return engine;
}

function sleepActive() {
  return state.sleepEnd > Date.now();
}

function startSleepTicker() {
  if (sleepTicker) clearInterval(sleepTicker);
  sleepTicker = setInterval(() => {
    const labelNode = state.root?.querySelector('[data-sleep-label]');
    if (state.sleepEnd && state.sleepEnd <= Date.now()) {
      state.sleepEnd = 0;
      engine?.pause();
      toast(bn() ? 'ঘুম টাইমার শেষ — অডিও বন্ধ হয়েছে।' : 'Sleep timer finished — audio paused.');
    }
    if (labelNode) {
      if (state.sleepEnd) {
        const left = Math.max(0, Math.ceil((state.sleepEnd - Date.now()) / 60000));
        labelNode.textContent = `${num(left)} ${bn() ? 'মিনিট' : 'min'}`;
      } else {
        labelNode.textContent = bn() ? 'টাইমার' : 'Timer';
      }
    }
  }, 1000);
}

function playTrack(id, resume = true) {
  const item = byId(id);
  if (!item) return;
  if (item.premium) {
    state.upgradeFor = item.id;
    renderRoot();
    return;
  }
  state.upgradeFor = '';
  const player = getEngine();
  const switching = state.current?.id !== item.id;
  if (switching) {
    state.current = item;
    player.src = item.audioUrl;
    const saved = resume ? (state.progress[item.id] || 0) : 0;
    const start = () => {
      if (saved > 2) {
        try {
          if (Number.isFinite(player.duration) && player.duration > 0) {
            player.currentTime = Math.min(saved, player.duration - 1);
          } else {
            player.currentTime = saved;
          }
        } catch {
          // Seeking is best effort before metadata is ready.
        }
      }
      player.playbackRate = state.speed;
      const promise = player.play();
      if (promise?.catch) {
        promise.catch(() => toast(bn() ? 'অডিও চালাতে আরেকবার চেষ্টা করুন।' : 'Tap play once more to start audio.'));
      }
    };
    if (player.readyState >= 1) start();
    else player.addEventListener('loadedmetadata', start, { once: true });
  } else if (player.paused) {
    player.playbackRate = state.speed;
    const promise = player.play();
    if (promise?.catch) {
      promise.catch(() => toast(bn() ? 'অডিও চালাতে আরেকবার চেষ্টা করুন।' : 'Tap play once more to start audio.'));
    }
  }
  recordHistory(item);
  renderRoot();
}

function renderRoot() {
  if (!state.root) return;
  const scrollY = window.scrollY;
  state.root.innerHTML = sectionMarkup();
  bind();
  syncPlayerUi();
  syncTime();
  window.scrollTo(0, scrollY);
}

function updateResults() {
  const host = state.root?.querySelector('[data-results]');
  if (host) host.innerHTML = state.items.length ? resultsMarkup() : host.innerHTML;
  state.root?.querySelectorAll('[data-card]').forEach((card) => {
    card.classList.toggle('is-playing', state.playing && card.dataset.card === state.current?.id);
  });
}

function toggleFavorite(id) {
  if (!id) return;
  if (state.favorites.has(id)) state.favorites.delete(id);
  else state.favorites.add(id);
  safeWrite(KEYS.favorites, [...state.favorites]);
  renderRoot();
  toast(state.favorites.has(id)
    ? (bn() ? 'প্রিয় তালিকায় যোগ হয়েছে।' : 'Added to favourites.')
    : (bn() ? 'প্রিয় তালিকা থেকে সরানো হয়েছে।' : 'Removed from favourites.'));
}

function setMood(key) {
  state.mood = state.mood === key ? '' : key;
  safeWrite(KEYS.mood, state.mood);
  renderRoot();
}

function setCategory(key) {
  state.category = state.category === key ? '' : key;
  renderRoot();
}

function bind() {
  const root = state.root;
  if (!root) return;

  root.onclick = (event) => {
    const trigger = event.target.closest('[data-action]');
    if (!trigger) return;
    const action = trigger.dataset.action;
    const id = trigger.dataset.id;
    if (action === 'play') playTrack(id);
    else if (action === 'favorite') toggleFavorite(id);
    else if (action === 'mood') setMood(trigger.dataset.mood);
    else if (action === 'mood-clear') setMood('');
    else if (action === 'category') setCategory(trigger.dataset.category || '');
    else if (action === 'refresh') {
      state.seed = (Date.now() ^ (state.seed * 2654435761)) >>> 0;
      safeWrite(KEYS.seed, state.seed);
      renderRoot();
      toast(bn() ? 'নতুন করে সাজানো হয়েছে।' : 'Picks refreshed.');
    } else if (action === 'toggle') {
      const player = getEngine();
      if (!state.current) {
        const first = filteredItems()[0] || state.items[0];
        if (first) playTrack(first.id);
        return;
      }
      if (player.paused) {
        player.playbackRate = state.speed;
        player.play().catch(() => toast(bn() ? 'অডিও চালাতে আরেকবার চেষ্টা করুন।' : 'Tap play once more to start audio.'));
      } else {
        player.pause();
      }
    } else if (action === 'back15' || action === 'forward15') {
      const player = getEngine();
      if (!state.current) return;
      const delta = action === 'back15' ? -15 : 15;
      player.currentTime = Math.max(0, Math.min((player.currentTime || 0) + delta, player.duration || state.current.duration || 0));
      syncTime();
    } else if (action === 'speed') {
      const rates = [1, 1.25, 1.5, 0.75];
      state.speed = rates[(rates.indexOf(state.speed) + 1) % rates.length];
      getEngine().playbackRate = state.speed;
      syncPlayerUi();
      toast(`${bn() ? 'গতিবেগ' : 'Speed'} ${state.speed}×`);
    } else if (action === 'sleep-toggle') {
      const menu = root.querySelector('[data-sleep-menu]');
      if (menu) {
        menu.hidden = !menu.hidden;
        trigger.setAttribute('aria-expanded', String(!menu.hidden));
      }
    } else if (action === 'sleep') {
      const minutes = Number(trigger.dataset.minutes) || 0;
      state.sleepEnd = minutes ? Date.now() + minutes * 60000 : 0;
      const menu = root.querySelector('[data-sleep-menu]');
      if (menu) menu.hidden = true;
      startSleepTicker();
      syncPlayerUi();
      toast(minutes
        ? (bn() ? `${num(minutes)} মিনিট পরে অডিও বন্ধ হবে।` : `Audio will pause in ${minutes} min.`)
        : (bn() ? 'ঘুম টাইমার বন্ধ।' : 'Sleep timer off.'));
    } else if (action === 'upgrade-close') {
      state.upgradeFor = '';
      renderRoot();
    }
  };

  root.oninput = (event) => {
    const target = event.target;
    if (target.id === 'ad-search') {
      state.query = target.value;
      updateResults();
      return;
    }
    if (target.matches('[data-seek]')) {
      target.dataset.seeking = '1';
      const player = getEngine();
      if (state.current) player.currentTime = Number(target.value) || 0;
      syncTime();
    }
  };

  root.onchange = (event) => {
    const target = event.target;
    if (target.matches('[data-seek]')) {
      delete target.dataset.seeking;
      if (state.current) rememberProgress(state.current.id, Number(target.value) || 0);
    }
  };
}

export function renderAudioDiscovery(root, rawItems) {
  if (!root) return;
  state.root = root;
  state.items = (rawItems || [])
    .map(normalize)
    .filter((item) => item.id && item.audioUrl);
  // Keep the playing track bound to the freshly localized item on re-render.
  if (state.current) {
    state.current = state.items.find((item) => item.id === state.current.id) || state.current;
  }
  if (!state.seed) {
    const stored = Number(safeRead(KEYS.seed, 0)) || 0;
    state.seed = stored || ((Date.now() ^ hash(String(Math.random()))) >>> 0);
  }
  // A page refresh should present a new arrangement; a language switch should not.
  if (!state.booted) {
    state.seed = (state.seed + 0x9e3779b9) >>> 0;
    safeWrite(KEYS.seed, state.seed);
    state.booted = true;
  }

  root.innerHTML = sectionMarkup();
  bind();
  syncPlayerUi();
  if (state.current) {
    const player = getEngine();
    state.playing = !player.paused;
    syncTime();
    syncPlayerUi();
  }
  if (state.sleepEnd) startSleepTicker();

  bootstrapAuth().then(() => {
    const node = state.root?.querySelector('[data-greeting]');
    if (node) node.textContent = greetingText();
  });
}

window.addEventListener('mb:auth', () => {
  const node = state.root?.querySelector('[data-greeting]');
  if (node) node.textContent = greetingText();
});
