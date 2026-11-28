# 숏폼 메이커 (아이폰 앱)

웹앱 [`shorts-maker/`](../shorts-maker/)와 같은 흐름을 SwiftUI로 만든 아이폰 앱이에요.
주제 → 구체화 → 분량 → 글씨체 → 그림체 → 대본·장면 → 영상 미리보기 순서로 넘어가요.

## 필요한 것

- Mac과 Xcode 16 이상 (App Store에서 무료로 설치)
- 아이폰에 직접 설치하려면: Apple ID (무료 계정이면 7일마다 다시 설치해야 해요. 연 $99 개발자 계정이면 1년 유지, 앱스토어 출시 가능)

## 실행하기

1. `shorts-maker-ios/ShortsMaker.xcodeproj`를 더블클릭해서 Xcode로 열어요.
2. 왼쪽에서 맨 위 **ShortsMaker** → **Signing & Capabilities** → **Team**에서 내 Apple ID를 골라요.
   번들 ID가 이미 쓰이고 있다고 나오면 `com.sxm1n2.shortsmaker` 끝에 아무 글자나 붙여주세요.
3. 위쪽 기기 목록에서 **iPhone 16** 같은 시뮬레이터를 고르고 ▶ 버튼을 눌러요.
4. 내 아이폰에서 돌리려면 케이블로 연결하고 기기 목록에서 내 아이폰을 고른 뒤 ▶.
   처음에는 아이폰 **설정 → 일반 → VPN 및 기기 관리**에서 개발자를 신뢰해야 해요.

## AI 연결

AI 키는 앱 안에 넣지 않아요 (앱 파일에서 키를 뽑아낼 수 있어서 위험해요).
대신 웹앱 서버가 AI를 부르고, 아이폰 앱은 그 서버에 요청만 보내요.

1. 웹앱을 Vercel에 올려요 (`shorts-maker/README.md` 참고).
2. 아이폰 앱 첫 화면 왼쪽 위 ⚙︎ 설정 → **서버 주소**에 Vercel 주소를 넣고 **연결 확인**.
3. "대본 AI 연결됨"이 뜨면 끝이에요.

서버 주소가 없으면 샘플 대본과 예시 그림으로 동작해요.
시뮬레이터에서는 Mac에서 `cd shorts-maker && npm start`로 켠 서버(`http://localhost:3000`)도 쓸 수 있어요.

## 폴더 구성

```
shorts-maker-ios/
├─ ShortsMaker.xcodeproj
├─ Info.plist                   개발 서버(localhost) 접속 허용
└─ ShortsMaker/
   ├─ App/                      앱 시작, 화면 순서, 글꼴 등록
   ├─ Model/                    선택 상태, 서버 통신, 글씨체·그림체 목록
   ├─ Views/                    화면 7개와 공통 부품
   └─ Resources/
      ├─ Fonts/                 자막용 한글 글꼴 6종 (SIL Open Font License, Google Fonts)
      └─ StyleImages/           그림체 예시 그림 (앱에서 직접 그린 예시)
```

## 아직 없는 것

- 영상 파일(mp4) 저장과 AI 음성: 다음 단계에서 추가할 예정이에요.
- 앱 아이콘
