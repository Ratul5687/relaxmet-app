// RELAXMET AI Companion API (Cloudflare Worker, free plan).
// Handles Firebase ID-token verified chat, voice sessions, and admin controls so
// the product works without Firebase Cloud Functions or Secret Manager.

import {
  commitWithIncrements,
  fieldFilter,
  getDocument,
  patchDocument,
  runQuery,
} from './firestore.js';
import {
  AiError,
  AUDIO_CATEGORIES,
  languageDirective,
  requestGemini,
  SUPPORTED_GEMINI_MODELS,
} from './gemini.js';
import { buildStreamResponse, resolveEpisodeAccess } from './media.js';
import { serveDoctorApk, storeDoctorApk } from './doctor_app.js';
import {
  pushAppointmentToDoctor,
  pushTestToUser,
  sweepAppointmentNotifications,
} from './push.js';
import {
  deleteMedia,
  listMedia,
  serveMedia,
  storePremiumAudio,
  uploadMedia,
} from './media_store.js';

const DEFAULT_MODEL = 'gemini-3.5-flash-lite';
const MAX_HISTORY_MESSAGES = 12;
const MAX_AUDIO_OPTIONS = 24;
const AUDIO_CATALOG_TTL_MS = 5 * 60 * 1000;
const VOICE_DURATION_GRACE_SECONDS = 5;
const AI_CONFIG_FIELDS = [
  'enabled',
  'textChatEnabled',
  'voiceCallEnabled',
  'model',
  'dailyRequestLimit',
  'monthlyRequestLimit',
  'perMinuteRequestLimit',
  'maxVoiceDurationSeconds',
  'audioRecommendationsEnabled',
  'maintenanceMode',
  'monthlyBudgetUsd',
  'maxOutputTokens',
  'requestTimeoutMs',
];

const AI_ERROR_MESSAGES = {
  AI_SETUP_REQUIRED: 'The AI key is not configured on the server.',
  AI_PROVIDER_LIMIT: 'The AI provider quota is temporarily exhausted.',
  AI_PROVIDER_AUTH: 'The AI provider rejected the server configuration.',
  AI_MODEL_UNAVAILABLE: 'The configured AI model is unavailable.',
  AI_MODEL_CONFIGURATION_INVALID: 'The configured AI model is not supported.',
  AI_PROVIDER_UNAVAILABLE: 'The AI provider is temporarily unavailable.',
  AI_PROVIDER_REQUEST: 'The AI provider could not process the request.',
  AI_PROVIDER_RESPONSE: 'The AI provider returned an invalid response.',
  AI_EMPTY_RESPONSE: 'The AI provider returned no usable response.',
  AI_TIMEOUT: 'The AI provider did not respond before the timeout.',
};

const CORS_HEADERS = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET,POST,OPTIONS',
  'access-control-allow-headers': 'authorization,content-type',
  'access-control-max-age': '86400',
};

let audioCatalogCache = { expiresAt: 0, options: [] };
let jwksCache = { expiresAt: 0, keys: [] };

// ---------------------------------------------------------------- utilities

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', ...CORS_HEADERS },
  });
}

function fail(error) {
  if (error instanceof AiError) {
    return json({ error: { code: error.message.split(':')[0], kind: error.kind, message: error.message } }, error.status);
  }
  if (error && typeof error.status === 'number' && typeof error.code === 'string') {
    return json({ error: { code: error.code, kind: 'media', message: error.message } }, error.status);
  }
  return json(
    { error: { code: 'AI_INTERNAL', kind: 'unknown', message: 'The service failed unexpectedly.' } },
    500,
  );
}

function integerInRange(value, fallback, minimum, maximum) {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= minimum && value <= maximum
    ? value
    : fallback;
}

function numberInRange(value, fallback, minimum, maximum) {
  return typeof value === 'number' && Number.isFinite(value) && value >= minimum && value <= maximum
    ? value
    : fallback;
}

function booleanValue(value, fallback) {
  return typeof value === 'boolean' ? value : fallback;
}

function isSupportedModel(value) {
  return typeof value === 'string' && SUPPORTED_GEMINI_MODELS.includes(value);
}

function counter(data, key) {
  const value = data?.[key];
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 ? value : 0;
}

function amount(data, key) {
  const value = data?.[key];
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 ? value : 0;
}

function rounded(value) {
  return Math.round(value * 100000000) / 100000000;
}

function isoNow() {
  return new Date().toISOString();
}

function newId() {
  return crypto.randomUUID().replace(/-/g, '').slice(0, 20);
}

function requiredString(value, field, maxLength) {
  if (typeof value !== 'string') throw new AiError('invalidRequest', `${field} is required.`, 400);
  const trimmed = value.trim();
  if (!trimmed) throw new AiError('invalidRequest', `${field} is required.`, 400);
  if (trimmed.length > maxLength) {
    throw new AiError('invalidRequest', `${field} is too long.`, 400);
  }
  return trimmed;
}

function requiredId(value, field) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,200}$/.test(value)) {
    throw new AiError('invalidRequest', `${field} is invalid.`, 400);
  }
  return value;
}

// ---------------------------------------------------------------- auth

const JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

function base64UrlToBytes(value) {
  const padded = value.replace(/-/g, '+').replace(/_/g, '/');
  const binary = atob(padded + '='.repeat((4 - (padded.length % 4)) % 4));
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function base64UrlToJson(value) {
  return JSON.parse(new TextDecoder().decode(base64UrlToBytes(value)));
}

async function googleKeys() {
  if (jwksCache.keys.length > 0 && jwksCache.expiresAt > Date.now()) return jwksCache.keys;
  const response = await fetch(JWKS_URL);
  if (!response.ok) throw new AiError('unavailable', 'The sign-in service is unavailable.', 503);
  const payload = await response.json();
  jwksCache = { expiresAt: Date.now() + 6 * 60 * 60 * 1000, keys: payload.keys || [] };
  return jwksCache.keys;
}

async function verifyIdToken(env, request) {
  const header = request.headers.get('authorization') || '';
  const token = header.toLowerCase().startsWith('bearer ') ? header.slice(7).trim() : '';
  if (!token) throw new AiError('unauthenticated', 'Sign in is required.', 401);

  const parts = token.split('.');
  if (parts.length !== 3) throw new AiError('unauthenticated', 'The session token is invalid.', 401);

  let payload;
  let headerJson;
  try {
    headerJson = base64UrlToJson(parts[0]);
    payload = base64UrlToJson(parts[1]);
  } catch {
    throw new AiError('unauthenticated', 'The session token is invalid.', 401);
  }

  const projectId = env.FIREBASE_PROJECT_ID;
  const now = Math.floor(Date.now() / 1000);
  if (headerJson.alg !== 'RS256') {
    throw new AiError('unauthenticated', 'The session token is invalid.', 401);
  }
  if (payload.aud !== projectId) throw new AiError('unauthenticated', 'The session token is invalid.', 401);
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) {
    throw new AiError('unauthenticated', 'The session token is invalid.', 401);
  }
  if (typeof payload.exp !== 'number' || payload.exp <= now) {
    throw new AiError('unauthenticated', 'The session has expired.', 401);
  }
  if (typeof payload.sub !== 'string' || !payload.sub) {
    throw new AiError('unauthenticated', 'The session token is invalid.', 401);
  }

  const keys = await googleKeys();
  const candidates = keys.filter((key) => key.kid === headerJson.kid);
  const usable = candidates.length > 0 ? candidates : keys;
  const signature = base64UrlToBytes(parts[2]);
  const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  for (const jwk of usable) {
    try {
      const key = await crypto.subtle.importKey(
        'jwk',
        { kty: jwk.kty, n: jwk.n, e: jwk.e, alg: 'RS256', ext: true },
        { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
        false,
        ['verify'],
      );
      const valid = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, signature, signed);
      if (valid) {
        return {
          uid: payload.sub,
          email: typeof payload.email === 'string' ? payload.email : '',
          emailVerified: payload.email_verified === true,
        };
      }
    } catch {
      // Try the next key.
    }
  }
  throw new AiError('unauthenticated', 'The session token is invalid.', 401);
}

function apiKey(env) {
  const value = (env.GEMINI_API_KEY || '').trim();
  if (!value) return '';
  // Google issues two Gemini key shapes: classic "AIza..." keys and newer "AQ...."
  // keys. Anything else means the secret was pasted incompletely or with extra
  // text, which Google would otherwise reject as an invalid key.
  const classic = /^AIza[0-9A-Za-z_-]{30,45}$/.test(value);
  const modern = /^AQ\.[0-9A-Za-z_.-]{20,90}$/.test(value);
  if (!classic && !modern) {
    console.error(`gemini_key_format_invalid length=${value.length}`);
    return '';
  }
  return value;
}

async function requireAdmin(env, request) {
  const user = await verifyIdToken(env, request);
  const configured = (env.RELAXMET_ADMIN_EMAIL || '').trim().toLowerCase();
  if (!configured) {
    throw new AiError('setupRequired', 'AI_ADMIN_SETUP_REQUIRED: Set RELAXMET_ADMIN_EMAIL on the server.', 412);
  }
  if (!user.emailVerified || user.email.trim().toLowerCase() !== configured) {
    throw new AiError('forbidden', 'AI_ADMIN_FORBIDDEN: This account cannot manage AI settings.', 403);
  }
  return user;
}

// Media uploads are restricted to accounts that the Firestore admin directory
// marks as an active super admin or content admin. The configured owner email
// remains a fallback so the console can never be locked out of its own media.
// `allowPharmacy` opens the pharmacy medicine image scope to pharmacy admins
// only; audio and other content scopes stay closed to them.
async function requireMediaAdmin(env, request, { allowPharmacy = false } = {}) {
  const user = await verifyIdToken(env, request);
  let allowed = false;
  try {
    const document = await getDocument(env, `adminUsers/${user.uid}`);
    const roles = Array.isArray(document?.data?.roles) ? document.data.roles : [];
    allowed =
      document?.data?.active === true &&
      (roles.includes('superAdmin') ||
        roles.includes('contentAdmin') ||
        (allowPharmacy && roles.includes('pharmacyAdmin')));
  } catch {
    allowed = false;
  }
  if (!allowed) {
    const configured = (env.RELAXMET_ADMIN_EMAIL || '').trim().toLowerCase();
    allowed = Boolean(configured) && user.email.trim().toLowerCase() === configured;
  }
  if (!allowed) {
    throw new AiError('forbidden', 'MEDIA_ADMIN_FORBIDDEN: This account cannot manage media.', 403);
  }
  return user;
}

/**
 * Build pipeline authentication for the Doctor APK upload.
 *
 * The release is produced by CI, which never holds a human admin session. CI
 * proves its identity with an OAuth access token minted from the project's own
 * service account; that account already owns every Firebase resource, so this
 * grants no new capability. Human publishing keeps using requireMediaAdmin.
 */
async function requireReleasePublisher(env, request) {
  const header = request.headers.get('authorization') || '';
  const token = header.toLowerCase().startsWith('bearer ') ? header.slice(7).trim() : '';
  if (!token) throw new AiError('unauthenticated', 'Authentication is required.', 401);

  let accountEmail = '';
  let accountClientId = '';
  try {
    const parsed = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT || '{}');
    accountEmail = String(parsed.client_email || '').trim();
    accountClientId = String(parsed.client_id || '').trim();
  } catch {
    accountEmail = '';
  }

  if (accountClientId) {
    // Service-account access tokens carry the account's numeric client id in
    // `azp`/`sub`; they do not carry an email claim unless userinfo scope was
    // requested, so the client id is the identity to compare.
    const response = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?access_token=${encodeURIComponent(token)}`,
    ).catch(() => null);
    const info = response && response.ok ? await response.json().catch(() => null) : null;
    const azp = String(info?.azp || '').trim();
    const sub = String(info?.sub || '').trim();
    if (azp === accountClientId || sub === accountClientId) {
      return { uid: 'service-account', email: accountEmail };
    }
    console.log(
      `release publisher token rejected: status=${response ? response.status : 'network'}`,
      `azp=${azp || '-'}`,
      `sub=${sub || '-'}`,
    );
  }

  // Anything else must be a human admin session token.
  return requireMediaAdmin(env, request);
}

// ---------------------------------------------------------------- configuration

function normalizeConfig(input) {
  const model = typeof input?.model === 'string' ? input.model.trim() : '';
  return {
    enabled: booleanValue(input?.enabled, true),
    textChatEnabled: booleanValue(input?.textChatEnabled, true),
    voiceCallEnabled: booleanValue(input?.voiceCallEnabled, true),
    model: isSupportedModel(model) ? model : DEFAULT_MODEL,
    dailyRequestLimit: integerInRange(input?.dailyRequestLimit, 20, 1, 100000),
    monthlyRequestLimit: integerInRange(input?.monthlyRequestLimit, 200, 1, 1000000),
    perMinuteRequestLimit: integerInRange(input?.perMinuteRequestLimit, 5, 1, 60),
    maxVoiceDurationSeconds: integerInRange(input?.maxVoiceDurationSeconds, 300, 30, 1800),
    audioRecommendationsEnabled: booleanValue(input?.audioRecommendationsEnabled, true),
    maintenanceMode: booleanValue(input?.maintenanceMode, false),
    monthlyBudgetUsd: numberInRange(input?.monthlyBudgetUsd, 0, 0, 1000000),
    maxOutputTokens: integerInRange(input?.maxOutputTokens, 700, 128, 2048),
    requestTimeoutMs: integerInRange(input?.requestTimeoutMs, 25000, 5000, 40000),
  };
}

async function loadConfig(env) {
  try {
    const snapshot = await getDocument(env, 'aiConfig/global');
    return normalizeConfig(snapshot?.data);
  } catch (error) {
    if (error instanceof AiError) throw error;
    throw new AiError(
      'setupRequired',
      'AI_SERVER_SETUP: The AI Worker cannot reach the database yet.',
      500,
    );
  }
}

function validateConfigUpdate(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) {
    throw new AiError('invalidRequest', 'A configuration object is required.', 400);
  }
  const fields = Object.keys(input);
  if (fields.length === 0) throw new AiError('invalidRequest', 'At least one field is required.', 400);
  for (const field of fields) {
    if (!AI_CONFIG_FIELDS.includes(field)) {
      throw new AiError('invalidRequest', `Unknown AI config field: ${field}.`, 400);
    }
  }
  const updates = {};
  for (const field of AI_CONFIG_FIELDS) {
    if (!Object.prototype.hasOwnProperty.call(input, field)) continue;
    const value = input[field];
    switch (field) {
      case 'enabled':
      case 'textChatEnabled':
      case 'voiceCallEnabled':
      case 'audioRecommendationsEnabled':
      case 'maintenanceMode':
        if (typeof value !== 'boolean') throw new AiError('invalidRequest', `${field} must be true or false.`, 400);
        updates[field] = value;
        break;
      case 'model': {
        const model = typeof value === 'string' ? value.trim() : '';
        if (!isSupportedModel(model)) throw new AiError('invalidRequest', 'model is not supported.', 400);
        updates.model = model;
        break;
      }
      case 'monthlyBudgetUsd':
        if (typeof value !== 'number' || !Number.isFinite(value) || value < 0 || value > 1000000) {
          throw new AiError('invalidRequest', 'monthlyBudgetUsd is out of range.', 400);
        }
        updates.monthlyBudgetUsd = value;
        break;
      default: {
        const ranges = {
          dailyRequestLimit: [1, 100000],
          monthlyRequestLimit: [1, 1000000],
          perMinuteRequestLimit: [1, 60],
          maxVoiceDurationSeconds: [30, 1800],
          maxOutputTokens: [128, 2048],
          requestTimeoutMs: [5000, 40000],
        }[field] || [1, 100000];
        if (typeof value !== 'number' || !Number.isSafeInteger(value) || value < ranges[0] || value > ranges[1]) {
          throw new AiError('invalidRequest', `${field} is out of range.`, 400);
        }
        updates[field] = value;
      }
    }
  }
  return updates;
}

function requireAvailability(config, mode, configured) {
  if (!config.enabled) throw new AiError('disabled', 'AI_DISABLED: The AI companion is disabled.', 412);
  if (config.maintenanceMode) throw new AiError('maintenance', 'AI_MAINTENANCE: The AI companion is under maintenance.', 412);
  if (mode === 'text' && !config.textChatEnabled) {
    throw new AiError('disabled', 'AI_TEXT_DISABLED: Text chat is disabled.', 412);
  }
  if (mode === 'voice' && !config.voiceCallEnabled) {
    throw new AiError('disabled', 'AI_VOICE_DISABLED: Voice calls are disabled.', 412);
  }
  if (!configured) throw new AiError('setupRequired', 'AI_SETUP_REQUIRED: The AI key is not configured.', 412);
}

function publicReason(config, configured) {
  if (!config.enabled) return 'disabled';
  if (config.maintenanceMode) return 'maintenance';
  if (!configured) return 'setup_required';
  if (!config.textChatEnabled && !config.voiceCallEnabled) return 'disabled';
  return 'ok';
}

// ---------------------------------------------------------------- audio catalog

function isHttpsUrl(value) {
  return typeof value === 'string' && value.length <= 2048 && /^https:\/\/[^\s]+$/i.test(value);
}

async function loadAudioCatalog(env) {
  if (audioCatalogCache.expiresAt > Date.now()) return audioCatalogCache.options;
  try {
    const documents = await runQuery(env, null, {
      from: [{ collectionId: 'audioContent' }],
      where: {
        compositeFilter: {
          op: 'AND',
          filters: [fieldFilter('published', 'EQUAL', true), fieldFilter('premium', 'EQUAL', false)],
        },
      },
      limit: 60,
    });
    const options = documents
      .reduce((items, document) => {
        const data = document.data || {};
        const titleBn = data.titleBn;
        if (typeof titleBn !== 'string' || !titleBn.trim()) return items;
        if (typeof data.category !== 'string' || !AUDIO_CATEGORIES.includes(data.category)) return items;
        if (!isHttpsUrl(data.audioUrl)) return items;
        const durationSeconds = data.durationSeconds;
        if (!Number.isSafeInteger(durationSeconds) || durationSeconds <= 0) return items;
        const nameBn = titleBn.trim().slice(0, 120);
        items.push({
          id: document.id,
          titleBn: nameBn,
          titleEn:
            typeof data.titleEn === 'string' && data.titleEn.trim()
              ? data.titleEn.trim().slice(0, 120)
              : nameBn,
          category: data.category,
          durationSeconds,
        });
        return items;
      }, [])
      .slice(0, MAX_AUDIO_OPTIONS);
    audioCatalogCache = { expiresAt: Date.now() + AUDIO_CATALOG_TTL_MS, options };
    return options;
  } catch {
    return [];
  }
}

// ---------------------------------------------------------------- usage

function estimateCost(model, inputTokens, outputTokens) {
  const pricing = {
    'gemini-3.5-flash-lite': { input: 0.1, output: 0.4 },
    'gemini-2.5-flash-lite': { input: 0.1, output: 0.4 },
    'gemini-2.5-flash': { input: 0.3, output: 2.5 },
  }[model];
  if (!pricing) return 0;
  return rounded((inputTokens * pricing.input + outputTokens * pricing.output) / 1000000);
}

async function reserveRequest(env, uid, config, mode) {
  const now = new Date();
  const minuteKey = now.toISOString().slice(0, 16);
  const dayKey = now.toISOString().slice(0, 10);
  const monthKey = now.toISOString().slice(0, 7);
  const [usageSnapshot, metricsSnapshot] = await Promise.all([
    getDocument(env, `aiUsage/${uid}`),
    getDocument(env, 'aiMetrics/global'),
  ]);
  const usage = usageSnapshot?.data || {};
  const metrics = metricsSnapshot?.data || {};
  const minuteRequests = usage.minuteKey === minuteKey ? counter(usage, 'minuteRequests') : 0;
  const dailyRequests = usage.dayKey === dayKey ? counter(usage, 'dailyRequests') : 0;
  const monthlyRequests = usage.monthKey === monthKey ? counter(usage, 'monthlyRequests') : 0;
  const sameDay = metrics.dayKey === dayKey;
  const sameMonth = metrics.monthKey === monthKey;
  const monthlyCost = sameMonth ? amount(metrics, 'monthlyEstimatedCostUsd') : 0;

  if (minuteRequests >= config.perMinuteRequestLimit) {
    throw new AiError('rateLimited', 'AI_RATE_LIMIT: Please wait a moment before asking again.', 429);
  }
  if (dailyRequests >= config.dailyRequestLimit) {
    throw new AiError('rateLimited', 'AI_DAILY_LIMIT: The daily AI limit has been reached.', 429);
  }
  if (monthlyRequests >= config.monthlyRequestLimit) {
    throw new AiError('rateLimited', 'AI_MONTHLY_LIMIT: The monthly AI limit has been reached.', 429);
  }
  if (config.monthlyBudgetUsd > 0 && monthlyCost >= config.monthlyBudgetUsd) {
    throw new AiError('rateLimited', 'AI_BUDGET_LIMIT: The monthly AI budget estimate has been reached.', 429);
  }

  const timestamp = new Date();
  await commitWithIncrements(env, [
    {
      path: `aiUsage/${uid}`,
      data: {
        userId: uid,
        minuteKey,
        dayKey,
        monthKey,
        minuteRequests: minuteRequests + 1,
        dailyRequests: dailyRequests + 1,
        monthlyRequests: monthlyRequests + 1,
        updatedAt: timestamp,
      },
      increments: { totalRequests: 1 },
    },
    {
      path: 'aiMetrics/global',
      data: {
        dayKey,
        monthKey,
        dailyRequests: (sameDay ? counter(metrics, 'dailyRequests') : 0) + 1,
        monthlyRequests: (sameMonth ? counter(metrics, 'monthlyRequests') : 0) + 1,
        totalTextRequests: counter(metrics, 'totalTextRequests') + (mode === 'text' ? 1 : 0),
        totalVoiceRequests: counter(metrics, 'totalVoiceRequests') + (mode === 'voice' ? 1 : 0),
        monthlyVoiceSeconds: sameMonth ? counter(metrics, 'monthlyVoiceSeconds') : 0,
        monthlyInputTokens: sameMonth ? counter(metrics, 'monthlyInputTokens') : 0,
        monthlyOutputTokens: sameMonth ? counter(metrics, 'monthlyOutputTokens') : 0,
        monthlyTokens: sameMonth ? counter(metrics, 'monthlyTokens') : 0,
        monthlyEstimatedCostUsd: monthlyCost,
        updatedAt: timestamp,
      },
    },
  ]);
  return { dayKey, monthKey, dailyRequests: dailyRequests + 1, monthlyRequests: monthlyRequests + 1 };
}

async function recordSuccess(env, uid, model, result) {
  const monthKey = isoNow().slice(0, 7);
  const cost = estimateCost(model, result.inputTokens, result.outputTokens);
  const metricsSnapshot = await getDocument(env, 'aiMetrics/global');
  const metrics = metricsSnapshot?.data || {};
  const sameMonth = metrics.monthKey === monthKey;
  const monthlyInput = (sameMonth ? counter(metrics, 'monthlyInputTokens') : 0) + result.inputTokens;
  const monthlyOutput = (sameMonth ? counter(metrics, 'monthlyOutputTokens') : 0) + result.outputTokens;
  await commitWithIncrements(env, [
    {
      path: 'aiMetrics/global',
      data: {
        monthKey,
        totalInputTokens: counter(metrics, 'totalInputTokens') + result.inputTokens,
        totalOutputTokens: counter(metrics, 'totalOutputTokens') + result.outputTokens,
        totalTokens: counter(metrics, 'totalTokens') + result.inputTokens + result.outputTokens,
        monthlyInputTokens: monthlyInput,
        monthlyOutputTokens: monthlyOutput,
        monthlyTokens: monthlyInput + monthlyOutput,
        estimatedCostUsd: rounded(amount(metrics, 'estimatedCostUsd') + cost),
        monthlyEstimatedCostUsd: rounded(
          (sameMonth ? amount(metrics, 'monthlyEstimatedCostUsd') : 0) + cost,
        ),
        updatedAt: new Date(),
      },
    },
    {
      path: `aiUsage/${uid}`,
      data: { updatedAt: new Date() },
      increments: { totalInputTokens: result.inputTokens, totalOutputTokens: result.outputTokens },
    },
  ]);
}

async function recordError(env, code, model, mode) {
  const safeCode = Object.prototype.hasOwnProperty.call(AI_ERROR_MESSAGES, code)
    ? code
    : 'AI_PROVIDER_UNAVAILABLE';
  try {
    await patchDocument(env, `aiErrors/${newId()}`, {
      code: safeCode,
      model: isSupportedModel(model) ? model : 'unknown',
      mode,
      createdAt: new Date(),
    });
  } catch {
    // Error history is best effort only.
  }
}

function errorCode(error) {
  if (error instanceof AiError) {
    const candidate = error.message.split(':')[0];
    if (Object.prototype.hasOwnProperty.call(AI_ERROR_MESSAGES, candidate)) return candidate;
  }
  return 'AI_PROVIDER_UNAVAILABLE';
}

// ---------------------------------------------------------------- handlers

async function statusHandler(env, request) {
  await verifyIdToken(env, request);
  const config = await loadConfig(env);
  const configured = apiKey(env).length > 0;
  return {
    configured,
    enabled: config.enabled,
    textChatEnabled: config.textChatEnabled,
    voiceCallEnabled: config.voiceCallEnabled,
    maintenanceMode: config.maintenanceMode,
    audioRecommendationsEnabled: config.audioRecommendationsEnabled,
    maxVoiceDurationSeconds: config.maxVoiceDurationSeconds,
    model: config.model,
    reason: publicReason(config, configured),
  };
}

async function historyFor(env, conversationId) {
  const documents = await runQuery(env, `aiConversations/${conversationId}`, {
    from: [{ collectionId: 'messages' }],
    orderBy: [{ field: { fieldPath: 'createdAt' }, direction: 'DESCENDING' }],
    limit: MAX_HISTORY_MESSAGES,
  });
  return documents.reverse().reduce((history, document) => {
    const data = document.data || {};
    if (typeof data.content !== 'string' || !data.content.trim()) return history;
    if (data.role === 'user') history.push({ role: 'user', parts: [{ text: data.content }] });
    else if (data.role === 'assistant') history.push({ role: 'model', parts: [{ text: data.content }] });
    return history;
  }, []);
}

async function chatHandler(env, request) {
  const user = await verifyIdToken(env, request);
  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') throw new AiError('invalidRequest', 'A request body is required.', 400);
  const message = requiredString(body.message, 'message', 4000);
  const mode = body.mode === undefined ? 'text' : body.mode;
  if (mode !== 'text' && mode !== 'voice') throw new AiError('invalidRequest', "mode must be 'text' or 'voice'.", 400);
  const conversationId =
    body.conversationId === undefined || body.conversationId === null || body.conversationId === ''
      ? undefined
      : requiredId(body.conversationId, 'conversationId');

  const config = await loadConfig(env);
  const key = apiKey(env);
  try {
    requireAvailability(config, mode, key.length > 0);
  } catch (error) {
    if (errorCode(error) === 'AI_SETUP_REQUIRED') await recordError(env, 'AI_SETUP_REQUIRED', config.model, mode);
    throw error;
  }

  const isNew = conversationId === undefined;
  if (!isNew) {
    const snapshot = await getDocument(env, `aiConversations/${conversationId}`);
    if (!snapshot || snapshot.data.userId !== user.uid) {
      throw new AiError('notFound', 'Conversation not found.', 404);
    }
  }

  const reservation = await reserveRequest(env, user.uid, config, mode);
  const history = isNew ? [] : await historyFor(env, conversationId);
  const audioOptions = config.audioRecommendationsEnabled ? await loadAudioCatalog(env) : [];

  let result;
  try {
    result = await requestGemini(
      key,
      config.model,
      config,
      [...history, { role: 'user', parts: [{ text: message }] }],
      audioOptions,
      languageDirective(message),
    );
  } catch (error) {
    await recordError(env, errorCode(error), config.model, mode);
    throw error;
  }
  await recordSuccess(env, user.uid, config.model, result);

  const recommended = result.audioId
    ? audioOptions.find((option) => option.id === result.audioId) || null
    : null;
  const targetId = isNew ? newId() : conversationId;
  const timestamp = new Date();
  const userMessageId = newId();
  const assistantMessageId = newId();
  const conversationData = {
    userId: user.uid,
    updatedAt: timestamp,
    lastMessageAt: timestamp,
    model: config.model,
  };
  if (isNew) {
    Object.assign(conversationData, {
      title: message.slice(0, 80),
      createdAt: timestamp,
      messageCount: 2,
    });
  }
  await commitWithIncrements(env, [
    {
      path: `aiConversations/${targetId}`,
      data: conversationData,
      increments: isNew ? {} : { messageCount: 2 },
    },
    {
      path: `aiConversations/${targetId}/messages/${userMessageId}`,
      data: { userId: user.uid, role: 'user', content: message, createdAt: timestamp },
    },
    {
      path: `aiConversations/${targetId}/messages/${assistantMessageId}`,
      data: {
        userId: user.uid,
        role: 'assistant',
        content: result.text,
        createdAt: new Date(),
        model: config.model,
        ...(recommended ? { audioId: recommended.id, audioCategory: recommended.category } : {}),
      },
    },
  ]);

  return {
    conversationId: targetId,
    messageId: assistantMessageId,
    reply: result.text,
    model: config.model,
    audio: recommended ? { id: recommended.id, category: recommended.category } : null,
    usage: {
      dailyRequests: reservation.dailyRequests,
      dailyLimit: config.dailyRequestLimit,
      monthlyRequests: reservation.monthlyRequests,
      monthlyLimit: config.monthlyRequestLimit,
    },
  };
}

async function voiceStartHandler(env, request) {
  const user = await verifyIdToken(env, request);
  const config = await loadConfig(env);
  const key = apiKey(env);
  try {
    requireAvailability(config, 'voice', key.length > 0);
  } catch (error) {
    if (errorCode(error) === 'AI_SETUP_REQUIRED') await recordError(env, 'AI_SETUP_REQUIRED', config.model, 'voice');
    throw error;
  }
  if (config.monthlyBudgetUsd > 0) {
    const metrics = (await getDocument(env, 'aiMetrics/global'))?.data || {};
    const monthKey = isoNow().slice(0, 7);
    const monthlyCost = metrics.monthKey === monthKey ? amount(metrics, 'monthlyEstimatedCostUsd') : 0;
    if (monthlyCost >= config.monthlyBudgetUsd) {
      throw new AiError('rateLimited', 'AI_BUDGET_LIMIT: The monthly AI budget estimate has been reached.', 429);
    }
  }
  const callId = newId();
  const timestamp = new Date();
  await patchDocument(env, `aiVoiceCalls/${callId}`, {
    userId: user.uid,
    status: 'active',
    model: config.model,
    maxVoiceDurationSeconds: config.maxVoiceDurationSeconds,
    startedAt: timestamp,
    createdAt: timestamp,
  });
  return { callId, maxVoiceDurationSeconds: config.maxVoiceDurationSeconds };
}

async function voiceFinishHandler(env, request) {
  const user = await verifyIdToken(env, request);
  const body = await request.json().catch(() => null);
  const callId = requiredId(body?.callId, 'callId');
  const snapshot = await getDocument(env, `aiVoiceCalls/${callId}`);
  const call = snapshot?.data;
  if (!call || call.userId !== user.uid) throw new AiError('notFound', 'Voice call not found.', 404);
  if (call.status !== 'active') {
    throw new AiError('invalidRequest', 'AI_VOICE_CALL_ALREADY_FINISHED', 412);
  }
  const startedAtMs = Date.parse(call.startedAt);
  if (!Number.isFinite(startedAtMs)) throw new AiError('unknown', 'AI_VOICE_CALL_INVALID', 500);

  const maxVoiceDurationSeconds = integerInRange(call.maxVoiceDurationSeconds, 300, 30, 1800);
  const elapsedSeconds = Math.max(0, Math.ceil((Date.now() - startedAtMs) / 1000));
  const durationSeconds = Math.min(elapsedSeconds, maxVoiceDurationSeconds + VOICE_DURATION_GRACE_SECONDS);
  const monthKey = isoNow().slice(0, 7);
  const metrics = (await getDocument(env, 'aiMetrics/global'))?.data || {};
  const sameMonth = metrics.monthKey === monthKey;
  await commitWithIncrements(env, [
    {
      path: 'aiMetrics/global',
      data: {
        monthKey,
        totalVoiceSeconds: counter(metrics, 'totalVoiceSeconds') + durationSeconds,
        monthlyVoiceSeconds: (sameMonth ? counter(metrics, 'monthlyVoiceSeconds') : 0) + durationSeconds,
        ...(sameMonth
          ? {}
          : {
              monthlyRequests: 0,
              monthlyInputTokens: 0,
              monthlyOutputTokens: 0,
              monthlyTokens: 0,
              monthlyEstimatedCostUsd: 0,
            }),
        updatedAt: new Date(),
      },
    },
    {
      path: `aiVoiceCalls/${callId}`,
      data: {
        status: 'finished',
        finishedAt: new Date(),
        elapsedSeconds,
        durationSeconds,
      },
    },
  ]);
  return { success: true, callId, durationSeconds };
}

function connectionSummary(data) {
  const status =
    data?.status === 'connected' || data?.status === 'setup_required' || data?.status === 'error'
      ? data.status
      : 'untested';
  const code =
    typeof data?.code === 'string' && Object.prototype.hasOwnProperty.call(AI_ERROR_MESSAGES, data.code)
      ? data.code
      : '';
  const message =
    status === 'untested'
      ? 'The AI connection has not been tested yet.'
      : status === 'connected'
        ? 'The AI connection succeeded.'
        : AI_ERROR_MESSAGES[code] || 'The AI connection test failed.';
  return {
    status,
    message,
    testedAt: status === 'untested' ? null : data?.testedAt || null,
  };
}

async function adminDashboard(env) {
  const [configSnapshot, adminSnapshot, metricsSnapshot, errors] = await Promise.all([
    getDocument(env, 'aiConfig/global'),
    getDocument(env, 'aiAdminState/global'),
    getDocument(env, 'aiMetrics/global'),
    runQuery(env, null, {
      from: [{ collectionId: 'aiErrors' }],
      orderBy: [{ field: { fieldPath: 'createdAt' }, direction: 'DESCENDING' }],
      limit: 10,
    }),
  ]);
  const config = normalizeConfig(configSnapshot?.data);
  const metrics = metricsSnapshot?.data || {};
  const dayKey = isoNow().slice(0, 10);
  const monthKey = isoNow().slice(0, 7);
  const monthlyEstimatedCostUsd = metrics.monthKey === monthKey ? rounded(amount(metrics, 'monthlyEstimatedCostUsd')) : 0;
  return {
    config,
    hasApiKey: apiKey(env).length > 0,
    connection: connectionSummary(adminSnapshot?.data),
    supportedModels: [...SUPPORTED_GEMINI_MODELS],
    usage: {
      totalTextRequests: counter(metrics, 'totalTextRequests'),
      totalVoiceRequests: counter(metrics, 'totalVoiceRequests'),
      totalVoiceSeconds: counter(metrics, 'totalVoiceSeconds'),
      estimatedCostUsd: rounded(amount(metrics, 'estimatedCostUsd')),
      dailyRequests: metrics.dayKey === dayKey ? counter(metrics, 'dailyRequests') : 0,
      monthlyRequests: metrics.monthKey === monthKey ? counter(metrics, 'monthlyRequests') : 0,
      monthlyEstimatedCostUsd,
      remainingBudgetUsd:
        config.monthlyBudgetUsd > 0 ? rounded(Math.max(0, config.monthlyBudgetUsd - monthlyEstimatedCostUsd)) : null,
    },
    recentErrors: (errors || []).map((document) => {
      const data = document.data || {};
      const code =
        typeof data.code === 'string' && Object.prototype.hasOwnProperty.call(AI_ERROR_MESSAGES, data.code)
          ? data.code
          : 'AI_PROVIDER_UNAVAILABLE';
      return {
        code,
        message: AI_ERROR_MESSAGES[code],
        model: isSupportedModel(data.model) ? data.model : 'unknown',
        mode: data.mode === 'text' || data.mode === 'voice' || data.mode === 'test' ? data.mode : 'unknown',
        createdAt: typeof data.createdAt === 'string' ? data.createdAt : null,
      };
    }),
  };
}

async function saveConnection(env, status, code) {
  await patchDocument(env, 'aiAdminState/global', {
    status,
    code: status === 'connected' ? '' : code,
    message: status === 'connected' ? 'The AI connection succeeded.' : AI_ERROR_MESSAGES[code] || '',
    testedAt: new Date(),
  });
}

async function adminConfigHandler(env, request) {
  const user = await requireAdmin(env, request);
  const body = await request.json().catch(() => null);
  const updates = validateConfigUpdate(body);
  await patchDocument(env, 'aiConfig/global', {
    ...updates,
    updatedAt: new Date(),
    updatedBy: user.uid,
  });
  return adminDashboard(env);
}

async function adminTestHandler(env, request) {
  await requireAdmin(env, request);
  const config = await loadConfig(env);
  const key = apiKey(env);
  if (!key) {
    await saveConnection(env, 'setup_required', 'AI_SETUP_REQUIRED');
    await recordError(env, 'AI_SETUP_REQUIRED', config.model, 'test');
    throw new AiError('setupRequired', 'AI_SETUP_REQUIRED: The AI key is not configured on the server.', 412);
  }
  const startedAt = Date.now();
  try {
    await requestGemini(key, config.model, { ...config, maxOutputTokens: 8 }, [
      { role: 'user', parts: [{ text: 'Reply with OK.' }] },
    ]);
    const latencyMs = Date.now() - startedAt;
    await saveConnection(env, 'connected', '');
    return { success: true, status: 'connected', model: config.model, latencyMs };
  } catch (error) {
    const code = errorCode(error);
    const setupRequired = ['AI_SETUP_REQUIRED', 'AI_PROVIDER_AUTH', 'AI_MODEL_UNAVAILABLE', 'AI_MODEL_CONFIGURATION_INVALID'].includes(code);
    await saveConnection(env, setupRequired ? 'setup_required' : 'error', code);
    await recordError(env, code, config.model, 'test');
    throw error;
  }
}

// ---------------------------------------------------------------- router

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    const url = new URL(request.url);
    const route = `${request.method} ${url.pathname.replace(/\/+$/, '')}`;
    try {
      switch (route) {
        case 'GET /':
        case 'GET /health':
          return json({ status: 'ok', service: 'relaxmet-ai', version: 1 });
        case 'GET /v1/push/health': {
          // Tells the team whether the appointment sweep is running. It holds
          // timestamps and counters only, so it is safe to publish.
          if (!env.MEDIA) return json({ lastSweepAt: null });
          const [lastSweepAt, lastAttemptAt, lastError, lastResult] = await Promise.all([
            env.MEDIA.get('health/push-sweep'),
            env.MEDIA.get('health/push-sweep-attempt'),
            env.MEDIA.get('health/push-sweep-error'),
            env.MEDIA.get('health/push-sweep-result'),
          ]);
          let result = null;
          try {
            result = lastResult ? JSON.parse(lastResult) : null;
          } catch {
            result = null;
          }
          return json({ lastSweepAt, lastAttemptAt, lastError, result });
        }
        case 'POST /v1/ai/status':
          return json(await statusHandler(env, request));
        case 'POST /v1/ai/chat':
          return json(await chatHandler(env, request));
        case 'POST /v1/ai/voice/start':
          return json(await voiceStartHandler(env, request));
        case 'POST /v1/ai/voice/finish':
          return json(await voiceFinishHandler(env, request));
        case 'POST /v1/audio/episode': {
          const user = await verifyIdToken(env, request);
          const body = await request.json().catch(() => null);
          return json(await resolveEpisodeAccess(env, user, body));
        }
        case 'GET /v1/audio/stream':
          return await buildStreamResponse(env, url);
        // ---------------------------------------------------- Content Studio media
        case 'POST /v1/media/upload': {
          const scope = (url.searchParams.get('scope') || '').trim();
          const user = await requireMediaAdmin(env, request, {
            allowPharmacy: scope === 'medicines',
          });
          return json(await uploadMedia(env, request, user, url));
        }
        case 'POST /v1/media/premium-audio': {
          const user = await requireMediaAdmin(env, request);
          const episodeId = (url.searchParams.get('episodeId') || '').trim();
          if (!/^[A-Za-z0-9_-]{1,140}$/.test(episodeId)) {
            throw new AiError('invalidRequest', 'A valid episodeId is required.', 400);
          }
          const result = await storePremiumAudio(env, request, user, url, {
            async readAssetKey() {
              const existing = await getDocument(env, `audioEpisodeAssets/${episodeId}`).catch(() => null);
              return typeof existing?.data?.assetKey === 'string' ? existing.data.assetKey : '';
            },
            async commit(data) {
              await patchDocument(env, `audioEpisodeAssets/${episodeId}`, data);
            },
          });
          return json(result);
        }
        case 'POST /v1/media/delete': {
          const body = await request.json().catch(() => null);
          const key = typeof body?.key === 'string' ? body.key.trim() : '';
          await requireMediaAdmin(env, request, {
            allowPharmacy: key.startsWith('media/public/medicines/'),
          });
          return json(await deleteMedia(env, request, key));
        }
        case 'POST /v1/media/list': {
          await requireMediaAdmin(env, request);
          return json(await listMedia(env, request));
        }
        case 'GET /v1/media/file':
          return await serveMedia(env, request, url);
        // ---------------------------------------------------- Doctor APK releases
        case 'POST /v1/doctor-app/upload': {
          const user = await requireReleasePublisher(env, request);
          return json(await storeDoctorApk(env, request, user, url));
        }
        case 'GET /v1/doctor-app/download':
        case 'HEAD /v1/doctor-app/download':
          return await serveDoctorApk(env, request, url);
        // ------------------------------------------------- Appointment push (FCM)
        case 'POST /v1/push/sweep': {
          await requireMediaAdmin(env, request);
          return json(await sweepAppointmentNotifications(env));
        }
        case 'POST /v1/push/appointment': {
          await requireMediaAdmin(env, request);
          const body = await request.json().catch(() => null);
          const appointmentId =
            typeof body?.appointmentId === 'string' ? body.appointmentId.trim() : '';
          if (!appointmentId) {
            return json({ error: { code: 'PUSH_BAD_REQUEST', message: 'appointmentId is required.' } }, 400);
          }
          return json(await pushAppointmentToDoctor(env, appointmentId));
        }
        case 'POST /v1/push/test': {
          await requireMediaAdmin(env, request);
          const body = await request.json().catch(() => null);
          const userId = typeof body?.userId === 'string' ? body.userId.trim() : '';
          if (!userId) {
            return json({ error: { code: 'PUSH_BAD_REQUEST', message: 'userId is required.' } }, 400);
          }
          return json(
            await pushTestToUser(
              env,
              userId,
              typeof body?.title === 'string' ? body.title : 'RelaxMet Doctor',
              typeof body?.body === 'string' ? body.body : 'পরীক্ষামূলক নোটিফিকেশন',
            ),
          );
        }
        case 'POST /v1/ai/admin/dashboard':
          await requireAdmin(env, request);
          return json(await adminDashboard(env));
        case 'POST /v1/ai/admin/config':
          return json(await adminConfigHandler(env, request));
        case 'POST /v1/ai/admin/test':
          return json(await adminTestHandler(env, request));
        default:
          return json({ error: { code: 'AI_NOT_FOUND', kind: 'unknown', message: 'Unknown endpoint.' } }, 404);
      }
    } catch (error) {
      return fail(error);
    }
  },

  // Every two minutes: push any appointment whose state changed since the last
  // sweep. This is the Cloud Functions replacement on the free plan.
  async scheduled(event, env, ctx) {
    ctx.waitUntil(
      (async () => {
        if (!env.MEDIA) return;
        // Proof that the schedule fires, plus the outcome, readable through
        // GET /v1/push/health.
        await env.MEDIA.put('health/push-sweep-attempt', new Date().toISOString()).catch(
          () => {},
        );
        try {
          const result = await sweepAppointmentNotifications(env);
          await env.MEDIA.put('health/push-sweep', new Date().toISOString()).catch(() => {});
          await env.MEDIA.put('health/push-sweep-result', JSON.stringify(result)).catch(
            () => {},
          );
          await env.MEDIA.delete('health/push-sweep-error').catch(() => {});
        } catch (error) {
          console.error('appointment notification sweep failed', error?.message || error);
          await env.MEDIA.put(
            'health/push-sweep-error',
            String(error?.stack || error?.message || error).slice(0, 500),
          ).catch(() => {});
        }
      })(),
    );
  },
};
