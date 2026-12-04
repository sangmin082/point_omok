import XCTest
@testable import PointOmokCore

final class EngineTests: XCTestCase {
    private func triple(_ r: Int, _ c: Int, _ dr: Int, _ dc: Int) -> Triple {
        Triple((0..<3).map { Board.index(r + $0 * dr, c + $0 * dc) })!
    }

    func testTripleMustBeContiguousLine() {
        XCTAssertNotNil(Triple([0, 1, 2]))                       // 가로
        XCTAssertNotNil(Triple([0, 19, 38]))                     // 세로
        XCTAssertNotNil(Triple([0, 20, 40]))                     // 대각선 ↘
        XCTAssertNotNil(Triple([2, 20, 38]))                     // 대각선 ↙
        XCTAssertNotNil(Triple([40, 0, 20]))                     // 순서는 상관없다
        XCTAssertNil(Triple([0, 1, 3]))                          // 떨어져 있음
        XCTAssertNil(Triple([17, 18, 19]))                       // 줄바꿈을 넘어감
        XCTAssertNil(Triple([0, 1, 20]))                         // 꺾임
        XCTAssertNil(Triple([0, 0, 1]))
        XCTAssertNil(Triple([0, 2, 4]))                          // 한 칸씩 건너뜀
    }

    func testHigherBidWinsAndTieGoesToNonChooser() {
        var game = Game(firstChooser: .black)
        XCTAssertTrue(game.choose(triple(9, 8, 0, 1)))
        let record = game.resolve(black: [5, 3, 0], white: [4, 3, 0])!
        XCTAssertEqual(record.owners, [.black, .white, .white])  // 큰 쪽 / 동점은 후 / 0:0도 후
        XCTAssertEqual(game.board[Board.index(9, 8)], .black)
        XCTAssertEqual(game.board[Board.index(9, 9)], .white)
        XCTAssertEqual(game.board[Board.index(9, 10)], .white)
        XCTAssertEqual(game.chooser, .white)
        XCTAssertEqual(game.round, 2)
    }

    func testLeftoverCarriesHalfRoundedDown() {
        var game = Game(firstChooser: .black)
        game.choose(triple(0, 0, 0, 1))
        game.resolve(black: [3, 0, 0], white: [0, 0, 0])
        XCTAssertEqual(game.points, [10 + 3, 10 + 5])            // 7 → 3, 10 → 5
        game.choose(triple(2, 0, 0, 1))
        game.resolve(black: [0, 0, 0], white: [15, 0, 0])
        XCTAssertEqual(game.points, [10 + 6, 10])                // 13 → 6, 0 → 0
        // 계속 아껴도 19를 넘지 못한다
        XCTAssertEqual(Game.nextPoints(current: 19, spent: 0), 19)
    }

    func testRejectsBadInput() {
        var game = Game(firstChooser: .black)
        XCTAssertNil(game.resolve(black: [0, 0, 0], white: [0, 0, 0]))   // 칸을 안 골랐음
        game.choose(triple(0, 0, 0, 1))
        XCTAssertFalse(game.choose(triple(1, 0, 0, 1)))                  // 이미 골랐음
        XCTAssertNil(game.resolve(black: [6, 5, 0], white: [0, 0, 0]))   // 포인트 초과
        XCTAssertNil(game.resolve(black: [-1, 0, 0], white: [0, 0, 0]))
        XCTAssertNotNil(game.resolve(black: [10, 0, 0], white: [0, 0, 0]))
        XCTAssertFalse(game.choose(triple(0, 0, 0, 1)))                  // 돌이 놓인 칸
    }

    func testFiveInARowWins() {
        let board = Board(rows: ["", ".BBBB"])
        var game = Game(board: board, chooser: .black, points: [10, 10])
        game.choose(triple(1, 5, 0, 1))
        game.resolve(black: [10, 0, 0], white: [9, 0, 0])
        XCTAssertEqual(game.result, .win(.black))
        XCTAssertEqual(game.winningRuns.count, 1)
        XCTAssertEqual(game.winningRuns[0].count, 5)
        XCTAssertFalse(game.choose(triple(5, 5, 0, 1)))
    }

    func testTieOnWinningCellBlocksChooser() {
        let board = Board(rows: ["", ".BBBB"])
        var game = Game(board: board, chooser: .black, points: [10, 10])
        game.choose(triple(1, 5, 0, 1))
        game.resolve(black: [10, 0, 0], white: [10, 0, 0])               // 동점 → 후(백)가 막는다
        XCTAssertNil(game.result)
        XCTAssertEqual(game.board[Board.index(1, 5)], .white)
    }

    func testOverlineCountsAsFive() {
        let board = Board(rows: ["BBB.BB"])
        var game = Game(board: board, chooser: .black, points: [10, 10])
        game.choose(triple(0, 3, 1, 0))
        game.resolve(black: [1, 0, 0], white: [0, 0, 0])
        XCTAssertEqual(game.result, .win(.black))
        XCTAssertEqual(game.winningRuns[0].count, 6)
    }

    func testSimultaneousFivesMoreLinesWins() {
        // (2,2): 흑의 세로 줄(과 가로 줄)을 완성 / (3,3): 백의 가로 줄을 완성
        func play(row2: String) -> Game {
            let board = Board(rows: [
                "..B",
                "..B",
                row2,
                "..B.WWWW",
                "..B",
            ])
            var game = Game(board: board, chooser: .black, points: [10, 10])
            game.choose(triple(2, 2, 1, 1))                              // (2,2),(3,3),(4,4)
            game.resolve(black: [10, 0, 0], white: [0, 5, 5])
            return game
        }
        let even = play(row2: "BB.B")
        XCTAssertEqual(even.board.fiveRuns(of: .black).count, 1)
        XCTAssertEqual(even.board.fiveRuns(of: .white).count, 1)
        XCTAssertEqual(even.result, .draw)                               // 한 줄씩 → 무승부
        XCTAssertEqual(even.winningRuns.count, 2)

        let more = play(row2: "BB.BB")
        XCTAssertEqual(more.board.fiveRuns(of: .black).count, 2)
        XCTAssertEqual(more.board.fiveRuns(of: .white).count, 1)
        XCTAssertEqual(more.result, .win(.black))                        // 두 줄 > 한 줄
    }
}
