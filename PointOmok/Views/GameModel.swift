import SwiftUI

enum GameMode: Hashable {
    case vsBot(BotLevel)
    case twoPlayer
    /// 온라인 대전 — 내 돌
    case online(Player)
}

/// 한 판의 화면 진행. 엔진(`Game`)은 규칙만 알고, 누가 언제 입력하는지는 여기서 정한다.
@MainActor
final class GameModel: ObservableObject {
    enum Step: Equatable {
        case choosing            // 사람이 세 칸을 고르는 중
        case botChoosing         // 컴퓨터가 세 칸을 고르는 중
        case waitingPick         // 온라인 상대가 세 칸을 고르는 중
        case bidding(Player)     // 이 플레이어가 포인트를 거는 중
        case handoff(Player)     // 이 플레이어에게 기기를 넘기는 중 (2인)
        case waitingBot          // 컴퓨터의 입찰을 기다리는 중
        case waitingOpponent     // 온라인 상대의 입찰을 기다리는 중
        case reveal              // 입찰 공개 (판이 끝났으면 결과도)
    }

    let mode: GameMode
    /// 컴퓨터 대전·온라인 대전에서 이 기기 주인의 돌
    let human: Player

    @Published private(set) var game: Game
    @Published private(set) var step: Step = .choosing
    @Published private(set) var selection: [Int] = []
    @Published private(set) var draft = [0, 0, 0]
    @Published private(set) var lastRecord: RoundRecord?
    /// 온라인: 상대가 나갔거나 연결이 끊겼다
    @Published private(set) var opponentLeft = false
    /// 온라인: 상대가 공개한 입찰이 봉인과 맞지 않았다
    @Published private(set) var opponentCheated = false

    private var bot: Bot?
    private let client: RoomClient?
    private var sealed: [Player: [Int]] = [:]
    private var firstChooser: Player
    /// 새 판을 시작하면 올라간다 — 이전 판에서 돌던 컴퓨터의 생각을 버리기 위한 표식
    private var generation = 0

    // 온라인 입찰 교환 상태 (라운드마다 초기화)
    private var mySalt = ""
    private var remoteCommit: String?
    private var revealSent = false

    init(mode: GameMode, client: RoomClient? = nil) {
        self.mode = mode
        self.client = client
        switch mode {
        case .vsBot(let level):
            // 컴퓨터 대전은 판마다 선을 번갈아 준다
            let played = UserDefaults.standard.integer(forKey: "gamesStarted")
            UserDefaults.standard.set(played + 1, forKey: "gamesStarted")
            human = .black
            firstChooser = played % 2 == 0 ? .black : .white
            bot = Bot(level: level)
        case .twoPlayer:
            human = .black
            firstChooser = .black
        case .online(let me):
            // 서버가 선으로 뽑은 쪽이 흑이다
            human = me
            firstChooser = .black
        }
        game = Game(firstChooser: firstChooser)
        client?.onRemoteEvent = { [weak self] in self?.handleRemote($0) }
        client?.onOpponentLeft = { [weak self] in self?.opponentLeft = true }
        startRound()
    }

    // MARK: - 상태 읽기

    var isVsBot: Bool {
        if case .vsBot = mode { return true }
        return false
    }
    var isOnline: Bool {
        if case .online = mode { return true }
        return false
    }
    /// 한 기기에 한 사람만 앉아 있다 (컴퓨터 대전·온라인)
    var isSolo: Bool { mode != .twoPlayer }
    func isBot(_ player: Player) -> Bool { isVsBot && player != human }
    /// 온라인에서 더 진행할 수 없는 상태
    var isBroken: Bool { opponentLeft || opponentCheated }

    /// 머리글의 라운드 번호 — 공개 화면에서는 방금 끝난 라운드
    var displayRound: Int {
        if step == .reveal, let record = lastRecord { return record.round }
        return game.round
    }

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
        guard step == .choosing, !isBroken, game.board.isEmpty(index) else { return }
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
        guard step == .choosing, !isBroken, let triple = Triple(selection), game.choose(triple) else { return }
        selection = []
        client?.sendPick(triple.cells)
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
        guard let player = biddingPlayer, !isBroken, game.isValidBid(draft, for: player) else { return }
        sealed[player] = draft
        let bid = draft
        draft = [0, 0, 0]
        if isOnline {
            // 값 대신 봉인만 먼저 보낸다
            mySalt = UUID().uuidString
            client?.sendCommit(RoomClient.seal(bid: bid, salt: mySalt))
            step = .waitingOpponent
            revealIfReady()
        } else if let black = sealed[.black], let white = sealed[.white] {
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
        guard step == .reveal, !game.isOver, !isBroken else { return }
        startRound()
    }

    func rematch() {
        guard !isOnline || (game.isOver && !isBroken) else { return }
        client?.sendRematch()
        startNextGame()
    }

    private func startNextGame() {
        generation += 1
        firstChooser = firstChooser.other
        game = Game(firstChooser: firstChooser)
        if case .vsBot(let level) = mode { bot = Bot(level: level) }
        lastRecord = nil
        startRound()
    }

    // MARK: - 온라인

    /// 상대가 보낸 메시지. 양쪽이 같은 순서로 같은 입력을 엔진에 넣으므로 판은 항상 일치한다.
    private func handleRemote(_ event: RoomClient.RemoteEvent) {
        guard isOnline, !isBroken else { return }
        switch event {
        case .pick(let cells):
            // 내가 아직 지난 라운드의 공개 화면을 보고 있으면 넘긴다
            if step == .reveal, !game.isOver { startRound() }
            guard step == .waitingPick, let triple = Triple(cells), game.choose(triple) else { return }
            Haptics.tap()
            beginBidding()
        case .commit(let seal):
            guard game.triple != nil, remoteCommit == nil else { return }
            remoteCommit = seal
            revealIfReady()
        case .reveal(let bid, let salt):
            // 내 봉인을 받은 뒤에만 공개할 수 있다
            guard let mine = sealed[human], let seal = remoteCommit, game.triple != nil else { return }
            guard RoomClient.seal(bid: bid, salt: salt) == seal, game.isValidBid(bid, for: human.other) else {
                opponentCheated = true
                client?.close()
                return
            }
            resolve(black: human == .black ? mine : bid, white: human == .black ? bid : mine)
        case .rematch:
            // 둘이 동시에 '한 판 더'를 누르면 먼저 시작된 새 판을 그대로 쓴다
            guard game.isOver else { return }
            startNextGame()
        }
    }

    /// 양쪽 봉인이 모두 나왔으면 내 값을 공개한다
    private func revealIfReady() {
        guard isOnline, !revealSent, let mine = sealed[human], remoteCommit != nil else { return }
        revealSent = true
        client?.sendReveal(bid: mine, salt: mySalt)
    }

    // MARK: - 진행

    private func startRound() {
        selection = []
        sealed = [:]
        draft = [0, 0, 0]
        remoteCommit = nil
        revealSent = false
        if isOnline && game.chooser != human {
            step = .waitingPick
            return
        }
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
        } else if isOnline {
            step = .bidding(human)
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
        }
        if isSolo, result.winner != human { Haptics.failure() } else { Haptics.success() }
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
