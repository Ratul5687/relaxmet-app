// Firebase bootstrap. Config comes from Firebase Hosting when available; no
// credentials are hardcoded here. When Firebase is unreachable the site keeps
// working with the local demo dataset (see data.js).
export const firebaseState = { ready: false, app: null, db: null, reason: 'init' };

const CDN = 'https://www.gstatic.com/firebasejs/10.12.2';

async function loadConfig() {
  if (window.MB_FIREBASE_CONFIG) return window.MB_FIREBASE_CONFIG;
  try {
    const response = await fetch('/__/firebase/init.json', { cache: 'no-cache' });
    if (!response.ok) return null;
    return await response.json();
  } catch {
    return null;
  }
}

export async function initFirebase() {
  const config = await loadConfig();
  if (!config?.projectId || !config?.apiKey) {
    firebaseState.reason = 'no-config';
    return firebaseState;
  }
  try {
    const [{ initializeApp }, firestore] = await Promise.all([
      import(`${CDN}/firebase-app.js`),
      import(`${CDN}/firebase-firestore.js`),
    ]);
    const app = initializeApp(config);
    firebaseState.app = app;
    firebaseState.db = firestore.getFirestore(app);
    firebaseState.api = firestore;
    firebaseState.ready = true;
    firebaseState.reason = 'ok';
  } catch (error) {
    firebaseState.reason = 'sdk-unavailable';
    console.warn('Firebase unavailable, using local content.', error);
  }
  return firebaseState;
}
