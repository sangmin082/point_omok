import XCTest

/// App Store 제출용 스크린샷. '함께 하기'에서 정해진 수순으로 두어 매번 같은 화면을 만든다.
/// store-screenshots 워크플로가 6.9" 시뮬레이터에서 이 클래스만 실행한다.
/// 언어는 TEST_RUNNER_STORE_LANG(ko/en)으로 고른다.
final class StoreScreenshots: XCTestCase {

    private var app: XCUIApplication!
    private let isEnglish = ProcessInfo.processInfo.environment["STORE_LANG"] == "en"

    /// 화면 문구 (한국어, 영어)
    private func t(_ ko: String, _ en: String) -> String { isEnglish ? en : ko }

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = isEnglish ? ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            : ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tapButton(containing text: String) {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if let match = app.buttons.allElementsBoundByIndex.first(where: { $0.label.contains(text) }) {
                return match.tap()
            }
            usleep(200_000)
        }
        XCTFail("버튼 없음: \(text)")
    }

    private func tap(_ id: String, times: Int = 1) {
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: 8), "버튼 없음: \(id)")
        for _ in 0..<times { target.tap() }
    }

    private func tapCell(_ row: Int, _ col: Int) {
        let board = app.descendants(matching: .any).matching(identifier: "board").firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        board.coordinate(withNormalizedOffset: CGVector(dx: (Double(col) + 0.5) / 19, dy: (Double(row) + 0.5) / 19)).tap()
    }

    // MARK: - 정해진 한 판

    /// 한 라운드: 가로 세 칸(row, col...col+2)과 [흑, 백]의 입찰
    private struct Round {
        let row: Int, col: Int
        let black: [Int], white: [Int]
    }

    /// 흑이 9번 줄(세로)에 넷을 잇고, 다섯째 라운드에 다섯 번째 칸을 따내 이긴다. 선은 흑부터 번갈아.
    private let script = [
        Round(row: 9, col: 9, black: [5, 0, 3], white: [3, 4, 3]),
        Round(row: 10, col: 8, black: [4, 4, 0], white: [5, 2, 3]),
        Round(row: 11, col: 9, black: [6, 0, 0], white: [3, 3, 4]),
        Round(row: 8, col: 7, black: [2, 0, 7], white: [3, 1, 6]),
        Round(row: 12, col: 8, black: [0, 11, 0], white: [2, 6, 2]),
    ]

    private func choose(_ round: Round) {
        tapCell(round.row, round.col)
        tapCell(round.row, round.col + 2)
    }

    private func enter(_ bid: [Int]) {
        for k in 0..<3 where bid[k] > 0 { tap("plus-\(k)", times: bid[k]) }
    }

    /// 라운드 `index`를 공개 화면까지 진행한다. 선이 먼저 걸고 기기를 넘긴다.
    private func play(_ index: Int, beforeFirstSubmit: (() -> Void)? = nil) {
        let round = script[index]
        let blackPicks = index % 2 == 0
        choose(round)
        tap("confirm")
        enter(blackPicks ? round.black : round.white)
        beforeFirstSubmit?()
        tap("submit")
        tap("handoff")
        enter(blackPicks ? round.white : round.black)
        tap("submit")
    }

    private func startGame(rounds: Int) {
        tapButton(containing: t("함께 하기", "Pass & Play"))
        for index in 0..<rounds {
            play(index)
            tap("next")
        }
    }

    // MARK: - 장면

    func test1_Home() {
        XCTAssertTrue(app.staticTexts[t("입찰 오목", "Bid Gomoku")].waitForExistence(timeout: 5))
        shot("1 홈")
    }

    func test2_Choose() {
        startGame(rounds: 3)
        choose(script[3])
        shot("2 세 칸 고르기")
    }

    func test3_Bid() {
        startGame(rounds: 3)
        play(3, beforeFirstSubmit: { self.shot("3 포인트 걸기") })
        shot("4 입찰 공개")
    }

    func test4_Win() {
        startGame(rounds: 4)
        play(4)
        XCTAssertTrue(app.buttons["rematch"].waitForExistence(timeout: 5))
        shot("5 오목 완성")
    }

    func test5_Rules() {
        tapButton(containing: t("규칙 보기", "Rules"))
        XCTAssertTrue(app.staticTexts[t("세 칸 고르기", "Pick three points")].waitForExistence(timeout: 5))
        shot("6 규칙")
    }
}
