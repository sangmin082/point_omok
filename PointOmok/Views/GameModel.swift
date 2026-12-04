import SwiftUI

enum GameMode: Hashable {
    case vsBot(BotLevel)
    case twoPlayer
}

/// 한 판의 화면 진행. 엔진(`Game`)은 규칙만 알고, 누가 언제 입력하는지는 여기서 정한다.
@MainActor
final class GameModel: ObservableObject {
    enum Step: Equatable {
        case choosing            // 사람이 세 칸을 고르는 중
        case botChoosing         // 컴퓨터가 세 칸을 고르는 중
        case bidding(Player)     // 이 플레이어가 포인트를 거는 중
        case handoff(Player)     // 이 플레이어에게 기기를 넘기는 중 (2인)
        case waitingBot          // 컴퓨터의 입찰을 기다리는 중
        case reveal              // 입찰 공개 (판이 끝났으면 결과도)
    }

    let mode: GameMode
    /// 컴퓨터 대전에서 사람의 돌
    let human: Player = .black

    @Published private(set) var game: Game
    @Published private(set) var step: Step = .choosing
    @Published private(set) var selection: [Int] = []
    @Published private(set) var draft = [0, 0, 0]
    @Published private(set) var lastRecord: RoundRecord?

    private var bot: Bot?
    private var sealed: [Player: [Int]] = [:]
    private var firstChooser: Player
    /// 새 판을 시작하면 올라간다 — 이전 판에서 돌던 컴퓨터의 생각을 버리기 위한 표식
    private var generation = 0

    init(mode: GameMode) {
        self.mode = mode
        // 컴퓨터 대전은 판마다 선을 번갈아 준다
        let played = UserDefaults.standard.integer(forKey: "gamesStarted")
        firstChooser = (mode == .twoPlayer || played % 2 == 0) ? .black : .white
        game = Game(firstChooser: firstChooser)
        if case .vsBot(let level) = mode {
            bot = Bot(level: level)
            UserDefaults.standard.set(played + 1, forKey: "gamesStarted")
        }
        startRound()
    }

    // MARK: - 상태 읽기

    var isVsBot: Bool { mode != .twoPlayer }
    func isBot(_ player: Player) -> Bool { isVsBot && player != human }

    /// 지금 판에 글자(A·B·C)로 표시할 세 칸
    var labeledCells: [Int] {
        if let triple = game.triple { return triple.cells }
        if step == .reveal, let record = lastRecord { return record.triple.cells }
        return []
    }

    var selectionIsValid: Bool {
        guard let triple = Triple(selection) else { return false }
        return game.canChoose(triple)
    }

    var biddingPlayer: Player? {
        if case .bidding(let player) = step { return player }
        return nil
    }

    var draftTotal: Int { draft.reduce(0, +) }
    var draftRemaining: Int {
        guard let player = biddingPlayer else { return 0 }
        return game.points(of: player) - draftTotal
    }

    // MARK: - 세 칸 고르기

    func tapCell(_ index: Int) {
        guard step == .choosing, game.board.isEmpty(index) else { return }
        if let at = selection.firstIndex(of: index) {
            selection.remove(at: at)
        } else if selection.count >= 3 {
            selection = [index]
        } else {
            selection.append(index)
            // 양 끝 두 칸을 찍으면 가운데를 채워 준다
            if selection.count == 2 {
                let a = selection[0], b = selection[1]
                let dr = Board.row(b) - Board.row(a), dc = Board.col(b) - Board.col(a)
                if max(abs(dr), abs(dc)) == 2, dr % 2 == 0, dc % 2 == 0 {
                    let middle = Board.index(Board.row(a) + dr / 2, Board.col(a) + dc / 2)
                    if game.board.isEmpty(middle) { selection.append(middle) }
                }
            }
        }
        Haptics.tap()
    }

    func confirmSelection() {
        guard step == .choosing, let triple = Triple(selection), game.choose(triple) else { return }
        selection = []
        beginBidding()
    }

    // MARK: - 입찰

    func adjustDraft(_ k: Int, by delta: Int) {
        guard let player = biddingPlayer else { return }
        let value = draft[k] + delta
        guard value >= 0, draftTotal + delta <= game.points(of: player) else { return }
        draft[k] = value
        Haptics.tap()
    }

    /// 남은 포인트를 전부 이 칸에 건다
    func allIn(_ k: Int) {
        guard biddingPlayer != nil, draftRemaining > 0 else { return }
        draft[k] += draftRemaining
        Haptics.tap()
    }

    func submitBid() {
        guard let player = biddingPlayer, game.isValidBid(draft, for: player) else { return }
        sealed[player] = draft
        draft = [0, 0, 0]
        if let black = sealed[.black], let white = sealed[.white] {
            resolve(black: black, white: white)
        } else if isVsBot {
            step = .waitingBot
        } else {
            step = .handoff(player.other)
        }
    }

    /// 기기를 넘겨받은 플레이어가 입찰을 시작한다
    func acceptHandoff() {
        guard case .handoff(let player) = step else { return }
        step = .bidding(player)
    }

    func nextRound() {
        guard step == .reveal, !game.isOver else { return }
        startRound()
    }

    func rematch() {
        generation += 1
        firstChooser = firstChooser.other
        game = Game(firstChooser: firstChooser)
        if case .vsBot(let level) = mode { bot = Bot(level: level) }
        lastRecord = nil
        startRound()
    }

    // MARK: - 진행

    private func startRound() {
        selection = []
        sealed = [:]
        draft = [0, 0, 0]
        guard isBot(game.chooser) else {
            step = .choosing
            return
        }
        step = .botChoosing
        let snapshot = game, token = generation
        Task {
            let started = Date()
            let pick = await think { $0.chooseTriple(game: snapshot) } ?? nil
            // 너무 빨리 고르면 무슨 일이 일어났는지 알기 어렵다
            let wait = 0.7 - Date().timeIntervalSince(started)
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard token == generation, step == .botChoosing, let pick, game.choose(pick) else { return }
            Haptics.tap()
            beginBidding()
        }
    }

    private func beginBidding() {
        draft = [0, 0, 0]
        if isVsBot {
            step = .bidding(human)
            let snapshot = game, token = generation, botPlayer = human.other
            Task {
                guard let bid = await think({ $0.bid(game: snapshot, as: botPlayer) }),
                      token == generation, game.triple == snapshot.triple, !game.isOver else { return }
                sealed[botPlayer] = bid
                if step == .waitingBot, let mine = sealed[human] {
                    resolve(black: human == .black ? mine : bid, white: human == .black ? bid : mine)
                }
            }
        } else {
            // 방금 칸을 고른 선이 기기를 들고 있으니 먼저 건다
            step = .bidding(game.chooser)
        }
    }

    private func resolve(black: [Int], white: [Int]) {
        guard let record = game.resolve(black: black, white: white) else { return }
        lastRecord = record
        step = .reveal
        guard let result = game.result else {
            Haptics.place()
            return
        }
        if case .vsBot(let level) = mode {
            Stats.add(result, human: human, level: level)
            if result.winner == human { Haptics.success() } else { Haptics.failure() }
        } else {
            Haptics.success()
        }
    }

    /// 컴퓨터의 계산을 화면 밖에서 돌린다
    private func think<T: Sendable>(_ work: @escaping @Sendable (inout Bot) -> T) async -> T? {
        guard let current = bot else { return nil }
        let (value, updated) = await Task.detached(priority: .userInitiated) { () -> (T, Bot) in
            var copy = current
            let value = work(&copy)
            return (value, copy)
        }.value
        bot = updated
        return value
    }
}
