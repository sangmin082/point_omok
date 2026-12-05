import CryptoKit
import Foundation

/// 2인용 온라인 대전 클라이언트.
/// 릴레이 서버와 WebSocket(JSON)으로 통신한다. 방을 만들면 6자리 방코드를 받고,
/// 상대가 코드로 입장하면 대국이 시작된다. 서버는 내용을 해석하지 않고 상대에게 그대로 전달만 한다.
///
/// 입찰은 동시에 내야 하므로 두 단계로 주고받는다: 먼저 입찰의 해시(봉인)를 보내고,
/// 양쪽 봉인이 모두 도착한 뒤에야 실제 값과 소금을 공개한다. 상대의 값을 보고 내 값을 바꿀 수 없다.
@MainActor
final class RoomClient: ObservableObject {
    enum ConnectionState: Equatable {
        case idle
        case connecting
        /// 방 생성 완료 — 상대 입장 대기 중
        case waitingForOpponent(code: String)
        /// 매칭 완료 — 내 돌. 첫 판의 선은 흑이고 서버가 무작위로 정한다
        case matched(me: Player)
        case opponentLeft
        case failed(Failure)
    }

    enum Failure: Equatable {
        case cannotConnect
        case disconnected
        case roomNotFound
        case roomFull
        case server(String)
    }

    /// 상대가 보낸 메시지
    enum RemoteEvent: Equatable {
        case pick([Int])
        case commit(String)
        case reveal(bid: [Int], salt: String)
        case rematch
    }

    @Published private(set) var state: ConnectionState = .idle
    /// 상대의 메시지가 도착하면 호출된다
    var onRemoteEvent: ((RemoteEvent) -> Void)?
    /// 상대가 방을 나가거나 연결이 끊기면 호출된다
    var onOpponentLeft: (() -> Void)?

    private let serverURL: URL
    private var task: URLSessionWebSocketTask?
    private var myIndex: Int?

    init(serverURL: URL = OnlineConfig.serverURL) {
        self.serverURL = serverURL
    }

    /// 입찰의 봉인: "a,b,c:소금"의 SHA-256
    nonisolated static func seal(bid: [Int], salt: String) -> String {
        let text = bid.map(String.init).joined(separator: ",") + ":" + salt
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: 서버 프로토콜 메시지

    /// 서버가 해석하지 않고 상대에게 그대로 전달하는 내용
    private struct Payload: Codable {
        var pick: [Int]?
        var commit: String?
        var bid: [Int]?
        var salt: String?
        var rematch: Bool?
    }

    private struct ServerMessage: Decodable {
        let type: String
        let code: String?
        let player: Int?
        let first: Int?
        let move: Payload?
        let message: String?
        let reason: String?
    }

    private struct ClientMessage: Encodable {
        let type: String
        var game: String? = nil
        var code: String? = nil
        var move: Payload? = nil
    }

    // MARK: 연결

    func createRoom() {
        connect { [weak self] in
            await self?.send(ClientMessage(type: "create", game: OnlineConfig.gameID))
        }
    }

    func joinRoom(code: String) {
        let normalized = code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        connect { [weak self] in
            await self?.send(ClientMessage(type: "join", game: OnlineConfig.gameID, code: normalized))
        }
    }

    func sendPick(_ cells: [Int]) { sendMove(Payload(pick: cells)) }
    func sendCommit(_ seal: String) { sendMove(Payload(commit: seal)) }
    func sendReveal(bid: [Int], salt: String) { sendMove(Payload(bid: bid, salt: salt)) }
    func sendRematch() { sendMove(Payload(rematch: true)) }

    private func sendMove(_ payload: Payload) {
        Task { await send(ClientMessage(type: "move", move: payload)) }
    }

    func close() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        myIndex = nil
        state = .idle
    }

    private func connect(then onOpen: @escaping () async -> Void) {
        close()
        state = .connecting
        let task = URLSession.shared.webSocketTask(with: serverURL)
        self.task = task
        task.resume()
        Task {
            await onOpen()
            await receiveLoop(task)
        }
    }

    // MARK: 수신

    private func receiveLoop(_ task: URLSessionWebSocketTask) async {
        while self.task === task {
            do {
                let message = try await task.receive()
                let data: Data
                switch message {
                case .string(let text): data = Data(text.utf8)
                case .data(let bytes): data = bytes
                @unknown default: continue
                }
                guard let decoded = try? JSONDecoder().decode(ServerMessage.self, from: data) else { continue }
                handle(decoded)
            } catch {
                guard self.task === task else { return }
                switch state {
                case .matched:
                    state = .opponentLeft
                    onOpponentLeft?()
                case .waitingForOpponent:
                    state = .failed(.disconnected)
                case .connecting:
                    state = .failed(.cannotConnect)
                default:
                    break
                }
                self.task = nil
                return
            }
        }
    }

    private func handle(_ msg: ServerMessage) {
        switch msg.type {
        case "room":
            myIndex = msg.player
            if let code = msg.code { state = .waitingForOpponent(code: code) }
        case "joined":
            myIndex = msg.player
        case "start":
            // first = 첫 판의 선(흑) 플레이어의 인덱스
            guard let myIndex, let first = msg.first else { return }
            state = .matched(me: myIndex == first ? .black : .white)
        case "move":
            guard let move = msg.move else { return }
            if let pick = move.pick {
                onRemoteEvent?(.pick(pick))
            } else if let commit = move.commit {
                onRemoteEvent?(.commit(commit))
            } else if let bid = move.bid, let salt = move.salt {
                onRemoteEvent?(.reveal(bid: bid, salt: salt))
            } else if move.rematch == true {
                onRemoteEvent?(.rematch)
            }
        case "left":
            state = .opponentLeft
            onOpponentLeft?()
        case "error":
            switch msg.reason {
            case "room_not_found": state = .failed(.roomNotFound)
            case "room_full": state = .failed(.roomFull)
            default: state = .failed(.server(msg.message ?? msg.reason ?? ""))
            }
        default:
            break
        }
    }

    private func send(_ message: ClientMessage) async {
        guard let task else { return }
        do {
            let data = try JSONEncoder().encode(message)
            try await task.send(.string(String(decoding: data, as: UTF8.self)))
        } catch {
            if self.task === task, case .connecting = state { state = .failed(.cannotConnect) }
        }
    }
}
