import { boot, mount } from './boot.js';
import {
  fetchDoctors, fetchOpenSlots, bookAppointment, methodsOf, methodLabel, money,
  formatSlot, BookingError,
} from './booking.js';
import { bootstrapAuth, authState, authFormHtml, bindAuthForm } from './auth.js';
import { escapeHtml, t, lang, num, toast, emptyState, skeletons } from './ui.js';

const bn = () => lang === 'bn';
const state = { term: '', specialty: '', method: '' };
let doctors = [];
let activeDoctor = null;
let openSlots = [];
let busy = false;

const demoBadge = (doctor) => (doctor.demo
  ? `<span class="chip neutral">${bn() ? 'ডেমো প্রোফাইল' : 'Demo profile'}</span>`
  : `<span class="chip">${bn() ? 'যাচাইকৃত' : 'Verified'}</span>`);

function doctorCard(doctor, index) {
  const initials = escapeHtml((doctor.nameBn || 'ড').trim().charAt(0));
  const photo = doctor.photoUrl
    ? `<img src="${escapeHtml(doctor.photoUrl)}" alt="${escapeHtml(doctor.nameBn || '')}" loading="lazy">`
    : `<span>${initials}</span>`;
  const methods = methodsOf(doctor);
  const methodChips = methods.length
    ? methods.map((method) => `<span class="chip neutral">${methodLabel(method)}</span>`).join('')
    : `<span class="chip neutral">${bn() ? 'পরামর্শের ধরন নির্ধারিত হয়নি' : 'Consultation method not set'}</span>`;
  return `<article class="card reveal">
    <div class="cover tone-${(index % 4) + 1}" style="aspect-ratio:4/3">${photo}</div>
    <div class="card-body">
      <div class="chip-row" style="margin:0">${demoBadge(doctor)}${methodChips}</div>
      <h3>${escapeHtml(doctor.nameBn || '')}</h3>
      <p style="font-weight:600;color:var(--brand-strong)">${escapeHtml(doctor.specialtyBn || '')}</p>
      ${doctor.qualificationsBn ? `<p>${escapeHtml(doctor.qualificationsBn).slice(0, 120)}</p>` : ''}
      <div class="meta">
        ${typeof doctor.experienceYears === 'number' && doctor.experienceYears > 0 ? `<span>${num(doctor.experienceYears)} ${bn() ? 'বছরের অভিজ্ঞতা' : 'years experience'}</span>` : ''}
        <span>${money(doctor.consultationFeeCents, doctor.currency)} ${bn() ? 'ফি' : 'fee'}</span>
      </div>
      <div class="resource-actions">
        <button class="button small" data-book="${escapeHtml(doctor.id)}" ${methods.length && !doctor.demo ? '' : 'disabled'}>
          ${doctor.demo ? (bn() ? 'ডেমো — বুকিং নেই' : 'Demo — no booking') : (bn() ? 'অ্যাপয়েন্টমেন্ট নিন' : 'Book appointment')}
        </button>
      </div>
    </div>
  </article>`;
}

function filtered() {
  const needle = state.term.trim().toLowerCase();
  return doctors.filter((doctor) => {
    const text = [doctor.nameBn, doctor.nameEn, doctor.specialtyBn, doctor.specialtyEn, doctor.bioBn]
      .filter(Boolean).join(' ').toLowerCase();
    const methods = methodsOf(doctor);
    return (!needle || text.includes(needle))
      && (!state.specialty || doctor.specialtyBn === state.specialty)
      && (!state.method || methods.includes(state.method));
  });
}

function draw() {
  const list = filtered();
  const target = document.getElementById('results');
  if (!target) return;
  target.innerHTML = list.map(doctorCard).join('') || emptyState();
  const count = document.getElementById('result-count');
  if (count) count.textContent = `${num(list.length)} ${bn() ? 'জন ডাক্তার' : 'doctors'}`;
  target.querySelectorAll('[data-book]').forEach((button) => {
    button.onclick = () => openBooking(button.dataset.book);
  });
}

function shell(hasDoctors) {
  const specialties = [...new Set(doctors.map((doctor) => doctor.specialtyBn).filter(Boolean))];
  const demoNotice = doctors.some((doctor) => doctor.demo)
    ? `<div class="notice warn">${bn()
      ? 'কিছু প্রোফাইল ডেমো হিসেবে চিহ্নিত। ডেমো প্রোফাইলে বুকিং নিষ্ক্রিয় — শুধু যাচাইকৃত, অনুমোদিত ও প্রকাশ্য ডাক্তারকে বুক করা যায়।'
      : 'Some profiles are marked as demo. Booking is disabled on demo profiles; only verified, approved and public doctors can be booked.'}</div>`
    : '';
  mount(`
    <section class="section"><div class="container">
      <div class="section-head"><div>
        <span class="eyebrow">${bn() ? 'ডাক্তার ও পরামর্শ' : 'Doctors & consultation'}</span>
        <h1>${bn() ? 'যাচাইকৃত ডাক্তার খুঁজুন' : 'Find a verified doctor'}</h1>
        <p>${bn()
          ? 'প্রোফাইল দেখুন, সময় বেছে নিন এবং অ্যাপয়েন্টমেন্টের অনুরোধ পাঠান। পেমেন্ট যাচাই করে অ্যাডমিন অনুমোদন দিলে সময়টি আপনার জন্য সংরক্ষিত হয়।'
          : 'Review profiles, pick a time and send a booking request. The slot is reserved only after an admin verifies the payment and approves it.'}</p>
      </div></div>
      <div id="content-status" class="notice warn"></div>
      ${demoNotice}
      <div class="notice">${bn()
        ? 'পেমেন্ট: এই মুহূর্তে ম্যানুয়াল যাচাই ব্যবস্থা চালু আছে। অনুরোধের সময় ট্রানজেকশন রেফারেন্স লিখুন; অ্যাডমিন তা যাচাই করে অনুমোদন দেন। কোনো কার্ড বা পিন কখনো এখানে নেওয়া হয় না।'
        : 'Payment: manual verification is in use. Submit a transaction reference with your request; an admin verifies it. Card numbers or PINs are never collected.'}</div>
      ${hasDoctors ? `<div class="filter-bar">
        <input type="search" id="q" value="${escapeHtml(state.term)}" placeholder="${bn() ? 'ডাক্তার বা বিশেষত্ব খুঁজুন…' : 'Search a doctor or specialty…'}" aria-label="${t('search')}">
        <select id="specialty" aria-label="${bn() ? 'বিশেষত্ব' : 'Specialty'}"><option value="">${bn() ? 'সব বিশেষত্ব' : 'All specialties'}</option>${specialties.map((item) => `<option ${item === state.specialty ? 'selected' : ''}>${escapeHtml(item)}</option>`).join('')}</select>
        <select id="method" aria-label="${bn() ? 'পরামর্শের ধরন' : 'Consultation method'}"><option value="">${bn() ? 'সব ধরন' : 'All methods'}</option><option value="online" ${state.method === 'online' ? 'selected' : ''}>${methodLabel('online')}</option><option value="inPerson" ${state.method === 'inPerson' ? 'selected' : ''}>${methodLabel('inPerson')}</option></select>
      </div>
      <p id="result-count" style="color:var(--muted)"></p>` : ''}
      <h2 class="visually-hidden">${bn() ? 'ডাক্তার তালিকা' : 'Doctor list'}</h2>
      <div class="grid cols-3" id="results"></div>
    </div></section>
    <dialog id="booking-dialog" class="mb-dialog"><div id="booking-body"></div></dialog>`);
  document.getElementById('q')?.addEventListener('input', (event) => { state.term = event.target.value; draw(); });
  document.getElementById('specialty')?.addEventListener('change', (event) => { state.specialty = event.target.value; draw(); });
  document.getElementById('method')?.addEventListener('change', (event) => { state.method = event.target.value; draw(); });
  document.getElementById('booking-dialog').addEventListener('click', (event) => {
    if (event.target.id === 'booking-dialog' || event.target.dataset.close !== undefined) closeBooking();
  });
  draw();
}

function closeBooking() {
  const dialog = document.getElementById('booking-dialog');
  if (dialog?.open) dialog.close();
  activeDoctor = null;
  openSlots = [];
}

function authPanel() {
  return authFormHtml();
}

async function openBooking(doctorId) {
  activeDoctor = doctors.find((doctor) => doctor.id === doctorId) || null;
  if (!activeDoctor) return;
  openSlots = [];
  const dialog = document.getElementById('booking-dialog');
  if (!dialog.open) dialog.showModal();
  await renderBooking();
}

async function renderBooking() {
  const doctor = activeDoctor;
  const body = document.getElementById('booking-body');
  if (!doctor || !body) return;
  const methods = methodsOf(doctor);
  const user = authState.user;

  if (!user) {
    body.innerHTML = `<div class="mb-dialog-head"><div>
        <h2>${bn() ? 'অ্যাপয়েন্টমেন্টের জন্য লগইন' : 'Sign in to book'}</h2>
        <p>${bn() ? 'বুকিং আপনার নিজের অ্যাকাউন্টে সংরক্ষিত হয়, তাই লগইন প্রয়োজন।' : 'Bookings are stored against your own account, so a sign-in is required.'}</p>
      </div><button class="icon-button" data-close aria-label="${bn() ? 'বন্ধ করুন' : 'Close'}">✕</button></div>
      <p class="notice ${authState.ready ? '' : 'warn'}">${authState.ready
        ? (bn() ? 'একই অ্যাকাউন্ট মোবাইল অ্যাপেও কাজ করবে।' : 'The same account works in the mobile app.')
        : (bn() ? 'Firebase Authentication এই মুহূর্তে সংযোগযোগ্য নয়, তাই লগইন করা যাচ্ছে না।' : 'Firebase Authentication is unreachable right now, so sign-in cannot complete.')}</p>
      ${authPanel()}`;
    bindAuthForm(renderBooking);
    return;
  }

  if (!openSlots.length) {
    body.innerHTML = `<div class="mb-dialog-head"><div>
        <h2>${escapeHtml(doctor.nameBn || '')}</h2>
        <p>${bn() ? 'ফাঁকা সময় লোড হচ্ছে…' : 'Loading open times…'}</p>
      </div><button class="icon-button" data-close aria-label="Close">✕</button></div>
      <div class="grid cols-3">${skeletons(3)}</div>`;
    try {
      openSlots = await fetchOpenSlots(doctor.id);
    } catch (error) {
      body.innerHTML = `<div class="mb-dialog-head"><div><h2>${escapeHtml(doctor.nameBn || '')}</h2></div><button class="icon-button" data-close>✕</button></div>
        <p class="notice warn">${bn() ? 'ফাঁকা সময় আনা যায়নি। ইন্টারনেট বা নেটওয়ার্ক সীমাবদ্ধতা থাকতে পারে।' : 'Open times could not be loaded. A network restriction may be blocking Firestore.'}</p>`;
      return;
    }
  }

  if (!openSlots.length) {
    body.innerHTML = `<div class="mb-dialog-head"><div>
        <h2>${escapeHtml(doctor.nameBn || '')}</h2>
        <p>${bn() ? 'এই ডাক্তারের জন্য এখন কোনো ফাঁকা সময় ঘোষণা করা হয়নি।' : 'This doctor has not published an open time yet.'}</p>
      </div><button class="icon-button" data-close>✕</button></div>
      <p class="notice warn">${bn() ? 'ডাক্তার সময় যোগ করলে এখানে দেখা যাবে।' : 'Times appear here once the doctor publishes availability.'}</p>`;
    return;
  }

  body.innerHTML = `<div class="mb-dialog-head"><div>
      <h2>${bn() ? 'অ্যাপয়েন্টমেন্টের অনুরোধ' : 'Booking request'}</h2>
      <p>${escapeHtml(doctor.nameBn || '')} · ${escapeHtml(doctor.specialtyBn || '')}</p>
    </div><button class="icon-button" data-close aria-label="${bn() ? 'বন্ধ করুন' : 'Close'}">✕</button></div>
    <p class="notice">${bn() ? 'লগইন করা হয়েছে' : 'Signed in'}: ${escapeHtml(user.email || user.uid)}</p>
    <div class="field"><label for="slot">${bn() ? 'সময় বেছে নিন' : 'Choose a time'}</label>
      <select id="slot">${openSlots.map((slot) => {
        const parts = formatSlot(slot.startAt);
        return `<option value="${escapeHtml(slot.id)}">${escapeHtml(parts.date)} · ${escapeHtml(parts.time)}</option>`;
      }).join('')}</select>
      <p class="hint">${bn() ? 'নির্বাচিত সময়টি পেমেন্ট যাচাই ও অ্যাডমিন অনুমোদনের পর সংরক্ষিত হবে।' : 'The chosen time is reserved after payment verification and admin approval.'}</p></div>
    ${methods.length > 1 ? `<div class="field"><label for="booking-method">${bn() ? 'পরামর্শের ধরন' : 'Consultation method'}</label>
      <select id="booking-method">${methods.map((method) => `<option value="${method}">${methodLabel(method)}</option>`).join('')}</select></div>` : ''}
    <div class="field"><label for="patient-name">${bn() ? 'রোগীর নাম' : 'Patient name'}</label>
      <input id="patient-name" required maxlength="120" value="${escapeHtml(user.displayName || '')}"></div>
    <div class="field"><label for="patient-contact">${bn() ? 'মোবাইল / যোগাযোগ' : 'Phone or contact'}</label>
      <input id="patient-contact" required maxlength="160" inputmode="tel" placeholder="${bn() ? 'যেমন ০১৭…' : 'e.g. +8801…'}"></div>
    <div class="field"><label for="patient-note">${bn() ? 'সংক্ষিপ্ত সমস্যা (ঐচ্ছিক)' : 'Short note (optional)'}</label>
      <textarea id="patient-note" rows="2" maxlength="1000"></textarea>
      <p class="hint">${bn() ? 'গোপনীয়তা: নোটটি শুধু আপনার, সংশ্লিষ্ট ডাক্তার ও অনুমোদিত অ্যাডমিন দেখতে পান। পুশ নোটিফিকেশনে রোগীর বিস্তারিত তথ্য পাঠানো হয় না।' : 'Privacy: the note is visible only to you, the assigned doctor and authorised admins. Patient details are not put in push previews.'}</p></div>
    <div class="field"><label for="payment-reference">${bn() ? 'পেমেন্ট ট্রানজেকশন রেফারেন্স' : 'Payment transaction reference'}</label>
      <input id="payment-reference" required maxlength="120" placeholder="${bn() ? 'যেমন bKash/Nagad TrxID' : 'e.g. bKash/Nagad TrxID'}">
      <p class="hint">${bn() ? `ফি: ${money(doctor.consultationFeeCents, doctor.currency)} · ম্যানুয়াল যাচাই (ডেমো): কোনো টাকা স্বয়ংক্রিয়ভাবে কাটা হয় না।` : `Fee: ${money(doctor.consultationFeeCents, doctor.currency)} · manual verification (demo): no money is charged automatically.`}</p></div>
    <p class="hint" id="booking-message" role="status"></p>
    <div class="resource-actions">
      <button class="button" id="booking-submit">${bn() ? 'অনুরোধ পাঠান' : 'Send request'}</button>
      <button class="button secondary" data-close>${bn() ? 'বাতিল' : 'Cancel'}</button>
    </div>`;

  document.getElementById('booking-submit').onclick = submitBooking;
}

async function submitBooking() {
  if (busy || !activeDoctor) return;
  const message = document.getElementById('booking-message');
  const patientName = document.getElementById('patient-name').value.trim();
  const patientContact = document.getElementById('patient-contact').value.trim();
  const reference = document.getElementById('payment-reference').value.trim();
  const note = document.getElementById('patient-note').value;
  const slotId = document.getElementById('slot').value;
  const methodField = document.getElementById('booking-method');
  const methods = methodsOf(activeDoctor);
  const method = methodField ? methodField.value : methods[0];
  const slot = openSlots.find((item) => item.id === slotId);

  if (!patientName || !patientContact || !reference || !slot) {
    message.textContent = bn() ? 'নাম, যোগাযোগ, সময় ও পেমেন্ট রেফারেন্স — সব দিন।' : 'Provide the name, contact, time and payment reference.';
    return;
  }
  busy = true;
  const button = document.getElementById('booking-submit');
  button.disabled = true;
  message.textContent = bn() ? 'সংরক্ষণ করা হচ্ছে…' : 'Saving…';
  try {
    const id = await bookAppointment({
      doctor: activeDoctor,
      slot,
      user: authState.user,
      patientName,
      patientContact,
      method,
      note,
      reference,
    });
    openSlots = openSlots.filter((item) => item.id !== slot.id);
    document.getElementById('booking-body').innerHTML = `<div class="mb-dialog-head"><div>
        <h2>${bn() ? 'অনুরোধ জমা হয়েছে' : 'Request submitted'}</h2>
        <p>${bn() ? 'অবস্থা' : 'Status'}: <strong>PAYMENT_RECEIVED</strong> → <strong>PENDING_ADMIN_APPROVAL</strong></p>
      </div><button class="icon-button" data-close>✕</button></div>
      <p class="notice">${bn()
        ? 'পেমেন্ট তথ্য যাচাই করে অ্যাডমিন অনুমোদন দিলে সময়টি নিশ্চিত হবে এবং আপনি নোটিফিকেশন পাবেন। অনুমোদনের আগে এটি নিশ্চিত বুকিং নয়।'
        : 'An admin will verify the payment. Your time is confirmed only after approval, and you will get a notification then. Until approval this is not a confirmed booking.'}</p>
      <p class="hint">${bn() ? 'রেফারেন্স নম্বর' : 'Reference'}: <code>${escapeHtml(id)}</code></p>
      <div class="resource-actions"><a class="button" href="/account.html">${bn() ? 'আমার অ্যাপয়েন্টমেন্ট' : 'My appointments'}</a></div>`;
  } catch (error) {
    const reason = error instanceof BookingError ? error.reason : error?.code || 'error';
    const map = {
      'slot-taken': bn() ? 'এই সময়টি এইমাত্র অন্য একজন নিয়ে নিয়েছেন। অন্য সময় বেছে নিন।' : 'That time was just taken. Please choose another.',
      'slot-inactive': bn() ? 'এই সময়টি আর খোলা নেই।' : 'That time is no longer open.',
      'slot-missing': bn() ? 'সময়টি পাওয়া যায়নি। পেজ রিফ্রেশ করুন।' : 'The time could not be found. Refresh the page.',
      'offline': bn() ? 'ডেটাবেজে সংযোগ নেই।' : 'The database is unreachable.',
      'permission-denied': bn() ? 'অনুমতি নেই — লগইন আবার করুন।' : 'Permission denied — sign in again.',
      'unavailable': bn() ? 'সার্ভার এই মুহূর্তে সংযোগযোগ্য নয়।' : 'The server is unreachable right now.',
    };
    message.textContent = map[reason] || (bn() ? `সংরক্ষণ ব্যর্থ (${reason})।` : `Could not save (${reason}).`);
    button.disabled = false;
  } finally {
    busy = false;
  }
}

async function start() {
  mount(`<section class="section"><div class="container"><div class="grid cols-3">${skeletons(3)}</div></div></section>`);
  await boot();
  const auth = await bootstrapAuth();
  const status = document.getElementById('content-status');
  if (status) {
    status.className = `notice${auth.ready ? '' : ' warn'}`;
    status.textContent = auth.ready
      ? (bn() ? 'সেশন যাচাই করা হয়েছে। বুকিংয়ের জন্য লগইন প্রয়োজন।' : 'Session checked. A sign-in is required to book.')
      : (bn() ? 'Firebase Authentication সংযোগযোগ্য নয় — এই মুহূর্তে লগইন ও বুকিং সম্ভব নয়।' : 'Firebase Authentication is unreachable — sign-in and booking cannot complete right now.');
  }
  try {
    doctors = await fetchDoctors();
  } catch {
    doctors = [];
  }
  shell(doctors.length > 0);
  draw();
  window.addEventListener('mb:lang', () => { shell(doctors.length > 0); draw(); });
  window.addEventListener('mb:auth', () => { if (activeDoctor) renderBooking(); });
}

if (document.body.dataset.page === 'doctors') {
  await start();
}
