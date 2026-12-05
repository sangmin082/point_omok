import SwiftUI

struct HomeView: View {
    @AppStorage("botLevel") private var botLevel: BotLevel = .normal
    @State private var showRules = false
    /// 게임에서 돌아오면 전적을 다시 읽는다
    @State private var statsTick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 0) {
                    wordmark
                        .padding(.top, 48)

                    Spacer()

                    menu

                    Spacer()

                    Text("19×19 · 라운드마다 10포인트 · 남은 포인트는 절반만 이월")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.bottom, 20)
                }
                .padding(.horizontal, 28)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRules) { RulesView() }
            .onAppear { statsTick += 1 }
        }
        .tint(Theme.ink)
    }

    // MARK: - 워드마크

    private var wordmark: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 미니 그림: 돌 넷과 값이 매겨진 다섯 번째 칸
            HStack(spacing: 5) {
                ForEach(0..<4, id: \.self) { _ in StoneDot(player: .black, size: 22) }
                Text("7")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Theme.accent))
            }
            .accessibilityHidden(true)

            Text("입찰 오목")
                .font(.system(size: 44, weight: .black, design: .serif))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text("돌을 두지 않습니다. 칸에 값을 매깁니다")
                .font(.system(.body, design: .serif))
                .italic()
                .foregroundStyle(Theme.inkSoft)
        }
    }

    // MARK: - 메뉴

    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                showRules = true
            } label: {
                rowLabel(title: "규칙 보기", detail: "다섯 줄로 끝나는 규칙")
            }
            NavigationLink {
                GameScreen(mode: .vsBot(botLevel))
            } label: {
                rowLabel(title: "컴퓨터 대전", detail: "판마다 선을 번갈아 한 판씩")
            }

            HStack(spacing: 20) {
                ForEach(BotLevel.allCases, id: \.self) { level in
                    let isSelected = botLevel == level
                    Button {
                        botLevel = level
                        Haptics.tap()
                    } label: {
                        Text(level.label)
                            .font(.system(.subheadline, weight: isSelected ? .bold : .regular))
                            .foregroundStyle(isSelected ? Theme.accent : Theme.inkSoft)
                            .overlay(alignment: .bottom) {
                                if isSelected {
                                    Rectangle().fill(Theme.accent).frame(height: 2).offset(y: 4)
                                }
                            }
                    }
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                Spacer()
                record
            }
            .padding(.top, 2)
            .padding(.bottom, 18)

            NavigationLink {
                GameScreen(mode: .twoPlayer)
            } label: {
                rowLabel(title: "함께 하기", detail: "한 기기를 주고받으며 몰래 입찰")
            }
            NavigationLink {
                OnlineScreen()
            } label: {
                rowLabel(title: "온라인 대전", detail: "방코드로 친구와 대결")
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }

    private var record: some View {
        let stats = Stats.record(for: botLevel)
        return Text("\(stats.wins)승 \(stats.losses)패 \(stats.draws)무")
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.inkSoft)
            .id(statsTick)
            .accessibilityIdentifier("record")
    }

    private func rowLabel(title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
    }
}
