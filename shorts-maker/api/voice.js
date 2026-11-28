// 대사 한 줄을 AI 음성(mp3)으로 읽어줘요.
// FISH_API_KEY가 있으면 Fish Audio(유료 충전식, 상업 이용 가능)를, 없고 GOOGLE_TTS_API_KEY가 있으면 Google Cloud
// Text-to-Speech(Chirp 3 HD)를 써요. 둘 다 없으면 앱이 아이폰 기본 음성으로 대신해요.
import { handler, clean, httpError } from "./_claude.js";

export const hasFish = () => !!process.env.FISH_API_KEY;
export const hasGoogle = () => !!process.env.GOOGLE_TTS_API_KEY;
export const hasVoice = () => hasFish() || hasGoogle();

// FISH_VOICES="이름:목소리ID,이름:목소리ID" 로 고를 수 있는 목소리 목록을 만들어요. 없으면 FISH_VOICE_ID 하나만 써요.
export function fishVoices() {
  if (!hasFish()) return [];
  const list = (process.env.FISH_VOICES || "")
    .split(",")
    .map((x) => {
      const i = x.indexOf(":");
      return i > 0 ? { name: x.slice(0, i).trim(), id: x.slice(i + 1).trim() } : null;
    })
    .filter((v) => v && v.name && v.id);
  return list;
}

// 한국어 Chirp 3 HD 목소리. 이름은 Google 목소리 목록에 있는 것만 써요.
export const VOICES = {
  female: "ko-KR-Chirp3-HD-Aoede",
  male: "ko-KR-Chirp3-HD-Charon",
};

async function googleVoice(text, body) {
  const name = process.env.GOOGLE_TTS_VOICE || VOICES[body.voice] || VOICES.female;
  const speed = Math.min(Math.max(Number(body.speed) || 1, 0.7), 1.3);

  const r = await fetch("https://texttospeech.googleapis.com/v1/text:synthesize", {
    method: "POST",
    headers: { "content-type": "application/json", "x-goog-api-key": process.env.GOOGLE_TTS_API_KEY },
    body: JSON.stringify({
      input: { text },
      voice: { languageCode: "ko-KR", name },
      audioConfig: { audioEncoding: "MP3", speakingRate: speed },
    }),
  });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) {
    const msg = j.error?.message || `HTTP ${r.status}`;
    if (r.status === 429) throw httpError(429, "이번 달 무료 음성 사용량을 넘었어요.");
    if (r.status === 400 && /API key/i.test(msg)) throw httpError(502, "Google 음성 키가 맞지 않아요.");
    if (r.status === 401 || r.status === 403) throw httpError(502, "Google 음성 키 권한이 없어요. Cloud Text-to-Speech API를 켰는지 확인해 주세요.");
    throw httpError(502, `Google에서 음성을 받지 못했어요. (${String(msg).slice(0, 120)})`);
  }
  if (!j.audioContent) throw httpError(502, "음성을 받지 못했어요. 다시 시도해 주세요.");
  return { audio: j.audioContent, format: "mp3" };   // audio는 base64
}

// Fish Audio. 목소리는 FISH_VOICE_ID(사이트에서 고른 목소리의 ID)로 정해요. 없으면 기본 목소리예요.
async function fishVoice(text, body) {
  const speed = Math.min(Math.max(Number(body.speed) || 1, 0.5), 2);
  const payload = { text, format: "mp3", mp3_bitrate: 128, prosody: { speed }, latency: "normal", language: "ko" };
  // 앱이 고른 목소리는 목록에 있는 ID일 때만 써요. 아니면 기본 목소리예요.
  const picked = fishVoices().find((v) => v.id === body.voice);
  const refId = picked ? picked.id : process.env.FISH_VOICE_ID;
  if (refId) payload.reference_id = refId;
  const r = await fetch("https://api.fish.audio/v1/tts", {
    method: "POST",
    headers: {
      authorization: `Bearer ${process.env.FISH_API_KEY}`,
      "content-type": "application/json",
      model: process.env.FISH_MODEL || "s2.1-pro",
    },
    body: JSON.stringify(payload),
  });
  if (!r.ok) {
    const detail = (await r.text().catch(() => "")).slice(0, 120);
    if (r.status === 402) throw httpError(402, "Fish Audio 충전 잔액이 부족해요. 충전해 주세요.");
    if (r.status === 429) throw httpError(429, "음성 요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요.");
    if (r.status === 503) throw httpError(503, "Fish Audio 서버가 잠시 바빠요. 다시 시도해 주세요.");
    if (r.status === 401 || r.status === 403) throw httpError(502, "Fish Audio 키가 맞지 않아요.");
    throw httpError(502, `Fish Audio에서 음성을 받지 못했어요. (${r.status} ${detail})`);
  }
  const bytes = Buffer.from(await r.arrayBuffer());
  if (bytes.length < 100) throw httpError(502, "음성을 받지 못했어요. 다시 시도해 주세요.");
  return { audio: bytes.toString("base64"), format: "mp3" };
}

export async function makeVoice(body) {
  if (!hasVoice()) throw httpError(503, "AI 음성 키(FISH_API_KEY 또는 GOOGLE_TTS_API_KEY)가 설정되지 않았어요.");
  const text = clean(body.text, 500);
  if (!text) throw httpError(400, "읽을 대사가 비어 있어요.");
  return hasFish() ? fishVoice(text, body) : googleVoice(text, body);
}

export default handler(makeVoice);
