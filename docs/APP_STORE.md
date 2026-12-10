# App Store 제출 정보

App Store Connect에 들어가는 값. 글자 수 제한은 괄호 안.

문안·URL·카테고리·스크린샷은 손으로 붙여 넣지 않아도 된다: Actions → **Store screenshots** → Run workflow에서
`upload`를 켜면 `fastlane/metadata/`의 문안과 새로 찍은 스크린샷을 올리고, 최신 빌드를 연결하고, 연령 등급을 채운다.
문안을 고칠 때는 `fastlane/metadata/`의 파일을 고친다(이 문서는 같은 내용을 한눈에 보기 위한 것).
가격, 앱 개인정보 보호 설문, 심사 연락처, 심사 제출은 웹에서 직접 한다.

## 앱 정보

| 항목 | 값 |
|---|---|
| 이름 (30) | 입찰 오목 |
| 부제 (30) | 포인트를 걸어 돌을 따내는 오목 |
| 번들 ID | com.pointomok.game |
| SKU | com.pointomok.game |
| 기본 언어 | 한국어 |
| 카테고리 | 게임 › 보드 / 보조: 게임 › 전략 |
| 콘텐츠 권한 | 서드파티 콘텐츠를 포함하지 않음 |
| 연령 등급 | 모든 항목 "없음" / "아니요" → 4+ (포인트는 게임 안의 점수일 뿐 도박·현금과 무관) |
| 저작권 | 2026 (본인 이름) |

## URL

| 항목 | 값 |
|---|---|
| 지원 URL | https://sangmin082.github.io/point_omok/ |
| 마케팅 URL (선택) | https://sangmin082.github.io/point_omok/ |
| 개인정보 처리방침 URL | https://sangmin082.github.io/point_omok/privacy.html |

## 가격 및 사용 가능 여부

- 가격은 직접 정한다 (리버스 틱택토는 대한민국 기준 ₩1,100)
- 판매 국가: 전체 (다른 나라 가격은 애플이 자동 환산)
- 유료로 팔려면 **비즈니스 › 유료 앱 계약**과 은행·세금 정보가 "활성" 상태여야 함

## 앱 개인정보 보호

- "데이터를 수집하지 않음" 선택

## 버전 1.0

### 프로모션 텍스트 (170)

```
돌을 두는 대신 칸에 값을 매깁니다. 세 칸을 고르고, 몰래 포인트를 걸고, 더 많이 건 쪽이 돌을 가져갑니다. 컴퓨터와 세 단계 난이도로, 친구와는 한 기기로 또는 방코드로 온라인에서.
```

### 설명 (4000)

```
오목인데, 돌을 두지 않습니다. 칸마다 포인트를 걸어 돌을 따냅니다.

라운드마다 선 플레이어가 19×19 판에서 한 줄로 붙은 빈칸 세 개를 고릅니다. 두 사람은 서로 모르게 세 칸 각각에 포인트를 겁니다. 공개하면 칸마다 더 많이 건 사람의 돌이 놓이고, 같으면 칸을 고르지 않은 사람의 돌이 놓입니다. 먼저 다섯 개를 이으면 승리.

포인트는 라운드마다 10점. 남기면 절반만 다음 라운드로 넘어갑니다. 지금 다 써서 이 칸을 가질지, 아껴서 다음 라운드에 상대를 누를지. 한 칸에 몰지, 셋에 나눌지. 상대가 어디에 얼마를 걸지 읽는 게임입니다.

■ 컴퓨터 대전
쉬움·보통·어려움 세 단계. 판마다 선이 바뀌고 난이도별 전적이 쌓입니다. '어려움'은 읽히지 않게 섞어서 거는 만만치 않은 상대입니다.

■ 함께 하기
한 기기를 주고받으며 둡니다. 입찰을 확정하면 화면에서 지워진 뒤 넘기므로 서로 볼 수 없습니다.

■ 온라인 대전
방을 만들어 6자리 방코드를 친구에게 보내면 바로 시작됩니다. 회원가입 없이, 두 사람이 모두 입찰을 확정한 뒤에야 값이 공개됩니다.

■ 규칙 한 장
다섯 줄 규칙과 요령을 언제든 볼 수 있습니다.

■ 이런 분께
- 오목은 익숙한데 새로운 변형을 찾는 분
- 심리전과 눈치 싸움을 좋아하는 분
- 친구와 짧고 진하게 한 판 하고 싶은 분

광고 없음 · 인앱 결제 없음 · 데이터 수집 없음 · 온라인 대전 외에는 오프라인 플레이
```

### 키워드 (100)

```
오목,입찰,경매,보드게임,두뇌게임,전략,심리전,2인용,온라인,대전,방코드,바둑판,눈치게임,수읽기,gomoku
```

### 이 버전의 새로운 기능

```
첫 출시입니다.
```

### 앱 심사 정보 › 메모

```
1. Purpose and audience
Bid Gomoku (입찰 오목) is a board/strategy game for players of all ages (rated 4+). It is five-in-a-row on a 19x19 board with one change: players do not place stones directly. Each round one player picks three adjacent empty points, both players secretly bid in-game points on each, and the higher bidder's stone is placed. The "points" are only an in-game score that resets every game; there is no currency, purchase, wagering or reward of any kind.

2. How to use the main features
No login, setup or sample files are needed. On the home screen:
- "규칙 보기" (Rules): one-page rules.
- "컴퓨터 대전" (Vs Computer): play against the built-in AI. Choose 쉬움/보통/어려움 (Easy/Normal/Hard) below it.
- "함께 하기" (Pass & Play): two people share one device.
- "온라인 대전" (Online): tap "방 만들기" (Create room) on one device to get a six-character room code, enter it on a second device and tap "입장" (Join); the game starts immediately. Online play needs two devices. If the server has been idle, the first connection can take up to a minute.
In a game: when it is your pick, tap the two end points of three adjacent empty points (the middle fills in) and tap "이 세 칸으로 정하기" (Use these three). Then use + / − under A, B and C to bid and tap "입찰하기" (Place bid). The bids are revealed and stones are placed; tap "다음 라운드" (Next round).
The app is localized in Korean and English; set the device language to English to see the English UI.

3. External services
Only online play uses the network: a small WebSocket relay server we operate ourselves (hosted on Render, reverse-chess-server.onrender.com) forwards the room code, chosen points and bids between the two players in real time and stores nothing. The app uses no third-party SDKs, analytics, ads, authentication, payment processors, data providers or AI services. The computer opponent is an algorithm that runs entirely on the device.

4. Accounts, purchases, user content
None. No account registration, login, user-generated content or in-app purchases.

5. Regional differences
None. Only the UI language follows the device setting (Korean or English).

6. Third-party material
The app contains no third-party protected material. All code, artwork and text are original.
```

- 로그인 필요: 아니요 (데모 계정 없음)
- 연락처: 본인 이름·전화번호·이메일 (심사팀만 봄)

### 빌드

- TestFlight에 올라간 최신 빌드 선택
- 수출 규정 문항은 Info.plist에 `ITSAppUsesNonExemptEncryption = NO`가 있어 묻지 않음

### 스크린샷

- iPhone 6.9" (1320×2868) 6장: Actions → **Store screenshots** 실행 후 아티팩트 `store-screenshots` (`ko/`, `en/`)
- 6.9"를 올리면 작은 iPhone 크기는 자동으로 축소해 쓰므로 따로 올리지 않아도 됨
- iPad는 지원하지 않으므로 필요 없음

## 영어 (선택: 현지화 추가 › 영어(미국))

| 항목 | 값 |
|---|---|
| 이름 | Bid Gomoku |
| 부제 | Five in a row, won by bidding |

프로모션 텍스트:

```
You don't place stones: you price the board. Pick three points, bid in secret, and the higher bid takes the stone. Play the computer, or a friend on one device or online.
```

설명:

```
Five in a row, except you never place a stone. You bid for each one.

Each round the picker chooses three empty points that touch in a line on a 19×19 board. Both players secretly bid points on each of the three. When the bids are revealed, every point gets the stone of the higher bidder; a tie goes to the player who didn't pick. First to line up five wins.

You get 10 points a round, and only half of what you save carries over. Spend it all to take this point, or save to overpower your opponent next round? Stack one point, or spread across three? The game is reading where your opponent will bid, and how much.

■ Vs Computer
Easy, Normal and Hard. The first pick alternates each game and your record is kept for each level. Hard mixes its bids so it can't be read.

■ Pass & Play
Share one device. Your bid is cleared from the screen before you hand it over.

■ Online
Create a room and send the six-character code to a friend; the game starts as soon as they join. No sign-up, and bids are exchanged only after both players lock in.

■ Rules on one page
Five short rules and a few tips, always one tap away.

No ads · No in-app purchases · No data collected · Plays offline except online games
```

키워드:

```
gomoku,five in a row,bidding,auction,board game,strategy,bluff,two player,online,multiplayer,brain
```
