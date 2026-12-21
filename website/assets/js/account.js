import { boot, mount } from './boot.js';
import { firebaseState } from './firebase.js';
import { bootstrapAuth, authState, authFormHtml, bindAuthForm, signOut } from './auth.js';
import {
  watchMyAppointments, watchNotifications, cancelAppointment, markNotificationRead,
  statusLabel, isConfirmed, formatSlot, methodLabel, money, fetchDoctors,
  browserNotificationsAvailable, requestBrowserNotifications, showBrowserNotification,
} from './booking.js';
import { escapeHtml, lang, num, toast, t, skeletons } from './ui.js';

const bn = () => lang === 'bn';
const CANCELLABLE = ['PAYMENT_PENDING', 'PAYMENT_RECEIVED', 'PENDING_ADMIN_APPROVAL', 'ADMIN_APPROVED', 'DOCTOR_NOTIFIED', 'TIME_PENDING', 'TIME_CONFIRMED'];

let doctorsById = new Map();
let appointments = [];
let notifications = [];
let seenNotifications = new Set();
let firstNotificationLoad = true;
let unsubAppointments = null;
let unsubNotifications = null;

const statusClass = (status) => {
  if (status === 'TIME_CONFIRMED' || status === 'COMPLETED') return 'chip';
  if (status === 'CANCELLED' || status === 'REJECTED' || status === 'REFUNDED') return 'chip neutral';
  return 'chip amber';
};

function doctorName(id) {
  const doctor = doctorsById.get(id);
  return doctor?.nameBn || id;
}

function appointmentCard(item) {
  const parts = formatSlot(item.scheduledAt);
  const fee = money(item.feeCents, item.currency);
  const cancellable = CANCELLABLE.includes(item.status);
  return `<article class="card"><div class="card-body">
    <div class="meta"><span class="${statusClass(item.status)}">${escapeHtml(statusLabel(item.status))}</span>
      <span>${escapeHtml(parts.date)} · ${escapeHtml(parts.time)}</span></div>
    <h3>${escapeHtml(doctorName(item.doctorId))}</h3>
    <p>${escapeHtml(methodLabel(item.consultationMethod))} · ${escapeHtml(fee)}</p>
    ${item.doctorNote ? `<p><strong>${bn() ? 'ডাক্তারের নোট' : 'Doctor note'}:</strong> ${escapeHtml(item.doctorNote)}</p>` : ''}
    ${item.rejectionReason ? `<p><strong>${bn() ? 'কারণ' : 'Reason'}:</strong> ${escapeHtml(item.rejectionReason)}</p>` : ''}
    <div class="meta"><span>${bn() ? 'বুকিং আইডি' : 'Booking ID'}: ${escapeHtml(item.id.slice(0, 10))}</span>
      <span>${bn() ? 'পেমেন্ট' : 'Payment'}: ${escapeHtml(item.paymentStatus || '—')}</span></div>
    ${isConfirmed(item.status) ? `<p class="hint">${bn() ? `সময় নিশ্চিত হয়েছে (${escapeHtml(parts.time)})। নির্ধারিত সময়ে প্রস্তুত থাকুন।` : `Time confirmed (${escapeHtml(parts.time)}). Please be ready at the scheduled time.`}</p>` : `<p class="hint">${bn() ? 'অ্যাডমিন অনুমোদনের আগে এটি নিশ্চিত বুকিং নয়।' : 'Not a confirmed booking until an admin approves it.'}</p>`}
    <div class="resource-actions">${cancellable ? `<button class="button secondary small" data-cancel="${escapeHtml(item.id)}">${bn() ? 'বাতিল করুন' : 'Cancel'}</button>` : ''}</div>
  </div></article>`;
}

function notificationCard(item) {
  return `<article class="card" data-notification="${escapeHtml(item.id)}"><div class="card-body">
    <div class="meta"><span class="${item.read ? 'chip neutral' : 'chip'}">${item.read ? (bn() ? 'পড়া' : 'Read') : (bn() ? 'অপঠিত' : 'Unread')}</span><span>${escapeHtml(formatSlot(item.createdAt).date)}</span></div>
    <h3>${escapeHtml(item.titleBn || '')}</h3>
    <p>${escapeHtml(item.bodyBn || '')}</p>
    ${item.read ? '' : `<div class="resource-actions"><button class="button secondary small" data-read="${escapeHtml(item.id)}">${bn() ? 'পড়া হয়েছে' : 'Mark as read'}</button></div>`}
  </div></article>`;
}

function authCard() {
  return `<div class="card"><div class="card-body">
    <h2>${bn() ? 'লগইন বা নতুন অ্যাকাউন্ট' : 'Sign in or create an account'}</h2>
    <p>${bn() ? 'একই অ্যাকাউন্টে অ্যাপয়েন্টমেন্ট, নোটিফিকেশন ও (ডাক্তার হলে) ডাক্তার পোর্টালের তথ্য দেখা যাবে।' : 'One account covers appointments, notifications and — for doctors — the doctor portal.'}</p>
    <p class="notice ${authState.ready ? '' : 'warn'}">${authState.ready
      ? (bn() ? 'Firebase Authentication প্রস্তুত।' : 'Firebase Authentication is ready.')
      : (bn() ? 'Firebase Authentication সংযোগযোগ্য নয়; এই মুহূর্তে লগইন সম্ভব নয়।' : 'Firebase Authentication is unreachable; sign-in cannot complete right now.')}</p>
    ${authFormHtml()}
  </div></div>`;
}

function renderAppointments() {
  const target = document.getElementById('appointments');
  if (!target) return;
  if (!appointments.length) {
    target.innerHTML = `<p class="notice">${bn() ? 'এখনো কোনো অ্যাপয়েন্টমেন্ট নেই।' : 'No appointments yet.'} <a href="/doctors.html">${bn() ? 'ডাক্তার খুঁজুন' : 'Find a doctor'}</a></p>`;
    return;
  }
  target.innerHTML = appointments.map(appointmentCard).join('');
  target.querySelectorAll('[data-cancel]').forEach((button) => {
    button.onclick = async () => {
      const record = appointments.find((item) => item.id === button.dataset.cancel);
      if (!record) return;
      button.disabled = true;
      try {
        await cancelAppointment(record);
        toast(bn() ? 'অ্যাপয়েন্টমেন্ট বাতিল হয়েছে।' : 'Appointment cancelled.');
      } catch (error) {
        toast(bn() ? `বাতিল করা যায়নি (${error?.code || 'error'})।` : `Could not cancel (${error?.code || 'error'}).`);
        button.disabled = false;
      }
    };
  });
}

function renderNotifications() {
  const target = document.getElementById('notifications');
  if (!target) return;
  const unread = notifications.filter((item) => !item.read).length;
  const badge = document.getElementById('unread-count');
  if (badge) badge.textContent = unread ? `${num(unread)} ${bn() ? 'অপঠিত' : 'unread'}` : '';
  target.innerHTML = notifications.length
    ? notifications.map(notificationCard).join('')
    : `<p class="notice">${bn() ? 'কোনো নোটিফিকেশন নেই।' : 'No notifications yet.'}</p>`;
  target.querySelectorAll('[data-read]').forEach((button) => {
    button.onclick = () => markNotificationRead(button.dataset.read).catch(() => {});
  });
}

async function renderDoctorPanel() {
  const panel = document.getElementById('doctor-panel');
  if (!panel || !authState.user || !firebaseState.ready) return;
  const { doc, getDoc } = firebaseState.api;
  let profile = null;
  try {
    const snapshot = await getDoc(doc(firebaseState.db, 'professionals', authState.user.uid));
    if (snapshot.exists()) profile = snapshot.data();
  } catch {
    profile = null;
  }
  if (profile) {
    panel.innerHTML = `<div class="card"><div class="card-body">
      <h2>${bn() ? 'ডাক্তার প্রোফাইল' : 'Doctor profile'}</h2>
      <p><strong>${escapeHtml(profile.nameBn || '')}</strong> · ${escapeHtml(profile.specialtyBn || '')}</p>
      <p class="hint">${bn() ? 'যাচাইয়ের অবস্থা' : 'Verification'}: ${escapeHtml(profile.verificationStatus || '')}${profile.isPublic ? (bn() ? ' · ওয়েবসাইটে প্রকাশ্য' : ' · public on the website') : ''}</p>
      <p class="hint">${bn()
        ? 'প্রোফাইল যাচাই ও প্রকাশের পর ডাক্তার পোর্টালে (অ্যাডমিন অ্যাপ) লগইন করে সময় নির্ধারণ ও অ্যাপয়েন্টমেন্ট দেখতে পারবেন।'
        : 'After verification the doctor portal in the admin app lets you set times and view appointments.'}</p>
      <div class="resource-actions"><a class="button small" href="https://monerbondhu-wellness-admin.web.app" rel="noopener">${bn() ? 'ডাক্তার পোর্টাল' : 'Doctor portal'}</a></div>
    </div></div>`;
    return;
  }
  panel.innerHTML = `<div class="card"><div class="card-body">
    <h2>${bn() ? 'ডাক্তার হিসেবে যোগ দিন' : 'Register as a doctor'}</h2>
    <p>${bn() ? 'প্রোফাইল জমা দিলে অ্যাডমিন যাচাই করে অনুমোদন দেবেন। অনুমোদনের আগে প্রোফাইল ওয়েবসাইটে প্রকাশিত হয় না।' : 'Submit a profile for admin verification. Nothing becomes public before approval.'}</p>
    <div class="field"><label for="doc-name">${bn() ? 'পূর্ণ নাম' : 'Full name'}</label><input id="doc-name" maxlength="200"></div>
    <div class="field"><label for="doc-specialty">${bn() ? 'বিশেষত্ব' : 'Specialization'}</label><input id="doc-specialty" maxlength="200"></div>
    <div class="field"><label for="doc-qualifications">${bn() ? 'শিক্ষা ও যোগ্যতা' : 'Qualification & education'}</label><textarea id="doc-qualifications" rows="2" maxlength="2000"></textarea></div>
    <div class="field"><label for="doc-bio">${bn() ? 'সংক্ষিপ্ত পরিচিতি' : 'Short introduction'}</label><textarea id="doc-bio" rows="3" maxlength="5000"></textarea></div>
    <div class="field"><label for="doc-experience">${bn() ? 'অভিজ্ঞতা (বছর)' : 'Experience (years)'}</label><input id="doc-experience" type="number" min="0" max="80" value="0"></div>
    <div class="field"><label for="doc-fee">${bn() ? 'কনসালটেশন ফি (টাকা)' : 'Consultation fee (BDT)'}</label><input id="doc-fee" type="number" min="0" value="500"></div>
    <div class="field"><label>${bn() ? 'পরামর্শের ধরন' : 'Consultation methods'}</label>
      <label><input type="checkbox" id="doc-online" checked> ${methodLabel('online')}</label>
      <label><input type="checkbox" id="doc-inperson" checked> ${methodLabel('inPerson')}</label></div>
    <p class="hint" id="doc-message" role="status"></p>
    <div class="resource-actions"><button class="button" id="doc-submit">${bn() ? 'প্রোফাইল জমা দিন' : 'Submit profile'}</button></div>
  </div></div>`;
  document.getElementById('doc-submit').onclick = submitDoctorProfile;
}

async function submitDoctorProfile() {
  const message = document.getElementById('doc-message');
  const { doc, setDoc } = firebaseState.api;
  const name = document.getElementById('doc-name').value.trim();
  const specialty = document.getElementById('doc-specialty').value.trim();
  const feeTaka = Number(document.getElementById('doc-fee').value) || 0;
  const experience = Number(document.getElementById('doc-experience').value) || 0;
  const methods = [];
  if (document.getElementById('doc-online').checked) methods.push('online');
  if (document.getElementById('doc-inperson').checked) methods.push('inPerson');
  if (!name || !specialty) {
    message.textContent = bn() ? 'নাম ও বিশেষত্ব দিন।' : 'Provide the name and specialization.';
    return;
  }
  message.textContent = bn() ? 'জমা দেওয়া হচ্ছে…' : 'Submitting…';
  try {
    await setDoc(doc(firebaseState.db, 'professionals', authState.user.uid), {
      userId: authState.user.uid,
      nameBn: name,
      nameEn: name,
      specialtyBn: specialty,
      specialtyEn: specialty,
      qualificationsBn: document.getElementById('doc-qualifications').value.trim(),
      qualificationsEn: document.getElementById('doc-qualifications').value.trim(),
      bioBn: document.getElementById('doc-bio').value.trim(),
      bioEn: document.getElementById('doc-bio').value.trim(),
      photoUrl: null,
      videoUrl: null,
      consultationFeeCents: Math.round(feeTaka * 100),
      currency: 'BDT',
      experienceYears: Math.min(80, Math.max(0, Math.round(experience))),
      consultationMethods: methods,
      verificationStatus: 'pending',
      verified: false,
      isPublic: false,
      active: true,
    });
    toast(bn() ? 'প্রোফাইল জমা হয়েছে; অ্যাডমিন যাচাই করবেন।' : 'Profile submitted for verification.');
    renderDoctorPanel();
  } catch (error) {
    message.textContent = bn()
      ? `জমা দেওয়া যায়নি (${error?.code || 'error'})।`
      : `Could not submit (${error?.code || 'error'}).`;
  }
}

function mountShell() {
  if (!authState.user) {
    mount(`<section class="section"><div class="container">
      <div class="section-head"><div><span class="eyebrow">${bn() ? 'অ্যাকাউন্ট' : 'Account'}</span>
        <h1>${bn() ? 'আমার অ্যাকাউন্ট' : 'My account'}</h1>
        <p>${bn() ? 'অ্যাপয়েন্টমেন্ট ও নোটিফিকেশন দেখতে লগইন করুন।' : 'Sign in to see your appointments and notifications.'}</p></div></div>
      ${authCard()}
    </div></section>`);
    bindAuthForm(() => window.location.reload());
    return;
  }
  mount(`<section class="section"><div class="container">
    <div class="section-head"><div><span class="eyebrow">${bn() ? 'অ্যাকাউন্ট' : 'Account'}</span>
      <h1>${bn() ? 'আমার অ্যাকাউন্ট' : 'My account'}</h1>
      <p>${escapeHtml(authState.user.email || authState.user.uid)}</p></div>
      <button class="button secondary small" id="sign-out">${bn() ? 'লগআউট' : 'Sign out'}</button></div>
    <div class="notice">${bn()
      ? 'নোটিফিকেশন এই সাইটে খোলা ট্যাবেই দেখানো হয় (ব্রাউজার নোটিফিকেশন অনুমতি দিলে)। ব্যাকগ্রাউন্ড পুশ নোটিফিকেশন এই বিল্ডে চালু নেই।'
      : 'Notifications are shown while this tab stays open (with browser permission). Background push is not enabled in this build.'}</div>
    <div class="grid cols-2">
      <div><h2>${bn() ? 'আমার অ্যাপয়েন্টমেন্ট' : 'My appointments'}</h2><div id="appointments"><div class="grid">${skeletons(2)}</div></div></div>
      <div><h2>${bn() ? 'নোটিফিকেশন' : 'Notifications'} <span class="chip neutral" id="unread-count"></span></h2>
        <div class="resource-actions" style="margin-bottom:12px">
          <button class="button secondary small" id="enable-notifications">${bn() ? 'ব্রাউজার নোটিফিকেশন চালু' : 'Enable browser notifications'}</button>
        </div>
        <p class="hint" id="notification-permission"></p>
        <div id="notifications"><div class="grid">${skeletons(2)}</div></div></div>
    </div>
    <div id="doctor-panel" style="margin-top:32px"></div>
  </div></section>`);
  document.getElementById('sign-out').onclick = async () => { await signOut(); window.location.reload(); };
  const permissionNote = document.getElementById('notification-permission');
  const describePermission = () => {
    if (!browserNotificationsAvailable()) {
      permissionNote.textContent = bn() ? 'এই ব্রাউজারে Notification API নেই।' : 'This browser has no Notification API.';
      return;
    }
    permissionNote.textContent = bn()
      ? `অনুমতি: ${Notification.permission}. অনুমতি দেওয়া থাকলে এই ট্যাব খোলা থাকলেই নতুন নোটিফিকেশন পপ-আপ হিসেবে দেখাবে।`
      : `Permission: ${Notification.permission}. While this tab stays open, new notifications also appear as a pop-up.`;
  };
  describePermission();
  document.getElementById('enable-notifications').onclick = async () => {
    const result = await requestBrowserNotifications();
    describePermission();
    if (result === 'granted') toast(bn() ? 'ব্রাউজার নোটিফিকেশন চালু হয়েছে।' : 'Browser notifications enabled.');
  };
  renderDoctorPanel();
}

function subscribe() {
  unsubAppointments?.();
  unsubNotifications?.();
  if (!authState.user) return;
  unsubAppointments = watchMyAppointments(
    authState.user.uid,
    (list) => { appointments = list; renderAppointments(); },
    () => {
      const target = document.getElementById('appointments');
      if (target) target.innerHTML = `<p class="notice warn">${bn() ? 'অ্যাপয়েন্টমেন্ট আনা যায়নি (নেটওয়ার্ক বা অনুমতি)।' : 'Appointments could not be loaded (network or permission).'}</p>`;
    },
  );
  unsubNotifications = watchNotifications(
    authState.user.uid,
    (list) => {
      const fresh = list.filter((item) => !seenNotifications.has(item.id));
      seenNotifications = new Set(list.map((item) => item.id));
      notifications = list;
      renderNotifications();
      if (!firstNotificationLoad) {
        fresh.filter((item) => !item.read).forEach(showBrowserNotification);
      }
      firstNotificationLoad = false;
    },
    () => {
      const target = document.getElementById('notifications');
      if (target) target.innerHTML = `<p class="notice warn">${bn() ? 'নোটিফিকেশন আনা যায়নি।' : 'Notifications could not be loaded.'}</p>`;
    },
  );
}

async function start() {
  mount(`<div class="section"><div class="container"><div class="grid">${skeletons(2)}</div></div></div>`);
  await boot();
  await bootstrapAuth();
  try {
    const doctors = await fetchDoctors();
    doctorsById = new Map(doctors.map((doctor) => [doctor.id, doctor]));
  } catch {
    doctorsById = new Map();
  }
  mountShell();
  subscribe();
  window.addEventListener('mb:auth', () => {
    mountShell();
    subscribe();
  });
  window.addEventListener('mb:lang', () => { mountShell(); renderAppointments(); renderNotifications(); });
  window.addEventListener('beforeunload', () => { unsubAppointments?.(); unsubNotifications?.(); });
}

if (document.body.dataset.page === 'account') {
  await start();
}
