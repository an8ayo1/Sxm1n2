// 주제, 방향, 길이, 장면 수, 그림체를 받아서 장면별 대본과 이미지 설명을 만들어요.
import { askJson, researchTopic, handler, clean, httpError } from "./_claude.js";

const schema = {
  type: "object",
  properties: {
    title: { type: "string" },
    scenes: {
      type: "array",
      items: {
        type: "object",
        properties: {
          narration: { type: "string" },
          caption: { type: "string" },
          image_prompt: { type: "string" },
        },
        required: ["narration", "caption", "image_prompt"],
        additionalProperties: false,
      },
    },
  },
  required: ["title", "scenes"],
  additionalProperties: false,
};

export async function makeScript(body) {
  const topic = clean(body.topic, 60);
  const angle = clean(body.angle, 80);
  const style = clean(body.style, 80) || "실사 사진";
  const seconds = Math.min(Math.max(Number(body.seconds) || 30, 10), 90);
  const scenes = Math.min(Math.max(Math.round(Number(body.scenes) || 4), 2), 10);
  if (!topic || !angle) throw httpError(400, "주제와 방향을 먼저 골라주세요.");

  const notes = await researchTopic(`${topic} - ${angle}`);
  const out = await askJson({
    system:
      "너는 조회수가 잘 나오는 유튜브 쇼츠 대본 작가야. 한국어로 쓰고, 말하듯 자연스럽게 써. " +
      "첫 장면은 3초 안에 시선을 잡는 질문이나 반전으로 시작하고, 마지막 장면은 짧은 정리와 구독 유도로 끝내. " +
      "narration: 그 장면에서 읽을 대사. 한국어 기준 1초에 약 7자로 계산해 장면 길이에 맞춰. " +
      "caption: 화면에 크게 띄울 핵심 자막. 14자 이내. " +
      "image_prompt: 그 장면 이미지를 그릴 영어 설명. 세로 9:16 구도, 주어진 그림체를 반영하고, 글자나 로고는 넣지 마. " +
      "title: 이 쇼츠의 제목. 20자 이내. " +
      "최신 소식 메모가 있으면 네가 아는 것보다 메모를 우선해서 쓰고, 검증 중이거나 논쟁 중인 내용은 확정된 것처럼 말하지 말고 '발표했다', '검토 중이다'처럼 정확히 써.",
    prompt:
      `주제: ${topic}\n방향: ${angle}\n전체 길이: ${seconds}초\n장면 수: 정확히 ${scenes}개\n` +
      `장면당 길이: 약 ${(seconds / scenes).toFixed(1)}초\n그림체: ${style}` +
      (notes ? `\n\n[웹 검색 메모]\n${notes}` : ""),
    schema,
    maxTokens: 6000,
  });

  const list = (out.scenes || []).slice(0, scenes).map((s) => ({
    narration: clean(s.narration, 300),
    caption: clean(s.caption, 20),
    image_prompt: clean(s.image_prompt, 600),
  }));
  if (list.length < 2) throw httpError(502, "대본을 만들지 못했어요. 다시 시도해 주세요.");
  return { title: clean(out.title, 30), scenes: list };
}

export default handler(makeScript);
