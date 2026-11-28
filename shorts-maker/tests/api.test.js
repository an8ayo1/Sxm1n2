// 키 없이도 돌릴 수 있는 기본 검사예요: 입력 확인과 에러 응답 형식을 봐요.
import { test } from "node:test";
import assert from "node:assert/strict";

delete process.env.ANTHROPIC_API_KEY;
delete process.env.OPENAI_API_KEY;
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
