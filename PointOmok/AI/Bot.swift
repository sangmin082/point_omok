import Foundation

public enum BotLevel: String, CaseIterable, Codable, Sendable {
    case easy, normal, hard
}

/// 재현 가능한 난수 (테스트에서 씨앗을 고정한다)
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// 컴퓨터 상대.
///
/// 입찰은 동시에 내는 수라서 '최선의 한 수'가 없다. 그래서 한 라운드를 영합 행렬 게임으로 보고
/// (내 입찰 × 상대 입찰 → 판의 가치 + 남긴 포인트의 가치) 후회 최소화(regret matching+)로
/// 섞어 쓰는 전략을 구한 뒤 그 분포에서 입찰을 뽑는다. 읽히지 않으면서 손해 보지 않는 입찰이 된다.
///
/// - 쉬움: 행렬 게임을 풀지 않고 칸의 가치에 비례해 대충 나눠 건다.
/// - 보통: 풀어서 걸지만 세 번에 한 번쯤은 쉬움처럼 걸고, 고를 칸은 얕게 본다.
/// - 어려움: 충분히 풀어서 건다. 고를 칸도 후보마다 풀어 보고 고른다.
public struct Bot: Sendable {
    public let level: BotLevel
    private var rng: SplitMix64

    public init(level: BotLevel, seed: UInt64? = nil) {
        self.level = level
        rng = SplitMix64(state: seed ?? UInt64.random(in: 0...UInt64.max))
    }

    // MARK: - 판 평가

    static let winValue = 1_000_000.0
    /// 다음 라운드에 선이 되는 쪽이 완성 칸을 갖고 포인트도 더 많으면 사실상 막을 수 없다
    static let forcedValue = 250_000.0
    /// 다음 라운드로 넘긴 포인트 1점의 가치
    static let carryValue = 9.0
    /// 다섯 칸 창 안에 한쪽 돌만 있을 때, 돌 개수별 가치
    static let windowWeights: [Double] = [0, 1, 5, 26, 130, 0]

    /// 판 위의 모든 다섯 칸 창 (칸 번호 다섯 개씩)
    static let windows: [[Int]] = {
        var all: [[Int]] = []
        for r in 0..<Board.size {
            for c in 0..<Board.size {
                for (dr, dc) in Board.directions where Board.inside(r + 4 * dr, c + 4 * dc) {
                    all.append((0..<5).map { Board.index(r + $0 * dr, c + $0 * dc) })
                }
            }
        }
        return all
    }()

    /// `me` 입장에서 본 판의 가치와, 각자 '놓으면 오목이 되는 칸'이 있는지
    static func evaluate(_ board: Board, for me: Player) -> (score: Double, myWinCell: Bool, oppWinCell: Bool) {
        var score = 0.0
        var myWin = false, oppWin = false
        let mine = me.stone
        board.cells.withUnsafeBufferPointer { cells in
            for window in windows {
                var m = 0, o = 0
                for index in window {
                    let v = cells[index]
                    if v == 0 { continue }
                    if v == mine { m += 1 } else { o += 1 }
                }
                if o == 0 {
                    score += windowWeights[m]
                    if m == 4 { myWin = true }
                } else if m == 0 {
                    score -= windowWeights[o]
                    if o == 4 { oppWin = true }
                }
            }
        }
        return (score, myWin, oppWin)
    }

    // MARK: - 한 라운드의 행렬 게임

    /// 세 칸의 주인이 정해지는 8가지 경우의 가치 (비트 k가 1이면 k번째 칸이 내 것)
    struct Stage {
        var value = [Double](repeating: 0, count: 8)
        /// 승패가 갈려서 남은 포인트가 의미 없는 경우
        var terminal = [Bool](repeating: false, count: 8)
        /// 다음 라운드의 선이 완성 칸을 갖게 되는 경우
        var nextChooserThreat = [Bool](repeating: false, count: 8)
        let iAmChooser: Bool
        let myPoints: Int
        let oppPoints: Int
    }

    static func makeStage(game: Game, triple: Triple, me: Player) -> Stage {
        var stage = Stage(iAmChooser: game.chooser == me,
                          myPoints: game.points(of: me), oppPoints: game.points(of: me.other))
        let base = evaluate(game.board, for: me).score
        for mask in 0..<8 {
            var board = game.board
            for k in 0..<3 {
                board.place(mask & (1 << k) != 0 ? me : me.other, at: triple.cells[k])
            }
            let myRuns = board.fiveRuns(of: me).count, oppRuns = board.fiveRuns(of: me.other).count
            if myRuns > 0 || oppRuns > 0 {
                stage.terminal[mask] = true
                stage.value[mask] = myRuns > oppRuns ? winValue : (oppRuns > myRuns ? -winValue : 0)
                continue
            }
            let eval = evaluate(board, for: me)
            stage.value[mask] = eval.score - base
            // 다음 라운드의 선은 지금 고르지 않은 쪽
            stage.nextChooserThreat[mask] = stage.iAmChooser ? eval.oppWinCell : eval.myWinCell
        }
        return stage
    }

    /// 낼 수 있는 입찰들. 상대 포인트보다 많이 거는 것은 낭비라 잘라 낸다.
    static func bidVectors(points: Int, cap: Int) -> [[UInt8]] {
        var all: [[UInt8]] = []
        let top = min(points, cap)
        for a in 0...top {
            for b in 0...min(top, points - a) {
                for c in 0...min(top, points - a - b) {
                    all.append([UInt8(a), UInt8(b), UInt8(c)])
                }
            }
        }
        return all
    }

    struct Solution {
        let bids: [[UInt8]]
        /// 각 입찰을 낼 확률
        let strategy: [Double]
        /// 내 입장의 기대 가치
        let value: Double
    }

    /// regret matching+으로 행렬 게임의 근사 균형을 구한다.
    static func solve(_ stage: Stage, iterations: Int) -> Solution {
        // 동점이면 고르지 않은 쪽 돌이 놓인다: 이기려면 선은 상대+1, 후는 상대와 같게만 걸면 된다
        let mine = bidVectors(points: stage.myPoints, cap: stage.oppPoints + (stage.iAmChooser ? 1 : 0))
        let opps = bidVectors(points: stage.oppPoints, cap: stage.myPoints + (stage.iAmChooser ? 0 : 1))
        let n = mine.count, m = opps.count

        // 평탄화: 입찰 세 칸 + 넘길 포인트
        var a = [UInt8](repeating: 0, count: n * 3), b = [UInt8](repeating: 0, count: m * 3)
        var carryA = [Double](repeating: 0, count: n), carryB = [Double](repeating: 0, count: m)
        for i in 0..<n {
            for k in 0..<3 { a[i * 3 + k] = mine[i][k] }
            carryA[i] = Double((stage.myPoints - mine[i].reduce(0) { $0 + Int($1) }) / 2)
        }
        for j in 0..<m {
            for k in 0..<3 { b[j * 3 + k] = opps[j][k] }
            carryB[j] = Double((stage.oppPoints - opps[j].reduce(0) { $0 + Int($1) }) / 2)
        }
        let tieToMe: UInt8 = stage.iAmChooser ? 0 : 1
        let value = stage.value, terminal = stage.terminal, threat = stage.nextChooserThreat
        let anyThreat = threat.contains(true)

        var x = [Double](repeating: 1.0 / Double(n), count: n)
        var y = [Double](repeating: 1.0 / Double(m), count: m)
        var regretX = [Double](repeating: 0, count: n), regretY = [Double](repeating: 0, count: m)
        var sumX = [Double](repeating: 0, count: n)
        var u = [Double](repeating: 0, count: n), v = [Double](repeating: 0, count: m)
        var lastValue = 0.0

        for t in 1...max(1, iterations) {
            for j in 0..<m { v[j] = 0 }
            a.withUnsafeBufferPointer { a in
                b.withUnsafeBufferPointer { b in
                    y.withUnsafeBufferPointer { y in
                        v.withUnsafeMutableBufferPointer { v in
                            for i in 0..<n {
                                let a0 = a[i * 3] &+ tieToMe, a1 = a[i * 3 + 1] &+ tieToMe, a2 = a[i * 3 + 2] &+ tieToMe
                                let xi = x[i], ci = carryA[i]
                                var ui = 0.0
                                for j in 0..<m {
                                    // 내 것이 되는 칸: (내 입찰 + 동점 보정) > 상대 입찰
                                    var mask = 0
                                    if a0 > b[j * 3] { mask |= 1 }
                                    if a1 > b[j * 3 + 1] { mask |= 2 }
                                    if a2 > b[j * 3 + 2] { mask |= 4 }
                                    var payoff = value[mask]
                                    if !terminal[mask] {
                                        let cj = carryB[j]
                                        payoff += carryValue * (ci - cj)
                                        if anyThreat && threat[mask] {
                                            if tieToMe == 1 {
                                                if ci > cj { payoff += forcedValue }
                                            } else if cj > ci {
                                                payoff -= forcedValue
                                            }
                                        }
                                    }
                                    ui += y[j] * payoff
                                    v[j] += xi * payoff
                                }
                                u[i] = ui
                            }
                        }
                    }
                }
            }
            var expected = 0.0
            for i in 0..<n { expected += x[i] * u[i] }
            lastValue = expected

            // 뒤로 갈수록 무겁게 평균을 낸다
            let weight = Double(t)
            for i in 0..<n { sumX[i] += weight * x[i] }

            var totalX = 0.0, totalY = 0.0
            for i in 0..<n {
                regretX[i] = max(0, regretX[i] + u[i] - expected)
                totalX += regretX[i]
            }
            for j in 0..<m {
                regretY[j] = max(0, regretY[j] + expected - v[j])
                totalY += regretY[j]
            }
            for i in 0..<n { x[i] = totalX > 0 ? regretX[i] / totalX : 1.0 / Double(n) }
            for j in 0..<m { y[j] = totalY > 0 ? regretY[j] / totalY : 1.0 / Double(m) }
        }

        let total = sumX.reduce(0, +)
        return Solution(bids: mine, strategy: sumX.map { $0 / total }, value: lastValue)
    }

    // MARK: - 입찰

    /// `player`로서 이번 라운드의 세 칸에 걸 포인트
    public mutating func bid(game: Game, as player: Player) -> [Int] {
        guard let triple = game.triple else { return [0, 0, 0] }
        let stage = Bot.makeStage(game: game, triple: triple, me: player)
        switch level {
        case .easy:
            return simpleBid(stage)
        case .normal:
            if Double.random(in: 0..<1, using: &rng) < 0.35 { return simpleBid(stage) }
            return sample(Bot.solve(stage, iterations: 40))
        case .hard:
            return sample(Bot.solve(stage, iterations: 40))
        }
    }

    /// 풀어 낸 분포에서 입찰 하나를 뽑는다. 거의 안 쓰는 입찰(풀이의 잔재)은 버린다.
    private mutating func sample(_ solution: Solution) -> [Int] {
        let top = solution.strategy.max() ?? 0
        let kept = solution.strategy.map { $0 >= top * 0.15 ? $0 : 0 }
        var pick = Double.random(in: 0..<1, using: &rng) * kept.reduce(0, +)
        for (i, p) in kept.enumerated() where p > 0 {
            pick -= p
            if pick <= 0 { return solution.bids[i].map(Int.init) }
        }
        let best = solution.strategy.firstIndex(of: top) ?? 0
        return solution.bids[best].map(Int.init)
    }

    /// 칸마다 '내 것일 때와 아닐 때의 차이'에 비례해 나눠 건다.
    private mutating func simpleBid(_ stage: Stage) -> [Int] {
        var importance = [Double](repeating: 0, count: 3)
        for k in 0..<3 {
            var with = 0.0, without = 0.0
            for mask in 0..<8 {
                if mask & (1 << k) != 0 { with += stage.value[mask] } else { without += stage.value[mask] }
            }
            importance[k] = max(1, (with - without) / 4) * Double.random(in: 0.6...1.4, using: &rng)
        }
        let total = importance.reduce(0, +)
        // 승패가 걸린 칸이 있으면 거기에 전부 건다
        if let top = importance.max(), top > 2_000, let k = importance.firstIndex(of: top) {
            var all = [0, 0, 0]
            all[k] = stage.myPoints
            return all
        }
        let spend = Int((Double(stage.myPoints) * Double.random(in: 0.5...1.0, using: &rng)).rounded())
        var bids = importance.map { Int(Double(spend) * $0 / total) }
        var left = spend - bids.reduce(0, +)
        while left > 0 {
            bids[importance.firstIndex(of: importance.max()!)!] += 1
            left -= 1
        }
        return bids
    }

    // MARK: - 세 칸 고르기

    /// 선 플레이어로서 고를 세 칸. 고를 칸이 없으면 nil.
    public mutating func chooseTriple(game: Game) -> Triple? {
        let me = game.chooser
        let board = game.board
        let candidates = Bot.candidateTriples(board)
        guard !candidates.isEmpty else { return nil }
        if board.stoneCount == 0 {
            // 첫 수: 한가운데를 지나는 세 칸
            let center = Board.index(9, 9)
            let through = candidates.filter { $0.cells[1] == center }
            if let pick = through.randomElement(using: &rng) { return pick }
        }

        // 빠른 점수: 칸마다 (내가 얻는 것 − 상대가 얻는 것). 선은 동점에서 지므로 상대에게도 좋은 칸은 피한다.
        let base = Bot.evaluate(board, for: me).score
        var gain = [Int: (mine: Double, theirs: Double)]()
        func cellGain(_ index: Int) -> (mine: Double, theirs: Double) {
            if let cached = gain[index] { return cached }
            var copy = board
            copy.place(me, at: index)
            let mine = copy.fiveRuns(of: me).isEmpty ? Bot.evaluate(copy, for: me).score - base : Bot.winValue
            copy.place(me.other, at: index)
            let theirs = copy.fiveRuns(of: me.other).isEmpty ? base - Bot.evaluate(copy, for: me).score : Bot.winValue
            gain[index] = (mine, theirs)
            return (mine, theirs)
        }
        var scored: [(triple: Triple, quick: Double, mine: Double)] = []
        for triple in candidates {
            var quick = 0.0, mine = 0.0
            for index in triple.cells {
                let g = cellGain(index)
                quick += g.mine - 0.9 * g.theirs
                mine += g.mine
            }
            quick += Double.random(in: 0..<2, using: &rng)
            scored.append((triple, quick, mine))
        }
        scored.sort { $0.quick > $1.quick }

        if level == .easy {
            return scored.prefix(6).randomElement(using: &rng)?.triple
        }

        // 후보마다 한 라운드를 풀어 보고 기대 가치가 가장 큰 것을 고른다
        var shortlist = Array(scored.prefix(level == .hard ? 8 : 4))
        let aggressive = scored.sorted { $0.mine > $1.mine }.prefix(level == .hard ? 4 : 2)
        for entry in aggressive where !shortlist.contains(where: { $0.triple == entry.triple }) {
            shortlist.append(entry)
        }
        var best: (triple: Triple, value: Double)?
        for entry in shortlist {
            var trial = game
            guard trial.choose(entry.triple) else { continue }
            let stage = Bot.makeStage(game: trial, triple: entry.triple, me: me)
            let value = Bot.solve(stage, iterations: level == .hard ? 6 : 3).value
            if best == nil || value > best!.value { best = (entry.triple, value) }
        }
        return best?.triple ?? scored.first?.triple
    }

    /// 돌 근처(두 칸 이내)에 걸친, 고를 수 있는 세 칸들. 빈 판이면 가운데 근처.
    static func candidateTriples(_ board: Board) -> [Triple] {
        var near = [Bool](repeating: false, count: Board.count)
        var any = false
        for index in 0..<Board.count where !board.isEmpty(index) {
            any = true
            let r = Board.row(index), c = Board.col(index)
            for dr in -2...2 {
                for dc in -2...2 where Board.inside(r + dr, c + dc) {
                    near[Board.index(r + dr, c + dc)] = true
                }
            }
        }
        if !any { near[Board.index(9, 9)] = true }

        func collect(onlyNear: Bool) -> [Triple] {
            var all: [Triple] = []
            for index in 0..<Board.count where board.isEmpty(index) {
                let r = Board.row(index), c = Board.col(index)
                for (dr, dc) in Board.directions where Board.inside(r + 2 * dr, c + 2 * dc) {
                    let cells = [index, Board.index(r + dr, c + dc), Board.index(r + 2 * dr, c + 2 * dc)]
                    guard board.isEmpty(cells[1]), board.isEmpty(cells[2]) else { continue }
                    if onlyNear && !cells.contains(where: { near[$0] }) { continue }
                    if let triple = Triple(cells) { all.append(triple) }
                }
            }
            return all
        }
        let nearby = collect(onlyNear: true)
        return nearby.isEmpty ? collect(onlyNear: false) : nearby
    }
}
