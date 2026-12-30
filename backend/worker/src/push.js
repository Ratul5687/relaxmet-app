// Firebase Cloud Messaging v1 sender for the Doctor app.
//
// The Worker holds the Firebase service account already, so it can mint a
// token with the firebase.messaging scope and post a real Android notification
// without Cloud Functions (which the Spark plan does not include).

import {
  accessToken,
  getDocument,
  patchDocument,
  runQuery,
} from './firestore.js';

const MESSAGING_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const FCM_ENDPOINT = 'https://fcm.googleapis.com/v1/projects';

const DOCTOR_ALERT_STATUSES = [
  'PENDING_ADMIN_APPROVAL',
  'ADMIN_APPROVED',
  'DOCTOR_NOTIFIED',
  'TIME_PENDING',
];

const PATIENT_ALERT_STATUSES = ['TIME_CONFIRMED', 'CANCELLED', 'REJECTED'];

const BN_DIGITS = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

function bn(value) {
  return String(value).replace(/[0-9]/g, (digit) => BN_DIGITS[Number(digit)]);
}

function projectId(env) {
  return env.FIREBASE_PROJECT_ID || 'monerbondhu-wellness';
}

function formatWhen(value) {
  if (!value) return '';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return '';
  const formatted = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Asia/Dhaka',
    day: '2-digit',
    month: 'short',
    hour: '2-digit',
    minute: '2-digit',
    hour12: true,
  }).format(date);
  return bn(formatted);
}

/**
 * Sends one notification to one device token.
 * Returns { ok: true } or { ok: false, status, invalidToken }.
 */
export async function sendFcmMessage(env, token, { title, body, data = {} }) {
  if (!token || typeof token !== 'string') {
    return { ok: false, status: 400, invalidToken: true };
  }
  const access = await accessToken(env, MESSAGING_SCOPE);
  const payload = {
    message: {
      token,
      notification: { title, body },
      data: Object.fromEntries(
        Object.entries(data)
          .filter(([, value]) => value !== undefined && value !== null)
          .map(([key, value]) => [key, String(value)]),
      ),
      android: {
        priority: 'HIGH',
        notification: {
          sound: 'default',
          default_vibrate_timings: true,
        },
      },
    },
  };
  const response = await fetch(`${FCM_ENDPOINT}/${projectId(env)}/messages:send`, {
    method: 'POST',
    headers: {
      authorization: `Bearer ${access}`,
      'content-type': 'application/json',
    },
    body: JSON.stringify(payload),
  });
  if (response.ok) return { ok: true, status: 200 };
  const text = await response.text();
  const invalidToken =
    response.status === 404 ||
    text.includes('registration-token-not-registered') ||
    text.includes('INVALID_ARGUMENT');
  return { ok: false, status: response.status, invalidToken, detail: text.slice(0, 300) };
}

async function deviceTokens(env, userId) {
  if (!userId) return [];
  const doc = await getDocument(env, `doctorDevices/${userId}`);
  if (!doc) return [];
  const tokens = doc.data?.tokens;
  if (!Array.isArray(tokens)) return [];
  return tokens.filter((token) => typeof token === 'string' && token.length > 20);
}

async function patientTokens(env, userId) {
  if (!userId) return [];
  // The patient app writes the same shape under patientDevices; when it has not
  // registered a token yet there is simply nobody to push to.
  const doc = await getDocument(env, `patientDevices/${userId}`);
  if (!doc) return [];
  const tokens = doc.data?.tokens;
  return Array.isArray(tokens)
    ? tokens.filter((token) => typeof token === 'string' && token.length > 20)
    : [];
}

function doctorMessage(appointment) {
  const patient = appointment.patientName || 'একজন রোগী';
  const when = formatWhen(appointment.scheduledAt || appointment.createdAt);
  return {
    title: 'নতুন অ্যাপয়েন্টমেন্ট',
    body: when
      ? `${patient} • ${when}`
      : `${patient} আপনার সময় নির্ধারণের অপেক্ষায়`,
    data: {
      type: 'appointment',
      appointmentId: appointment.id,
      status: appointment.status,
    },
  };
}

function patientMessage(appointment) {
  if (appointment.status === 'TIME_CONFIRMED') {
    return {
      title: 'অ্যাপয়েন্টমেন্ট নিশ্চিত হয়েছে',
      body: `${formatWhen(appointment.scheduledAt)} সময়ে আপনার কনসালটেশন নিশ্চিত হয়েছে।`,
      data: { type: 'appointment', appointmentId: appointment.id, status: appointment.status },
    };
  }
  return {
    title: 'অ্যাপয়েন্টমেন্ট বাতিল হয়েছে',
    body: 'ডাক্তার এই অ্যাপয়েন্টমেন্টটি বাতিল করেছেন। বিস্তারিত অ্যাপে দেখুন।',
    data: { type: 'appointment', appointmentId: appointment.id, status: appointment.status },
  };
}

async function writePatientInbox(env, appointment, message) {
  const id = `appt_${appointment.id}_${String(appointment.status).toLowerCase()}`;
  await patchDocument(env, `notifications/${id}`, {
    userId: appointment.userId,
    titleBn: message.title,
    bodyBn: message.body,
    type: 'appointment',
    appointmentId: appointment.id,
    read: false,
    createdAt: new Date(),
  });
}

/**
 * Sends the doctor notification for one appointment id.
 * Used by the sweep and by the admin "test push" endpoint.
 */
export async function pushAppointmentToDoctor(env, appointmentId) {
  const doc = await getDocument(env, `appointments/${appointmentId}`);
  if (!doc) return { ok: false, error: 'appointment-not-found' };
  const appointment = { id: doc.id, ...doc.data };
  const tokens = await deviceTokens(env, appointment.doctorUserId);
  if (tokens.length === 0) {
    return { ok: false, error: 'doctor-has-no-device-token', appointmentId };
  }
  const message = doctorMessage(appointment);
  const results = [];
  for (const token of tokens.slice(0, 5)) {
    results.push(await sendFcmMessage(env, token, message));
  }
  const sent = results.filter((item) => item.ok).length;
  return { ok: sent > 0, sent, attempted: results.length, appointmentId };
}

/**
 * Periodic sweep: pushes every appointment state change exactly once by
 * comparing the stored `doctorPushStatus` / `patientPushStatus` markers.
 */
export async function sweepAppointmentNotifications(env) {
  const statuses = [...DOCTOR_ALERT_STATUSES, ...PATIENT_ALERT_STATUSES];
  // The collection is named in `from`; the parent must stay the database root.
  const records = await runQuery(env, null, {
    from: [{ collectionId: 'appointments' }],
    where: {
      fieldFilter: {
        field: { fieldPath: 'status' },
        op: 'IN',
        value: {
          arrayValue: { values: statuses.map((status) => ({ stringValue: status })) },
        },
      },
    },
    limit: 100,
  });

  let doctorPushes = 0;
  let patientPushes = 0;
  let patientInbox = 0;

  for (const record of records) {
    const appointment = { id: record.id, ...record.data };
    const status = appointment.status;

    if (
      DOCTOR_ALERT_STATUSES.includes(status) &&
      appointment.doctorPushStatus !== status
    ) {
      const tokens = await deviceTokens(env, appointment.doctorUserId);
      if (tokens.length > 0) {
        const message = doctorMessage(appointment);
        let sent = false;
        for (const token of tokens.slice(0, 5)) {
          const result = await sendFcmMessage(env, token, message);
          if (result.ok) sent = true;
        }
        if (sent) doctorPushes += 1;
      }
      // The marker is written even without a token so the sweep does not retry
      // forever; the in-app badge still shows the booking.
      await patchDocument(env, `appointments/${appointment.id}`, {
        doctorPushStatus: status,
        doctorPushAt: new Date(),
      });
    }

    if (
      PATIENT_ALERT_STATUSES.includes(status) &&
      appointment.patientPushStatus !== status
    ) {
      const message = patientMessage(appointment);
      try {
        await writePatientInbox(env, appointment, message);
        patientInbox += 1;
      } catch (error) {
        console.warn('patient inbox write failed', appointment.id, error?.message);
      }
      const tokens = await patientTokens(env, appointment.userId);
      for (const token of tokens.slice(0, 5)) {
        const result = await sendFcmMessage(env, token, message);
        if (result.ok) patientPushes += 1;
      }
      await patchDocument(env, `appointments/${appointment.id}`, {
        patientPushStatus: status,
        patientPushAt: new Date(),
      });
    }
  }

  return { scanned: records.length, doctorPushes, patientPushes, patientInbox };
}

/** Admin test endpoint target: any user id with a stored device token. */
export async function pushTestToUser(env, userId, title, body) {
  const tokens = await deviceTokens(env, userId);
  if (tokens.length === 0) {
    return { ok: false, error: 'no-device-token', userId };
  }
  const results = [];
  for (const token of tokens.slice(0, 3)) {
    results.push(
      await sendFcmMessage(env, token, {
        title,
        body,
        data: { type: 'test' },
      }),
    );
  }
  return { ok: results.some((item) => item.ok), sent: results.filter((i) => i.ok).length };
}
