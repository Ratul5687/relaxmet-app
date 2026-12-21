import { firebaseState } from './firebase.js';
import { loadSeed } from './data.js';

// Real-time listeners keep the public site in sync with admin changes without
// redeploys. When Firebase is not configured we fall back to the local seed.
export async function watchPublished(collection, onData) {
  const seed = (await loadSeed())[collection] || [];
  if (!firebaseState.ready) {
    onData(seed.filter((doc) => doc.published !== false), { live: false });
    return () => {};
  }
  const { query, where, onSnapshot, collection: col } = firebaseState.api;
  const q = query(col(firebaseState.db, collection), where('published', '==', true));
  return onSnapshot(
    q,
    (snapshot) => onData(snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() })), { live: true }),
    () => onData(seed.filter((doc) => doc.published !== false), { live: false }),
  );
}

export async function watchSiteSettings(onData) {
  const seed = (await loadSeed()).siteSettings || null;
  if (!firebaseState.ready) { onData(seed, { live: false }); return () => {}; }
  const { doc, onSnapshot } = firebaseState.api;
  return onSnapshot(
    doc(firebaseState.db, 'siteSettings', 'public'),
    (snapshot) => onData(snapshot.exists() ? snapshot.data() : seed, { live: true }),
    () => onData(seed, { live: false }),
  );
}
