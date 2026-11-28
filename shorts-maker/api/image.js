// 장면 설명을 받아서 이미지 한 장을 만들어요.
// Cloudflare Workers AI(하루 무료량 있음)가 설정돼 있으면 그걸 먼저 쓰고, 없으면 OpenAI를 써요.
// 둘 다 없으면 앱이 예시 그림으로 대신 보여줘요.
import OpenAI from "openai";
import { handler, clean, httpError } from "./_claude.js";

const IMAGE_MODEL = process.env.IMAGE_MODEL || "gpt-image-2";
const CF_IMAGE_MODEL = process.env.CF_IMAGE_MODEL || "@cf/black-forest-labs/flux-1-schnell";
let client;

export const hasCloudflare = () => !!(process.env.CLOUDFLARE_ACCOUNT_ID && process.env.CLOUDFLARE_API_TOKEN);
export const hasImageAI = () => hasCloudflare() || !!process.env.OPENAI_API_KEY;

function fullPrompt(prompt, style) {
  return `${prompt}\nArt style: ${style}. Vertical 9:16 composition for a YouTube Short. No text, no letters, no logos, no watermark.`;
}

async function cloudflareImage(prompt) {
  const url = `https://api.cloudflare.com/client/v4/accounts/${process.env.CLOUDFLARE_ACCOUNT_ID}/ai/run/${CF_IMAGE_MODEL}`;
  const r = await fetch(url, {
    method: "POST",
    headers: { authorization: `Bearer ${process.env.CLOUDFLARE_API_TOKEN}`, "content-type": "application/json" },
    body: JSON.stringify({ prompt, steps: 4 }),
  });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || !j.success) {
    const msg = j.errors?.[0]?.message || `HTTP ${r.status}`;
    if (r.status === 429 || /limit|quota|neuron/i.test(msg)) throw httpError(429, "오늘 무료 그림 사용량을 다 썼어요. 내일 다시 그려보세요.");
    if (r.status === 401 || r.status === 403) throw httpError(502, "Cloudflare 토큰이나 계정 ID가 맞지 않아요.");
    throw httpError(502, `Cloudflare에서 그림을 받지 못했어요. (${msg.slice(0, 120)})`);
  }
  const b64 = j.result?.image;
  if (!b64) throw httpError(502, "이미지를 받지 못했어요. 다시 그리기를 눌러주세요.");
  return { image: `data:image/jpeg;base64,${b64}` };
}

async function openaiImage(prompt) {
  client ??= new OpenAI();
  const result = await client.images.generate({ model: IMAGE_MODEL, prompt, size: "1024x1536", quality: "low", n: 1 });
  const b64 = result.data?.[0]?.b64_json;
  if (!b64) throw httpError(502, "이미지를 받지 못했어요. 다시 그리기를 눌러주세요.");
  return { image: `data:image/png;base64,${b64}` };
}

export async function makeImage(body) {
  if (!hasImageAI()) throw httpError(503, "이미지 AI 키가 설정되지 않았어요.");
  const prompt = clean(body.prompt, 800);
  const style = clean(body.style, 80);
  if (!prompt) throw httpError(400, "장면 설명이 비어 있어요.");
  const p = fullPrompt(prompt, style);
  return hasCloudflare() ? cloudflareImage(p) : openaiImage(p);
}

export default handler(makeImage);
