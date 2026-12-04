import Foundation

public enum GameResult: Equatable, Sendable {
    case win(Player)
    case draw

    public var winner: Player? {
        if case .win(let player) = self { return player }
        return nil
    }
}

/// 한 라운드의 기록: 고른 칸, 양쪽이 건 포인트, 그 결과.
public struct RoundRecord: Equatable, Sendable {
    public let round: Int
    public let chooser: Player
    public let triple: Triple
    /// [흑, 백] 각각 세 칸(A, B, C)에 건 포인트
    public let bids: [[Int]]
    /// 세 칸에 놓인 돌의 주인
    public let owners: [Player]
    public let pointsBefore: [Int]
    public let pointsAfter: [Int]
}

/// 포인트 입찰 오목의 진행.
///
/// 한 라운드: 선 플레이어가 `choose`로 세 칸을 고르고 → 양쪽이 칸마다 포인트를 걸면 `resolve`가
/// 돌을 놓고 승패를 판정한다. 다음 라운드에는 선이 바뀐다.
public struct Game: Equatable, Sendable {
    /// 매 라운드 받는 포인트
    public static let income = 10

    public private(set) var board = Board()
    /// 이번 라운드에 세 칸을 고르는 쪽
    public private(set) var chooser: Player
    /// [흑, 백] 이번 라운드에 쓸 수 있는 포인트
    public private(set) var points = [Game.income, Game.income]
    public private(set) var round = 1
    /// 이번 라운드에 고른 세 칸 (아직 안 골랐으면 nil)
    public private(set) var triple: Triple?
    public private(set) var result: GameResult?
    /// 승부를 가른 오목 줄들 (양쪽이 동시에 만들었으면 둘 다)
    public private(set) var winningRuns: [[Int]] = []
    public private(set) var history: [RoundRecord] = []

    public init(firstChooser: Player = .black) {
        chooser = firstChooser
    }

    /// 임의의 국면에서 시작한다 (테스트·AI 검증용).
    public init(board: Board, chooser: Player, points: [Int]) {
        precondition(points.count == 2)
        self.board = board
        self.chooser = chooser
        self.points = points
    }

    public var isOver: Bool { result != nil }
    public func points(of player: Player) -> Int { points[player.rawValue] }

    /// 쓰고 남은 포인트는 절반(소수점 버림)만 다음 라운드로 넘어간다.
    public static func nextPoints(current: Int, spent: Int) -> Int {
        income + (current - spent) / 2
    }

    public func canChoose(_ triple: Triple) -> Bool {
        !isOver && self.triple == nil && triple.isOpen(on: board)
    }

    @discardableResult
    public mutating func choose(_ triple: Triple) -> Bool {
        guard canChoose(triple) else { return false }
        self.triple = triple
        return true
    }

    public func isValidBid(_ bid: [Int], for player: Player) -> Bool {
        bid.count == 3 && bid.allSatisfy { $0 >= 0 } && bid.reduce(0, +) <= points(of: player)
    }

    /// 양쪽의 입찰을 공개해 돌을 놓는다. 더 많이 건 쪽의 돌이 놓이고, 같으면 고르지 않은 쪽의 돌이 놓인다.
    @discardableResult
    public mutating func resolve(black: [Int], white: [Int]) -> RoundRecord? {
        guard !isOver, let triple, isValidBid(black, for: .black), isValidBid(white, for: .white) else {
            return nil
        }
        let bids = [black, white]
        let nonChooser = chooser.other
        var owners: [Player] = []
        for k in 0..<3 {
            let mine = bids[chooser.rawValue][k], theirs = bids[nonChooser.rawValue][k]
            let owner = mine > theirs ? chooser : nonChooser
            owners.append(owner)
            board.place(owner, at: triple.cells[k])
        }

        let before = points
        points = [
            Game.nextPoints(current: before[0], spent: black.reduce(0, +)),
            Game.nextPoints(current: before[1], spent: white.reduce(0, +)),
        ]
        let record = RoundRecord(round: round, chooser: chooser, triple: triple, bids: bids,
                                 owners: owners, pointsBefore: before, pointsAfter: points)
        history.append(record)
        self.triple = nil

        // 승패: 먼저 오목을 만든 쪽. 같은 라운드에 둘 다 만들었으면 더 많은 줄을 만든 쪽.
        let blackRuns = board.fiveRuns(of: .black), whiteRuns = board.fiveRuns(of: .white)
        if !blackRuns.isEmpty || !whiteRuns.isEmpty {
            winningRuns = blackRuns + whiteRuns
            if blackRuns.count > whiteRuns.count {
                result = .win(.black)
            } else if whiteRuns.count > blackRuns.count {
                result = .win(.white)
            } else {
                result = .draw
            }
        } else if !board.hasAnyTriple {
            result = .draw
        } else {
            round += 1
            chooser = nonChooser
        }
        return record
    }
}
