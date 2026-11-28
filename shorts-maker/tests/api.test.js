// 키 없이도 돌릴 수 있는 기본 검사예요: 입력 확인과 에러 응답 형식을 봐요.
import { test } from "node:test";
import assert from "node:assert/strict";

delete process.env.ANTHROPIC_API_KEY;
delete process.env.OPENAI_API_KEY;
delete process.env.CLOUDFLARE_ACCOUNT_ID;
delete process.env.CLOUDFLARE_API_TOKEN;
delete process.env.GOOGLE_TTS_API_KEY;
delete process.env.FISH_API_KEY;
const { makeAngles } = await import("../api/angles.js");
const { makeScript } = await import("../api/script.js");
const { makeImage } = await import("../api/image.js");
const health = (await import("../api/health.js")).default;
const angles = (await import("../api/angles.js")).default;

function fakeRes() {
  const r = { code: 0, body: null };
  r.status = (c) => { r.code = c; return r; };
  r.json = (b) => { r.body = b; return r; };
  return r;
}

test("health는 키 값 없이 연결 여부만 알려준다", () => {
  const res = fakeRes();
  health({}, res);
  assert.deepEqual(res.body, { ai: false, image: false, voice: false, voices: [] });
});

test("빈 주제는 400", async () => {
  await assert.rejects(makeAngles({ topic: "  " }), (e) => e.status === 400);
});

test("키가 없으면 503과 이유를 알려준다", async () => {
  await assert.rejects(makeAngles({ topic: "자취 요리" }), (e) => e.status === 503);
  await assert.rejects(makeScript({ topic: "자취 요리", angle: "5분 요리", seconds: 30, scenes: 4 }), (e) => e.status === 503);
  await assert.rejects(makeImage({ prompt: "a kitchen", style: "photo" }), (e) => e.status === 503);
});

test("대본은 주제와 방향이 있어야 한다", async () => {
  await assert.rejects(makeScript({ topic: "자취 요리" }), (e) => e.status === 400);
});

test("핸들러는 POST만 받고 에러를 JSON으로 돌려준다", async () => {
  const r1 = fakeRes();
  await angles({ method: "GET" }, r1);
  assert.equal(r1.code, 405);
  const r2 = fakeRes();
  await angles({ method: "POST", body: { topic: "" } }, r2);
  assert.equal(r2.code, 400);
  assert.match(r2.body.error, /주제/);
});

test("Cloudflare가 설정되면 그 그림을 data URL로 돌려준다", async () => {
  process.env.CLOUDFLARE_ACCOUNT_ID = "acc";
  process.env.CLOUDFLARE_API_TOKEN = "tok";
  const realFetch = globalThis.fetch;
  let called;
  globalThis.fetch = async (url, opts) => {
    called = { url, auth: opts.headers.authorization, body: JSON.parse(opts.body) };
    return new Response(JSON.stringify({ success: true, result: { image: "QUJD" } }), { status: 200 });
  };
  try {
    const r = await makeImage({ prompt: "a cat on a sofa", style: "사진" });
    assert.equal(r.image, "data:image/jpeg;base64,QUJD");
    assert.match(called.url, /accounts\/acc\/ai\/run\/@cf\//);
    assert.equal(called.auth, "Bearer tok");
    assert.match(called.body.prompt, /a cat on a sofa/);
    const res = fakeRes();
    health({}, res);
    assert.equal(res.body.image, true);
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.CLOUDFLARE_ACCOUNT_ID;
    delete process.env.CLOUDFLARE_API_TOKEN;
  }
});

test("Cloudflare 무료량이 끝나면 429로 알려준다", async () => {
  process.env.CLOUDFLARE_ACCOUNT_ID = "acc";
  process.env.CLOUDFLARE_API_TOKEN = "tok";
  const realFetch = globalThis.fetch;
  globalThis.fetch = async () => new Response(JSON.stringify({ success: false, errors: [{ message: "daily free allocation of neurons exceeded" }] }), { status: 429 });
  try {
    await assert.rejects(makeImage({ prompt: "x", style: "y" }), (e) => e.status === 429);
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.CLOUDFLARE_ACCOUNT_ID;
    delete process.env.CLOUDFLARE_API_TOKEN;
  }
});

test("검색 결과가 섞여도 마지막 글 블록의 JSON을 읽는다", async () => {
  process.env.ANTHROPIC_API_KEY = "test";
  const mod = await import("../api/_claude.js");
  const calls = [];
  // 첫 응답은 pause_turn, 두 번째 응답은 설명 글 + JSON 글
  const fake = {
    beta: { messages: { create: async (p) => {
      calls.push(p);
      if (calls.length === 1) return { stop_reason: "pause_turn", content: [{ type: "server_tool_use", id: "x", name: "web_search", input: {} }] };
      return { stop_reason: "end_turn", content: [{ type: "text", text: "검색해 봤어요" }, { type: "text", text: '{"ok":true}' }] };
    } } },
  };
  mod.__setClientForTest(fake);
  try {
    const out = await mod.askJson({ system: "s", prompt: "p", schema: { type: "object" }, search: true });
    assert.deepEqual(out, { ok: true });
    assert.equal(calls.length, 2);
    assert.equal(calls[0].tools[0].name, "web_search");
    assert.equal(calls[1].messages.at(-1).role, "assistant");
  } finally {
    mod.__setClientForTest(undefined);
    delete process.env.ANTHROPIC_API_KEY;
  }
});

test("search가 꺼져 있으면 도구를 보내지 않는다", async () => {
  process.env.ANTHROPIC_API_KEY = "test";
  process.env.WEB_SEARCH = "off";
  const mod = await import("../api/_claude.js");
  let sent;
  mod.__setClientForTest({ beta: { messages: { create: async (p) => { sent = p; return { stop_reason: "end_turn", content: [{ type: "text", text: "{}" }] }; } } } });
  try {
    await mod.askJson({ system: "s", prompt: "p", schema: { type: "object" }, search: true });
    assert.equal(sent.tools, undefined);
  } finally {
    mod.__setClientForTest(undefined);
    delete process.env.ANTHROPIC_API_KEY;
    delete process.env.WEB_SEARCH;
  }
});

test("음성 키가 없으면 503", async () => {
  const { makeVoice } = await import("../api/voice.js");
  await assert.rejects(makeVoice({ text: "안녕하세요" }), (e) => e.status === 503);
});

test("Google 음성 요청을 보내고 base64 mp3를 돌려준다", async () => {
  process.env.GOOGLE_TTS_API_KEY = "k";
  const { makeVoice } = await import("../api/voice.js");
  const realFetch = globalThis.fetch;
  let sent;
  globalThis.fetch = async (url, opts) => {
    sent = { url, key: opts.headers["x-goog-api-key"], body: JSON.parse(opts.body) };
    return new Response(JSON.stringify({ audioContent: "QUJD" }), { status: 200 });
  };
  try {
    assert.deepEqual(await makeVoice({ text: "안녕하세요", voice: "male", speed: 5 }), { audio: "QUJD", format: "mp3" });
    assert.match(sent.url, /texttospeech\.googleapis\.com\/v1\/text:synthesize/);
    assert.equal(sent.key, "k");
    assert.equal(sent.body.voice.name, "ko-KR-Chirp3-HD-Charon");
    assert.equal(sent.body.audioConfig.speakingRate, 1.3);
    await assert.rejects(makeVoice({ text: "  " }), (e) => e.status === 400);
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.GOOGLE_TTS_API_KEY;
  }
});

test("FISH_API_KEY가 있으면 Fish Audio를 먼저 쓰고 mp3를 base64로 돌려준다", async () => {
  process.env.FISH_API_KEY = "fk";
  process.env.GOOGLE_TTS_API_KEY = "gk";
  process.env.FISH_VOICE_ID = "voice123";
  const { makeVoice } = await import("../api/voice.js");
  const realFetch = globalThis.fetch;
  let sent;
  globalThis.fetch = async (url, opts) => {
    sent = { url, headers: opts.headers, body: JSON.parse(opts.body) };
    return new Response(new Uint8Array(300).fill(7), { status: 200 });
  };
  try {
    const out = await makeVoice({ text: "안녕하세요", speed: 0.95 });
    assert.equal(out.format, "mp3");
    assert.equal(Buffer.from(out.audio, "base64").length, 300);
    assert.equal(sent.url, "https://api.fish.audio/v1/tts");
    assert.equal(sent.headers.authorization, "Bearer fk");
    assert.equal(sent.body.reference_id, "voice123");
    assert.equal(sent.body.format, "mp3");
    assert.equal(sent.body.prosody.speed, 0.95);
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.FISH_API_KEY;
    delete process.env.GOOGLE_TTS_API_KEY;
    delete process.env.FISH_VOICE_ID;
  }
});

test("FISH_VOICES 목록에 있는 목소리만 골라 쓰고, 모르는 ID는 기본 목소리로 바꾼다", async () => {
  process.env.FISH_API_KEY = "fk";
  process.env.FISH_VOICE_ID = "basic";
  process.env.FISH_VOICES = "차분한 여자:aaa, 활기찬 남자:bbb";
  const { makeVoice, fishVoices } = await import("../api/voice.js");
  assert.deepEqual(fishVoices(), [{ name: "차분한 여자", id: "aaa" }, { name: "활기찬 남자", id: "bbb" }]);
  const realFetch = globalThis.fetch;
  const ids = [];
  globalThis.fetch = async (_u, opts) => {
    ids.push(JSON.parse(opts.body).reference_id);
    return new Response(new Uint8Array(300).fill(7), { status: 200 });
  };
  try {
    await makeVoice({ text: "안녕", voice: "bbb" });
    await makeVoice({ text: "안녕", voice: "zzz" });
    assert.deepEqual(ids, ["bbb", "basic"]);
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.FISH_API_KEY;
    delete process.env.FISH_VOICE_ID;
    delete process.env.FISH_VOICES;
  }
});

test("Fish Audio 잔액이 없으면 402로 알려준다", async () => {
  process.env.FISH_API_KEY = "fk";
  const { makeVoice } = await import("../api/voice.js");
  const realFetch = globalThis.fetch;
  globalThis.fetch = async () => new Response("payment required", { status: 402 });
  try {
    await assert.rejects(makeVoice({ text: "안녕" }), (e) => e.status === 402);
  } finally {
    globalThis.fetch = realFetch;
    delete process.env.FISH_API_KEY;
  }
});
