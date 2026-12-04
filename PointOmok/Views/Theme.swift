import SwiftUI

/// 앱 전역 팔레트 — 종이 바탕에 나무 판, 먹색 글씨, 주홍 악센트.
/// 다크모드 분기 없이 하나의 톤으로 고정한 보드게임 룩.
enum Theme {
    static let paper = Color(red: 0.957, green: 0.945, blue: 0.902)     // 배경
    static let ink = Color(red: 0.106, green: 0.118, blue: 0.149)       // 본문 / 흑돌
    static let inkSoft = Color(red: 0.106, green: 0.118, blue: 0.149).opacity(0.58)
    static let accent = Color(red: 0.776, green: 0.263, blue: 0.169)    // 주홍: 고른 칸·이긴 줄
    static let hairline = Color(red: 0.106, green: 0.118, blue: 0.149).opacity(0.18)
    static let wood = Color(red: 0.878, green: 0.741, blue: 0.494)      // 판
    static let woodLine = Color(red: 0.29, green: 0.20, blue: 0.10).opacity(0.75)
    static let whiteStone = Color(red: 0.975, green: 0.970, blue: 0.955)
    static let card = Color.white.opacity(0.55)
}

/// 본문 버튼: 먹색 테두리의 플랫 버튼
struct InkButtonStyle: ButtonStyle {
    var filled: Bool = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, weight: .semibold))
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.paper : Theme.ink)
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .fill(filled ? Theme.ink : .clear)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.ink, lineWidth: 1.5))
            )
            .opacity(!isEnabled ? 0.3 : (configuration.isPressed ? 0.6 : 1))
    }
}

/// 돌 하나 (머리글·입찰 표에 쓰는 작은 표시)
struct StoneDot: View {
    let player: Player
    var size: CGFloat = 16

    var body: some View {
        Circle()
            .fill(player == .black ? Theme.ink : Theme.whiteStone)
            .overlay(Circle().strokeBorder(Theme.ink.opacity(player == .black ? 0 : 0.55), lineWidth: 1))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// 엔진 타입의 화면 표기 (엔진은 UI·현지화와 분리되어 있음)
extension BotLevel {
    var label: LocalizedStringKey {
        switch self {
        case .easy: "쉬움"
        case .normal: "보통"
        case .hard: "어려움"
        }
    }
}
