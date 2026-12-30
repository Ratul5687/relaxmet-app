// RelaxMet Doctor — public doctor directory, profile, booking wizard and the
// patient's own appointments. Everything rendered here comes from Firestore;
// fields that are missing are hidden instead of invented.
import { boot, mount } from './boot.js';
import {
  fetchDoctors, fetchOpenSlots, bookAppointment, submitPaymentReference,
  watchMyAppointments, cancelAppointment, methodsOf, methodLabel, money,
  formatSlot, statusLabel, BookingError,
} from './booking.js';
import { bootstrapAuth, authState, authFormHtml, bindAuthForm } from './auth.js';
import { escapeHtml, t, lang, num } from './ui.js';

/* --------------------------------------------------------------- helpers */
const bn = () => lang === 'bn';
const L = (bnText, enText) => (bn() ? bnText : enText);
// escapeHtml already escapes & < > " and ', so it is safe inside attributes.
const esc = (value) => escapeHtml(value);

const CANCELLABLE = [
  'PAYMENT_PENDING', 'PAYMENT_RECEIVED', 'PENDING_ADMIN_APPROVAL',
  'ADMIN_APPROVED', 'DOCTOR_NOTIFIED', 'TIME_PENDING', 'TIME_CONFIRMED',
];

const PAYMENT_LABELS = {
  unpaid: { bn: 'পেমেন্ট অপেক্ষমাণ', en: 'Payment pending' },
  submitted: { bn: 'রেফারেন্স জমা হয়েছে', en: 'Reference submitted' },
  verified: { bn: 'পেমেন্ট যাচাই হয়েছে', en: 'Payment verified' },
  refunded: { bn: 'রিফান্ড হয়েছে', en: 'Refunded' },
  failed: { bn: 'ব্যর্থ', en: 'Failed' },
};

const TABS = [
  { key: 'ALL', bn: 'সব', en: 'All', statuses: null },
  { key: 'PAYMENT_PENDING', bn: 'পেমেন্ট অপেক্ষমাণ', en: 'Pending payment', statuses: ['PAYMENT_PENDING'] },
  { key: 'PAYMENT_VERIFY', bn: 'পেমেন্ট যাচাই', en: 'Payment verification', statuses: ['PAYMENT_RECEIVED', 'PENDING_ADMIN_APPROVAL'] },
  { key: 'SCHEDULE', bn: 'সময়ের অপেক্ষায়', en: 'Waiting for schedule', statuses: ['ADMIN_APPROVED', 'DOCTOR_NOTIFIED', 'TIME_PENDING'] },
  { key: 'CONFIRMED', bn: 'নিশ্চিত', en: 'Confirmed', statuses: ['TIME_CONFIRMED'] },
  { key: 'COMPLETED', bn: 'সম্পন্ন', en: 'Completed', statuses: ['COMPLETED'] },
  { key: 'CANCELLED', bn: 'বাতিল', en: 'Cancelled', statuses: ['CANCELLED', 'REJECTED', 'REFUNDED'] },
];

const state = {
  term: '', specialty: '', method: '', maxFee: '', minExperience: '',
  onlineOnly: false, sort: 'relevance', tab: 'ALL',
};

let doctors = [];
let dataState = 'loading'; // loading | ready | error
let activeProfileId = '';
let profileSlots = null; // null loading | 'error' | array
let wizard = null;
let appointments = [];
let apptState = 'signed-out'; // signed-out | loading | ready | error
let unsubscribeAppointments = null;
let cancelPending = '';
let payTarget = null;
let bound = false;

const safeUrl = (value) => {
  const url = String(value || '').trim();
  return /^(https?:\/\/|\/)\S+$/i.test(url) ? url : '';
};

const pickText = (doc, base) => {
  const bnValue = doc[`${base}Bn`];
  const enValue = doc[`${base}En`];
  return ((bn() ? bnValue || enValue : enValue || bnValue) || '').toString();
};

const specialtyKey = (doctor) => String(doctor.specialtyEn || doctor.specialtyBn || '').trim();
// The key is language-independent; the label follows the current language.
const specialtyLabel = (key) => {
  const doctor = doctors.find((item) => specialtyKey(item) === key);
  return doctor ? (pickText(doctor, 'specialty') || key) : key;
};
const feeCents = (doctor) => (typeof doctor.consultationFeeCents === 'number' && doctor.consultationFeeCents >= 0
  ? doctor.consultationFeeCents
  : null);
const experienceOf = (doctor) => (typeof doctor.experienceYears === 'number' && doctor.experienceYears > 0
  ? doctor.experienceYears
  : null);
const ratingOf = (doctor) => (typeof doctor.rating === 'number' && doctor.rating > 0 ? doctor.rating : null);
const isVerified = (doctor) => doctor.verified === true && doctor.verificationStatus === 'verified';
const doctorById = (id) => doctors.find((doctor) => doctor.id === id) || null;

function onlineInfo(doctor) {
  switch (doctor.onlineStatus) {
    case 'online':
      return { key: 'online', cls: 'is-online', label: L('অনলাইনে আছেন', 'Online') };
    case 'offline':
      return { key: 'offline', cls: 'is-offline', label: L('এখন অনলাইনে নেই', 'Offline') };
    case 'busy':
      return { key: 'busy', cls: 'is-busy', label: L('ব্যস্ত আছেন', 'Busy') };
    case 'unavailable':
      return { key: 'unavailable', cls: 'is-offline', label: L('সাময়িকভাবে অনুপলব্ধ', 'Temporarily unavailable') };
    default:
      return { key: 'unknown', cls: 'is-unknown', label: L('অবস্থা জানানো হয়নি', 'Status not shared') };
  }
}

function photoHtml(doctor, label) {
  const url = safeUrl(doctor?.photoUrl);
  if (url) return `<div class="dx-photo"><img src="${esc(url)}" alt="${esc(label)}" loading="lazy"></div>`;
  const initial = esc(String(label || 'ড').trim().charAt(0) || 'ড');
  return `<div class="dx-photo" aria-hidden="true"><span>${initial}</span></div>`;
}

function reasonText(reason) {
  const map = {
    'slot-taken': L('এই সময়টি এইমাত্র অন্য একজন নিয়ে নিয়েছেন। অন্য সময় বেছে নিন।', 'That time was just taken. Please choose another.'),
    'slot-inactive': L('এই সময়টি আর খোলা নেই।', 'That time is no longer open.'),
    'slot-missing': L('সময়টি পাওয়া যায়নি। আবার চেষ্টা করুন।', 'That time could not be found. Please try again.'),
    offline: L('ডেটাবেজে সংযোগ নেই।', 'The database is unreachable.'),
    'permission-denied': L('অনুমতি নেই — আবার লগইন করুন।', 'Permission denied — please sign in again.'),
    unavailable: L('সার্ভার এই মুহূর্তে সংযোগযোগ্য নয়।', 'The server is unreachable right now.'),
    'network-request-failed': L('ইন্টারনেট সংযোগ পাওয়া যাচ্ছে না।', 'The network request failed.'),
    'reference-required': L('ট্রানজেকশন রেফারেন্স লিখুন।', 'Enter the transaction reference.'),
    'reference-too-long': L('রেফারেন্স ১২০ অক্ষরের কম হতে হবে।', 'The reference must be under 120 characters.'),
    'not-payment-pending': L('এই অনুরোধের পেমেন্ট আর অপেক্ষমাণ নেই।', 'This request is no longer waiting for payment.'),
    'appointment-missing': L('অ্যাপয়েন্টমেন্ট পাওয়া যায়নি।', 'The appointment could not be found.'),
  };
  return map[reason] || L(`সম্পন্ন করা যায়নি (${reason})।`, `Could not complete (${reason}).`);
}

const errorReason = (error) => {
  if (error instanceof BookingError) return error.reason;
  if (error?.code) return error.code;
  return error?.message === 'offline' ? 'offline' : 'error';
};

const paymentLabel = (value) => {
  const entry = PAYMENT_LABELS[value];
  if (!entry) return value || '—';
  return bn() ? entry.bn : entry.en;
};

/* -------------------------------------------------------------- statics */
const ICON_SPECIALTY = `<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">
  <path d="M6 3v6a4 4 0 0 0 8 0V3"></path><path d="M6 3H4.6M14 3h1.4"></path>
  <path d="M10 13v2.5a4.5 4.5 0 0 0 9 0V13"></path><circle cx="19" cy="11" r="2"></circle></svg>`;

const ICON_CHECK = `<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"></path></svg>`;

const HERO_ART = `<svg viewBox="0 0 220 220" role="presentation" aria-hidden="true">
  <circle cx="110" cy="110" r="96" fill="#E7F2EE"></circle>
  <circle cx="110" cy="110" r="72" fill="#FFFFFF" opacity="0.85"></circle>
  <rect x="99" y="70" width="22" height="80" rx="7" fill="#0E6E5C"></rect>
  <rect x="70" y="99" width="80" height="22" rx="7" fill="#0E6E5C" opacity="0.85"></rect>
  <circle cx="168" cy="60" r="15" fill="#12A150"></circle>
  <path d="M161 60l5 5 9-10" stroke="#FFFFFF" stroke-width="3.4" fill="none" stroke-linecap="round" stroke-linejoin="round"></path>
</svg>`;

/* ------------------------------------------------------------ rendering */
function statsHtml() {
  const specialties = new Set(doctors.map(specialtyKey).filter(Boolean));
  const online = doctors.filter((doctor) => doctor.onlineStatus === 'online').length;
  const items = [];
  if (doctors.length) items.push([num(doctors.length), L('যাচাইকৃত ডাক্তার', 'Verified doctors')]);
  if (specialties.size) items.push([num(specialties.size), L('বিশেষত্ব', 'Specialties')]);
  if (online) items.push([num(online), L('এখন অনলাইনে', 'Online now')]);
  if (!items.length) return '';
  return `<div class="dx-stats">${items
    .map(([value, label]) => `<div class="dx-stat"><strong>${value}</strong><span>${esc(label)}</span></div>`)
    .join('')}</div>`;
}

function quickChipsHtml() {
  const hasRating = doctors.some((doctor) => ratingOf(doctor) !== null);
  const all = !state.onlineOnly && state.sort === 'relevance';
  const chips = [
    `<button class="dx-chip" data-dx-action="quick" data-value="all" aria-pressed="${all}">${L('সব', 'All')}</button>`,
    `<button class="dx-chip" data-dx-action="quick" data-value="online" aria-pressed="${state.onlineOnly}">${L('অনলাইন', 'Online')}</button>`,
  ];
  if (hasRating) {
    chips.push(`<button class="dx-chip" data-dx-action="quick" data-value="rating" aria-pressed="${state.sort === 'rating'}">${L('সর্বোচ্চ রেটিং', 'Top rated')}</button>`);
  }
  chips.push(`<button class="dx-chip" data-dx-action="quick" data-value="experience" aria-pressed="${state.sort === 'experience'}">${L('সর্বাধিক অভিজ্ঞ', 'Most experienced')}</button>`);
  return chips.join('');
}

function specialtyOptions() {
  const counts = new Map();
  doctors.forEach((doctor) => {
    const key = specialtyKey(doctor);
    if (!key) return;
    counts.set(key, (counts.get(key) || 0) + 1);
  });
  return [...counts.entries()];
}

function feeOptions() {
  const values = [...new Set(doctors.map(feeCents).filter((value) => value !== null))].sort((a, b) => a - b);
  return values;
}

function shellHtml() {
  const hasDoctors = doctors.length > 0;
  const demoDoctors = doctors.some((doctor) => doctor.demo);
  return `<div class="dx-page">
    <section class="dx-hero">
      <div class="dx-container dx-hero-inner">
        <div>
          <span class="dx-eyebrow">${L('RelaxMet ডাক্তার', 'RelaxMet Doctor')}</span>
          <h1>${L('আপনার জন্য যাচাইকৃত ডাক্তার', 'A verified doctor, chosen by you')}</h1>
          <p class="dx-hero-sub">${L(
            'প্রোফাইল দেখুন, আসল ফাঁকা সময় থেকে সময় বেছে নিন এবং অ্যাপয়েন্টমেন্টের অনুরোধ পাঠান। অ্যাডমিন পেমেন্ট যাচাই করে অনুমোদন দিলে সময়টি নিশ্চিত হয়।',
            'Review real profiles, pick a time from the doctor\'s published availability and send a booking request. The time is confirmed only after an admin verifies the payment and approves it.',
          )}</p>
          <div class="dx-hero-actions">
            <button class="dx-btn dx-btn-primary" data-dx-action="find">${L('ডাক্তার খুঁজুন', 'Find your doctor')}</button>
            <button class="dx-btn dx-btn-outline" data-dx-action="find-online">${L('অনলাইন পরামর্শ নিন', 'Book an online consultation')}</button>
          </div>
          <div id="dx-stats">${statsHtml()}</div>
        </div>
        <div class="dx-hero-art">${HERO_ART}</div>
      </div>
      <div class="dx-container">
        <p class="dx-note dx-note-warn" role="note">${L(
          `জরুরি অবস্থায় অবিলম্বে ${num(999)} নম্বরে কল করুন। RelaxMet জরুরি সেবা নয় — এটি রুটিন পরামর্শের জন্য।`,
          `In an emergency, call ${num(999)} now. RelaxMet is not an emergency service; it is for routine consultation.`,
        )}</p>
      </div>
    </section>

    <section class="dx-section" id="dx-specialties-section">
      <div class="dx-container">
        <div class="dx-section-head">
          <div>
            <span class="dx-eyebrow">${L('বিশেষত্ব', 'Specialties')}</span>
            <h2>${L('কোন ধরনের বিশেষজ্ঞ দরকার?', 'Which specialist do you need?')}</h2>
          </div>
          <button class="dx-chip dx-chip-clear" data-dx-action="see-all">${L('সব দেখুন', 'See all')}</button>
        </div>
        <div class="dx-rail" id="dx-specialties" aria-label="${esc(L('বিশেষত্বের তালিকা', 'Specialty list'))}"></div>
      </div>
    </section>

    <section class="dx-section dx-section-alt" id="dx-available-section">
      <div class="dx-container">
        <div class="dx-section-head">
          <div>
            <span class="dx-eyebrow">${L('এখনই', 'Right now')}</span>
            <h2>${L('এখন অনলাইনে আছেন', 'Available now')}</h2>
            <p>${L('শুধু যাঁরা নিজের অবস্থা “অনলাইন” হিসেবে দিয়েছেন।', 'Only doctors who have marked their own status as online.')}</p>
          </div>
        </div>
        <div class="dx-rail" id="dx-available"></div>
      </div>
    </section>

    <section class="dx-section" id="dx-directory">
      <div class="dx-container">
        <div class="dx-section-head">
          <div>
            <span class="dx-eyebrow">${L('ডাক্তার তালিকা', 'Directory')}</span>
            <h2>${L('ডাক্তার খুঁজুন', 'Find a doctor')}</h2>
          </div>
        </div>
        <div class="dx-chips" id="dx-quick" role="group" aria-label="${esc(L('দ্রুত ফিল্টার', 'Quick filters'))}">${quickChipsHtml()}</div>
        <div class="dx-filters" style="margin-top:12px">
          <label class="dx-search">
            <svg viewBox="0 0 24 24" width="18" height="18" aria-hidden="true"><path d="M10.5 3a7.5 7.5 0 1 1-4.6 13.4l-3.2 3.2a1 1 0 1 1-1.4-1.4l3.2-3.2A7.5 7.5 0 0 1 10.5 3zm0 2a5.5 5.5 0 1 0 0 11 5.5 5.5 0 0 0 0-11z" fill="currentColor"></path></svg>
            <input id="dx-q" type="search" autocomplete="off" value="${esc(state.term)}" placeholder="${esc(L('ডাক্তার বা বিশেষত্ব খুঁজুন…', 'Search a doctor or specialty…'))}" aria-label="${esc(t('search'))}">
          </label>
          <div class="dx-filter-grid">
            <div class="dx-filter">
              <label for="dx-specialty">${L('বিশেষত্ব', 'Specialty')}</label>
              <select id="dx-specialty">
                <option value="">${L('সব বিশেষত্ব', 'All specialties')}</option>
              </select>
            </div>
            <div class="dx-filter">
              <label for="dx-method">${L('পরামর্শের ধরন', 'Method')}</label>
              <select id="dx-method">
                <option value="">${L('সব ধরন', 'Any method')}</option>
                <option value="online" ${state.method === 'online' ? 'selected' : ''}>${methodLabel('online')}</option>
                <option value="inPerson" ${state.method === 'inPerson' ? 'selected' : ''}>${methodLabel('inPerson')}</option>
              </select>
            </div>
            <div class="dx-filter">
              <label for="dx-fee">${L('সর্বোচ্চ ফি', 'Max fee')}</label>
              <select id="dx-fee">
                <option value="">${L('যেকোনো ফি', 'Any fee')}</option>
              </select>
            </div>
            <div class="dx-filter">
              <label for="dx-exp">${L('অভিজ্ঞতা', 'Experience')}</label>
              <select id="dx-exp">
                <option value="">${L('যেকোনো', 'Any')}</option>
                ${[1, 3, 5, 10].map((value) => `<option value="${value}" ${String(value) === state.minExperience ? 'selected' : ''}>${esc(L(`${num(value)}+ বছর`, `${num(value)}+ years`))}</option>`).join('')}
              </select>
            </div>
            <div class="dx-filter">
              <label for="dx-sort">${L('সাজান', 'Sort')}</label>
              <select id="dx-sort">
                <option value="relevance" ${state.sort === 'relevance' ? 'selected' : ''}>${L('প্রাসঙ্গিক', 'Relevance')}</option>
                <option value="fee-asc" ${state.sort === 'fee-asc' ? 'selected' : ''}>${L('ফি: কম → বেশি', 'Fee: low to high')}</option>
                <option value="fee-desc" ${state.sort === 'fee-desc' ? 'selected' : ''}>${L('ফি: বেশি → কম', 'Fee: high to low')}</option>
                <option value="experience" ${state.sort === 'experience' ? 'selected' : ''}>${L('অভিজ্ঞতা', 'Experience')}</option>
              </select>
            </div>
            <label class="dx-toggle" for="dx-online">
              <input id="dx-online" type="checkbox" ${state.onlineOnly ? 'checked' : ''}>
              ${L('শুধু এখন অনলাইনে আছেন', 'Online only')}
            </label>
          </div>
        </div>
        <div class="dx-result-line">
          <span id="dx-count"></span>
          <button class="dx-link-btn" data-dx-action="reset">${L('ফিল্টার মুছুন', 'Reset filters')}</button>
        </div>
        ${demoDoctors ? `<p class="dx-note dx-note-plain">${L(
          'কিছু প্রোফাইল ডেমো হিসেবে চিহ্নিত (ডেটাবেজ সংযোগযোগ্য নয়)। ডেমো প্রোফাইলে বুকিং নিষ্ক্রিয়।',
          'Some profiles are marked as demo (the database is unreachable). Booking is disabled on demo profiles.',
        )}</p>` : ''}
        <h3 class="dx-visually-hidden">${L('ডাক্তার তালিকা', 'Doctor list')}</h3>
        <div class="dx-grid" id="dx-results" aria-live="polite"></div>
      </div>
    </section>

    <section class="dx-section dx-section-alt" id="dx-appointments">
      <div class="dx-container">
        <div class="dx-section-head">
          <div>
            <span class="dx-eyebrow">${L('আমার', 'My')}</span>
            <h2>${L('আমার অ্যাপয়েন্টমেন্ট', 'My appointments')}</h2>
            <p>${L('আপনার নিজের অ্যাকাউন্টে করা অনুরোধগুলো এখানে দেখা যাবে।', 'The requests made from your own account appear here.')}</p>
          </div>
          <a class="dx-chip" href="/account.html">${L('অ্যাকাউন্ট', 'Account')}</a>
        </div>
        <div class="dx-chips dx-tabs" id="dx-tabs" role="tablist" aria-label="${esc(L('অ্যাপয়েন্টমেন্টের অবস্থা', 'Appointment status'))}"></div>
        <div id="dx-appt-list"></div>
      </div>
    </section>

    <section class="dx-section">
      <div class="dx-container">
        <p class="dx-note dx-note-plain">${L(
          'এই পাতার প্রতিটি ডাক্তার প্রোফাইল, ফি, সময় ও অবস্থা ডেটাবেজ থেকে আসে। কোনো রেটিং, রিভিউ বা পেমেন্ট নম্বর আমরা বানিয়ে দেখাই না।',
          'Every profile, fee, time and status on this page comes from the database. We never invent ratings, reviews or payment numbers.',
        )}</p>
      </div>
    </section>

    <dialog class="dx-dialog" id="dx-profile" aria-labelledby="dx-profile-title"><div class="dx-dialog-inner" id="dx-profile-body"></div></dialog>
    <dialog class="dx-dialog" id="dx-booking" aria-labelledby="dx-booking-title"><div class="dx-dialog-inner" id="dx-booking-body"></div></dialog>
    <dialog class="dx-dialog" id="dx-appt" aria-labelledby="dx-appt-title"><div class="dx-dialog-inner" id="dx-appt-body"></div></dialog>
    <dialog class="dx-dialog dx-dialog-sm" id="dx-pay" aria-labelledby="dx-pay-title"><div class="dx-dialog-inner" id="dx-pay-body"></div></dialog>
  </div>`;
}

function doctorCard(doctor) {
  const name = pickText(doctor, 'name') || L('নাম পাওয়া যায়নি', 'Name unavailable');
  const specialty = pickText(doctor, 'specialty');
  const qualifications = pickText(doctor, 'qualifications');
  const status = onlineInfo(doctor);
  const fee = feeCents(doctor);
  const experience = experienceOf(doctor);
  const rating = ratingOf(doctor);
  const methods = methodsOf(doctor);
  const bookable = doctor.demo !== true && methods.length > 0;
  const notBookableLabel = doctor.demo
    ? L('ডেমো — বুকিং নেই', 'Demo — no booking')
    : L('পরামর্শের ধরন নেই', 'Method not published');
  const verifiedBadge = isVerified(doctor)
    ? `<span class="dx-badge">${ICON_CHECK}${L('যাচাইকৃত', 'Verified')}</span>`
    : '';
  const demoBadge = doctor.demo ? `<span class="dx-badge dx-badge-neutral">${L('ডেমো', 'Demo')}</span>` : '';
  const feeHtml = fee === null
    ? `<span class="dx-fee-note">${L('ফি জানানো হয়নি', 'Fee not published')}</span>`
    : `<span class="dx-fee">${esc(money(fee, doctor.currency || 'BDT'))}</span><span class="dx-fee-note">${L('কনসালটেশন ফি', 'Consultation fee')}</span>`;
  const bookAttrs = bookable ? '' : 'disabled';
  return `<article class="dx-doctor" data-doctor="${esc(doctor.id)}">
    ${photoHtml(doctor, name)}
    <div class="dx-main">
      <div class="dx-name-row">
        <h3>${esc(name)}</h3>
        ${verifiedBadge}${demoBadge}
      </div>
      ${specialty ? `<p class="dx-doctor-specialty">${esc(specialty)}</p>` : ''}
      ${qualifications ? `<p class="dx-doctor-qual">${esc(qualifications)}</p>` : ''}
      <div class="dx-facts">
        <span class="dx-status ${status.cls}"><i class="dx-dot"></i>${esc(status.label)}</span>
        ${experience !== null ? `<span>${num(experience)} ${L('বছরের অভিজ্ঞতা', 'years experience')}</span>` : ''}
        ${rating !== null ? `<span>${L('রেটিং', 'Rating')}: ${num(rating)}</span>` : ''}
      </div>
    </div>
    <div class="dx-side">
      ${feeHtml}
      <button class="dx-btn dx-btn-primary dx-btn-sm" data-dx-book="${esc(doctor.id)}" ${bookAttrs}>${bookable ? L('বুক করুন', 'Book') : '—'}</button>
    </div>
    <div class="dx-actions">
      <button class="dx-btn dx-btn-quiet dx-btn-sm" data-dx-profile="${esc(doctor.id)}">${L('প্রোফাইল দেখুন', 'View profile')}</button>
      <button class="dx-btn dx-btn-primary dx-btn-sm" data-dx-book="${esc(doctor.id)}" ${bookAttrs}>${bookable ? L('অ্যাপয়েন্টমেন্ট নিন', 'Book appointment') : notBookableLabel}</button>
    </div>
  </article>`;
}

function filteredDoctors() {
  const needle = state.term.trim().toLowerCase();
  const maxFee = state.maxFee === '' ? null : Number(state.maxFee);
  const minExperience = state.minExperience === '' ? null : Number(state.minExperience);
  const list = doctors.filter((doctor) => {
    const haystack = [
      doctor.nameBn, doctor.nameEn, doctor.specialtyBn, doctor.specialtyEn,
      doctor.subSpecialtyBn, doctor.subSpecialtyEn,
      Array.isArray(doctor.languages) ? doctor.languages.join(' ') : '',
    ].filter(Boolean).join(' ').toLowerCase();
    const methods = methodsOf(doctor);
    const fee = feeCents(doctor);
    const experience = experienceOf(doctor);
    if (needle && !haystack.includes(needle)) return false;
    if (state.specialty && specialtyKey(doctor) !== state.specialty) return false;
    if (state.method && !methods.includes(state.method)) return false;
    if (state.onlineOnly && doctor.onlineStatus !== 'online') return false;
    if (maxFee !== null && (fee === null || fee > maxFee)) return false;
    if (minExperience !== null && (experience === null || experience < minExperience)) return false;
    return true;
  });
  const byFee = (a, b) => {
    const first = feeCents(a);
    const second = feeCents(b);
    if (first === null && second === null) return 0;
    if (first === null) return 1;
    if (second === null) return -1;
    return first - second;
  };
  if (state.sort === 'fee-asc') list.sort(byFee);
  else if (state.sort === 'fee-desc') list.sort((a, b) => byFee(b, a));
  else if (state.sort === 'experience') list.sort((a, b) => (experienceOf(b) || 0) - (experienceOf(a) || 0));
  else if (state.sort === 'rating') list.sort((a, b) => (ratingOf(b) || 0) - (ratingOf(a) || 0));
  return list;
}

function renderStats() {
  const node = document.getElementById('dx-stats');
  if (node) node.innerHTML = statsHtml();
}

function renderQuickChips() {
  const node = document.getElementById('dx-quick');
  if (node) node.innerHTML = quickChipsHtml();
}

function renderSpecialties() {
  const node = document.getElementById('dx-specialties');
  if (!node) return;
  const groups = specialtyOptions();
  if (!groups.length) {
    node.innerHTML = `<p class="dx-note dx-note-plain">${L('এখনো কোনো বিশেষত্ব তালিকাভুক্ত হয়নি।', 'No specialty is listed yet.')}</p>`;
    return;
  }
  node.innerHTML = groups
    .map(([key, count]) => `<button class="dx-spec" data-dx-action="specialty" data-key="${esc(key)}" aria-pressed="${key === state.specialty}">
      <span class="dx-spec-icon">${ICON_SPECIALTY}</span>
      <span class="dx-spec-name">${esc(specialtyLabel(key))}</span>
      <span class="dx-spec-count">${num(count)} ${L('জন ডাক্তার', 'doctors')}</span>
    </button>`)
    .join('');
}

function renderAvailable() {
  const section = document.getElementById('dx-available-section');
  const node = document.getElementById('dx-available');
  if (!node || !section) return;
  const online = doctors.filter((doctor) => doctor.onlineStatus === 'online');
  section.hidden = online.length === 0;
  node.innerHTML = online.map(doctorCard).join('');
}

function renderDirectory() {
  const target = document.getElementById('dx-results');
  if (!target) return;
  const count = document.getElementById('dx-count');
  if (dataState === 'loading') {
    if (count) count.textContent = L('ডাক্তার তালিকা লোড হচ্ছে…', 'Loading doctors…');
    target.innerHTML = Array.from({ length: 4 }, () => '<div class="dx-skeleton"></div>').join('');
    return;
  }
  if (dataState === 'error') {
    if (count) count.textContent = '';
    target.innerHTML = `<div class="dx-error">
      <h3>${L('ডাক্তার তালিকা আনা যায়নি', 'The doctor list could not be loaded')}</h3>
      <p>${L('নেটওয়ার্ক বা অনুমতির সমস্যা হতে পারে। আবার চেষ্টা করুন।', 'This may be a network or permission problem. Please try again.')}</p>
      <p style="margin-top:12px"><button class="dx-btn dx-btn-primary dx-btn-sm" data-dx-action="retry-doctors">${L('আবার চেষ্টা করুন', 'Try again')}</button></p>
    </div>`;
    return;
  }
  if (!doctors.length) {
    if (count) count.textContent = '';
    target.innerHTML = `<div class="dx-empty">
      <h3>${L('এখন কোনো যাচাইকৃত ডাক্তার প্রকাশ্য নয়', 'No verified doctor is public yet')}</h3>
      <p>${L('তালিকা খালি থাকাই ভালো — আমরা ডেমো বা অনুমোদনহীন প্রোফাইল দেখাই না। যাচাই শেষ হলে ডাক্তার এখানে দেখা যাবেন।', 'An empty list is better than a fake one — no demo or unapproved profile is shown here. Verified doctors appear once approval completes.')}</p>
    </div>`;
    return;
  }
  const list = filteredDoctors();
  if (count) {
    count.textContent = `${num(list.length)} ${L('জন ডাক্তার', 'doctors')}`;
  }
  target.innerHTML = list.length
    ? list.map(doctorCard).join('')
    : `<div class="dx-empty">
        <h3>${L('এই ফিল্টারে কোনো ডাক্তার মেলেনি', 'No doctor matches these filters')}</h3>
        <p>${L('অন্য শব্দ লিখুন বা ফিল্টার মুছে দেখুন।', 'Try another keyword or clear the filters.')}</p>
        <p style="margin-top:12px"><button class="dx-btn dx-btn-quiet dx-btn-sm" data-dx-action="reset">${L('ফিল্টার মুছুন', 'Reset filters')}</button></p>
      </div>`;
}

function renderTabs() {
  const node = document.getElementById('dx-tabs');
  if (!node) return;
  node.innerHTML = TABS
    .map((tab) => `<button class="dx-chip" role="tab" data-dx-tab="${tab.key}" aria-selected="${state.tab === tab.key}" aria-pressed="${state.tab === tab.key}">${bn() ? tab.bn : tab.en}</button>`)
    .join('');
}

function dayLabelFor(value) {
  const parts = formatSlot(value);
  const date = value?.toDate ? value.toDate() : value ? new Date(value) : null;
  if (!date || Number.isNaN(date.getTime())) return L('তারিখ জানানো হয়নি', 'Date unavailable');
  const today = new Date();
  const tomorrow = new Date(today.getTime() + 24 * 60 * 60 * 1000);
  if (date.toDateString() === today.toDateString()) return `${L('আজ', 'Today')} · ${parts.date}`;
  if (date.toDateString() === tomorrow.toDateString()) return `${L('আগামীকাল', 'Tomorrow')} · ${parts.date}`;
  return parts.date;
}

function appointmentCard(item) {
  const doctor = doctorById(item.doctorId);
  const name = doctor ? pickText(doctor, 'name') : (item.doctorName || L('ডাক্তারের প্রোফাইল পাওয়া যায়নি', 'Doctor profile unavailable'));
  const parts = formatSlot(item.scheduledAt);
  const time = [parts.date, parts.time].filter(Boolean).join(' · ') || L('সময় নির্ধারিত হয়নি', 'Time not set');
  const cancellable = CANCELLABLE.includes(item.status);
  const canPay = item.status === 'PAYMENT_PENDING';
  const confirmed = item.status === 'TIME_CONFIRMED';
  const meetingUrl = safeUrl(item.meetingUrl);
  const joinHtml = confirmed && meetingUrl
    ? `<a class="dx-btn dx-btn-primary dx-btn-sm" href="${esc(meetingUrl)}" target="_blank" rel="noopener">${L('কনসালটেশনে যোগ দিন', 'Join consultation')}</a>`
    : `<button class="dx-btn dx-btn-outline dx-btn-sm" disabled aria-disabled="true">${L('কনসালটেশনে যোগ দিন', 'Join consultation')}</button>
       <p class="dx-hint">${confirmed
        ? L('ডাক্তার এখনো মিটিং লিংক দেননি — লিংক প্রকাশ হলে এখানে দেখা যাবে।', 'The doctor has not published a meeting link yet; it appears here once shared.')
        : L('সময় নিশ্চিত (TIME_CONFIRMED) হলে এবং মিটিং লিংক থাকলে এই বোতাম চালু হবে।', 'This button enables once the time is confirmed and a meeting link exists.')}</p>`;
  return `<article class="dx-appt" data-appointment="${esc(item.id)}">
    ${doctor ? photoHtml(doctor, name) : `<div class="dx-photo" aria-hidden="true"><span>${esc(String(name).trim().charAt(0) || '—')}</span></div>`}
    <div>
      <div class="dx-appt-head">
        <div>
          <h3 class="dx-appt-name">${esc(name)}</h3>
          <p class="dx-appt-time">${esc(time)}</p>
        </div>
        <span class="dx-badge ${confirmed ? 'dx-badge-ok' : (cancellable ? '' : 'dx-badge-neutral')}">${esc(statusLabel(item.status))}</span>
      </div>
      <dl class="dx-appt-meta">
        <div><dt>${L('বুকিং আইডি', 'Booking ID')}</dt><dd>${esc(item.id)}</dd></div>
        <div><dt>${L('পেমেন্ট', 'Payment')}</dt><dd>${esc(paymentLabel(item.paymentStatus))}</dd></div>
        <div><dt>${L('ধরন', 'Method')}</dt><dd>${esc(item.consultationMethod ? methodLabel(item.consultationMethod) : '—')}</dd></div>
        <div><dt>${L('ফি', 'Fee')}</dt><dd>${typeof item.feeCents === 'number' ? esc(money(item.feeCents, item.currency || 'BDT')) : '—'}</dd></div>
      </dl>
    </div>
    <div class="dx-appt-actions">
      <button class="dx-btn dx-btn-quiet dx-btn-sm" data-dx-action="appt-view" data-id="${esc(item.id)}">${L('বিস্তারিত', 'View details')}</button>
      ${canPay ? `<button class="dx-btn dx-btn-primary dx-btn-sm" data-dx-action="appt-pay" data-id="${esc(item.id)}">${L('পেমেন্ট রেফারেন্স দিন', 'Submit payment reference')}</button>` : ''}
      ${cancellable ? (cancelPending === item.id
        ? `<button class="dx-btn dx-btn-outline dx-btn-sm" data-dx-action="appt-cancel-confirm" data-id="${esc(item.id)}">${L('নিশ্চিত বাতিল করুন', 'Confirm cancel')}</button>`
        : `<button class="dx-btn dx-btn-outline dx-btn-sm" data-dx-action="appt-cancel" data-id="${esc(item.id)}">${L('অনুরোধ বাতিল', 'Cancel request')}</button>`) : ''}
      <button class="dx-btn dx-btn-outline dx-btn-sm" data-dx-action="appt-rx" data-id="${esc(item.id)}">${L('প্রেসক্রিপশন', 'View prescription')}</button>
      ${joinHtml}
    </div>
  </article>`;
}

function renderAppointments() {
  const target = document.getElementById('dx-appt-list');
  if (!target) return;
  renderTabs();
  if (!authState.user) {
    apptState = 'signed-out';
    target.innerHTML = `<div class="dx-empty" style="text-align:left">
      <h3>${L('নিজের অ্যাপয়েন্টমেন্ট দেখতে লগইন করুন', 'Sign in to see your own appointments')}</h3>
      <p style="margin-bottom:12px">${L('অ্যাপয়েন্টমেন্ট আপনার নিজের অ্যাকাউন্টে সংরক্ষিত হয়, তাই লগইন দরকার। একই অ্যাকাউন্ট মোবাইল অ্যাপেও কাজ করবে।', 'Appointments are stored against your own account, so a sign-in is required. The same account works in the mobile app.')}</p>
      <p class="dx-note ${authState.ready ? 'dx-note-info' : 'dx-note-warn'}">${authState.ready
        ? L('Firebase Authentication প্রস্তুত।', 'Firebase Authentication is ready.')
        : L('Firebase Authentication এই মুহূর্তে সংযোগযোগ্য নয়, তাই লগইন করা যাচ্ছে না।', 'Firebase Authentication is unreachable right now, so sign-in cannot complete.')}</p>
      ${authFormHtml()}
    </div>`;
    bindAuthForm(() => { subscribeAppointments(); renderAppointments(); });
    return;
  }
  if (apptState === 'loading') {
    target.innerHTML = `<div class="dx-grid">${Array.from({ length: 2 }, () => '<div class="dx-skeleton" style="min-height:88px"></div>').join('')}</div>`;
    return;
  }
  if (apptState === 'error') {
    target.innerHTML = `<div class="dx-error">
      <h3>${L('আপনার অ্যাপয়েন্টমেন্ট আনা যায়নি', 'Your appointments could not be loaded')}</h3>
      <p>${L('এটি নেটওয়ার্ক বা অনুমতির সমস্যা হতে পারে। পাতা রিফ্রেশ করে আবার চেষ্টা করুন।', 'This may be a network or permission problem. Refresh the page to try again.')}</p>
    </div>`;
    return;
  }
  const tab = TABS.find((entry) => entry.key === state.tab) || TABS[0];
  const list = tab.statuses ? appointments.filter((item) => tab.statuses.includes(item.status)) : appointments;
  if (!appointments.length) {
    target.innerHTML = `<div class="dx-empty">
      <h3>${L('এখনো কোনো অ্যাপয়েন্টমেন্ট নেই', 'No appointment yet')}</h3>
      <p>${L('ডাক্তার বেছে নিয়ে সময়ের অনুরোধ পাঠালে সেটি এখানে দেখা যাবে। কোনো নকল রেকর্ড আমরা দেখাই না।', 'Once you pick a doctor and send a request it appears here. No record is ever faked.')}</p>
      <p style="margin-top:12px"><button class="dx-btn dx-btn-quiet dx-btn-sm" data-dx-action="find">${L('ডাক্তার খুঁজুন', 'Find a doctor')}</button></p>
    </div>`;
    return;
  }
  if (!list.length) {
    target.innerHTML = `<div class="dx-empty">
      <h3>${L('এই অবস্থায় কোনো অনুরোধ নেই', 'Nothing in this status')}</h3>
      <p>${L('অন্য ট্যাব দেখুন বা “সব” বেছে নিন।', 'Check another tab or choose “All”.')}</p>
    </div>`;
    return;
  }
  const groups = [];
  const index = new Map();
  list.forEach((item) => {
    const label = dayLabelFor(item.scheduledAt);
    if (!index.has(label)) {
      index.set(label, { label, items: [] });
      groups.push(index.get(label));
    }
    index.get(label).items.push(item);
  });
  target.innerHTML = groups
    .map((group) => `<div class="dx-appt-group">
      <p class="dx-appt-day">${esc(group.label)}</p>
      ${group.items.map(appointmentCard).join('')}
    </div>`)
    .join('');
}

function syncControls() {
  const term = document.getElementById('dx-q');
  if (term && term.value !== state.term) term.value = state.term;
  const specialty = document.getElementById('dx-specialty');
  if (specialty) specialty.value = state.specialty;
  const method = document.getElementById('dx-method');
  if (method) method.value = state.method;
  const fee = document.getElementById('dx-fee');
  if (fee) fee.value = state.maxFee;
  const exp = document.getElementById('dx-exp');
  if (exp) exp.value = state.minExperience;
  const sort = document.getElementById('dx-sort');
  if (sort) sort.value = state.sort;
  const online = document.getElementById('dx-online');
  if (online) online.checked = state.onlineOnly;
}

function renderFilterOptions() {
  const specialty = document.getElementById('dx-specialty');
  if (specialty) {
    specialty.innerHTML = `<option value="">${L('সব বিশেষত্ব', 'All specialties')}</option>`
      + specialtyOptions()
        .map(([key, count]) => `<option value="${esc(key)}">${esc(specialtyLabel(key))} (${num(count)})</option>`)
        .join('');
  }
  const fee = document.getElementById('dx-fee');
  if (fee) {
    fee.innerHTML = `<option value="">${L('যেকোনো ফি', 'Any fee')}</option>`
      + feeOptions()
        .map((value) => `<option value="${value}">${esc(L(`${money(value)} পর্যন্ত`, `Up to ${money(value)}`))}</option>`)
        .join('');
  }
  syncControls();
}

function renderAll() {
  renderStats();
  renderQuickChips();
  renderSpecialties();
  renderAvailable();
  renderFilterOptions();
  renderDirectory();
  renderAppointments();
  syncControls();
}

function renderShell() {
  mount(shellHtml());
  renderAll();
}

/* ----------------------------------------------------------- dialogs */
const isDialogOpen = (dialog) => !!dialog && (dialog.open === true || dialog.hasAttribute('open'));

function openDialog(dialog) {
  if (!dialog) return;
  if (typeof dialog.showModal === 'function') {
    try {
      if (!isDialogOpen(dialog)) dialog.showModal();
      return;
    } catch {
      // Fall through to the attribute form (older engines / jsdom).
    }
  }
  dialog.setAttribute('open', '');
}

function closeDialog(dialog) {
  if (!dialog) return;
  if (typeof dialog.close === 'function' && dialog.open) {
    try { dialog.close(); return; } catch { /* fall through */ }
  }
  dialog.removeAttribute('open');
}

function closeAllDialogs() {
  ['dx-profile', 'dx-booking', 'dx-appt', 'dx-pay'].forEach((id) => closeDialog(document.getElementById(id)));
}

/* ----------------------------------------------------------- profile */
function openTimesLine() {
  if (profileSlots === null) return L('ফাঁকা সময় দেখা হচ্ছে…', 'Checking open times…');
  if (profileSlots === 'error') return L('ফাঁকা সময় আনা যায়নি', 'Open times could not be loaded');
  if (!profileSlots.length) return L('এখন কোনো ফাঁকা সময় ঘোষণা করা হয়নি', 'No open time published yet');
  const today = new Date().toDateString();
  const todayCount = profileSlots.filter((slot) => {
    const date = slot.startAt?.toDate ? slot.startAt.toDate() : new Date(slot.startAt);
    return !Number.isNaN(date.getTime()) && date.toDateString() === today;
  }).length;
  if (todayCount) {
    return `${L('আজই সময় আছে', 'Available today')} · ${num(todayCount)} ${L('টি সময়', 'times')}`;
  }
  return `${num(profileSlots.length)} ${L('টি খোলা সময় প্রকাশিত', 'open times published')}`;
}

function renderProfile() {
  const body = document.getElementById('dx-profile-body');
  const doctor = doctorById(activeProfileId);
  if (!body || !doctor) return;
  const name = pickText(doctor, 'name') || L('নাম পাওয়া যায়নি', 'Name unavailable');
  const specialty = pickText(doctor, 'specialty');
  const subSpecialty = pickText(doctor, 'subSpecialty');
  const bio = pickText(doctor, 'bio');
  const qualifications = pickText(doctor, 'qualifications');
  const hospital = pickText(doctor, 'hospital');
  const languages = Array.isArray(doctor.languages) ? doctor.languages.filter(Boolean) : [];
  const methods = methodsOf(doctor);
  const status = onlineInfo(doctor);
  const fee = feeCents(doctor);
  const experience = experienceOf(doctor);
  const duration = typeof doctor.consultationDurationMinutes === 'number' && doctor.consultationDurationMinutes > 0
    ? doctor.consultationDurationMinutes
    : null;
  const rating = ratingOf(doctor);
  const reviews = Array.isArray(doctor.reviews)
    ? doctor.reviews.filter((review) => review && (review.text || review.comment))
    : [];
  const credentials = [];
  if (isVerified(doctor)) credentials.push(`<span class="dx-badge">${ICON_CHECK}${L('যাচাইকৃত', 'Verified')}</span>`);
  if (doctor.verifiedBy) credentials.push(`<span class="dx-badge">${L('অ্যাডমিন অনুমোদিত', 'Admin approved')}</span>`);
  if (doctor.demo) credentials.push(`<span class="dx-badge dx-badge-neutral">${L('ডেমো প্রোফাইল', 'Demo profile')}</span>`);

  const sections = [];
  if (bio) sections.push(`<div class="dx-block"><h3>${L('ডাক্তার সম্পর্কে', 'About doctor')}</h3><p>${esc(bio)}</p></div>`);
  if (qualifications) sections.push(`<div class="dx-block"><h3>${L('শিক্ষা ও যোগ্যতা', 'Qualifications')}</h3><p>${esc(qualifications)}</p></div>`);
  if (experience !== null || hospital) {
    sections.push(`<div class="dx-block"><h3>${L('অভিজ্ঞতা', 'Experience')}</h3>
      ${experience !== null ? `<div class="dx-kv"><span>${L('অভিজ্ঞতা', 'Experience')}</span><span>${num(experience)} ${L('বছর', 'years')}</span></div>` : ''}
      ${hospital ? `<div class="dx-kv"><span>${L('হাসপাতাল', 'Hospital')}</span><span>${esc(hospital)}</span></div>` : ''}
    </div>`);
  }
  if (specialty || subSpecialty) {
    sections.push(`<div class="dx-block"><h3>${L('বিশেষত্ব', 'Specialization')}</h3>
      ${specialty ? `<div class="dx-kv"><span>${L('বিশেষত্ব', 'Specialty')}</span><span>${esc(specialty)}</span></div>` : ''}
      ${subSpecialty ? `<div class="dx-kv"><span>${L('উপ-বিশেষত্ব', 'Sub-specialty')}</span><span>${esc(subSpecialty)}</span></div>` : ''}
    </div>`);
  }
  if (languages.length) {
    sections.push(`<div class="dx-block"><h3>${L('ভাষা', 'Languages')}</h3>
      <div class="dx-langs">${languages.map((item) => `<span class="dx-badge dx-badge-neutral">${esc(item)}</span>`).join('')}</div>
    </div>`);
  }
  sections.push(`<div class="dx-block"><h3>${L('পরামর্শের তথ্য', 'Consultation details')}</h3>
    <div class="dx-kv"><span>${L('ফি', 'Fee')}</span><span>${fee === null ? L('জানানো হয়নি', 'Not published') : esc(money(fee, doctor.currency || 'BDT'))}</span></div>
    ${duration !== null ? `<div class="dx-kv"><span>${L('সময়কাল', 'Duration')}</span><span>${num(duration)} ${L('মিনিট', 'minutes')}</span></div>` : ''}
    <div class="dx-kv"><span>${L('ধরন', 'Method')}</span><span>${methods.length ? methods.map((item) => esc(methodLabel(item))).join(' · ') : L('জানানো হয়নি', 'Not published')}</span></div>
    <div class="dx-kv"><span>${L('খোলা সময়', 'Open times')}</span><span>${esc(openTimesLine())}</span></div>
  </div>`);
  if (reviews.length) {
    sections.push(`<div class="dx-block"><h3>${L('রোগীর মতামত', 'Patient reviews')}</h3>
      ${reviews.map((review) => `<div class="dx-kv"><span>${esc(review.authorName || L('রোগী', 'Patient'))}</span><span>${esc(review.text || review.comment)}</span></div>`).join('')}
    </div>`);
  } else {
    sections.push(`<div class="dx-block"><h3>${L('রোগীর মতামত', 'Patient reviews')}</h3>
      <p class="dx-hint">${L('এখনো কোনো যাচাইকৃত রিভিউ নেই। আমরা রেটিং বা রিভিউ বানিয়ে দেখাই না।', 'No verified review yet. We never invent ratings or reviews.')}</p>
    </div>`);
  }

  body.innerHTML = `
    <div class="dx-dialog-body" style="padding:0">
      <div class="dx-profile-hero">
        ${photoHtml(doctor, name)}
        <div>
          <h2 id="dx-profile-title">${esc(name)}</h2>
          <p class="dx-profile-line">${[specialty, experience !== null ? `${num(experience)} ${L('বছরের অভিজ্ঞতা', 'years experience')}` : ''].filter(Boolean).map(esc).join(' · ') || L('বিস্তারিত দেওয়া হয়নি', 'Details not published')}</p>
          <span class="dx-status ${status.cls}"><i class="dx-dot"></i>${esc(status.label)}</span>
          ${credentials.length ? `<div class="dx-profile-badges">${credentials.join('')}</div>` : ''}
        </div>
        <button class="dx-close dx-profile-close" data-dx-close="dx-profile" aria-label="${esc(L('বন্ধ করুন', 'Close'))}">✕</button>
      </div>
      <div class="dx-profile-body">
        <div class="dx-fee-row">
          ${fee === null ? `<span class="dx-fee-note">${L('ফি প্রকাশ করা হয়নি', 'Fee not published')}</span>` : `<span class="dx-fee">${esc(money(fee, doctor.currency || 'BDT'))}</span><small>${L('কনসালটেশন ফি', 'Consultation fee')}</small>`}
          ${methods.length ? `<span class="dx-badge">${esc(methods.map((item) => methodLabel(item)).join(' · '))}</span>` : ''}
        </div>
        ${sections.join('')}
        ${rating !== null ? `<p class="dx-hint">${L('রেটিং', 'Rating')}: ${num(rating)}</p>` : ''}
      </div>
    </div>
    <div class="dx-dialog-actions">
      <button class="dx-btn dx-btn-primary" data-dx-book="${esc(doctor.id)}" ${doctor.demo || !methods.length ? 'disabled' : ''}>${L('অ্যাপয়েন্টমেন্ট নিন', 'Book appointment')}</button>
      <button class="dx-btn dx-btn-outline" data-dx-close="dx-profile">${L('বন্ধ করুন', 'Close')}</button>
    </div>`;
}

async function openProfile(doctorId) {
  const doctor = doctorById(doctorId);
  if (!doctor) return;
  activeProfileId = doctor.id;
  profileSlots = null;
  openDialog(document.getElementById('dx-profile'));
  renderProfile();
  try {
    profileSlots = await fetchOpenSlots(doctor.id);
  } catch {
    profileSlots = 'error';
  }
  if (activeProfileId === doctor.id && isDialogOpen(document.getElementById('dx-profile'))) renderProfile();
}

/* ------------------------------------------------------------ booking */
function blankWizard() {
  return {
    doctor: null, step: 1, day: '', slotId: '', patientName: '', patientContact: '',
    note: '', method: '', slots: [], slotsLoading: true, slotsError: '', error: '',
    submitting: false, bookingId: '', payMessage: '', payOk: false,
  };
}

function groupSlotsByDay() {
  const groups = [];
  const index = new Map();
  (wizard?.slots || []).forEach((slot) => {
    const parts = formatSlot(slot.startAt);
    const key = parts.date || 'unknown';
    if (!index.has(key)) {
      index.set(key, { key, label: parts.date, times: [] });
      groups.push(index.get(key));
    }
    index.get(key).times.push({ slot, time: parts.time });
  });
  return groups;
}

function progressHtml() {
  const steps = [
    L('তারিখ ও সময়', 'Date & time'),
    L('আপনার তথ্য', 'Your details'),
    L('নিশ্চিত করুন', 'Confirm'),
  ];
  return `<div class="dx-progress">${steps.map((label, index) => {
    const number = index + 1;
    const cls = wizard.bookingId ? 'is-done' : (wizard.step === number ? 'is-active' : (wizard.step > number ? 'is-done' : ''));
    return `<div class="dx-progress-step ${cls}"><i>${num(number)}</i><span>${esc(label)}</span></div>`;
  }).join('')}</div>`;
}

function summaryCardHtml(doctor, feeLabel) {
  const name = pickText(doctor, 'name');
  return `<div class="dx-summary-card">
    ${photoHtml(doctor, name)}
    <div>
      <p class="dx-summary-name">${esc(name)}</p>
      <p class="dx-summary-sub">${esc(pickText(doctor, 'specialty') || L('বিশেষত্ব জানানো হয়নি', 'Specialty not published'))}</p>
    </div>
    <div class="dx-summary-fee">${feeLabel}</div>
  </div>`;
}

function stepOneHtml(doctor) {
  const feeLabel = feeCents(doctor) === null ? esc(L('ফি নেই', 'No fee')) : esc(money(feeCents(doctor), doctor.currency || 'BDT'));
  const head = summaryCardHtml(doctor, feeLabel);
  if (wizard.slotsLoading) {
    return `${head}<div class="dx-grid">${Array.from({ length: 3 }, () => '<div class="dx-skeleton" style="min-height:64px"></div>').join('')}</div>`;
  }
  if (wizard.slotsError) {
    return `${head}<div class="dx-error">
      <h3>${L('ফাঁকা সময় আনা যায়নি', 'Open times could not be loaded')}</h3>
      <p>${L('নেটওয়ার্ক বা অনুমতির সমস্যা হতে পারে। আবার চেষ্টা করুন।', 'This may be a network or permission problem.')}</p>
      <p style="margin-top:12px"><button class="dx-btn dx-btn-primary dx-btn-sm" data-dx-action="reload-slots">${L('আবার চেষ্টা করুন', 'Try again')}</button></p>
    </div>`;
  }
  const groups = groupSlotsByDay();
  if (!groups.length) {
    return `${head}<div class="dx-empty">
      <h3>${L('এই ডাক্তার এখনো কোনো সময় প্রকাশ করেননি', 'This doctor has not published a time yet')}</h3>
      <p>${L('ডাক্তার সময় যোগ করলে এখানে দেখা যাবে। এখন বুকিং করা সম্ভব নয়।', 'Times appear here once the doctor publishes availability, so booking is not possible yet.')}</p>
    </div>`;
  }
  const active = groups.find((group) => group.key === wizard.day) || groups[0];
  const dayChips = groups.map((group) => `<button class="dx-day" data-dx-day="${esc(group.key)}" aria-pressed="${group.key === active.key}">
      ${esc(group.label)}<small>${num(group.times.length)} ${L('টি সময়', 'times')}</small>
    </button>`).join('');
  const timeChips = active.times.map((entry) => `<button class="dx-time" data-dx-slot="${esc(entry.slot.id)}" aria-pressed="${entry.slot.id === wizard.slotId}">${esc(entry.time)}</button>`).join('');
  return `${head}
    <p class="dx-step-title">${L('তারিখ বেছে নিন', 'Select date')}</p>
    <div class="dx-days">${dayChips}</div>
    <p class="dx-note dx-note-info">${L('বুকিং শুধু বেছে নেওয়া দিনের জন্য প্রযোজ্য।', 'The booking is only valid for the selected day.')}</p>
    <p class="dx-step-title">${L('সময় বেছে নিন', 'Select time slot')}</p>
    <div class="dx-times">${timeChips}</div>
    <p class="dx-note dx-note-warn">${L('অ্যাপয়েন্টমেন্ট শুধু বেছে নেওয়া দিন ও সময়ের জন্য বৈধ।', 'The appointment is valid only for the selected day and time.')}</p>`;
}

function stepTwoHtml(doctor) {
  const feeLabel = feeCents(doctor) === null ? '' : esc(money(feeCents(doctor), doctor.currency || 'BDT'));
  const methods = methodsOf(doctor);
  return `${summaryCardHtml(doctor, feeLabel)}
    <div class="dx-field">
      <label for="dx-patient-name">${L('রোগীর নাম', 'Patient name')}</label>
      <input id="dx-patient-name" maxlength="120" value="${esc(wizard.patientName || authState.user?.displayName || '')}" autocomplete="name">
    </div>
    <div class="dx-field">
      <label for="dx-patient-contact">${L('মোবাইল / যোগাযোগ', 'Phone or contact')}</label>
      <input id="dx-patient-contact" inputmode="tel" maxlength="160" value="${esc(wizard.patientContact)}" placeholder="${esc(L('যেমন ০১৭XXXXXXXX', 'e.g. 017XXXXXXXX'))}">
    </div>
    ${methods.length > 1 ? `<div class="dx-field">
      <label for="dx-method-select">${L('পরামর্শের ধরন', 'Consultation method')}</label>
      <select id="dx-method-select">${methods.map((item) => `<option value="${item}" ${item === wizard.method ? 'selected' : ''}>${esc(methodLabel(item))}</option>`).join('')}</select>
    </div>` : ''}
    <div class="dx-field">
      <label for="dx-patient-note">${L('সংক্ষিপ্ত সমস্যা (ঐচ্ছিক)', 'Short reason (optional)')}</label>
      <textarea id="dx-patient-note" maxlength="1000" rows="3">${esc(wizard.note)}</textarea>
      <p class="dx-hint">${L('গোপনীয়তা: নোটটি শুধু আপনি, সংশ্লিষ্ট ডাক্তার ও অনুমোদিত অ্যাডমিন দেখতে পান।', 'Privacy: the note is visible only to you, the assigned doctor and authorised admins.')}</p>
    </div>
    <p class="dx-message ${wizard.error ? 'is-error' : ''}" role="status">${esc(wizard.error)}</p>`;
}

function stepThreeHtml(doctor) {
  const slot = (wizard.slots || []).find((item) => item.id === wizard.slotId);
  const parts = slot ? formatSlot(slot.startAt) : { date: '', time: '' };
  const duration = typeof doctor.consultationDurationMinutes === 'number' && doctor.consultationDurationMinutes > 0
    ? doctor.consultationDurationMinutes : null;
  const feeLabel = feeCents(doctor) === null ? esc(L('ফি প্রকাশ করা হয়নি', 'Fee not published')) : esc(money(feeCents(doctor), doctor.currency || 'BDT'));
  return `${summaryCardHtml(doctor, feeLabel)}
    <div class="dx-block">
      <h3>${L('নির্বাচিত সময়', 'Selected time')}</h3>
      <div class="dx-kv"><span>${L('তারিখ', 'Date')}</span><span>${esc(parts.date || L('নির্বাচিত হয়নি', 'Not selected'))}</span></div>
      <div class="dx-kv"><span>${L('সময়', 'Time')}</span><span>${esc(parts.time || L('নির্বাচিত হয়নি', 'Not selected'))}</span></div>
      ${duration !== null ? `<div class="dx-kv"><span>${L('সময়কাল', 'Duration')}</span><span>${num(duration)} ${L('মিনিট', 'minutes')}</span></div>` : ''}
      <div class="dx-kv"><span>${L('ধরন', 'Method')}</span><span>${esc(wizard.method ? methodLabel(wizard.method) : L('জানানো হয়নি', 'Not selected'))}</span></div>
    </div>
    <div class="dx-block">
      <h3>${L('রোগীর তথ্য', 'Patient details')}</h3>
      <div class="dx-kv"><span>${L('নাম', 'Name')}</span><span>${esc(wizard.patientName)}</span></div>
      <div class="dx-kv"><span>${L('যোগাযোগ', 'Contact')}</span><span>${esc(wizard.patientContact)}</span></div>
      ${wizard.note ? `<div class="dx-kv"><span>${L('নোট', 'Note')}</span><span>${esc(wizard.note)}</span></div>` : ''}
    </div>
    <p class="dx-note dx-note-warn">${L(
      'এখন কোনো পেমেন্ট পদ্ধতি চালু নেই। জমা দিলে কোনো টাকা কাটা হবে না — অনুরোধটি “পেমেন্ট অপেক্ষমাণ” থাকবে, পরে রেফারেন্স দিতে পারবেন, এবং অ্যাডমিন যাচাই করে অনুমোদনের পর সময় নিশ্চিত হবে।',
      'No payment method is active yet. Nothing is charged now: the request stays “Payment pending”, you can submit a reference later, and the time is confirmed only after an admin verifies and approves it.',
    )}</p>
    <p class="dx-message ${wizard.error ? 'is-error' : ''}" role="status">${esc(wizard.error)}</p>`;
}

function confirmationHtml(doctor) {
  const slot = (wizard.slots || []).find((item) => item.id === wizard.slotId);
  const parts = slot ? formatSlot(slot.startAt) : { date: '', time: '' };
  const feeLabel = feeCents(doctor) === null ? esc(L('ফি প্রকাশ করা হয়নি', 'Fee not published')) : esc(money(feeCents(doctor), doctor.currency || 'BDT'));
  return `<div class="dx-success">
      <span class="dx-success-mark" aria-hidden="true">✓</span>
      <div>
        <strong>${L('অনুরোধ জমা হয়েছে', 'Request submitted')}</strong>
        <small>${L('অবস্থা', 'Status')}: ${esc(statusLabel('PAYMENT_PENDING'))} · ${parts.date || ''} ${parts.time || ''}</small>
        <span class="dx-booking-id">${L('বুকিং আইডি', 'Booking ID')}: ${esc(wizard.bookingId)}</span>
      </div>
    </div>
    <p class="dx-note dx-note-plain">${L(
      'এই মুহূর্তে কোনো টাকা নেওয়া হয়নি। কোনো পেমেন্ট পদ্ধতি এখনো চালু হয়নি, তাই কোনো নম্বর বা অ্যাকাউন্টে টাকা পাঠাবেন না। পেমেন্ট যাচাই ও অ্যাডমিন অনুমোদনের পরই সময়টি নিশ্চিত হবে।',
      'No money has been taken. No payment method is configured yet, so do not send money to any number or account. The time is confirmed only after the payment is verified and an admin approves the booking.',
    )}</p>
    ${summaryCardHtml(doctor, feeLabel)}
    <div class="dx-block">
      <h3>${L('পেমেন্ট', 'Payment')}</h3>
      <div class="dx-pay-row"><div><strong>bKash</strong><small>${L('পেমেন্ট চালু হয়নি', 'Payment not active')}</small></div><span class="dx-badge dx-badge-neutral">${L('শীঘ্রই', 'Coming soon')}</span></div>
      <div class="dx-pay-row"><div><strong>Nagad</strong><small>${L('পেমেন্ট চালু হয়নি', 'Payment not active')}</small></div><span class="dx-badge dx-badge-neutral">${L('শীঘ্রই', 'Coming soon')}</span></div>
      <p class="dx-note dx-note-warn">${L('পেমেন্টের তথ্য জমা দিন এবং যাচাইয়ের জন্য অপেক্ষা করুন।', 'Submit payment details and wait for verification.')}</p>
      <div class="dx-field">
        <label for="dx-confirm-ref">${L('পেমেন্ট ট্রানজেকশন রেফারেন্স', 'Payment transaction reference')}</label>
        <input id="dx-confirm-ref" maxlength="120" placeholder="${esc(L('যেমন TrxID', 'e.g. TrxID'))}">
      </div>
      <p class="dx-message ${wizard.payMessage ? (wizard.payOk ? 'is-ok' : 'is-error') : ''}" id="dx-confirm-message" role="status">${esc(wizard.payMessage)}</p>
      <button class="dx-btn dx-btn-primary dx-btn-wide" data-dx-action="confirm-pay">${L('রেফারেন্স জমা দিন', 'Submit reference')}</button>
    </div>`;
}

function renderWizard() {
  const body = document.getElementById('dx-booking-body');
  if (!body || !wizard?.doctor) return;
  const doctor = wizard.doctor;
  const head = `<div class="dx-dialog-head">
      <div>
        <h2 id="dx-booking-title">${wizard.bookingId ? L('বুকিং সম্পন্ন', 'Booking submitted') : L('অ্যাপয়েন্টমেন্টের অনুরোধ', 'Booking request')}</h2>
        <p>${esc(pickText(doctor, 'name'))}${pickText(doctor, 'specialty') ? ` · ${esc(pickText(doctor, 'specialty'))}` : ''}</p>
      </div>
      <button class="dx-close" data-dx-close="dx-booking" aria-label="${esc(L('বন্ধ করুন', 'Close'))}">✕</button>
    </div>`;
  if (!authState.user) {
    body.innerHTML = `${head}
      <div class="dx-dialog-body">
        <p class="dx-note ${authState.ready ? 'dx-note-info' : 'dx-note-warn'}">${authState.ready
          ? L('বুকিং আপনার নিজের অ্যাকাউন্টে সংরক্ষিত হয়, তাই লগইন প্রয়োজন। একই অ্যাকাউন্ট মোবাইল অ্যাপেও কাজ করবে।', 'Bookings are stored against your own account, so a sign-in is required. The same account works in the mobile app.')
          : L('Firebase Authentication এই মুহূর্তে সংযোগযোগ্য নয়, তাই লগইন করা যাচ্ছে না।', 'Firebase Authentication is unreachable right now, so sign-in cannot complete.')}</p>
        ${authFormHtml()}
      </div>`;
    bindAuthForm(() => { renderWizard(); void loadWizardSlots(); });
    return;
  }
  if (wizard.bookingId) {
    body.innerHTML = `${head}<div class="dx-dialog-body">${confirmationHtml(doctor)}</div>
      <div class="dx-dialog-actions">
        <button class="dx-btn dx-btn-quiet" data-dx-action="go-appointments">${L('আমার অ্যাপয়েন্টমেন্ট', 'My appointments')}</button>
        <button class="dx-btn dx-btn-outline" data-dx-close="dx-booking">${L('বন্ধ করুন', 'Close')}</button>
      </div>`;
    return;
  }
  const stepHtml = wizard.step === 1 ? stepOneHtml(doctor) : (wizard.step === 2 ? stepTwoHtml(doctor) : stepThreeHtml(doctor));
  const back = wizard.step > 1
    ? `<button class="dx-btn dx-btn-outline" data-dx-action="wizard-back">${L('পেছনে', 'Back')}</button>`
    : `<button class="dx-btn dx-btn-outline" data-dx-close="dx-booking">${L('বাতিল', 'Cancel')}</button>`;
  const next = wizard.step === 3
    ? `<button class="dx-btn dx-btn-primary" data-dx-action="wizard-submit" ${wizard.submitting ? 'disabled' : ''}>${wizard.submitting ? L('জমা হচ্ছে…', 'Submitting…') : L('বুকিং নিশ্চিত করুন', 'Confirm booking')}</button>`
    : `<button class="dx-btn dx-btn-primary" data-dx-action="wizard-next" ${wizard.slotsLoading || wizard.slotsError ? 'disabled' : ''}>${L('এগিয়ে যান', 'Continue')}</button>`;
  body.innerHTML = `${head}${progressHtml()}<div class="dx-dialog-body">${stepHtml}</div>
    <div class="dx-dialog-actions">${back}${next}</div>`;
}

async function loadWizardSlots() {
  if (!wizard?.doctor) return;
  wizard.slotsLoading = true;
  wizard.slotsError = '';
  renderWizard();
  try {
    const slots = await fetchOpenSlots(wizard.doctor.id);
    wizard.slots = Array.isArray(slots) ? slots : [];
  } catch {
    wizard.slots = [];
    wizard.slotsError = 'unavailable';
  }
  wizard.slotsLoading = false;
  const groups = groupSlotsByDay();
  if (groups.length && !groups.some((group) => group.key === wizard.day)) wizard.day = groups[0].key;
  renderWizard();
}

async function openWizard(doctorId) {
  const doctor = doctorById(doctorId);
  if (!doctor) return;
  wizard = blankWizard();
  wizard.doctor = doctor;
  wizard.method = methodsOf(doctor)[0] || 'online';
  openDialog(document.getElementById('dx-booking'));
  renderWizard();
  if (authState.user) await loadWizardSlots();
}

function readStepTwo() {
  const nameNode = document.getElementById('dx-patient-name');
  const contactNode = document.getElementById('dx-patient-contact');
  const noteNode = document.getElementById('dx-patient-note');
  const methodNode = document.getElementById('dx-method-select');
  const name = (nameNode?.value || '').trim();
  const contact = (contactNode?.value || '').trim();
  const digits = contact.replace(/[^\d]/g, '');
  if (!name) {
    wizard.error = L('রোগীর নাম দিন।', 'Enter the patient name.');
    return false;
  }
  if (digits.length < 7 || digits.length > 15) {
    wizard.error = L('সঠিক মোবাইল নম্বর দিন (৭–১৫ সংখ্যা)।', 'Enter a plausible phone number (7–15 digits).');
    return false;
  }
  wizard.patientName = name;
  wizard.patientContact = contact;
  wizard.note = (noteNode?.value || '').trim();
  if (methodNode?.value) wizard.method = methodNode.value;
  wizard.error = '';
  return true;
}

async function submitWizard() {
  if (!wizard?.doctor || wizard.submitting) return;
  if (!wizard.patientName) {
    wizard.step = 2;
    wizard.error = L('রোগীর তথ্য দিন।', 'Enter the patient details.');
    renderWizard();
    return;
  }
  const slot = wizard.slots.find((item) => item.id === wizard.slotId);
  if (!slot) {
    wizard.step = 1;
    wizard.error = L('সময় বেছে নিন।', 'Choose a time first.');
    renderWizard();
    return;
  }
  wizard.submitting = true;
  wizard.error = '';
  renderWizard();
  try {
    const bookingId = await bookAppointment({
      doctor: wizard.doctor,
      slot,
      user: authState.user,
      patientName: wizard.patientName,
      patientContact: wizard.patientContact,
      method: wizard.method,
      note: wizard.note,
    });
    wizard.bookingId = bookingId;
    wizard.slots = wizard.slots.filter((item) => item.id !== slot.id);
  } catch (error) {
    wizard.error = reasonText(errorReason(error));
  } finally {
    wizard.submitting = false;
  }
  renderWizard();
}

/* -------------------------------------------------- payment reference */
async function submitReference(appointment, reference, messageNode, button) {
  const value = (reference || '').trim();
  if (!value) {
    if (messageNode) { messageNode.className = 'dx-message is-error'; messageNode.textContent = reasonText('reference-required'); }
    return false;
  }
  if (button) button.disabled = true;
  if (messageNode) { messageNode.className = 'dx-message'; messageNode.textContent = L('জমা দেওয়া হচ্ছে…', 'Submitting…'); }
  try {
    await submitPaymentReference(appointment, value);
    if (messageNode) {
      messageNode.className = 'dx-message is-ok';
      messageNode.textContent = L('রেফারেন্স জমা হয়েছে। অ্যাডমিন যাচাই করে অনুমোদন দেবেন।', 'Reference submitted. An admin will verify it and approve the booking.');
    }
    return true;
  } catch (error) {
    if (messageNode) { messageNode.className = 'dx-message is-error'; messageNode.textContent = reasonText(errorReason(error)); }
    if (button) button.disabled = false;
    return false;
  }
}

function openPayDialog(appointment) {
  const body = document.getElementById('dx-pay-body');
  if (!body || !appointment) return;
  payTarget = appointment;
  const doctor = doctorById(appointment.doctorId);
  const name = doctor ? pickText(doctor, 'name') : (appointment.doctorName || L('ডাক্তার', 'Doctor'));
  body.innerHTML = `<div class="dx-dialog-head">
      <div>
        <h2 id="dx-pay-title">${L('পেমেন্ট রেফারেন্স দিন', 'Submit payment reference')}</h2>
        <p>${esc(name)}</p>
      </div>
      <button class="dx-close" data-dx-close="dx-pay" aria-label="${esc(L('বন্ধ করুন', 'Close'))}">✕</button>
    </div>
    <div class="dx-dialog-body">
      <div class="dx-kv"><span>${L('বুকিং আইডি', 'Booking ID')}</span><span>${esc(appointment.id)}</span></div>
      <div class="dx-kv"><span>${L('ফি', 'Fee')}</span><span>${typeof appointment.feeCents === 'number' ? esc(money(appointment.feeCents, appointment.currency || 'BDT')) : '—'}</span></div>
      <p class="dx-note dx-note-warn">${L('কোনো টাকা স্বয়ংক্রিয়ভাবে কাটা হয় না। রেফারেন্স জমা দেওয়ার পর অ্যাডমিন যাচাই করবেন; কোনো নম্বরে টাকা পাঠানোর নির্দেশ এই সাইট দেয় না।', 'Nothing is charged automatically. An admin verifies the reference; this site never tells you to send money to a number.')}</p>
      <div class="dx-field">
        <label for="dx-pay-ref">${L('ট্রানজেকশন রেফারেন্স', 'Transaction reference')}</label>
        <input id="dx-pay-ref" maxlength="120" placeholder="${esc(L('যেমন TrxID', 'e.g. TrxID'))}">
      </div>
      <p class="dx-message" id="dx-pay-message" role="status"></p>
    </div>
    <div class="dx-dialog-actions">
      <button class="dx-btn dx-btn-primary" data-dx-action="pay-submit">${L('জমা দিন', 'Submit')}</button>
      <button class="dx-btn dx-btn-outline" data-dx-close="dx-pay">${L('বাতিল', 'Cancel')}</button>
    </div>`;
  openDialog(document.getElementById('dx-pay'));
}

function openAppointmentDialog(appointment) {
  const body = document.getElementById('dx-appt-body');
  if (!body || !appointment) return;
  const doctor = doctorById(appointment.doctorId);
  const name = doctor ? pickText(doctor, 'name') : (appointment.doctorName || L('ডাক্তারের প্রোফাইল পাওয়া যায়নি', 'Doctor profile unavailable'));
  const parts = formatSlot(appointment.scheduledAt);
  const rows = [
    [L('বুকিং আইডি', 'Booking ID'), appointment.id],
    [L('ডাক্তার', 'Doctor'), name],
    [L('নির্বাচিত সময়', 'Requested time'), [parts.date, parts.time].filter(Boolean).join(' · ') || L('নির্ধারিত হয়নি', 'Not set')],
    [L('অ্যাপয়েন্টমেন্টের অবস্থা', 'Appointment status'), statusLabel(appointment.status)],
    [L('পেমেন্টের অবস্থা', 'Payment status'), paymentLabel(appointment.paymentStatus)],
    [L('পেমেন্ট রেফারেন্স', 'Payment reference'), appointment.paymentReference || L('দেওয়া হয়নি', 'Not submitted')],
    [L('ধরন', 'Method'), appointment.consultationMethod ? methodLabel(appointment.consultationMethod) : '—'],
    [L('ফি', 'Fee'), typeof appointment.feeCents === 'number' ? money(appointment.feeCents, appointment.currency || 'BDT') : '—'],
  ];
  body.innerHTML = `<div class="dx-dialog-head">
      <div><h2 id="dx-appt-title">${L('অ্যাপয়েন্টমেন্টের বিস্তারিত', 'Appointment details')}</h2><p>${esc(name)}</p></div>
      <button class="dx-close" data-dx-close="dx-appt" aria-label="${esc(L('বন্ধ করুন', 'Close'))}">✕</button>
    </div>
    <div class="dx-dialog-body">
      ${rows.map(([label, value]) => `<div class="dx-kv"><span>${esc(label)}</span><span>${esc(value)}</span></div>`).join('')}
      ${appointment.patientNote ? `<div class="dx-block"><h3>${L('আপনার নোট', 'Your note')}</h3><p>${esc(appointment.patientNote)}</p></div>` : ''}
      ${appointment.doctorNote ? `<div class="dx-block"><h3>${L('ডাক্তারের নোট', 'Doctor note')}</h3><p>${esc(appointment.doctorNote)}</p></div>` : ''}
      ${appointment.rejectionReason ? `<div class="dx-block"><h3>${L('কারণ', 'Reason')}</h3><p>${esc(appointment.rejectionReason)}</p></div>` : ''}
      <p class="dx-note dx-note-plain">${L('সময় নিশ্চিত (TIME_CONFIRMED) হওয়ার আগে এটি নিশ্চিত বুকিং নয়।', 'This is not a confirmed booking until the status is TIME_CONFIRMED.')}</p>
    </div>
    <div class="dx-dialog-actions"><button class="dx-btn dx-btn-outline" data-dx-close="dx-appt">${L('বন্ধ করুন', 'Close')}</button></div>`;
  openDialog(document.getElementById('dx-appt'));
}

function openPrescriptionDialog(appointment) {
  const body = document.getElementById('dx-appt-body');
  if (!body) return;
  const doctor = doctorById(appointment.doctorId);
  const name = doctor ? pickText(doctor, 'name') : (appointment.doctorName || L('ডাক্তার', 'Doctor'));
  body.innerHTML = `<div class="dx-dialog-head">
      <div><h2 id="dx-appt-title">${L('প্রেসক্রিপশন', 'Prescription')}</h2><p>${esc(name)} · ${esc(appointment.id)}</p></div>
      <button class="dx-close" data-dx-close="dx-appt" aria-label="${esc(L('বন্ধ করুন', 'Close'))}">✕</button>
    </div>
    <div class="dx-dialog-body">
      <div class="dx-empty">
        <h3>${L('এখনো কোনো প্রেসক্রিপশন নেই', 'No prescription yet')}</h3>
        <p>${L('প্রেসক্রিপশন ডাক্তার পরামর্শের পরে দেন। ডাক্তার প্রকাশ করলে সেটি এখানে দেখা যাবে — আমরা কোনো প্রেসক্রিপশন বানিয়ে দেখাই না।', 'Prescriptions are issued by the doctor after the consultation. Once the doctor publishes one it appears here; we never generate a prescription ourselves.')}</p>
      </div>
    </div>
    <div class="dx-dialog-actions"><button class="dx-btn dx-btn-outline" data-dx-close="dx-appt">${L('বন্ধ করুন', 'Close')}</button></div>`;
  openDialog(document.getElementById('dx-appt'));
}

/* ------------------------------------------------------- appointments */
function subscribeAppointments() {
  if (typeof unsubscribeAppointments === 'function') unsubscribeAppointments();
  unsubscribeAppointments = null;
  if (!authState.user) {
    appointments = [];
    apptState = 'signed-out';
    renderAppointments();
    return;
  }
  apptState = 'loading';
  renderAppointments();
  try {
    unsubscribeAppointments = watchMyAppointments(
      authState.user.uid,
      (list) => {
        appointments = Array.isArray(list) ? list : [];
        apptState = 'ready';
        renderAppointments();
      },
      () => {
        apptState = 'error';
        renderAppointments();
      },
    );
  } catch {
    apptState = 'error';
    renderAppointments();
  }
}

async function cancelFlow(appointment) {
  if (!appointment) return;
  cancelPending = '';
  try {
    await cancelAppointment(appointment);
    appointment.status = 'CANCELLED';
    renderAppointments();
  } catch (error) {
    apptState = apptState === 'ready' ? 'ready' : apptState;
    renderAppointments();
    const target = document.getElementById('dx-appt-list');
    if (target) {
      const note = document.createElement('p');
      note.className = 'dx-note dx-note-warn';
      note.textContent = L(`বাতিল করা যায়নি (${error?.code || 'error'})।`, `Could not cancel (${error?.code || 'error'}).`);
      target.prepend(note);
    }
  }
}

/* ------------------------------------------------------------- events */
function scrollToDirectory() {
  const node = document.getElementById('dx-directory');
  if (node && typeof node.scrollIntoView === 'function') {
    try { node.scrollIntoView({ behavior: 'smooth', block: 'start' }); } catch { /* no-op */ }
  }
}

function resetFilters() {
  state.term = '';
  state.specialty = '';
  state.method = '';
  state.maxFee = '';
  state.minExperience = '';
  state.onlineOnly = false;
  state.sort = 'relevance';
  syncControls();
  renderSpecialties();
  renderQuickChips();
  renderDirectory();
}

function onDocumentClick(event) {
  const target = event.target?.closest?.('[data-dx-action], [data-dx-book], [data-dx-profile], [data-dx-close], [data-dx-day], [data-dx-slot], [data-dx-tab]');
  if (!target) return;

  if (target.dataset.dxClose) {
    closeDialog(document.getElementById(target.dataset.dxClose));
    if (target.dataset.dxClose === 'dx-booking') wizard = null;
    return;
  }
  if (target.dataset.dxBook) {
    if (target.disabled) return;
    openWizard(target.dataset.dxBook);
    return;
  }
  if (target.dataset.dxProfile) {
    openProfile(target.dataset.dxProfile);
    return;
  }
  if (target.dataset.dxDay !== undefined && wizard) {
    wizard.day = target.dataset.dxDay;
    renderWizard();
    return;
  }
  if (target.dataset.dxSlot !== undefined && wizard) {
    wizard.slotId = target.dataset.dxSlot;
    renderWizard();
    return;
  }
  if (target.dataset.dxTab) {
    state.tab = target.dataset.dxTab;
    cancelPending = '';
    renderAppointments();
    return;
  }

  const action = target.dataset.dxAction;
  if (action === 'find') {
    scrollToDirectory();
    return;
  }
  if (action === 'find-online') {
    state.method = 'online';
    state.onlineOnly = true;
    syncControls();
    renderSpecialties();
    renderQuickChips();
    renderDirectory();
    scrollToDirectory();
    return;
  }
  if (action === 'reset') {
    resetFilters();
    return;
  }
  if (action === 'see-all') {
    state.specialty = '';
    syncControls();
    renderSpecialties();
    renderDirectory();
    return;
  }
  if (action === 'specialty') {
    state.specialty = target.dataset.key || '';
    syncControls();
    renderSpecialties();
    renderDirectory();
    scrollToDirectory();
    return;
  }
  if (action === 'quick') {
    const value = target.dataset.value;
    if (value === 'all') {
      resetFilters();
    } else if (value === 'online') {
      state.onlineOnly = true;
      state.sort = 'relevance';
      syncControls();
      renderQuickChips();
      renderDirectory();
    } else if (value === 'experience') {
      state.sort = 'experience';
      state.onlineOnly = false;
      syncControls();
      renderQuickChips();
      renderDirectory();
    } else if (value === 'rating') {
      state.sort = 'rating';
      syncControls();
      renderQuickChips();
      renderDirectory();
    }
    return;
  }
  if (action === 'retry-doctors') {
    void reloadDoctors();
    return;
  }
  if (action === 'wizard-next' && wizard) {
    if (wizard.step === 1) {
      if (!wizard.slotId) return;
      wizard.step = 2;
      wizard.error = '';
      renderWizard();
      return;
    }
    if (wizard.step === 2) {
      if (!readStepTwo()) { renderWizard(); return; }
      wizard.step = 3;
      renderWizard();
    }
    return;
  }
  if (action === 'wizard-back' && wizard) {
    if (wizard.step === 2) readStepTwo();
    wizard.error = '';
    wizard.step = Math.max(1, wizard.step - 1);
    renderWizard();
    return;
  }
  if (action === 'wizard-submit') {
    void submitWizard();
    return;
  }
  if (action === 'reload-slots') {
    void loadWizardSlots();
    return;
  }
  if (action === 'confirm-pay' && wizard) {
    const input = document.getElementById('dx-confirm-ref');
    const message = document.getElementById('dx-confirm-message');
    void submitReference({ id: wizard.bookingId, status: 'PAYMENT_PENDING' }, input?.value || '', message, target).then((ok) => {
      if (ok) {
        wizard.payOk = true;
        wizard.payMessage = message?.textContent || '';
        renderWizard();
        subscribeAppointments();
      } else {
        wizard.payOk = false;
        wizard.payMessage = message?.textContent || '';
      }
    });
    return;
  }
  if (action === 'go-appointments') {
    closeAllDialogs();
    wizard = null;
    const node = document.getElementById('dx-appointments');
    if (node && typeof node.scrollIntoView === 'function') {
      try { node.scrollIntoView({ behavior: 'smooth', block: 'start' }); } catch { /* no-op */ }
    }
    subscribeAppointments();
    return;
  }
  if (action === 'appt-view') {
    const record = appointments.find((item) => item.id === target.dataset.id);
    if (record) openAppointmentDialog(record);
    return;
  }
  if (action === 'appt-rx') {
    const record = appointments.find((item) => item.id === target.dataset.id);
    if (record) openPrescriptionDialog(record);
    return;
  }
  if (action === 'appt-pay') {
    const record = appointments.find((item) => item.id === target.dataset.id);
    if (record) openPayDialog(record);
    return;
  }
  if (action === 'pay-submit') {
    const message = document.getElementById('dx-pay-message');
    const input = document.getElementById('dx-pay-ref');
    void submitReference(payTarget, input?.value || '', message, target).then((ok) => {
      if (!ok) return;
      closeDialog(document.getElementById('dx-pay'));
      payTarget = null;
      subscribeAppointments();
    });
    return;
  }
  if (action === 'appt-cancel') {
    cancelPending = target.dataset.id;
    renderAppointments();
    return;
  }
  if (action === 'appt-cancel-confirm') {
    const record = appointments.find((item) => item.id === target.dataset.id);
    void cancelFlow(record);
  }
}

function onDocumentInput(event) {
  if (event.target?.id === 'dx-q') {
    state.term = event.target.value;
    renderDirectory();
  }
}

function onDocumentChange(event) {
  const id = event.target?.id;
  if (!id) return;
  if (id === 'dx-specialty') state.specialty = event.target.value;
  else if (id === 'dx-method') state.method = event.target.value;
  else if (id === 'dx-fee') state.maxFee = event.target.value;
  else if (id === 'dx-exp') state.minExperience = event.target.value;
  else if (id === 'dx-sort') state.sort = event.target.value;
  else if (id === 'dx-online') state.onlineOnly = event.target.checked;
  else return;
  renderQuickChips();
  renderSpecialties();
  renderDirectory();
}

async function reloadDoctors() {
  dataState = 'loading';
  renderDirectory();
  try {
    doctors = await fetchDoctors();
    dataState = 'ready';
  } catch {
    doctors = [];
    dataState = 'error';
  }
  renderAll();
}

/* --------------------------------------------------------------- boot */
async function start() {
  mount(`<div class="dx-page"><div class="dx-container dx-loading">${Array.from({ length: 3 }, () => '<div class="dx-skeleton"></div>').join('')}</div></div>`);
  await boot();
  await bootstrapAuth();
  renderShell();
  try {
    doctors = await fetchDoctors();
    dataState = 'ready';
  } catch {
    doctors = [];
    dataState = 'error';
  }
  renderAll();
  subscribeAppointments();

  if (bound) return;
  bound = true;
  document.addEventListener('click', (event) => {
    const dialog = event.target?.tagName === 'DIALOG' ? event.target : null;
    if (dialog) {
      closeDialog(dialog);
      if (dialog.id === 'dx-booking') wizard = null;
      return;
    }
    onDocumentClick(event);
  });
  document.addEventListener('input', onDocumentInput);
  document.addEventListener('change', onDocumentChange);

  window.addEventListener('mb:lang', () => {
    closeAllDialogs();
    wizard = null;
    activeProfileId = '';
    profileSlots = null;
    cancelPending = '';
    renderShell();
    subscribeAppointments();
  });

  window.addEventListener('mb:auth', () => {
    subscribeAppointments();
    if (wizard) renderWizard();
  });
}

if (document.body.dataset.page === 'doctors') {
  await start();
}
