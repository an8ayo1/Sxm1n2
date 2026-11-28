// 장면 설명을 받아서 세로 이미지 한 장을 만들어요. OPENAI_API_KEY가 없으면 앱이 예시 그림으로 대신 보여줘요.
import OpenAI from "openai";
import { handler, clean, httpError } from "./_claude.js";

const IMAGE_MODEL = process.env.IMAGE_MODEL || "gpt-image-2";
let client;

export async function makeImage(body) {
  if (!process.env.OPENAI_API_KEY) throw httpError(503, "OPENAI_API_KEY가 설정되지 않았어요.");
  const prompt = clean(body.prompt, 800);
  const style = clean(body.style, 80);
  if (!prompt) throw httpError(400, "장면 설명이 비어 있어요.");
  client ??= new OpenAI();
  const result = await client.images.generate({
    model: IMAGE_MODEL,
    prompt: `${prompt}\nArt style: ${style}. Vertical 9:16 composition for a YouTube Short. No text, no letters, no logos, no watermark.`,
    size: "1024x1536",
    quality: "low",
    n: 1,
  });
  const b64 = result.data?.[0]?.b64_json;
  if (!b64) throw httpError(502, "이미지를 받지 못했어요. 다시 그리기를 눌러주세요.");
  return { image: `data:image/png;base64,${b64}` };
}

export default handler(makeImage);
