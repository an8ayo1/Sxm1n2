// Claude 호출을 한곳에 모아둔 도우미. api/ 안에서 밑줄(_)로 시작하는 파일은 Vercel이 주소로 공개하지 않아요.
import Anthropic from "@anthropic-ai/sdk";

export const MODEL = process.env.CLAUDE_MODEL || "claude-opus-5-5";

let client;
/** 테스트에서 가짜 클라이언트를 끼워 넣을 때만 써요. */
export function __setClientForTest(c) {
  client = c;
}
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

/**
 * Claude에게 JSON 스키마에 맞는 답을 받아요.
 * search가 true면 웹 검색 도구를 같이 줘요. 검색이 필요한지는 Claude가 스스로 판단해서,
 * 최신 소식이 아닌 주제는 검색 없이 바로 답해요. (WEB_SEARCH=off 로 끌 수 있어요.)
 */
export async function askJson({ system, prompt, schema, maxTokens = 4000, search = false }) {
  const useSearch = search && process.env.WEB_SEARCH !== "off";
  const messages = [{ role: "user", content: prompt }];
  let response;
  // 서버 쪽 검색이 길어지면 pause_turn으로 멈춰요. 이어서 보내면 계속해요.
  for (let i = 0; i < 3; i++) {
    response = await getClient().beta.messages.create({
      model: MODEL,
      max_tokens: maxTokens,
      // 안전 필터가 거절하면 서버가 다른 모델로 한 번 더 시도해요.
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      output_config: { effort: "low", format: { type: "json_schema", schema } },
      system: useSearch
        ? system +
          " 주제가 최근 뉴스나 요즘 일어난 일, 최신 수치와 관련 있어 보이면 웹 검색으로 먼저 확인하고, " +
          "네가 아는 것보다 검색 결과를 우선해. 검증 중이거나 논쟁 중인 내용은 확정된 것처럼 쓰지 말고 '발표했다', '검토 중이다'처럼 정확히 써. " +
          "최신 정보가 필요 없는 주제는 검색하지 말고 바로 답해."
        : system,
      ...(useSearch ? { tools: [{ type: "web_search_20260209", name: "web_search", max_uses: 3 }] } : {}),
      messages,
    });
    if (response.stop_reason !== "pause_turn") break;
    messages.push({ role: "assistant", content: response.content });
  }
  if (response.stop_reason === "refusal") throw httpError(422, "이 주제로는 만들 수 없어요. 다른 주제를 입력해 주세요.");
  if (response.stop_reason === "max_tokens") throw httpError(502, "대본이 너무 길어져서 중간에 끊겼어요. 다시 시도해 주세요.");
  // 검색을 쓰면 검색 전 설명 글이 앞에 붙을 수 있어서, JSON이 들어 있는 마지막 글 블록을 읽어요.
  const text = response.content.filter((b) => b.type === "text").at(-1)?.text;
  if (!text) throw httpError(502, "AI가 빈 답을 보냈어요. 다시 시도해 주세요.");
  try {
    return JSON.parse(text);
  } catch {
    throw httpError(502, "AI 답을 읽지 못했어요. 다시 시도해 주세요.");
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
