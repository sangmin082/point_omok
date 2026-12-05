import XCTest

/// 시뮬레이터에서 실제로 앱을 눌러 보며 주요 흐름을 확인하고 스크린샷을 남긴다.
/// 스크린샷은 xcresult 첨부로 저장되어 ui-tests 워크플로가 아티팩트로 올린다.
final class PlaythroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()
    }

    // MARK: - 도우미

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 라벨에 글자가 든 버튼. 한글은 NSPredicate CONTAINS가 못 미더워 Swift 문자열로 거른다.
    private func tapButton(containing text: String, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if let match = app.buttons.allElementsBoundByIndex.first(where: { $0.label.contains(text) }) {
                match.tap()
                return
            }
            usleep(200_000)
        }
        XCTFail("버튼 없음: \(text)", file: file, line: line)
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tapCell(row: Int, col: Int) {
        let board = element("board")
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        board.coordinate(withNormalizedOffset: CGVector(dx: (Double(col) + 0.5) / 19, dy: (Double(row) + 0.5) / 19)).tap()
    }

    private func tap(_ id: String, times: Int = 1, timeout: TimeInterval = 10,
                     file: StaticString = #filePath, line: UInt = #line) {
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "버튼 없음: \(id)", file: file, line: line)
        for _ in 0..<times { target.tap() }
    }

    /// 여러 버튼 중 먼저 나타나는 것의 식별자
    private func waitForAny(_ ids: [String], timeout: TimeInterval) -> String? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let found = ids.first(where: { app.buttons[$0].exists }) { return found }
            usleep(200_000)
        }
        return nil
    }

    // MARK: - 시나리오

    func testHomeAndRules() {
        XCTAssertTrue(app.staticTexts["입찰 오목"].waitForExistence(timeout: 5))
        shot("01-home")
        tapButton(containing: "규칙 보기")
        XCTAssertTrue(app.staticTexts["세 칸 고르기"].waitForExistence(timeout: 5))
        shot("02-rules")
        tapButton(containing: "닫기")
    }

    func testVsComputerRounds() {
        tapButton(containing: "컴퓨터 대전")
        for round in 1...4 {
            guard let state = waitForAny(["confirm", "submit", "rematch"], timeout: 30) else {
                return XCTFail("라운드 \(round): 진행이 멈춤 — \(element("status").label)")
            }
            if state == "rematch" { break }
            if state == "confirm" {
                // 내가 선: 양 끝을 눌러 세 칸을 고른다. 컴퓨터는 돌 근처에만 두므로
                // 두 번째로 고를 때는 반대쪽 구석을 써서 겹치지 않게 한다
                XCTAssertFalse(app.buttons["confirm"].isEnabled)
                let (row, col) = round <= 2 ? (1, 2) : (17, 14)
                tapCell(row: row, col: col)
                tapCell(row: row, col: col + 2)
                XCTAssertTrue(app.buttons["confirm"].isEnabled, "세 칸이 선택되지 않음")
                if round == 1 { shot("03-choosing") }
                tap("confirm")
            }
            tap("plus-0", times: 3, timeout: 30)
            tap("plus-1", times: 2)
            XCTAssertEqual(element("bid-0").label, "3")
            if round <= 2 { shot("04-bidding-\(round)") }
            tap("submit")
            guard let after = waitForAny(["next", "rematch"], timeout: 60) else {
                return XCTFail("라운드 \(round): 공개되지 않음 — \(element("status").label)")
            }
            XCTAssertTrue(element("board").value.map { "\($0)" }?.contains("\(round * 3)") ?? false,
                          "돌이 \(round * 3)개가 아님: \(String(describing: element("board").value))")
            shot("05-reveal-\(round)")
            if after == "rematch" { break }
            tap("next")
        }
    }

    func testPassAndPlay() {
        tapButton(containing: "함께 하기")
        tap("confirm")                                   // 아직 못 누른다
        XCTAssertFalse(app.buttons["submit"].exists)
        tapCell(row: 9, col: 8)
        tapCell(row: 9, col: 9)
        tapCell(row: 9, col: 10)
        tap("confirm")
        // 흑: A에 전부
        tap("all-0")
        XCTAssertEqual(element("bid-0").label, "10")
        tap("submit")
        XCTAssertTrue(app.buttons["handoff"].waitForExistence(timeout: 5))
        shot("06-handoff")
        tap("handoff")
        // 백: B에 1 — 흑의 입찰이 남아 있으면 안 된다
        XCTAssertEqual(element("bid-0").label, "0")
        tap("plus-1")
        tap("submit")
        XCTAssertTrue(app.buttons["next"].waitForExistence(timeout: 5))
        shot("07-two-player-reveal")
        // 흑은 다 썼고(10), 백은 9가 남아 4가 넘어간다(14)
        XCTAssertTrue(element("points-black").label.contains("10"), element("points-black").label)
        XCTAssertTrue(element("points-white").label.contains("14"), element("points-white").label)
        tap("next")
        XCTAssertTrue(element("status").label.contains("백이 선"), element("status").label)
    }
}
