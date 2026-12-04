import Foundation

/// 두 플레이어. 흑·백은 돌 색일 뿐이고, 누가 먼저 칸을 고르는지는 `Game.chooser`가 정한다.
public enum Player: Int, CaseIterable, Codable, Sendable {
    case black = 0
    case white = 1

    public var other: Player { self == .black ? .white : .black }
    var stone: UInt8 { UInt8(rawValue + 1) }
}

/// 19×19 판. 칸은 0...360의 번호(행 × 19 + 열)로 가리킨다.
public struct Board: Equatable, Sendable {
    public static let size = 19
    public static let count = size * size
    /// 줄의 네 방향: 가로, 세로, 대각선(↘), 대각선(↙)
    static let directions: [(dr: Int, dc: Int)] = [(0, 1), (1, 0), (1, 1), (1, -1)]

    /// 0 = 빈칸, 1 = 흑, 2 = 백
    private(set) var cells = [UInt8](repeating: 0, count: Board.count)

    public init() {}

    /// 테스트·화면 예시용: "B"/"W"와 그 밖의 글자(빈칸)로 된 줄들을 왼쪽 위부터 채운다.
    public init(rows: [String]) {
        for (r, line) in rows.enumerated() where r < Board.size {
            for (c, ch) in line.enumerated() where c < Board.size {
                if ch == "B" { cells[Board.index(r, c)] = Player.black.stone }
                if ch == "W" { cells[Board.index(r, c)] = Player.white.stone }
            }
        }
    }

    public static func index(_ row: Int, _ col: Int) -> Int { row * size + col }
    public static func row(_ index: Int) -> Int { index / size }
    public static func col(_ index: Int) -> Int { index % size }
    static func inside(_ row: Int, _ col: Int) -> Bool {
        row >= 0 && row < size && col >= 0 && col < size
    }

    public subscript(index: Int) -> Player? {
        switch cells[index] {
        case 1: return .black
        case 2: return .white
        default: return nil
        }
    }

    public func isEmpty(_ index: Int) -> Bool { cells[index] == 0 }
    public var stoneCount: Int { cells.reduce(0) { $0 + ($1 == 0 ? 0 : 1) } }

    mutating func place(_ player: Player, at index: Int) {
        cells[index] = player.stone
    }

    mutating func clear(_ index: Int) {
        cells[index] = 0
    }

    /// 다섯 개 이상 이어진 줄들. 여섯 개 이상(장목)도 한 줄로 센다.
    public func fiveRuns(of player: Player) -> [[Int]] {
        let stone = player.stone
        var runs: [[Int]] = []
        for index in 0..<Board.count where cells[index] == stone {
            let r = Board.row(index), c = Board.col(index)
            for (dr, dc) in Board.directions {
                // 줄의 첫 돌에서만 센다
                let pr = r - dr, pc = c - dc
                if Board.inside(pr, pc), cells[Board.index(pr, pc)] == stone { continue }
                var run = [index]
                var nr = r + dr, nc = c + dc
                while Board.inside(nr, nc), cells[Board.index(nr, nc)] == stone {
                    run.append(Board.index(nr, nc))
                    nr += dr
                    nc += dc
                }
                if run.count >= 5 { runs.append(run) }
            }
        }
        return runs
    }

    /// 고를 수 있는 세 칸(빈칸 셋이 한 줄로 연속)이 하나라도 남아 있는가
    public var hasAnyTriple: Bool {
        for index in 0..<Board.count where cells[index] == 0 {
            let r = Board.row(index), c = Board.col(index)
            for (dr, dc) in Board.directions {
                let r2 = r + 2 * dr, c2 = c + 2 * dc
                guard Board.inside(r2, c2) else { continue }
                if cells[Board.index(r + dr, c + dc)] == 0, cells[Board.index(r2, c2)] == 0 { return true }
            }
        }
        return false
    }
}

/// 선 플레이어가 고르는 세 칸. 가로·세로·대각선 중 하나로 연속해야 한다.
public struct Triple: Equatable, Hashable, Sendable {
    /// 판 번호가 작은 칸부터 (A, B, C)
    public let cells: [Int]

    public init?(_ cells: [Int]) {
        guard cells.count == 3, Set(cells).count == 3,
              cells.allSatisfy({ $0 >= 0 && $0 < Board.count }) else { return nil }
        let sorted = cells.sorted()
        let dr = Board.row(sorted[1]) - Board.row(sorted[0])
        let dc = Board.col(sorted[1]) - Board.col(sorted[0])
        guard Board.directions.contains(where: { $0.dr == dr && $0.dc == dc }),
              Board.row(sorted[2]) - Board.row(sorted[1]) == dr,
              Board.col(sorted[2]) - Board.col(sorted[1]) == dc else { return nil }
        self.cells = sorted
    }

    /// 세 칸이 모두 비어 있는가
    public func isOpen(on board: Board) -> Bool {
        cells.allSatisfy { board.isEmpty($0) }
    }
}
