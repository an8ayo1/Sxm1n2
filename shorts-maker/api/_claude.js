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

/**
 * 주제의 최신 소식을 웹에서 찾아 짧은 메모로 돌려줘요. 실패하거나 꺼져 있으면 빈 문자열이라
 * 호출한 쪽은 검색 없이 그대로 진행해요. (검색 결과 출처 표기와 JSON 형식 출력은 같이 못 써서 두 단계로 나눠요.)
 */
export async function researchTopic(topic) {
  if (process.env.WEB_SEARCH === "off") return "";
  try {
    const messages = [{
      role: "user",
      content: `쇼츠 주제: ${topic}\n\n이 주제와 관련된 최신 소식과 핵심 사실을 웹에서 찾아서, 한국어 메모로 정리해 줘.`,
    }];
    let response;
    // 서버 쪽 검색이 길어지면 pause_turn으로 멈춰요. 이어서 보내면 계속해요.
    for (let i = 0; i < 3; i++) {
      response = await getClient().beta.messages.create({
        model: MODEL,
        max_tokens: 2000,
        output_config: { effort: "low" },
        system:
          "너는 쇼츠 기획자를 돕는 리서처야. 웹 검색으로 주제의 최신 상황을 확인해. " +
          "오늘 날짜는 " + new Date().toISOString().slice(0, 10) + "이야. " +
          "결과는 800자 이내 불릿 메모로: 확인된 사실, 날짜, 아직 검증 중이거나 논쟁 중인 부분을 구분해서 써. " +
          "확실하지 않은 내용을 확정된 것처럼 쓰지 마. 검색 결과가 없으면 '없음'이라고만 써.",
        tools: [{ type: "web_search_20260209", name: "web_search", max_uses: 3 }],
        messages,
      });
      if (response.stop_reason !== "pause_turn") break;
      messages.push({ role: "assistant", content: response.content });
    }
    const text = response.content.filter((b) => b.type === "text").map((b) => b.text).join("\n").trim();
    return text === "없음" ? "" : text.slice(0, 1500);
  } catch (e) {
    if (e.status === 503) throw e; // 키가 없는 건 검색 문제가 아니라 설정 문제예요.
    console.error("web search failed:", e?.message || e);
    return "";
  }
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
