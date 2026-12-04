import XCTest
@testable import PointOmokCore

final class BotTests: XCTestCase {
    private func triple(_ r: Int, _ c: Int, _ dr: Int, _ dc: Int) -> Triple {
        Triple((0..<3).map { Board.index(r + $0 * dr, c + $0 * dc) })!
    }

    /// 한 판을 끝까지 둔다. 반환: 결과와 라운드 수
    private func playGame(black: BotLevel, white: BotLevel, seed: UInt64, maxRounds: Int = 60) -> (GameResult?, Int) {
        var bots = [Bot(level: black, seed: seed), Bot(level: white, seed: seed &+ 1)]
        var game = Game(firstChooser: seed % 2 == 0 ? .black : .white)
        while !game.isOver && game.round <= maxRounds {
            guard let pick = bots[game.chooser.rawValue].chooseTriple(game: game) else { break }
            XCTAssertTrue(game.choose(pick))
            let b = bots[0].bid(game: game, as: .black), w = bots[1].bid(game: game, as: .white)
            XCTAssertTrue(game.isValidBid(b, for: .black), "\(b)")
            XCTAssertTrue(game.isValidBid(w, for: .white), "\(w)")
            XCTAssertNotNil(game.resolve(black: b, white: w))
        }
        return (game.result, game.round)
    }

    func testBidsAreAlwaysLegal() {
        for level in BotLevel.allCases {
            let (_, rounds) = playGame(black: level, white: .easy, seed: 7, maxRounds: level == .hard ? 6 : 15)
            XCTAssertGreaterThan(rounds, 1)
        }
    }

    func testTakesWinWhenRicher() {
        // 흑이 선이고 포인트가 더 많다: 완성 칸에 상대가 가진 것보다 많이 걸면 반드시 이긴다
        let board = Board(rows: ["", ".BBBB", "", ".WW"])
        for level in [BotLevel.normal, .hard] {
            for seed in 0..<5 {
                var game = Game(board: board, chooser: .black, points: [15, 10])
                var bot = Bot(level: level, seed: UInt64(seed))
                let pick = bot.chooseTriple(game: game)!
                XCTAssertTrue(pick.cells.contains(Board.index(1, 5)) || pick.cells.contains(Board.index(1, 0)),
                              "\(level) seed \(seed): 완성 칸을 고르지 않음 \(pick.cells)")
                game.choose(pick)
                let bid = bot.bid(game: game, as: .black)
                game.resolve(black: bid, white: [10, 0, 0].enumerated().map { pick.cells[$0.offset] == Board.index(1, 5) || pick.cells[$0.offset] == Board.index(1, 0) ? 10 : 0 })
                XCTAssertEqual(game.result, .win(.black), "\(level) seed \(seed): \(bid)")
            }
        }
    }

    func testBlocksWinningCell() {
        // 백(후)은 흑의 완성 칸에 흑이 가진 만큼 걸어야 한다 (동점이면 후의 돌)
        let board = Board(rows: ["", ".BBBB", "", ".WW"])
        for level in [BotLevel.normal, .hard] {
            for seed in 0..<5 {
                var game = Game(board: board, chooser: .black, points: [10, 10])
                game.choose(triple(1, 5, 0, 1))
                var bot = Bot(level: level, seed: UInt64(seed))
                let bid = bot.bid(game: game, as: .white)
                XCTAssertEqual(bid[0], 10, "\(level) seed \(seed): \(bid)")
            }
        }
    }

    func testChooserAvoidsHandingOverTheWin() {
        // 백이 선: 흑의 완성 칸이 든 세 칸을 고르면 동점으로도 흑이 가져간다
        let board = Board(rows: ["", ".BBBB", "", ".WW"])
        for seed in 0..<5 {
            let game = Game(board: board, chooser: .white, points: [10, 10])
            var bot = Bot(level: .hard, seed: UInt64(seed))
            let pick = bot.chooseTriple(game: game)!
            XCTAssertFalse(pick.cells.contains(Board.index(1, 5)), "seed \(seed)")
            XCTAssertFalse(pick.cells.contains(Board.index(1, 0)), "seed \(seed)")
        }
    }

    /// 난이도 순서 검증 — 오래 걸려서 STRENGTH=1일 때만 돈다 (`swift test -c release`).
    func testStrengthOrdering() throws {
        guard let games = ProcessInfo.processInfo.environment["STRENGTH"].flatMap(Int.init) else {
            throw XCTSkip("STRENGTH=<판 수>로 켠다")
        }
        for (strong, weak) in [(BotLevel.hard, BotLevel.normal), (.normal, .easy), (.hard, .easy)] {
            var wins = 0, losses = 0, draws = 0, rounds = 0
            let start = Date()
            for g in 0..<games {
                // 돌 색을 번갈아 준다
                let strongIsBlack = g % 2 == 0
                let (result, r) = playGame(black: strongIsBlack ? strong : weak, white: strongIsBlack ? weak : strong,
                                           seed: UInt64(g * 7 + 3), maxRounds: 80)
                rounds += r
                switch result?.winner {
                case .black?: if strongIsBlack { wins += 1 } else { losses += 1 }
                case .white?: if strongIsBlack { losses += 1 } else { wins += 1 }
                default: draws += 1
                }
            }
            print("\(strong) vs \(weak): \(wins)승 \(losses)패 \(draws)무, 평균 \(rounds / games)라운드, \(Int(Date().timeIntervalSince(start)))초")
            XCTAssertGreaterThan(wins, losses, "\(strong) vs \(weak)")
        }
    }
}
