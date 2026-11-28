// 앱이 처음 열릴 때 어떤 AI가 연결돼 있는지 알려줘요. 키 값 자체는 절대 보내지 않아요.
import { hasImageAI } from "./image.js";
import { hasVoice, fishVoices } from "./voice.js";

export default function health(_req, res) {
  res.status(200).json({ ai: !!process.env.ANTHROPIC_API_KEY, image: hasImageAI(), voice: hasVoice(), voices: fishVoices() });
}
