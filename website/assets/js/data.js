import { initFirebase, firebaseState } from './firebase.js';

let seedPromise;
let seedData = { articles: [], resources: [], categories: [], audioContent: [], videoContent: [] };

export const contentState = { source: 'seed', live: false, error: null };

export async function loadSeed() {
  if (!seedPromise) {
    seedPromise = fetch('/assets/seed/content.json')
      .then((response) => (response.ok ? response.json() : seedData))
      .then((data) => { seedData = { ...seedData, ...data }; return seedData; })
      .catch(() => seedData);
  }
  return seedPromise;
}

function matches(doc, filters) {
  return Object.entries(filters).every(([key, value]) => value === undefined || doc[key] === value);
}

async function fromFirestore(collection, filters = {}) {
  const { query, where, getDocs, collection: col } = firebaseState.api;
  const constraints = Object.entries(filters)
    .filter(([, value]) => value !== undefined)
    .map(([key, value]) => where(key, '==', value));
  const snapshot = await getDocs(query(col(firebaseState.db, collection), ...constraints));
  return snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}

// Firestore is the source of truth. The bundled seed keeps the site useful in
// local preview / offline situations and is clearly labelled as demo content.
export async function fetchCollection(collection, filters = {}) {
  const local = (await loadSeed())[collection] || [];
  if (!firebaseState.ready) return local.filter((doc) => matches(doc, filters));
  try {
    const remote = await fromFirestore(collection, filters);
    contentState.live = true;
    contentState.source = 'firestore';
    contentState.error = null;
    if (remote.length > 0) return remote;
    return local.filter((doc) => matches(doc, filters));
  } catch (error) {
    contentState.error = error?.code || 'unavailable';
    return local.filter((doc) => matches(doc, filters));
  }
}

export async function fetchArticle(slug) {
  const articles = await fetchCollection('articles', { published: true });
  return articles.find((article) => article.id === slug || article.slug === slug) || null;
}

export async function searchContent(term) {
  const needle = term.trim().toLowerCase();
  const [articles, resources, audioContent, videoContent] = await Promise.all([
    fetchCollection('articles', { published: true }),
    fetchCollection('resources', { published: true }),
    fetchCollection('audioContent', { published: true }),
    fetchCollection('videoContent', { published: true }),
  ]);
  if (!needle) return { articles: [], resources: [], audioContent, videoContent, term: '' };
  const haystack = (doc, fields) => fields
    .flatMap((field) => {
      const value = doc[field];
      return Array.isArray(value) ? value : [value];
    })
    .filter(Boolean)
    .join(' ')
    .toLowerCase();
  const match = (fields) => (doc) => haystack(doc, fields).includes(needle);
  return {
    articles: articles.filter(match(['titleBn', 'titleEn', 'excerptBn', 'excerptEn', 'bodyBn', 'authorName', 'tags', 'category'])),
    resources: resources.filter(match(['titleBn', 'titleEn', 'descriptionBn', 'descriptionEn', 'category', 'authorSource', 'fileType'])),
    audioContent: audioContent.filter(match(['titleBn', 'titleEn', 'descriptionBn', 'category'])),
    videoContent: videoContent.filter(match(['titleBn', 'titleEn', 'descriptionBn', 'category'])),
    term,
  };
}

export async function registerDownload(resource) {
  // Counters only work against live Firestore; demo files never fake counts.
  if (!firebaseState.ready || !resource.id || resource.demo) return false;
  try {
    const { doc, updateDoc, increment } = firebaseState.api;
    await updateDoc(doc(firebaseState.db, 'resources', resource.id), { downloads: increment(1) });
    return true;
  } catch (error) {
    console.warn('Download counter not updated.', error);
    return false;
  }
}

export async function submitForm(collection, payload) {
  if (!firebaseState.ready) {
    return { ok: false, reason: 'offline' };
  }
  try {
    const { addDoc, collection: col, serverTimestamp } = firebaseState.api;
    await addDoc(col(firebaseState.db, collection), { ...payload, createdAt: serverTimestamp() });
    return { ok: true };
  } catch (error) {
    return { ok: false, reason: error?.code || 'error' };
  }
}

export { initFirebase, firebaseState };
