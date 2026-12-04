import SwiftUI

/// 규칙 한 장
struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    private let rules: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("세 칸 고르기", "선 플레이어가 빈칸 세 개를 고릅니다. 세 칸은 가로·세로·대각선 중 하나로 붙어 있어야 합니다. 선은 라운드마다 바뀝니다."),
        ("몰래 포인트 걸기", "두 사람이 동시에, 서로 모르게 세 칸 각각에 포인트를 겁니다. 한 칸에 몰아도 되고 0을 걸어도 됩니다."),
        ("돌 놓기", "칸마다 더 많이 건 사람의 돌이 놓입니다. 같은 포인트면 칸을 고르지 않은 사람의 돌이 놓입니다."),
        ("포인트", "라운드마다 10포인트를 받습니다. 쓰고 남은 포인트는 절반만(소수점 버림) 다음 라운드로 넘어갑니다."),
        ("승리", "자기 돌 다섯 개를 먼저 한 줄로 이으면 이깁니다. 같은 라운드에 둘 다 오목을 만들면 더 많은 줄을 만든 쪽이 이기고, 줄 수도 같으면 무승부입니다."),
    ]

    private let tips: [LocalizedStringKey] = [
        "선은 동점에서 집니다. 꼭 가져야 할 칸에는 상대가 가진 포인트보다 1점 더 걸어야 확실합니다.",
        "아끼면 최대 19포인트까지 모을 수 있습니다. 상대보다 포인트가 많은 선은 원하는 칸 하나를 반드시 가져갑니다.",
        "상대가 네 개를 이어 두었다면, 내가 선일 때 그 옆 칸이 든 세 칸은 고르지 않는 편이 안전합니다.",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("19×19 판에서 돌을 두는 대신, 칸마다 포인트를 걸어 돌을 따냅니다.")
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Theme.inkSoft)

                    ForEach(rules.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("\(i + 1)")
                                .font(.system(size: 28, weight: .black, design: .serif))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 24, alignment: .leading)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rules[i].title)
                                    .font(.system(.headline, design: .serif))
                                Text(rules[i].body)
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.inkSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    Rectangle().fill(Theme.hairline).frame(height: 1)

                    Text("요령")
                        .font(.system(.headline, design: .serif))
                    ForEach(tips.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("·").fontWeight(.black)
                            Text(tips[i])
                                .font(.subheadline)
                                .foregroundStyle(Theme.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding(24)
            }
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(Text("규칙"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
        .tint(Theme.ink)
    }
}
