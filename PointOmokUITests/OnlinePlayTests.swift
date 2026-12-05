import CryptoKit
import XCTest

/// 실제 릴레이 서버로 온라인 대전을 확인한다.
/// 시뮬레이터의 앱이 방을 만들고, 테스트 코드가 별도 WebSocket으로 그 방에 들어가 상대 역할을 한다.
@MainActor
final class OnlinePlayTests: XCTestCase {

    /// 테스트 쪽 상대 플레이어 (서버 프로토콜을 직접 말한다)
    private final class Peer {
        let task: URLSessionWebSocketTask

        init(url: URL) {
            task = URLSession.shared.webSocketTask(with: url)
            task.resume()
        }

        func send(_ json: [String: Any]) async throws {
            let data = try JSONSerialization.data(withJSONObject: json)
            try await task.send(.string(String(decoding: data, as: UTF8.self)))
        }

        func receive() async throws -> [String: Any] {
            guard case .string(let text) = try await task.receive(),
                  let json = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
            else { return [:] }
            return json
        }

        /// 상대(앱)가 보낸 내용
        func receiveMove() async throws -> [String: Any] {
            let message = try await receive()
            return message["move"] as? [String: Any] ?? [:]
        }
    }

    private var app: XCUIApplication!

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func seal(_ bid: [Int], _ salt: String) -> String {
        let text = bid.map(String.init).joined(separator: ",") + ":" + salt
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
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

    private func tapCell(row: Int, col: Int) {
        let board = element("board")
        XCTAssertTrue(board.waitForExistence(timeout: 5))
        board.coordinate(withNormalizedOffset: CGVector(dx: (Double(col) + 0.5) / 19, dy: (Double(row) + 0.5) / 19)).tap()
    }

    func testOnlineGameAgainstPeer() async throws {
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]
        app.launch()

        tapButton(containing: "온라인 대전")
        tapButton(containing: "방 만들기")

        // 무료 서버가 잠들어 있으면 깨어나는 데 최대 1분 정도 걸린다
        let codeLabel = app.staticTexts["createdRoomCode"]
        XCTAssertTrue(codeLabel.waitForExistence(timeout: 120), "방코드가 나타나지 않았습니다")
        let code = codeLabel.label
        XCTAssertEqual(code.count, 6)
        shot("11-online-room")

        // 테스트가 상대가 되어 입장
        let peer = Peer(url: URL(string: "wss://reverse-chess-server.onrender.com")!)
        try await peer.send(["type": "join", "code": code, "game": "pointomok"])
        let joined = try await peer.receive()
        XCTAssertEqual(joined["type"] as? String, "joined")
        let start = try await peer.receive()
        let first = try XCTUnwrap(start["first"] as? Int)
        var peerPicks = first == (joined["player"] as? Int)   // 첫 선이 테스트 쪽인가

        // 두 라운드: 선이 한 번씩 돌아간다
        let peerBids = [[0, 1, 0], [2, 0, 0]]
        var appPoints = 10, peerPoints = 10
        for round in 0..<2 {
            let cells: [Int]
            if peerPicks {
                cells = [19 * 9 + 8, 19 * 9 + 9, 19 * 9 + 10].map { $0 + 19 * round }
                try await peer.send(["type": "move", "move": ["pick": cells]])
            } else {
                XCTAssertTrue(app.buttons["confirm"].waitForExistence(timeout: 15), element("status").label)
                tapCell(row: 3 + round, col: 2)
                tapCell(row: 3 + round, col: 4)
                app.buttons["confirm"].tap()
                let pick = try await peer.receiveMove()
                cells = try XCTUnwrap(pick["pick"] as? [Int], "앱이 고른 칸이 전달되지 않았습니다")
                XCTAssertEqual(cells, [2, 3, 4].map { 19 * (3 + round) + $0 })
            }

            // 앱: A에 4 → 봉인만 먼저 온다
            XCTAssertTrue(app.buttons["plus-0"].waitForExistence(timeout: 15), element("status").label)
            for _ in 0..<4 { app.buttons["plus-0"].tap() }
            app.buttons["submit"].tap()
            let commit = try await peer.receiveMove()
            let appSeal = try XCTUnwrap(commit["commit"] as? String, "봉인이 아니라 \(commit)이(가) 왔습니다")
            XCTAssertNil(commit["bid"], "봉인 단계에서 값이 새어 나왔습니다")
            if round == 0 { shot("12-online-waiting") }

            // 상대: 봉인 → 앱의 공개 확인 → 공개
            let salt = "salt-\(round)"
            try await peer.send(["type": "move", "move": ["commit": seal(peerBids[round], salt)]])
            let reveal = try await peer.receiveMove()
            let appBid = try XCTUnwrap(reveal["bid"] as? [Int])
            let appSalt = try XCTUnwrap(reveal["salt"] as? String)
            XCTAssertEqual(appBid, [4, 0, 0])
            XCTAssertEqual(seal(appBid, appSalt), appSeal, "앱의 공개 값이 봉인과 다릅니다")
            try await peer.send(["type": "move", "move": ["bid": peerBids[round], "salt": salt]])

            XCTAssertTrue(app.buttons["next"].waitForExistence(timeout: 10), element("status").label)
            appPoints = 10 + (appPoints - 4) / 2
            peerPoints = 10 + (peerPoints - peerBids[round].reduce(0, +)) / 2
            // 앱의 돌 색: 첫 선이 흑
            let appIsBlack = first != (joined["player"] as? Int)
            XCTAssertTrue(element(appIsBlack ? "points-black" : "points-white").label.contains("\(appPoints)"))
            XCTAssertTrue(element(appIsBlack ? "points-white" : "points-black").label.contains("\(peerPoints)"))
            shot("13-online-reveal-\(round + 1)")
            if round == 0 { app.buttons["next"].tap() }
            peerPicks.toggle()
        }

        // 상대가 나가면 앱이 알려 준다
        peer.task.cancel(with: .goingAway, reason: nil)
        let left = app.staticTexts["상대가 나가서 대국이 끝났습니다"]
        XCTAssertTrue(left.waitForExistence(timeout: 15), "상대 퇴장이 표시되지 않았습니다")
        shot("14-online-left")
    }
}
