// 대사 한 줄을 AI 음성(mp3)으로 읽어줘요. Google Cloud Text-to-Speech (Chirp 3 HD, 한국어).
// GOOGLE_TTS_API_KEY가 없으면 앱이 아이폰 기본 음성으로 대신해요.
import { handler, clean, httpError } from "./_claude.js";

export const hasVoice = () => !!process.env.GOOGLE_TTS_API_KEY;

// 한국어 Chirp 3 HD 목소리. 이름은 Google 목소리 목록에 있는 것만 써요.
export const VOICES = {
  female: "ko-KR-Chirp3-HD-Aoede",
  male: "ko-KR-Chirp3-HD-Charon",
};

export async function makeVoice(body) {
  if (!hasVoice()) throw httpError(503, "GOOGLE_TTS_API_KEY가 설정되지 않았어요.");
  const text = clean(body.text, 500);
  if (!text) throw httpError(400, "읽을 대사가 비어 있어요.");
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

export default handler(makeVoice);
