const assert = require("node:assert/strict");
const { test } = require("node:test");
const {
  AUDIO_CATEGORIES,
  SUPPORTED_GEMINI_MODELS,
  normalizeAiConfig,
  parseStructuredReply,
  validateAiConfigUpdate,
  validateAiRequest,
  validateAiVoiceCallFinishRequest,
} = require("../lib/ai.js");

test("AI request validation trims text and accepts an optional conversation ID", () => {
  assert.deepEqual(validateAiRequest({ message: "  আমি ভালো নই  ", conversationId: "chat_1" }), {
    message: "আমি ভালো নই",
    conversationId: "chat_1",
    mode: "text",
  });
  assert.equal(validateAiRequest({ message: "Hello" }).conversationId, undefined);
  assert.equal(validateAiRequest({ message: "Hello", mode: "voice" }).mode, "voice");
});

test("AI request validation rejects empty, oversized, and malformed input", () => {
  for (const input of [
    null,
    [],
    {},
    { message: "" },
    { message: "   " },
    { message: "x".repeat(4001) },
    { message: "Hello", conversationId: "bad/id" },
    { message: "Hello", mode: "video" },
    { message: "Hello", mode: null },
  ]) {
    assert.throws(() => validateAiRequest(input), (error) => error.code === "invalid-argument");
  }
});

test("AI configuration uses bounded defaults and valid overrides", () => {
  const defaults = {
    enabled: true,
    textChatEnabled: true,
    voiceCallEnabled: true,
    model: "gemini-2.5-flash-lite",
    dailyRequestLimit: 20,
    monthlyRequestLimit: 200,
    perMinuteRequestLimit: 5,
    maxVoiceDurationSeconds: 300,
    audioRecommendationsEnabled: true,
    maintenanceMode: false,
    monthlyBudgetUsd: 0,
    maxOutputTokens: 700,
    requestTimeoutMs: 25000,
  };
  assert.deepEqual(normalizeAiConfig(), defaults);
  assert.deepEqual(normalizeAiConfig({
    enabled: false,
    textChatEnabled: false,
    voiceCallEnabled: false,
    model: "gemini-2.5-flash",
    dailyRequestLimit: 50,
    monthlyRequestLimit: 500,
    perMinuteRequestLimit: 8,
    maxVoiceDurationSeconds: 600,
    audioRecommendationsEnabled: false,
    maintenanceMode: true,
    monthlyBudgetUsd: 12.5,
    maxOutputTokens: 900,
    requestTimeoutMs: 20000,
  }), {
    enabled: false,
    textChatEnabled: false,
    voiceCallEnabled: false,
    model: "gemini-2.5-flash",
    dailyRequestLimit: 50,
    monthlyRequestLimit: 500,
    perMinuteRequestLimit: 8,
    maxVoiceDurationSeconds: 600,
    audioRecommendationsEnabled: false,
    maintenanceMode: true,
    monthlyBudgetUsd: 12.5,
    maxOutputTokens: 900,
    requestTimeoutMs: 20000,
  });
  assert.equal(normalizeAiConfig({ dailyRequestLimit: 0 }).dailyRequestLimit, 20);
  assert.equal(normalizeAiConfig({ monthlyRequestLimit: -1 }).monthlyRequestLimit, 200);
  assert.equal(normalizeAiConfig({ perMinuteRequestLimit: 500 }).perMinuteRequestLimit, 5);
  assert.equal(normalizeAiConfig({ maxVoiceDurationSeconds: 29 }).maxVoiceDurationSeconds, 300);
  assert.equal(normalizeAiConfig({ maxVoiceDurationSeconds: 1801 }).maxVoiceDurationSeconds, 300);
  assert.equal(normalizeAiConfig({ monthlyBudgetUsd: -1 }).monthlyBudgetUsd, 0);
  assert.equal(normalizeAiConfig({ monthlyBudgetUsd: Infinity }).monthlyBudgetUsd, 0);
  assert.equal(normalizeAiConfig({ maxOutputTokens: 127 }).maxOutputTokens, 700);
  assert.equal(normalizeAiConfig({ requestTimeoutMs: 40001 }).requestTimeoutMs, 25000);
});

test("only explicitly supported Gemini models are accepted", () => {
  assert.deepEqual([...SUPPORTED_GEMINI_MODELS], [
    "gemini-3.5-flash-lite",
    "gemini-2.5-flash-lite",
    "gemini-2.5-flash",
  ]);
  for (const model of SUPPORTED_GEMINI_MODELS) {
    assert.equal(normalizeAiConfig({ model }).model, model);
    assert.deepEqual(validateAiConfigUpdate({ model }), { model });
  }
  assert.equal(normalizeAiConfig({ model: "gemini-pro" }).model, "gemini-2.5-flash-lite");
  assert.throws(
    () => validateAiConfigUpdate({ model: "gemini-pro" }),
    (error) => error.code === "invalid-argument",
  );
});

test("admin config updates allow partial values but reject malformed or unknown fields", () => {
  assert.deepEqual(validateAiConfigUpdate({
    enabled: false,
    voiceCallEnabled: true,
    maxVoiceDurationSeconds: 1800,
    monthlyBudgetUsd: 0,
    requestTimeoutMs: 5000,
  }), {
    enabled: false,
    voiceCallEnabled: true,
    maxVoiceDurationSeconds: 1800,
    monthlyBudgetUsd: 0,
    requestTimeoutMs: 5000,
  });
  for (const input of [
    null,
    [],
    {},
    { enabled: "false" },
    { maintenanceMode: 0 },
    { dailyRequestLimit: 0 },
    { monthlyRequestLimit: 1000001 },
    { perMinuteRequestLimit: 61 },
    { maxVoiceDurationSeconds: 29 },
    { maxVoiceDurationSeconds: 1801 },
    { monthlyBudgetUsd: -0.01 },
    { monthlyBudgetUsd: NaN },
    { maxOutputTokens: 2049 },
    { requestTimeoutMs: 4999 },
    { apiKey: "not-a-real-key" },
  ]) {
    assert.throws(
      () => validateAiConfigUpdate(input),
      (error) => error.code === "invalid-argument",
    );
  }
});

test("structured replies accept only catalog audio ids", () => {
  const allowed = new Set(["sleep_track_1"]);
  assert.deepEqual(
    parseStructuredReply(
      '{"reply":"চলুন শ্বাস নিই।","audioId":"sleep_track_1"}',
      allowed,
    ),
    { reply: "চলুন শ্বাস নিই।", audioId: "sleep_track_1" },
  );
  assert.deepEqual(
    parseStructuredReply(
      '```json\n{"reply":"Hello","audioId":"invented_track"}\n```',
      allowed,
    ),
    { reply: "Hello", audioId: "" },
  );
  assert.deepEqual(
    parseStructuredReply("Just a plain answer.", allowed),
    { reply: "Just a plain answer.", audioId: "" },
  );
  assert.deepEqual(
    parseStructuredReply('{"reply":"Line\\nbreak","audioId":""}', allowed),
    { reply: "Line\nbreak", audioId: "" },
  );
  assert.throws(
    () => parseStructuredReply("{not json at all", allowed),
    (error) => error.code === "failed-precondition",
  );
});

test("audio categories match the existing RelaxMet library", () => {
  assert.deepEqual([...AUDIO_CATEGORIES], [
    "motivation",
    "sleep",
    "relaxation",
    "focus",
    "overthinking",
  ]);
});

test("voice call finish validation requires a valid call ID", () => {
  assert.deepEqual(validateAiVoiceCallFinishRequest({ callId: "call_123" }), {
    callId: "call_123",
  });
  for (const input of [null, {}, { callId: "bad/id" }, { callId: "" }]) {
    assert.throws(
      () => validateAiVoiceCallFinishRequest(input),
      (error) => error.code === "invalid-argument",
    );
  }
});
