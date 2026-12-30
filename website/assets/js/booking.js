// Shared booking helpers for the public website: doctor listing, slot
// reservation, patient appointments and the in-app notification centre.
// Everything here talks to the same Firestore project the mobile app and the
// admin console use; the security rules remain authoritative.
import { firebaseState } from './firebase.js';
import { fetchCollection } from './data.js';
import { lang } from './ui.js';

export const APPOINTMENT_STATUS = {
  PAYMENT_PENDING: { bn: 'পেমেন্ট অপেক্ষমাণ', en: 'Payment pending' },
  PAYMENT_RECEIVED: { bn: 'পেমেন্ট জমা হয়েছে', en: 'Payment submitted' },
  PENDING_ADMIN_APPROVAL: { bn: 'অ্যাডমিন যাচাইয়ের অপেক্ষায়', en: 'Pending admin approval' },
  ADMIN_APPROVED: { bn: 'অ্যাডমিন অনুমোদিত', en: 'Admin approved' },
  DOCTOR_NOTIFIED: { bn: 'ডাক্তারকে জানানো হয়েছে', en: 'Doctor notified' },
  TIME_PENDING: { bn: 'সময় নির্ধারণের অপেক্ষায়', en: 'Time pending' },
  TIME_CONFIRMED: { bn: 'সময় নিশ্চিত', en: 'Time confirmed' },
  COMPLETED: { bn: 'সম্পন্ন', en: 'Completed' },
  CANCELLED: { bn: 'বাতিল', en: 'Cancelled' },
  REFUNDED: { bn: 'রিফান্ড হয়েছে', en: 'Refunded' },
  REJECTED: { bn: 'প্রত্যাখ্যাত', en: 'Rejected' },
};

export const statusLabel = (status) => {
  const entry = APPOINTMENT_STATUS[status];
  if (!entry) return status || '—';
  return lang === 'bn' ? entry.bn : entry.en;
};

export const isConfirmed = (status) => status === 'TIME_CONFIRMED' || status === 'COMPLETED';

export function formatSlot(value) {
  const date = value?.toDate ? value.toDate() : value ? new Date(value) : null;
  if (!date || Number.isNaN(date.getTime())) return { date: '', time: '' };
  return {
    date: new Intl.DateTimeFormat(lang === 'bn' ? 'bn-BD' : 'en-GB', {
      weekday: 'short',
      day: 'numeric',
      month: 'short',
      year: 'numeric',
    }).format(date),
    time: new Intl.DateTimeFormat(lang === 'bn' ? 'bn-BD' : 'en-GB', {
      hour: 'numeric',
      minute: '2-digit',
    }).format(date),
  };
}

export const methodLabel = (method) => (method === 'online'
  ? (lang === 'bn' ? 'অনলাইন' : 'Online')
  : (lang === 'bn' ? 'সরাসরি (চেম্বারে)' : 'In person'));

export const money = (cents, currency = 'BDT') => {
  const amount = Math.round((Number(cents) || 0) / 100);
  return currency === 'BDT' ? `৳${amount}` : `${currency} ${amount}`;
};

// Only verified, approved and public professionals are ever requested, so an
// unverified profile cannot leak onto the public site.
export async function fetchDoctors() {
  return fetchCollection('professionals', {
    verificationStatus: 'verified',
    verified: true,
    isPublic: true,
  });
}

export function methodsOf(doctor) {
  const list = Array.isArray(doctor.consultationMethods) ? doctor.consultationMethods : [];
  return list.filter((method) => method === 'online' || method === 'inPerson');
}

function firestore() {
  if (!firebaseState.ready) throw new Error('offline');
  return firebaseState.api;
}

// Free, future slots for one doctor. The composite index
// (doctorId, active, startAt) covers this query.
export async function fetchOpenSlots(doctorId) {
  const { collection, query, where, getDocs, orderBy } = firestore();
  const snapshot = await getDocs(query(
    collection(firebaseState.db, 'availabilitySlots'),
    where('doctorId', '==', doctorId),
    where('active', '==', true),
    orderBy('startAt', 'asc'),
  ));
  const now = Date.now();
  return snapshot.docs
    .map((doc) => ({ id: doc.id, ...doc.data() }))
    .filter((slot) => {
      const start = slot.startAt?.toDate ? slot.startAt.toDate().getTime() : 0;
      // A reserved or booked slot is excluded until an admin releases it, so a
      // pending payment can never be double booked.
      return start > now && (slot.bookedAppointmentId || '') === '';
    });
}

export class BookingError extends Error {
  constructor(reason) {
    super(reason);
    this.reason = reason;
  }
}

// Reserves the slot and creates the appointment in one atomic commit. This is
// what makes double booking impossible: the slot only flips to reserved when
// the appointment that points at it lands in the same transaction.
//
// `reference` is optional. With a reference the appointment starts as a
// submitted payment (the original behaviour); without one it starts as
// PAYMENT_PENDING/unpaid, which is what the public site uses while no payment
// method is configured. The patient can add a reference later through
// submitPaymentReference().
export async function bookAppointment({ doctor, slot, user, patientName, patientContact, method, note, reference }) {
  const { doc, runTransaction, serverTimestamp, Timestamp } = firestore();
  const appointmentRef = doc(firebaseState.db, 'appointments');
  const slotRef = doc(firebaseState.db, 'availabilitySlots', slot.id);
  const reservedUntil = Timestamp.fromDate(new Date(Date.now() + 15 * 60 * 1000));
  const paymentReference = typeof reference === 'string' ? reference.trim() : '';
  const payload = {
    userId: user.uid,
    createdBy: user.uid,
    doctorId: doctor.id,
    doctorUserId: doctor.userId,
    slotId: slot.id,
    scheduledAt: slot.startAt,
    status: paymentReference ? 'PAYMENT_RECEIVED' : 'PAYMENT_PENDING',
    patientName: patientName.trim(),
    patientContact: patientContact.trim(),
    patientNote: (note || '').trim(),
    consultationMethod: method,
    feeCents: Number(doctor.consultationFeeCents) || 0,
    currency: doctor.currency || 'BDT',
    paymentStatus: paymentReference ? 'submitted' : 'unpaid',
    ...(paymentReference
      ? { paymentReference, paymentSubmittedAt: serverTimestamp() }
      : {}),
    createdAt: serverTimestamp(),
  };
  await runTransaction(firebaseState.db, async (transaction) => {
    const slotSnapshot = await transaction.get(slotRef);
    if (!slotSnapshot.exists()) throw new BookingError('slot-missing');
    const data = slotSnapshot.data();
    if (data.active !== true) throw new BookingError('slot-inactive');
    if ((data.bookedAppointmentId || '') !== '') throw new BookingError('slot-taken');
    transaction.set(appointmentRef, payload);
    transaction.update(slotRef, {
      bookedAppointmentId: appointmentRef.id,
      reservedUntil,
    });
  });
  return appointmentRef.id;
}

// The only appointment update the security rules allow a patient is
// PAYMENT_PENDING -> PAYMENT_RECEIVED with a reference, and only those four
// fields may change. Anything else stays with the admin console.
export async function submitPaymentReference(appointment, reference) {
  if (!appointment?.id) throw new BookingError('appointment-missing');
  const value = typeof reference === 'string' ? reference.trim() : '';
  if (!value) throw new BookingError('reference-required');
  if (value.length > 120) throw new BookingError('reference-too-long');
  if (appointment.status !== 'PAYMENT_PENDING') throw new BookingError('not-payment-pending');
  const { doc, updateDoc, serverTimestamp } = firestore();
  await updateDoc(doc(firebaseState.db, 'appointments', appointment.id), {
    status: 'PAYMENT_RECEIVED',
    paymentStatus: 'submitted',
    paymentReference: value,
    paymentSubmittedAt: serverTimestamp(),
  });
}

export function watchMyAppointments(uid, onChange, onError) {
  const { collection, query, where, orderBy, onSnapshot } = firestore();
  return onSnapshot(
    query(
      collection(firebaseState.db, 'appointments'),
      where('userId', '==', uid),
      orderBy('createdAt', 'desc'),
    ),
    (snapshot) => onChange(snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }))),
    onError,
  );
}

export async function cancelAppointment(appointment) {
  const { doc, updateDoc, addDoc, collection, serverTimestamp } = firestore();
  await updateDoc(doc(firebaseState.db, 'appointments', appointment.id), { status: 'CANCELLED' });
  // The doctor is a party to this appointment, so the rules let the patient
  // leave a cancellation notice in the doctor's in-app inbox.
  if (appointment.doctorUserId) {
    try {
      await addDoc(collection(firebaseState.db, 'notifications'), {
        userId: appointment.doctorUserId,
        appointmentId: appointment.id,
        type: 'PATIENT_CANCELLED',
        titleBn: 'রোগী অ্যাপয়েন্টমেন্ট বাতিল করেছেন',
        titleEn: 'A patient cancelled an appointment',
        bodyBn: 'একজন রোগী তাঁর অ্যাপয়েন্টমেন্ট বাতিল করেছেন। ড্যাশবোর্ডে বিস্তারিত দেখুন।',
        bodyEn: 'A patient cancelled their appointment. Open the dashboard for details.',
        read: false,
        createdAt: serverTimestamp(),
      });
    } catch {
      // The cancellation itself succeeded; the inbox note is best effort.
    }
  }
}

// In-app notification centre. Browser notifications are only shown while this
// tab is open and only when the visitor granted permission; there is no service
// worker or push subscription in this build.
export function watchNotifications(uid, onChange, onError) {
  const { collection, query, where, orderBy, onSnapshot } = firestore();
  return onSnapshot(
    query(
      collection(firebaseState.db, 'notifications'),
      where('userId', '==', uid),
      orderBy('createdAt', 'desc'),
    ),
    (snapshot) => onChange(snapshot.docs.map((doc) => ({ id: doc.id, ...doc.data() }))),
    onError,
  );
}

export async function markNotificationRead(id, read = true) {
  const { doc, updateDoc, serverTimestamp } = firestore();
  await updateDoc(doc(firebaseState.db, 'notifications', id), { read, readAt: serverTimestamp() });
}

export function browserNotificationsAvailable() {
  return typeof Notification !== 'undefined';
}

export async function requestBrowserNotifications() {
  if (!browserNotificationsAvailable()) return 'unsupported';
  if (Notification.permission === 'granted') return 'granted';
  try {
    return await Notification.requestPermission();
  } catch {
    return 'denied';
  }
}

// Shows a notification for a document that arrived while the tab was open.
export function showBrowserNotification(notification) {
  if (!browserNotificationsAvailable() || Notification.permission !== 'granted') return false;
  try {
    new Notification(notification.titleBn || 'RelaxMet', {
      body: notification.bodyBn || '',
      tag: notification.id,
    });
    return true;
  } catch {
    return false;
  }
}
