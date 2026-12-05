import SwiftUI

struct GameScreen: View {
    @StateObject private var model: GameModel
    @Environment(\.dismiss) private var dismiss
    @State private var showRules = false

    init(mode: GameMode) {
        _model = StateObject(wrappedValue: GameModel(mode: mode))
    }

    /// 온라인 대전: 로비가 연결을 쥔 채로 만든 모델을 넘겨준다
    init(model: GameModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 10) {
                topBar
                HStack(spacing: 10) {
                    playerCard(.black)
                    playerCard(.white)
                }
                .padding(.horizontal, 12)

                BoardView(
                    board: model.game.board,
                    selection: model.selection,
                    labeled: model.labeledCells,
                    justPlaced: model.step == .reveal ? (model.lastRecord?.triple.cells ?? []) : [],
                    winningRuns: model.game.winningRuns,
                    onTap: model.step == .choosing ? { model.tapCell($0) } : nil
                )
                .padding(.horizontal, 6)

                Text(status)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .accessibilityIdentifier("status")

                panel
                    .padding(.horizontal, 16)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showRules) { RulesView() }
    }

    // MARK: - 머리글

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(.body, weight: .semibold))
                    .frame(width: 44, height: 36)
            }
            .accessibilityLabel(Text("나가기"))
            Spacer()
            Text("라운드 \(model.displayRound)")
                .font(.system(.headline, design: .serif))
                .accessibilityIdentifier("round")
            Spacer()
            Button {
                showRules = true
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.system(.body, weight: .semibold))
                    .frame(width: 44, height: 36)
            }
            .accessibilityLabel(Text("규칙"))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 4)
    }

    private func name(_ player: Player) -> LocalizedStringKey {
        if model.isVsBot { return player == model.human ? "나" : "컴퓨터" }
        if model.isOnline { return player == model.human ? "나" : "상대" }
        return player == .black ? "흑" : "백"
    }

    private func playerCard(_ player: Player) -> some View {
        let isChooser = !model.game.isOver && model.game.chooser == player
        return HStack(spacing: 8) {
            StoneDot(player: player, size: 20)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(name(player))
                        .font(.system(.subheadline, weight: .bold))
                    if isChooser {
                        Text("선")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Theme.accent))
                    }
                }
                Text("\(model.game.points(of: player)) 포인트")
                    .font(.system(.footnote, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityIdentifier(player == .black ? "points-black" : "points-white")
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(isChooser ? Theme.accent : Theme.hairline, lineWidth: isChooser ? 1.5 : 1))
    }

    // MARK: - 안내 문구

    private var status: LocalizedStringKey {
        if model.opponentCheated { return "상대의 입찰이 봉인과 달라 대국을 끝냈습니다" }
        if model.opponentLeft { return "상대가 나가서 대국이 끝났습니다" }
        switch model.step {
        case .choosing:
            if model.isSolo { return "내가 선입니다. 빈칸 세 개를 한 줄로 고르세요" }
            return model.game.chooser == .black ? "흑이 선입니다. 빈칸 세 개를 한 줄로 고르세요"
                : "백이 선입니다. 빈칸 세 개를 한 줄로 고르세요"
        case .botChoosing:
            return "컴퓨터가 세 칸을 고르는 중…"
        case .waitingPick:
            return "상대가 세 칸을 고르는 중…"
        case .waitingOpponent:
            return "상대의 입찰을 기다리는 중…"
        case .bidding(let player):
            if model.isSolo { return "A · B · C 칸에 포인트를 나눠 거세요" }
            return player == .black ? "흑 차례: 상대가 보지 않게 포인트를 거세요"
                : "백 차례: 상대가 보지 않게 포인트를 거세요"
        case .handoff:
            return "입찰을 숨겼습니다"
        case .waitingBot:
            return "컴퓨터가 고민하는 중…"
        case .reveal:
            guard let result = model.game.result else { return "입찰 공개" }
            switch result {
            case .draw:
                return "무승부"
            case .win(let winner):
                if model.isVsBot { return winner == model.human ? "승리! 오목을 완성했습니다" : "패배… 컴퓨터가 오목을 완성했습니다" }
                if model.isOnline { return winner == model.human ? "승리! 오목을 완성했습니다" : "패배… 상대가 오목을 완성했습니다" }
                return winner == .black ? "흑 승리!" : "백 승리!"
            }
        }
    }

    // MARK: - 아래 패널

    @ViewBuilder
    private var panel: some View {
        if model.isBroken {
            Button("홈으로") { dismiss() }
                .buttonStyle(InkButtonStyle(filled: true))
                .padding(.top, 8)
                .accessibilityIdentifier("leave")
        } else {
            stepPanel
        }
    }

    @ViewBuilder
    private var stepPanel: some View {
        switch model.step {
        case .choosing:
            VStack(spacing: 10) {
                Text("가로 · 세로 · 대각선으로 이어진 세 칸. 양 끝 두 칸을 누르면 가운데가 채워집니다.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                Button("이 세 칸으로 정하기") { model.confirmSelection() }
                    .buttonStyle(InkButtonStyle(filled: true))
                    .disabled(!model.selectionIsValid)
                    .accessibilityIdentifier("confirm")
            }
        case .botChoosing, .waitingBot, .waitingPick, .waitingOpponent:
            ProgressView()
                .tint(Theme.ink)
                .padding(.top, 20)
        case .bidding(let player):
            bidPanel(player)
        case .handoff(let player):
            handoffPanel(player)
        case .reveal:
            revealPanel
        }
    }

    private func handoffPanel(_ player: Player) -> some View {
        let message: LocalizedStringKey = player == .black ? "흑에게 기기를 넘겨주세요" : "백에게 기기를 넘겨주세요"
        let start: LocalizedStringKey = player == .black ? "흑 입찰 시작" : "백 입찰 시작"
        return VStack(spacing: 12) {
            Text(message)
                .font(.system(.title3, design: .serif).weight(.bold))
                .foregroundStyle(Theme.ink)
            Button(start) { model.acceptHandoff() }
                .buttonStyle(InkButtonStyle(filled: true))
                .accessibilityIdentifier("handoff")
        }
        .padding(.top, 8)
    }

    private func bidPanel(_ player: Player) -> some View {
        let submit: LocalizedStringKey = model.isSolo ? "입찰하기" : (player == .black ? "흑 입찰 확정" : "백 입찰 확정")
        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { k in
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            Text(BoardView.letters[k])
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(Theme.accent))
                            Text("\(model.draft[k])")
                                .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(Theme.ink)
                                .frame(minWidth: 34)
                                .accessibilityIdentifier("bid-\(k)")
                        }
                        HStack(spacing: 6) {
                            stepButton("minus", id: "minus-\(k)") { model.adjustDraft(k, by: -1) }
                                .disabled(model.draft[k] == 0)
                            stepButton("plus", id: "plus-\(k)") { model.adjustDraft(k, by: 1) }
                                .disabled(model.draftRemaining == 0)
                        }
                        Button("전부") { model.allIn(k) }
                            .font(.system(.caption, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                            .disabled(model.draftRemaining == 0)
                            .accessibilityIdentifier("all-\(k)")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.card))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline, lineWidth: 1))
                }
            }
            Text("남는 \(model.draftRemaining)포인트 중 \(model.draftRemaining / 2)포인트가 다음 라운드로 넘어갑니다")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Theme.inkSoft)
                .accessibilityIdentifier("remaining")
            Button(submit) { model.submitBid() }
                .buttonStyle(InkButtonStyle(filled: true))
                .accessibilityIdentifier("submit")
        }
    }

    private func stepButton(_ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(.body, weight: .bold))
                .frame(width: 44, height: 36)
                .background(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.ink, lineWidth: 1.2))
                .contentShape(Rectangle())
        }
        .buttonRepeatBehavior(.enabled)
        .foregroundStyle(Theme.ink)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private var revealPanel: some View {
        if let record = model.lastRecord {
            VStack(spacing: 10) {
                VStack(spacing: 0) {
                    HStack {
                        HStack(spacing: 5) { StoneDot(player: .black, size: 13); Text(name(.black)) }
                            .frame(maxWidth: .infinity)
                        Text("칸").frame(width: 44)
                        HStack(spacing: 5) { StoneDot(player: .white, size: 13); Text(name(.white)) }
                            .frame(maxWidth: .infinity)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.vertical, 5)

                    ForEach(0..<3, id: \.self) { k in
                        Rectangle().fill(Theme.hairline).frame(height: 1)
                        HStack {
                            bidCell(record.bids[0][k], won: record.owners[k] == .black)
                            HStack(spacing: 4) {
                                Text(BoardView.letters[k])
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                                StoneDot(player: record.owners[k], size: 14)
                            }
                            .frame(width: 44)
                            bidCell(record.bids[1][k], won: record.owners[k] == .white)
                        }
                        .padding(.vertical, 5)
                        .accessibilityElement(children: .combine)
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 6).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline, lineWidth: 1))

                if record.bids[0].indices.contains(where: { record.bids[0][$0] == record.bids[1][$0] }) {
                    Text("같은 포인트를 건 칸은 고르지 않은 쪽의 돌이 놓입니다")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSoft)
                }

                if model.game.isOver {
                    HStack(spacing: 10) {
                        Button("홈으로") { dismiss() }
                            .buttonStyle(InkButtonStyle())
                        Button("한 판 더") { model.rematch() }
                            .buttonStyle(InkButtonStyle(filled: true))
                            .accessibilityIdentifier("rematch")
                    }
                } else {
                    Button("다음 라운드") { model.nextRound() }
                        .buttonStyle(InkButtonStyle(filled: true))
                        .accessibilityIdentifier("next")
                }
            }
        }
    }

    private func bidCell(_ value: Int, won: Bool) -> some View {
        Text("\(value)")
            .font(.system(size: 20, weight: won ? .heavy : .regular, design: .rounded).monospacedDigit())
            .foregroundStyle(won ? Theme.accent : Theme.inkSoft)
            .frame(maxWidth: .infinity)
    }
}
