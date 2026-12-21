// Patient / doctor account handling for the public website. The same Firebase
// Authentication project backs the website, the mobile app and the admin
// console, so one account works everywhere. Nothing is stored locally except
// the SDK's own session token.
import { initFirebase, firebaseState } from './firebase.js';

const CDN = 'https://www.gstatic.com/firebasejs/10.12.2';
const BN = () => (localStorage.getItem('mb-lang') || 'bn') === 'bn';

export const authState = {
  ready: false,
  reason: 'init',
  user: null,
  service: null,
  api: null,
};

let bootstrapping;

function friendly(code) {
  const bn = BN();
  const messages = {
    'auth/invalid-email': bn ? 'ইমেইল ঠিকানাটি সঠিক নয়।' : 'That email address is not valid.',
    'auth/missing-password': bn ? 'পাসওয়ার্ড দিন।' : 'Enter your password.',
    'auth/weak-password': bn ? 'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।' : 'The password must be at least 6 characters.',
    'auth/email-already-in-use': bn ? 'এই ইমেইলে আগেই অ্যাকাউন্ট আছে। লগইন করুন।' : 'An account already exists for this email. Please sign in.',
    'auth/user-not-found': bn ? 'এই ইমেইলে কোনো অ্যাকাউন্ট নেই।' : 'No account exists for this email.',
    'auth/wrong-password': bn ? 'পাসওয়ার্ড মিলছে না।' : 'The password is incorrect.',
    'auth/invalid-credential': bn ? 'ইমেইল বা পাসওয়ার্ড মিলছে না।' : 'The email or password is incorrect.',
    'auth/too-many-requests': bn ? 'অনেকবার চেষ্টা হয়েছে। কিছুক্ষণ পরে আবার চেষ্টা করুন।' : 'Too many attempts. Please try again later.',
    'auth/network-request-failed': bn
      ? 'Firebase Authentication সার্ভারে পৌঁছানো যাচ্ছে না। ইন্টারনেট বা নেটওয়ার্ক সীমাবদ্ধতা দেখুন।'
      : 'Firebase Authentication is unreachable. Check your connection or network restrictions.',
    'auth/operation-not-allowed': bn
      ? 'এই লগইন পদ্ধতিটি Firebase প্রজেক্টে চালু করা নেই।'
      : 'This sign-in method is not enabled in the Firebase project.',
  };
  return messages[code] || (BN() ? `লগইন ব্যর্থ হয়েছে (${code || 'unknown'})।` : `Sign-in failed (${code || 'unknown'}).`);
}

export function bootstrapAuth() {
  if (bootstrapping) return bootstrapping;
  bootstrapping = (async () => {
    await initFirebase();
    if (!firebaseState.ready || !firebaseState.app) {
      authState.reason = 'no-config';
      return authState;
    }
    try {
      const api = await import(`${CDN}/firebase-auth.js`);
      authState.api = api;
      authState.service = api.getAuth(firebaseState.app);
      try {
        await api.setPersistence(authState.service, api.browserLocalPersistence);
      } catch {
        // Persistence is a nicety; the session still works for this tab.
      }
      api.onAuthStateChanged(authState.service, (user) => {
        authState.user = user ? { uid: user.uid, email: user.email, displayName: user.displayName } : null;
        window.dispatchEvent(new CustomEvent('mb:auth'));
      });
      authState.ready = true;
      authState.reason = 'ok';
    } catch (error) {
      authState.reason = 'sdk-unavailable';
      console.warn('Firebase Authentication unavailable.', error);
    }
    return authState;
  })();
  return bootstrapping;
}

export async function signIn(email, password) {
  await bootstrapAuth();
  if (!authState.ready) return { ok: false, message: friendly(authState.reason === 'no-config' ? 'auth/operation-not-allowed' : 'auth/network-request-failed') };
  try {
    await authState.api.signInWithEmailAndPassword(authState.service, email.trim(), password);
    return { ok: true };
  } catch (error) {
    return { ok: false, message: friendly(error?.code) };
  }
}

export async function signUp(email, password) {
  await bootstrapAuth();
  if (!authState.ready) return { ok: false, message: friendly('auth/network-request-failed') };
  try {
    await authState.api.createUserWithEmailAndPassword(authState.service, email.trim(), password);
    return { ok: true };
  } catch (error) {
    return { ok: false, message: friendly(error?.code) };
  }
}

export async function signOut() {
  await bootstrapAuth();
  if (!authState.service) return;
  await authState.api.signOut(authState.service);
}

export function requireUser() {
  return authState.user?.uid ? authState.user : null;
}

// One shared sign-in / sign-up form so the booking dialog and the account page
// behave identically.
export function authFormHtml() {
  const bn = BN();
  return `<div class="field">
      <label for="auth-email">${bn ? 'ইমেইল' : 'Email'}</label>
      <input id="auth-email" type="email" autocomplete="email" inputmode="email" placeholder="you@example.com">
    </div>
    <div class="field">
      <label for="auth-password">${bn ? 'পাসওয়ার্ড' : 'Password'}</label>
      <input id="auth-password" type="password" autocomplete="current-password" minlength="6">
      <p class="hint">${bn ? 'পাসওয়ার্ড সংরক্ষণ করা হয় না; Firebase Authentication পরিচালনা করে।' : 'The password is never stored by this site; Firebase Authentication handles it.'}</p>
    </div>
    <div class="resource-actions">
      <button class="button" id="auth-signin" type="button">${bn ? 'লগইন করুন' : 'Sign in'}</button>
      <button class="button secondary" id="auth-signup" type="button">${bn ? 'নতুন অ্যাকাউন্ট' : 'Create account'}</button>
    </div>
    <p class="hint" id="auth-message" role="status"></p>`;
}

export function bindAuthForm(onSignedIn) {
  const bn = BN();
  const message = document.getElementById('auth-message');
  const read = () => ({
    email: document.getElementById('auth-email').value,
    password: document.getElementById('auth-password').value,
  });
  const run = async (action, successText) => {
    const { email, password } = read();
    if (!email.includes('@') || password.length < 6) {
      message.textContent = bn ? 'সঠিক ইমেইল ও কমপক্ষে ৬ অক্ষরের পাসওয়ার্ড দিন।' : 'Enter a valid email and a password of at least 6 characters.';
      return;
    }
    message.textContent = bn ? 'অপেক্ষা করুন…' : 'Please wait…';
    const result = await action(email, password);
    if (result.ok) {
      message.textContent = successText;
      await onSignedIn?.();
    } else {
      message.textContent = result.message;
    }
  };
  document.getElementById('auth-signin').onclick = () => run(signIn, bn ? 'লগইন সম্পন্ন।' : 'Signed in.');
  document.getElementById('auth-signup').onclick = () => run(signUp, bn ? 'অ্যাকাউন্ট তৈরি হয়েছে।' : 'Account created.');
}

export { friendly as friendlyAuthMessage };
