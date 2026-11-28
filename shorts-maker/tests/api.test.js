// 키 없이도 돌릴 수 있는 기본 검사예요: 입력 확인과 에러 응답 형식을 봐요.
import { test } from "node:test";
import assert from "node:assert/strict";

delete process.env.ANTHROPIC_API_KEY;
delete process.env.OPENAI_API_KEY;
delete process.env.CLOUDFLARE_ACCOUNT_ID;
delete process.env.CLOUDFLARE_API_TOKEN;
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
  assert.deepEqual(res.body, { ai: false, image: false });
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

test("WEB_SEARCH=off면 검색 없이 빈 메모를 돌려준다", async () => {
  process.env.WEB_SEARCH = "off";
  try {
    const { researchTopic } = await import("../api/_claude.js");
    assert.equal(await researchTopic("아무 주제"), "");
  } finally {
    delete process.env.WEB_SEARCH;
  }
});

test("키가 없으면 검색 단계에서도 503을 그대로 알려준다", async () => {
  const { researchTopic } = await import("../api/_claude.js");
  await assert.rejects(researchTopic("아무 주제"), (e) => e.status === 503);
});
