# 숏폼 메이커

주제만 입력하면 AI가 질문을 이어가며 유튜브 쇼츠를 함께 만들어 주는 웹앱이에요.

1. **주제** 입력 (예: 직장인 아침 루틴)
2. **구체화**: AI가 방향 4개를 제안하고, 직접 입력도 가능
3. **분량**: 15·30·45·60초 중 선택, 장면 수는 − / + 로 조절
4. **글씨체**: 실제 자막처럼 보이는 미리보기 6종
5. **그림체**: 실사 사진, 시네마틱, 애니메이션풍, 3D 클레이, 라인 드로잉, 직접 입력
6. **대본·장면**: 장면별 대사와 이미지를 확인하고 고치기
7. **영상**: 세로 9:16 미리보기 (AI 음성과 영상 파일 저장은 다음 단계에서 추가 예정)

## 폴더 구성

```
shorts-maker/
├─ public/index.html   화면 전체 (아이폰 기본 앱 스타일)
├─ api/                서버 기능 (Vercel이 그대로 실행)
│  ├─ health.js        어떤 AI 키가 연결됐는지 확인
│  ├─ angles.js        주제 → 구체화 보기 4개 (Claude)
│  ├─ script.js        장면별 대사·자막·이미지 설명 (Claude)
│  ├─ voice.js         대사를 AI 음성(mp3)으로 읽기 (Fish Audio 또는 Google)
│  ├─ image.js         장면 이미지 생성 (Cloudflare 무료 AI 또는 OpenAI)
│  └─ _claude.js       Claude 호출 공통 코드
├─ server.js           내 컴퓨터에서 실행하는 작은 서버
└─ tests/              키 없이 돌리는 기본 검사
```

## 필요한 키

| 이름 | 용도 | 발급처 |
| --- | --- | --- |
| `ANTHROPIC_API_KEY` | 구체화 보기, 대본 | https://console.anthropic.com |
| `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN` | 장면 이미지 (하루 무료량 안에서 무료, 먼저 사용) | https://dash.cloudflare.com → AI → Workers AI |
| `FISH_API_KEY`, `FISH_VOICE_ID`, `FISH_VOICES`(선택, `이름:ID,이름:ID`) | AI 음성 (Fish Audio, 유료 충전식이라 상업 이용 가능, 먼저 사용) | https://fish.audio |
| `GOOGLE_TTS_API_KEY` | AI 음성 (Google Chirp 3 HD, Fish Audio가 없을 때 사용) | https://console.cloud.google.com → Cloud Text-to-Speech API |
| `OPENAI_API_KEY` | 장면 이미지 (유료, Cloudflare가 없을 때 사용) | https://platform.openai.com |

키가 하나도 없어도 앱은 열려요. 그때는 샘플 대본과 예시 그림으로 흐름만 보여줘요.
키는 코드나 채팅에 붙여넣지 말고 아래처럼 `.env` 파일이나 Vercel 설정에만 넣어주세요.

웹 검색: 보기와 대본을 만들 때 Claude가 최신 소식이 필요한 주제라고 판단하면 스스로 웹 검색을 해요(검색 1회당 약 1센트, 그때만 몇 초~20초 더 걸려요). 끄려면 `WEB_SEARCH=off`.

선택 설정: `CLAUDE_MODEL` (기본 `claude-opus-5-5`), `IMAGE_MODEL` (기본 `gpt-image-2`), `CF_IMAGE_MODEL` (기본 `@cf/black-forest-labs/flux-1-schnell`).

이미지 키가 하나도 없으면 예시 그림으로 대신 보여줘요.

## 내 컴퓨터에서 실행하기

Node.js 20.12 이상이 필요해요.

```sh
cd shorts-maker
npm install
cp .env.example .env   # .env 파일을 열어 키를 적어주세요
npm start              # http://localhost:3000 을 열면 돼요
```

## 인터넷에 올리기 (Vercel, 무료)

1. https://vercel.com 에 GitHub 계정으로 가입해요.
2. **Add New → Project**에서 `Sxm1n2` 저장소를 고르고, **Root Directory**를 `shorts-maker`로 바꿔요.
3. **Environment Variables**에 `ANTHROPIC_API_KEY`와 이미지 키(`CLOUDFLARE_ACCOUNT_ID`·`CLOUDFLARE_API_TOKEN` 또는 `OPENAI_API_KEY`)를 넣고 **Deploy**를 눌러요.
4. 나온 주소를 폰에서 열고, 공유 버튼 → **홈 화면에 추가**를 누르면 앱처럼 쓸 수 있어요.

## 검사 실행

```sh
npm test
```

## 비용 감각

쓴 만큼 요금이 나가요. 쇼츠 한 편(장면 4개)에 대본은 몇십 원, 이미지는 장면당 수십 원 정도예요.
요금은 각 서비스의 사용량 페이지에서 확인하고, 월 한도를 걸어두는 걸 추천해요.
