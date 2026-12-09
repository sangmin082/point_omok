# 입찰 오목 — iOS

돌을 두는 대신 칸마다 포인트를 걸어 돌을 따내는 오목. SwiftUI로 만든 네이티브 iOS 게임.

- Bundle ID: `com.pointomok.game`
- 데이터 수집 없음 · 한국어/영어 · 온라인 대전만 네트워크 사용

## 게임 규칙

- 19×19 판. 라운드마다 **선**이 빈칸 세 개(가로·세로·대각선으로 연속)를 고른다. 선은 라운드마다 바뀐다.
- 두 사람이 동시에, 서로 모르게 세 칸 각각에 포인트를 건다.
- 칸마다 더 많이 건 쪽의 돌이 놓인다. **같으면 고르지 않은 쪽의 돌**이 놓인다.
- 라운드마다 10포인트를 받고, 쓰고 남은 포인트는 절반(소수점 버림)만 넘어간다. (아껴도 최대 19)
- 먼저 오목을 만들면 승리. 같은 라운드에 둘 다 만들면 더 많은 줄을 만든 쪽이 이긴다.

규칙에 적혀 있지 않아 이 앱에서 정한 것:

- 줄 수까지 같으면 **무승부**
- 여섯 개 이상(장목)도 오목으로 인정, 금수 없음
- 더 고를 세 칸이 없으면 무승부

## 앱 구성

```
PointOmok/
  App/      PointOmokApp.swift
  Engine/   Board.swift(판·세 칸·오목 판정) Game.swift(라운드 진행·포인트·승패)
  AI/       Bot.swift (쉬움·보통·어려움)
  Online/   RoomClient(WebSocket 클라이언트) OnlineConfig(서버 주소·게임 이름)
  Views/    HomeView / GameScreen + GameModel / OnlineScreen / BoardView / RulesView / Theme / Haptics / Stats
Tests/PointOmokCoreTests/   엔진·AI 단위 테스트 (Package.swift)
PointOmokUITests/           시뮬레이터에서 눌러 보는 테스트 + 스크린샷
scripts/                    strings.py(번역표 → xcstrings) icon.py(아이콘) asc.py(App Store Connect)
```

- **컴퓨터 대전**: 쉬움/보통/어려움, 판마다 선을 번갈아, 난이도별 전적
- **함께 하기**: 한 기기를 주고받으며 입찰. 한 사람이 걸면 화면을 가리고 넘긴다

- **온라인 대전**: 방을 만들면 6자리 방코드 발급, 친구가 코드로 입장하면 시작. 첫 선(흑)은 서버가 무작위 배정,
  '한 판 더'를 누르면 첫 선이 바뀐다

### 온라인 대전 서버

리버스 체스의 릴레이 서버(`sangmin082/reverse_chess`의 `server/`, Render 배포
`wss://reverse-chess-server.onrender.com`)를 함께 쓴다. 서버는 내용을 해석하지 않고 전달만 한다.

한 라운드에 오가는 메시지(모두 `move`에 담는다):

1. 선 → `{"pick":[a,b,c]}` 고른 세 칸
2. 양쪽 → `{"commit":"…"}` 입찰의 봉인 = SHA-256(`"a,b,c:소금"`)
3. 양쪽 봉인이 다 오면 → `{"bid":[a,b,c],"salt":"…"}` 공개. 받은 쪽은 봉인과 맞는지 확인한다

값을 먼저 보내지 않으므로 상대 입찰을 보고 내 입찰을 바꿀 수 없다. 재대국은 `{"rematch":true}`.

### AI 메모

입찰은 동시에 내는 수라 '최선의 한 수'가 없다. 한 라운드를 영합 행렬 게임(내 입찰 × 상대 입찰 →
판의 가치 + 넘긴 포인트의 가치)으로 보고 regret matching+로 섞어 쓰는 전략을 구한 뒤 그 분포에서
입찰을 뽑는다. 판의 가치는 다섯 칸 창 평가에, '다음 선이 완성 칸과 더 많은 포인트를 가지면 못 막는다'를 더했다.

자가 대국(30판씩, `STRENGTH=30 swift test -c release`): 어려움 28:2 보통, 보통 29:1 쉬움, 어려움 30:0 쉬움.

### 문구 고치기

화면 문구는 코드에 한국어로 쓰고, 영어는 `scripts/strings.py`의 표에 둔다.
문구를 바꾸면 `python3 scripts/strings.py`로 xcstrings를 다시 쓴다 (`--check`로 빠진 문구 확인).

## 빌드

로컬(Mac): `PointOmok.xcodeproj`를 Xcode 26+로 열고 실행.
엔진 테스트는 Mac 없이도 가능: `swift test` (리눅스 Swift 툴체인 OK).

CI (GitHub Actions):

- `.github/workflows/ios.yml` — push/PR 시 엔진 테스트 + 서명 없이 컴파일 검증
- `.github/workflows/ui-tests.yml` — 시뮬레이터에서 주요 흐름을 눌러 보고 스크린샷을 아티팩트로 남김
- `.github/workflows/store-screenshots.yml` — App Store용 6.9" 스크린샷(한국어·영어)을 아티팩트로 남김
- `.github/workflows/testflight.yml` — Actions 탭 Run workflow 또는 `v*` 태그 푸시 시 TestFlight 업로드

시크릿과 첫 배포 절차는 [docs/RELEASE.md](./docs/RELEASE.md), App Store 제출에 넣을 값은 [docs/APP_STORE.md](./docs/APP_STORE.md) 참고.
