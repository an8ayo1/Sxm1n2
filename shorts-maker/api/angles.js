// 주제를 받아서 구체화 보기 4개를 만들어요.
import { askJson, researchTopic, handler, clean, httpError } from "./_claude.js";

const schema = {
  type: "object",
  properties: { angles: { type: "array", items: { type: "string" } } },
  required: ["angles"],
  additionalProperties: false,
};

export async function makeAngles({ topic }) {
  const t = clean(topic, 60);
  if (!t) throw httpError(400, "주제를 입력해 주세요.");
  const notes = await researchTopic(t);
  const out = await askJson({
    system:
      "너는 유튜브 쇼츠 기획자야. 사용자가 준 주제를 쇼츠 한 편으로 만들 수 있게 구체적인 방향 4개를 제안해. " +
      "각 방향은 서로 겹치지 않게, 한국어로 25자 이내, 클릭하고 싶어지는 제목처럼 써. 따옴표나 번호는 붙이지 마. " +
      "최신 소식 메모가 있으면 네가 아는 것보다 메모를 우선하되, 검증 중인 내용을 확정된 것처럼 쓰지 마.",
    prompt: `주제: ${t}` + (notes ? `\n\n[웹 검색 메모]\n${notes}` : ""),
    schema,
    maxTokens: 1500,
  });
  const angles = (out.angles || []).map((a) => clean(a, 40)).filter(Boolean).slice(0, 4);
  if (angles.length < 4) throw httpError(502, "보기를 충분히 만들지 못했어요. 다시 시도해 주세요.");
  return { angles };
}

export default handler(makeAngles);
