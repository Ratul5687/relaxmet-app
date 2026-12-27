import { boot } from './boot.js';
import { fetchCollection, firebaseState } from './data.js';
import { escapeHtml, lang, toast } from './ui.js';

const bn = () => lang === 'bn';
const tr = (b, e) => (bn() ? b : e);

const CART_KEY = 'relaxmet_pharmacy_cart_v1';
const ORDERS_KEY = 'relaxmet_pharmacy_orders_v1';
const ADDRESS_KEY = 'relaxmet_pharmacy_address_v1';
const MAX_QTY = 20;

const CATEGORIES = {
  painRelief: { bn: 'ব্যথা ও জ্বর', en: 'Pain & fever', color: '#f472b6' },
  antibiotic: { bn: 'অ্যান্টিবায়োটিক', en: 'Antibiotics', color: '#a78bfa' },
  gastric: { bn: 'গ্যাস্ট্রিক ও হজম', en: 'Gastric & digestion', color: '#ffa24b' },
  respiratory: { bn: 'সর্দি, কাশি ও অ্যালার্জি', en: 'Cold, cough & allergy', color: '#38bdf8' },
  vitamin: { bn: 'ভিটামিন ও সাপ্লিমেন্ট', en: 'Vitamins & supplements', color: '#4ade80' },
  diabetes: { bn: 'ডায়াবেটিস', en: 'Diabetes', color: '#60a5fa' },
  heart: { bn: 'হার্ট ও রক্তচাপ', en: 'Heart & blood pressure', color: '#ff5c7a' },
  skin: { bn: 'ত্বক ও চুল', en: 'Skin & hair', color: '#34d399' },
  eyeEar: { bn: 'চোখ ও কান', en: 'Eye & ear', color: '#22d3ee' },
  neuro: { bn: 'স্নায়ু ও মানসিক স্বাস্থ্য', en: 'Neuro & mental health', color: '#c084fc' },
  sexualHealth: { bn: 'পুরুষ স্বাস্থ্য', en: "Men's health", color: '#818cf8' },
  firstAid: { bn: 'প্রাথমিক চিকিৎসা', en: 'First aid', color: '#fb7185' },
  other: { bn: 'অন্যান্য', en: 'Other', color: '#94a3b8' },
};

const state = {
  term: '',
  category: '',
  medicines: [],
  cart: {},
  orders: [],
  address: null,
  live: false,
  ready: false,
  detailId: null,
  checkoutOpen: false,
};

/* ------------------------------------------------------------------ utils */

const readJson = (key, fallback) => {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
};

const writeJson = (key, value) => {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    /* storage full or blocked: keep the in-memory state */
  }
};

const bnDigits = (value) => String(value).replace(/[0-9]/g, (digit) => '০১২৩৪৫৬৭৮৯'[digit]);
const fmtNum = (value) => (bn() ? bnDigits(value) : String(value));

function taka(cents, currency = 'BDT') {
  const total = Math.max(0, Math.round(Number(cents) || 0));
  const whole = Math.floor(total / 100);
  const rest = total % 100;
  const amount = rest === 0 ? `${whole}` : `${whole}.${String(rest).padStart(2, '0')}`;
  return currency === 'BDT' ? `৳${amount}` : `${currency} ${amount}`;
}

const nameOf = (m) => (bn() && m.nameBn ? m.nameBn : m.nameEn || m.nameBn);
const descOf = (m) => (bn() ? m.descBn || m.descEn : m.descEn || m.descBn);
const categoryOf = (m) => CATEGORIES[m.category] || CATEGORIES.other;

function stampLabel(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const hour = date.getHours() % 12 === 0 ? 12 : date.getHours() % 12;
  const minute = String(date.getMinutes()).padStart(2, '0');
  const suffix = date.getHours() >= 12 ? 'PM' : 'AM';
  return `${fmtNum(date.getDate())} ${months[date.getMonth()]} ${date.getFullYear()}, ${hour}:${minute} ${suffix}`;
}

function orderCode(date) {
  const two = (n) => String(n).padStart(2, '0');
  return `RM${two(date.getFullYear() % 100)}${two(date.getMonth() + 1)}${two(date.getDate())}${two(date.getHours())}${two(date.getMinutes())}${two(date.getSeconds())}`;
}

const pillSvg = (color) => `<svg viewBox="0 0 48 48" aria-hidden="true">
  <rect x="6" y="17" width="36" height="16" rx="8" fill="${color}" opacity="0.28"></rect>
  <rect x="6" y="17" width="19" height="16" rx="8" fill="${color}" opacity="0.95"></rect>
  <circle cx="37" cy="12" r="3.4" fill="${color}" opacity="0.6"></circle>
</svg>`;

const media = (m) => (m.image
  ? `<img src="${escapeHtml(m.image)}" alt="${escapeHtml(nameOf(m))}" loading="lazy">`
  : pillSvg(categoryOf(m).color));

/* ------------------------------------------------------------------ model */

function normalise(id, doc) {
  const price = Number(doc.priceCents);
  const image = String(doc.imageUrl || '');
  return {
    id,
    nameEn: String(doc.nameEn || doc.nameBn || '').trim(),
    nameBn: String(doc.nameBn || doc.nameEn || '').trim(),
    generic: String(doc.genericName || '').trim(),
    category: CATEGORIES[doc.category] ? doc.category : 'other',
    priceCents: Number.isFinite(price) && price > 0 ? price : 0,
    currency: String(doc.currency || 'BDT'),
    rx: doc.prescriptionRequired === true,
    pack: String(doc.packSize || '').trim(),
    descBn: String(doc.descriptionBn || '').trim(),
    descEn: String(doc.descriptionEn || '').trim(),
    image: /^https:\/\//i.test(image) ? image : null,
  };
}

const byName = (a, b) => nameOf(a).localeCompare(nameOf(b));

const qtyOf = (id) => state.cart[id] || 0;

const cartLines = () => state.medicines
  .filter((medicine) => qtyOf(medicine.id) > 0)
  .map((medicine) => ({ medicine, qty: qtyOf(medicine.id) }));

const cartCount = () => cartLines().reduce((total, line) => total + line.qty, 0);
const subtotalCents = () => cartLines().reduce((total, line) => total + line.medicine.priceCents * line.qty, 0);
const currencyNow = () => state.medicines[0]?.currency || 'BDT';

function pruneCart() {
  if (!state.medicines.length) return;
  const available = new Set(state.medicines.map((medicine) => medicine.id));
  let changed = false;
  Object.keys(state.cart).forEach((id) => {
    if (!available.has(id)) {
      delete state.cart[id];
      changed = true;
    }
  });
  if (changed) writeJson(CART_KEY, state.cart);
}

/* -------------------------------------------------------------- rendering */

function visibleMedicines() {
  const needle = state.term.trim().toLowerCase();
  return state.medicines.filter((medicine) => {
    if (state.category && medicine.category !== state.category) return false;
    if (!needle) return true;
    return `${medicine.nameBn} ${medicine.nameEn} ${medicine.generic}`.toLowerCase().includes(needle);
  });
}

function renderStats() {
  const countEl = document.getElementById('ph-stat-count');
  const catEl = document.getElementById('ph-stat-categories');
  const liveEl = document.getElementById('ph-live-status');
  const present = new Set(state.medicines.map((medicine) => medicine.category));
  if (countEl) countEl.textContent = fmtNum(state.medicines.length);
  if (catEl) catEl.textContent = fmtNum(present.size);
  if (liveEl) {
    liveEl.classList.toggle('is-offline', !state.live);
    if (!state.ready) liveEl.textContent = tr('তালিকা লোড হচ্ছে…', 'Loading catalogue…');
    else if (state.live) liveEl.textContent = tr('লাইভ — অ্যাডমিন প্যানেল থেকে', 'Live from the Admin Panel');
    else liveEl.textContent = tr('সংরক্ষিত তালিকা (অফলাইন)', 'Saved catalogue (offline)');
  }
}

function renderChips() {
  const holder = document.getElementById('ph-category-chips');
  if (!holder) return;
  const counts = new Map();
  state.medicines.forEach((medicine) => counts.set(medicine.category, (counts.get(medicine.category) || 0) + 1));
  const chips = [`<button type="button" class="ph-chip${state.category ? '' : ' is-active'}" data-cat="">
      ${tr('সব', 'All')} (${fmtNum(state.medicines.length)})
    </button>`];
  Object.keys(CATEGORIES).forEach((key) => {
    if (!counts.has(key)) return;
    chips.push(`<button type="button" class="ph-chip${state.category === key ? ' is-active' : ''}" data-cat="${key}">
      ${escapeHtml(bn() ? CATEGORIES[key].bn : CATEGORIES[key].en)} (${fmtNum(counts.get(key))})
    </button>`);
  });
  holder.innerHTML = chips.join('');
}

function cardOf(medicine) {
  const qty = qtyOf(medicine.id);
  const footer = qty > 0
    ? `<div class="ph-qty" role="group" aria-label="${tr('পরিমাণ', 'Quantity')}">
        <button type="button" data-minus="${medicine.id}" aria-label="${tr('কমান', 'Decrease')}">−</button>
        <span>${fmtNum(qty)}</span>
        <button type="button" data-plus="${medicine.id}" aria-label="${tr('বাড়ান', 'Increase')}">+</button>
      </div>`
    : `<button type="button" class="ph-btn ph-btn-green small" data-add="${medicine.id}">
        ${tr('কার্টে যোগ করুন', 'Add to Cart')}
      </button>`;
  return `<article class="ph-card">
    <button type="button" class="ph-card-media" data-detail="${medicine.id}" aria-label="${escapeHtml(nameOf(medicine))}">
      ${media(medicine)}
      ${medicine.rx ? '<span class="ph-rx">Rx</span>' : ''}
    </button>
    <h3>${escapeHtml(nameOf(medicine))}</h3>
    <p class="ph-sub">${escapeHtml(bn() ? categoryOf(medicine).bn : categoryOf(medicine).en)}${medicine.pack ? ` · ${escapeHtml(medicine.pack)}` : ''}</p>
    <div class="ph-card-foot">
      <span class="ph-price">${taka(medicine.priceCents, medicine.currency)}</span>
      ${footer}
    </div>
  </article>`;
}

function renderGrid() {
  const grid = document.getElementById('ph-grid');
  const empty = document.getElementById('ph-empty');
  const count = document.getElementById('ph-result-count');
  if (!grid) return;
  const list = visibleMedicines();
  grid.innerHTML = list.map(cardOf).join('');
  if (empty) empty.hidden = list.length > 0;
  if (count) count.textContent = tr(`${fmtNum(list.length)}টি ঔষধ`, `${list.length} medicines`);
}

function renderCart() {
  const items = document.getElementById('ph-cart-items');
  const summary = document.getElementById('ph-cart-summary');
  const checkout = document.getElementById('ph-checkout-btn');
  const headCount = document.getElementById('ph-cart-items-count');
  if (!items || !summary) return;
  const lines = cartLines();
  const count = cartCount();

  ['ph-cart-count', 'ph-cart-fab-count'].forEach((id) => {
    const badge = document.getElementById(id);
    if (badge) badge.textContent = fmtNum(count);
  });
  if (headCount) headCount.textContent = tr(`${fmtNum(count)}টি`, `${count} items`);

  if (!lines.length) {
    items.innerHTML = `<div class="ph-cart-empty">${tr('কার্ট এখন খালি', 'Your cart is empty')}</div>`;
    summary.innerHTML = '';
    if (checkout) checkout.disabled = true;
    return;
  }

  items.innerHTML = lines.map(({ medicine, qty }) => `
    <div class="ph-cart-row">
      <div class="ph-cart-thumb">${media(medicine)}</div>
      <div>
        <p class="ph-cart-name">${escapeHtml(nameOf(medicine))}</p>
        <p class="ph-cart-price">${taka(medicine.priceCents * qty, medicine.currency)}</p>
      </div>
      <div class="ph-cart-actions">
        <div class="ph-qty">
          <button type="button" data-minus="${medicine.id}" aria-label="${tr('কমান', 'Decrease')}">−</button>
          <span>${fmtNum(qty)}</span>
          <button type="button" data-plus="${medicine.id}" aria-label="${tr('বাড়ান', 'Increase')}">+</button>
        </div>
        <button type="button" class="ph-remove" data-remove="${medicine.id}" aria-label="${tr('সরান', 'Remove')}">✕</button>
      </div>
    </div>`).join('');

  summary.innerHTML = `
    <div class="ph-summary-row"><span>${tr('সাবটোটাল', 'Subtotal')}</span><span>${taka(subtotalCents(), currencyNow())}</span></div>
    <div class="ph-summary-row muted"><span>${tr('ডেলিভারি ফি', 'Delivery fee')}</span><span>${tr('ফার্মেসি নির্ধারণ করবে', 'Set by pharmacy')}</span></div>
    <div class="ph-summary-row total"><span>${tr('মোট', 'Total')}</span><span>${taka(subtotalCents(), currencyNow())}</span></div>`;
  if (checkout) checkout.disabled = false;
}

function renderOrders() {
  const holder = document.getElementById('ph-orders-list');
  const clear = document.getElementById('ph-clear-orders');
  if (!holder) return;
  if (clear) clear.hidden = state.orders.length === 0;
  if (!state.orders.length) {
    holder.innerHTML = `<div class="ph-orders-empty">${tr('এখনো কোনো অর্ডার নেই।', 'No orders yet.')}</div>`;
    return;
  }
  holder.innerHTML = state.orders.map((order) => {
    const count = Number(order.itemCount)
      || (order.lines || []).reduce((total, line) => total + (Number(line.qty) || 0), 0);
    const total = Number(order.totalCents) || Number(order.subtotalCents)
      || (order.lines || []).reduce((sum, line) => sum + (Number(line.priceCents) || 0) * (Number(line.qty) || 1), 0);
    return `
    <div class="ph-order">
      <div>
        <div class="ph-order-id">${escapeHtml(order.id)}</div>
        <div class="ph-order-meta">
          ${stampLabel(order.placedAt)} · ${tr(`${fmtNum(count)}টি আইটেম`, `${count} items`)} · ${tr('শুধু এই ব্রাউজারে সংরক্ষিত', 'stored in this browser only')}
        </div>
      </div>
      <div>
        <div class="ph-order-total">${taka(total, order.currency)}</div>
        <button type="button" class="ph-link-btn" data-track="${escapeHtml(order.id)}" style="color:#9dbcff">
          ${tr('ট্র্যাকিং দেখুন', 'View tracking')}
        </button>
      </div>
    </div>`;
  }).join('');
}

function renderAll() {
  renderStats();
  renderChips();
  renderGrid();
  renderCart();
  renderOrders();
  if (state.detailId) refreshDetail();
}

/* ------------------------------------------------------------- cart writes */

function addToCart(id) {
  if (!state.medicines.some((medicine) => medicine.id === id)) return;
  if (qtyOf(id) >= MAX_QTY) return;
  state.cart[id] = qtyOf(id) + 1;
  writeJson(CART_KEY, state.cart);
  renderCart();
  renderGrid();
  if (state.detailId === id) refreshDetail();
  toast(tr('কার্টে যোগ হয়েছে', 'Added to cart'));
}

function decrease(id) {
  const qty = qtyOf(id);
  if (qty <= 0) return;
  if (qty === 1) delete state.cart[id];
  else state.cart[id] = qty - 1;
  writeJson(CART_KEY, state.cart);
  renderCart();
  renderGrid();
  if (state.detailId === id) refreshDetail();
}

function removeLine(id) {
  delete state.cart[id];
  writeJson(CART_KEY, state.cart);
  renderCart();
  renderGrid();
  if (state.detailId === id) refreshDetail();
}

/* --------------------------------------------------------------- checkout */

function summaryLinesHtml() {
  return cartLines().map(({ medicine, qty }) => `
    <div class="ph-kv">
      <span>${escapeHtml(nameOf(medicine))} × ${fmtNum(qty)}</span>
      <span>${taka(medicine.priceCents * qty, medicine.currency)}</span>
    </div>`).join('');
}

function checkoutHtml() {
  const address = state.address || {};
  return `<div class="ph-modal-inner">
    <div class="ph-modal-head">
      <h2 id="ph-checkout-title">${tr('চেকআউট', 'Checkout')}</h2>
      <button type="button" class="ph-close" data-close aria-label="${tr('বন্ধ করুন', 'Close')}">✕</button>
    </div>
    <form id="ph-address-form" novalidate>
      <h3 style="font-size:12.5px;margin:0 0 8px;color:#f2f6fc">${tr('ডেলিভারি ঠিকানা', 'Delivery address')}</h3>
      <div class="ph-field">
        <label for="ph-name">${tr('নাম', 'Name')}</label>
        <input id="ph-name" name="name" value="${escapeHtml(address.name || '')}" autocomplete="name">
        <div class="ph-field-error" data-error="name" hidden>${tr('নাম লিখুন', 'Enter a name')}</div>
      </div>
      <div class="ph-field">
        <label for="ph-phone">${tr('মোবাইল নম্বর', 'Mobile number')}</label>
        <input id="ph-phone" name="phone" inputmode="tel" value="${escapeHtml(address.phone || '')}" autocomplete="tel">
        <div class="ph-field-error" data-error="phone" hidden>${tr('১১ সংখ্যার নম্বর দিন', 'Enter an 11 digit number')}</div>
      </div>
      <div class="ph-field">
        <label for="ph-line">${tr('ঠিকানা', 'Address')}</label>
        <textarea id="ph-line" name="line">${escapeHtml(address.line || '')}</textarea>
        <div class="ph-field-error" data-error="line" hidden>${tr('ঠিকানা লিখুন', 'Enter an address')}</div>
      </div>
      <div class="ph-block" style="margin-top:6px">
        <h3>${tr('অর্ডার সারাংশ', 'Order summary')}</h3>
        ${summaryLinesHtml()}
        <div class="ph-kv"><span>${tr('সাবটোটাল', 'Subtotal')}</span><span>${taka(subtotalCents(), currencyNow())}</span></div>
        <div class="ph-kv"><span>${tr('ডেলিভারি ফি', 'Delivery fee')}</span><span>${tr('ফার্মেসি নির্ধারণ করবে', 'Set by pharmacy')}</span></div>
        <div class="ph-kv"><span>${tr('সর্বমোট', 'Total')}</span><span style="color:#22c55e">${taka(subtotalCents(), currencyNow())}</span></div>
      </div>
      <div style="margin-top:14px">
        <h3 style="font-size:12.5px;margin:0 0 8px;color:#f2f6fc">${tr('পেমেন্ট পদ্ধতি', 'Payment method')}</h3>
        <div class="ph-pay"><span aria-hidden="true">💵</span><div><strong>${tr('ক্যাশ অন ডেলিভারি', 'Cash on Delivery')}</strong><small>${tr('পেমেন্ট চালু হয়নি — ফার্মেসি নিশ্চিত করবে', 'Not active yet — confirmed by the pharmacy')}</small></div></div>
        <div class="ph-pay"><span aria-hidden="true">📱</span><div><strong>bKash</strong><small>${tr('শীঘ্রই আসছে', 'Coming soon')}</small></div></div>
        <div class="ph-pay"><span aria-hidden="true">📱</span><div><strong>Nagad</strong><small>${tr('শীঘ্রই আসছে', 'Coming soon')}</small></div></div>
      </div>
      <div class="ph-notice">${tr('অনলাইন পেমেন্ট ও ফার্মেসি ফুলফিলমেন্ট এখনো সংযুক্ত হয়নি। অর্ডারটি শুধু এই ব্রাউজারে সংরক্ষিত হবে এবং কোনো ফার্মেসিতে পাঠানো হবে না।', 'Online payment and pharmacy fulfilment are not connected yet. The order is saved in this browser only and is not sent to a pharmacy.')}</div>
      <div class="ph-detail-actions">
        <button type="submit" class="ph-btn ph-btn-green" id="ph-place-order">${tr('অর্ডার সংরক্ষণ করুন', 'Place order')}</button>
      </div>
    </form>
  </div>`;
}

function openCheckout() {
  if (!cartLines().length) return;
  state.checkoutOpen = true;
  const dialog = document.getElementById('ph-checkout-modal');
  dialog.innerHTML = checkoutHtml();
  if (typeof dialog.showModal === 'function') dialog.showModal();
  else dialog.setAttribute('open', '');
  dialog.querySelectorAll('[data-close]').forEach((button) => {
    button.addEventListener('click', () => closeDialog(dialog));
  });
  dialog.querySelector('#ph-address-form').addEventListener('submit', submitOrder);
  dialog.querySelector('#ph-name')?.focus();
}

function closeDialog(dialog) {
  if (typeof dialog.close === 'function') dialog.close();
  else dialog.removeAttribute('open');
  if (dialog.id === 'ph-checkout-modal') state.checkoutOpen = false;
  if (dialog.id === 'ph-detail-modal') state.detailId = null;
}

function readAddress(form) {
  const data = new FormData(form);
  const address = {
    name: String(data.get('name') || '').trim(),
    phone: String(data.get('phone') || '').trim(),
    line: String(data.get('line') || '').trim(),
  };
  const errors = {};
  if (!address.name) errors.name = true;
  if (address.phone.replace(/[^0-9]/g, '').length !== 11) errors.phone = true;
  if (!address.line) errors.line = true;
  return { address, errors };
}

async function submitOrder(event) {
  event.preventDefault();
  const form = event.currentTarget;
  const { address, errors } = readAddress(form);
  form.querySelectorAll('[data-error]').forEach((node) => {
    node.hidden = !errors[node.dataset.error];
  });
  if (Object.keys(errors).length) return;

  state.address = address;
  writeJson(ADDRESS_KEY, address);

  const lines = cartLines();
  if (!lines.length) return;
  const now = new Date();
  const order = {
    id: `${orderCode(now)}${state.orders.length + 1}`,
    placedAt: now.toISOString(),
    status: 'saved',
    currency: currencyNow(),
    subtotalCents: subtotalCents(),
    deliveryFeeCents: 0,
    totalCents: subtotalCents(),
    itemCount: cartCount(),
    address,
    lines: lines.map(({ medicine, qty }) => ({
      medicineId: medicine.id,
      name: nameOf(medicine),
      qty,
      priceCents: medicine.priceCents,
    })),
  };
  state.orders.unshift(order);
  writeJson(ORDERS_KEY, state.orders);
  state.cart = {};
  writeJson(CART_KEY, state.cart);

  closeDialog(document.getElementById('ph-checkout-modal'));
  renderCart();
  renderGrid();
  renderOrders();
  openTracking(order.id);
}

/* -------------------------------------------------------------- detail UI */

function refreshDetail() {
  const dialog = document.getElementById('ph-detail-modal');
  if (!dialog || !state.detailId) return;
  if (!state.medicines.some((medicine) => medicine.id === state.detailId)) {
    closeDialog(dialog);
    state.detailId = null;
    return;
  }
  dialog.innerHTML = detailHtml(state.detailId);
  bindDetail(dialog);
}

function detailHtml(id) {
  const medicine = state.medicines.find((item) => item.id === id);
  if (!medicine) return '';
  const description = descOf(medicine);
  const qty = qtyOf(id);
  return `<div class="ph-modal-inner">
    <div class="ph-modal-head">
      <h2 id="ph-detail-title">${tr('ঔষধের বিবরণ', 'Medicine details')}</h2>
      <button type="button" class="ph-close" data-close aria-label="${tr('বন্ধ করুন', 'Close')}">✕</button>
    </div>
    <div class="ph-detail-grid">
      <div class="ph-detail-media">${media(medicine)}</div>
      <div>
        <h3 class="ph-detail-name" id="ph-detail-name">${escapeHtml(nameOf(medicine))}</h3>
        ${medicine.generic ? `<p class="ph-detail-generic">${escapeHtml(medicine.generic)}</p>` : ''}
        <div class="ph-price" style="font-size:20px">${taka(medicine.priceCents, medicine.currency)}</div>
        <div class="ph-pills">
          <span class="ph-pill blue">${escapeHtml(bn() ? categoryOf(medicine).bn : categoryOf(medicine).en)}</span>
          ${medicine.rx ? `<span class="ph-pill red">${tr('প্রেসক্রিপশন লাগবে', 'Rx required')}</span>` : `<span class="ph-pill green">${tr('প্রেসক্রিপশন ছাড়া', 'No prescription needed')}</span>`}
          <span class="ph-pill green">${tr('তালিকায় আছে', 'Listed')}</span>
        </div>
      </div>
    </div>
    <div class="ph-block">
      <h3>${tr('বিবরণ', 'Description')}</h3>
      <p>${description ? escapeHtml(description) : tr('এই ঔষধের বিস্তারিত বিবরণ এখনো অ্যাডমিন প্যানেলে যোগ করা হয়নি।', 'Detailed information for this medicine has not been added in the Admin Panel yet.')}</p>
    </div>
    <div class="ph-block">
      <div class="ph-kv"><span>${tr('প্যাক / সাইজ', 'Pack / size')}</span><span>${escapeHtml(medicine.pack || tr('উল্লেখ নেই', 'Not specified'))}</span></div>
      <div class="ph-kv"><span>${tr('জেনেরিক', 'Generic')}</span><span>${escapeHtml(medicine.generic || tr('উল্লেখ নেই', 'Not specified'))}</span></div>
      <div class="ph-kv"><span>${tr('দাম', 'Price')}</span><span style="color:#22c55e">${taka(medicine.priceCents, medicine.currency)}</span></div>
    </div>
    <div class="ph-notice">${tr('দাম ও তথ্য অ্যাডমিন প্যানেল থেকে সরাসরি আসে। স্টক, ডেলিভারি ও পেমেন্ট ফার্মেসি নিশ্চিত করবে; এই সাইটে কোনো পেমেন্ট নেওয়া হয় না।', 'Price and details come directly from the Admin Panel. Stock, delivery and payment are confirmed by the pharmacy; no payment is taken on this site.')}</div>
    <div class="ph-detail-actions">
      <div class="ph-qty">
        <button type="button" data-detail-minus aria-label="${tr('কমান', 'Decrease')}">−</button>
        <span>${fmtNum(qty)}</span>
        <button type="button" data-detail-plus aria-label="${tr('বাড়ান', 'Increase')}">+</button>
      </div>
      <button type="button" class="ph-btn ph-btn-green" data-detail-add>${tr('কার্টে যোগ করুন', 'Add to Cart')}</button>
    </div>
  </div>`;
}

function bindDetail(dialog) {
  dialog.querySelectorAll('[data-close]').forEach((button) => {
    button.addEventListener('click', () => closeDialog(dialog));
  });
  const id = state.detailId;
  dialog.querySelector('[data-detail-plus]')?.addEventListener('click', () => addToCart(id));
  dialog.querySelector('[data-detail-minus]')?.addEventListener('click', () => decrease(id));
  dialog.querySelector('[data-detail-add]')?.addEventListener('click', () => addToCart(id));
}

function openDetail(id) {
  if (!state.medicines.some((medicine) => medicine.id === id)) return;
  state.detailId = id;
  const dialog = document.getElementById('ph-detail-modal');
  dialog.innerHTML = detailHtml(id);
  bindDetail(dialog);
  if (typeof dialog.showModal === 'function') dialog.showModal();
  else dialog.setAttribute('open', '');
}

/* ------------------------------------------------------------- tracking UI */

function trackingHtml(order) {
  const steps = [
    { title: tr('অর্ডার সংরক্ষিত', 'Order placed'), note: stampLabel(order.placedAt), done: true },
    { title: tr('ফার্মেসি নিশ্চিতকরণ', 'Processing'), note: tr('ফার্মেসি সংযুক্ত হলে নিশ্চিত হবে', 'Confirmed once a pharmacy is connected'), done: false },
    { title: tr('ডেলিভারির পথে', 'Out for delivery'), note: tr('এখনো শুরু হয়নি', 'Not started yet'), done: false },
    { title: tr('ডেলিভারি সম্পন্ন', 'Delivered'), note: tr('এখনো শুরু হয়নি', 'Not started yet'), done: false },
  ];
  return `<div class="ph-modal-inner">
    <div class="ph-modal-head">
      <h2 id="ph-tracking-title">${tr('অর্ডার ট্র্যাকিং', 'Order tracking')}</h2>
      <button type="button" class="ph-close" data-close aria-label="${tr('বন্ধ করুন', 'Close')}">✕</button>
    </div>
    <div class="ph-saved">
      <div class="ph-saved-mark">✓</div>
      <div>
        <strong>${tr('অর্ডার সংরক্ষিত হয়েছে', 'Order saved')}</strong>
        <small>${tr('কোনো পেমেন্ট নেওয়া হয়নি, কোনো ফার্মেসিতে পাঠানো হয়নি।', 'No payment was taken and nothing was sent to a pharmacy.')}</small>
      </div>
    </div>
    <ul class="ph-timeline">
      ${steps.map((step) => `<li class="ph-step${step.done ? ' done' : ''}"><strong>${step.title}</strong><small>${step.note}</small></li>`).join('')}
    </ul>
    <div class="ph-block">
      <div class="ph-kv"><span>${tr('অর্ডার আইডি', 'Order ID')}</span><span>${escapeHtml(order.id)}</span></div>
      <div class="ph-kv"><span>${tr('সর্বমোট', 'Total')}</span><span style="color:#22c55e">${taka(order.totalCents, order.currency)}</span></div>
      ${order.lines.map((line) => `<div class="ph-kv"><span>${escapeHtml(line.name)} × ${fmtNum(line.qty)}</span><span>${taka(line.priceCents * line.qty, order.currency)}</span></div>`).join('')}
      ${order.address ? `<div class="ph-kv"><span>${tr('ঠিকানা', 'Address')}</span><span>${escapeHtml(order.address.name)} · ${escapeHtml(order.address.phone)}<br>${escapeHtml(order.address.line)}</span></div>` : ''}
    </div>
    <div class="ph-notice">${tr('পেমেন্ট ও ফার্মেসি ফুলফিলমেন্ট এখনো সংযুক্ত হয়নি, তাই পরের ধাপগুলো এখনই দেখানো হচ্ছে না।', 'Payment and pharmacy fulfilment are not connected yet, so later steps are not shown as complete.')}</div>
    <div class="ph-detail-actions">
      <button type="button" class="ph-btn ph-btn-blue" data-close>${tr('ঠিক আছে', 'Done')}</button>
    </div>
  </div>`;
}

function openTracking(orderId) {
  const order = state.orders.find((item) => item.id === orderId);
  if (!order) return;
  const dialog = document.getElementById('ph-tracking-modal');
  dialog.innerHTML = trackingHtml(order);
  dialog.querySelectorAll('[data-close]').forEach((button) => {
    button.addEventListener('click', () => closeDialog(dialog));
  });
  if (typeof dialog.showModal === 'function') dialog.showModal();
  else dialog.setAttribute('open', '');
}

/* ----------------------------------------------------------------- wiring */

function bindEvents() {
  document.getElementById('ph-search')?.addEventListener('input', (event) => {
    state.term = event.target.value;
    renderGrid();
  });

  document.getElementById('ph-category-chips')?.addEventListener('click', (event) => {
    const button = event.target.closest('[data-cat]');
    if (!button) return;
    state.category = button.dataset.cat || '';
    renderChips();
    renderGrid();
  });

  const handleAddControls = (event) => {
    const add = event.target.closest('[data-add]');
    const plus = event.target.closest('[data-plus]');
    const minus = event.target.closest('[data-minus]');
    const remove = event.target.closest('[data-remove]');
    if (add) addToCart(add.dataset.add);
    else if (plus) addToCart(plus.dataset.plus);
    else if (minus) decrease(minus.dataset.minus);
    else if (remove) removeLine(remove.dataset.remove);
    else {
      const detail = event.target.closest('[data-detail]');
      if (detail) openDetail(detail.dataset.detail);
    }
  };
  document.getElementById('ph-grid')?.addEventListener('click', handleAddControls);
  document.getElementById('ph-cart-panel')?.addEventListener('click', handleAddControls);

  document.getElementById('ph-checkout-btn')?.addEventListener('click', openCheckout);

  document.getElementById('ph-orders-list')?.addEventListener('click', (event) => {
    const button = event.target.closest('[data-track]');
    if (button) openTracking(button.dataset.track);
  });

  document.getElementById('ph-clear-orders')?.addEventListener('click', () => {
    state.orders = [];
    writeJson(ORDERS_KEY, state.orders);
    renderOrders();
  });

  const checkoutDialog = document.getElementById('ph-checkout-modal');
  checkoutDialog?.addEventListener('close', () => { state.checkoutOpen = false; });
  const detailDialog = document.getElementById('ph-detail-modal');
  detailDialog?.addEventListener('close', () => { state.detailId = null; });
  document.querySelectorAll('dialog.ph-modal').forEach((dialog) => {
    dialog.addEventListener('click', (event) => {
      if (event.target === dialog) closeDialog(dialog);
    });
  });

  window.addEventListener('mb:lang', () => renderAll());
}

function afterCatalogue() {
  state.ready = true;
  pruneCart();
  renderAll();
}

async function loadCatalogue() {
  if (firebaseState.ready) {
    try {
      const { query, where, onSnapshot, collection } = firebaseState.api;
      const medicinesQuery = query(
        collection(firebaseState.db, 'medicines'),
        where('active', '==', true),
        where('published', '==', true),
      );
      onSnapshot(
        medicinesQuery,
        (snapshot) => {
          state.medicines = snapshot.docs
            .map((doc) => normalise(doc.id, doc.data()))
            .sort(byName);
          state.live = true;
          afterCatalogue();
        },
        async (error) => {
          console.warn('Live medicine feed unavailable, using a one-off read.', error);
          state.live = false;
          await loadOnce();
        },
      );
      return;
    } catch (error) {
      console.warn('Medicine subscription failed.', error);
    }
  }
  await loadOnce();
}

async function loadOnce() {
  try {
    const docs = await fetchCollection('medicines', { active: true, published: true });
    state.medicines = docs.map((doc) => normalise(doc.id, doc)).sort(byName);
    state.live = firebaseState.ready && state.medicines.length > 0;
  } catch (error) {
    state.medicines = [];
    state.live = false;
  }
  afterCatalogue();
}

async function start() {
  state.cart = readJson(CART_KEY, {}) || {};
  state.orders = readJson(ORDERS_KEY, []) || [];
  state.address = readJson(ADDRESS_KEY, null);
  bindEvents();
  renderStats();
  renderCart();
  renderOrders();

  await boot();
  await loadCatalogue();
}

start();
