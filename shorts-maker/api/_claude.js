// Claude 호출을 한곳에 모아둔 도우미. api/ 안에서 밑줄(_)로 시작하는 파일은 Vercel이 주소로 공개하지 않아요.
import Anthropic from "@anthropic-ai/sdk";

export const MODEL = process.env.CLAUDE_MODEL || "claude-opus-5-5";

let client;
function getClient() {
  if (!process.env.ANTHROPIC_API_KEY) throw httpError(503, "ANTHROPIC_API_KEY가 설정되지 않았어요.");
  client ??= new Anthropic();
  return client;
}

export function httpError(status, message) {
  const e = new Error(message);
  e.status = status;
  return e;
}

/** Claude에게 JSON 스키마에 맞는 답을 받아요. */
export async function askJson({ system, prompt, schema, maxTokens = 4000 }) {
  const response = await getClient().beta.messages.create({
    model: MODEL,
    max_tokens: maxTokens,
    // 안전 필터가 거절하면 서버가 다른 모델로 한 번 더 시도해요.
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
    output_config: { effort: "low", format: { type: "json_schema", schema } },
    system,
    messages: [{ role: "user", content: prompt }],
  });
  if (response.stop_reason === "refusal") throw httpError(422, "이 주제로는 만들 수 없어요. 다른 주제를 입력해 주세요.");
  if (response.stop_reason === "max_tokens") throw httpError(502, "대본이 너무 길어져서 중간에 끊겼어요. 다시 시도해 주세요.");
  const text = response.content.find((b) => b.type === "text")?.text;
  if (!text) throw httpError(502, "AI가 빈 답을 보냈어요. 다시 시도해 주세요.");
  return JSON.parse(text);
}

/** 모든 API 핸들러를 같은 방식으로 감싸요: POST만 받고, 에러는 JSON으로 돌려줘요. */
export function handler(fn) {
  return async (req, res) => {
    if (req.method !== "POST") return res.status(405).json({ error: "POST로 요청해 주세요." });
    try {
      const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : req.body || {};
      res.status(200).json(await fn(body));
    } catch (e) {
      const status = e.status && e.status < 600 ? e.status : 500;
      if (status >= 500) console.error(e);
      res.status(status).json({ error: status === 500 ? "서버에서 문제가 생겼어요. 잠시 뒤 다시 시도해 주세요." : e.message });
    }
  };
}

export function clean(v, max = 200) {
  return String(v ?? "").replace(/\s+/g, " ").trim().slice(0, max);
}
