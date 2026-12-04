import SwiftUI

/// 19×19 판. 선의 교차점에 돌을 놓는다.
struct BoardView: View {
    let board: Board
    /// 고르는 중인 칸 (주홍 점)
    var selection: [Int] = []
    /// 이번 라운드에 정해진 세 칸 — A, B, C 글자를 붙인다
    var labeled: [Int] = []
    /// 방금 놓인 돌 (주홍 테두리)
    var justPlaced: [Int] = []
    /// 승부를 가른 줄
    var winningRuns: [[Int]] = []
    var onTap: ((Int) -> Void)?

    static let letters = ["A", "B", "C"]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(Board.size)
            Canvas { context, _ in
                draw(in: &context, side: side, cell: cell)
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    guard let onTap else { return }
                    let col = Int(value.location.x / cell), row = Int(value.location.y / cell)
                    guard row >= 0, row < Board.size, col >= 0, col < Board.size else { return }
                    onTap(Board.index(row, col))
                }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityIdentifier("board")
        .accessibilityLabel(Text("오목판"))
        .accessibilityValue(Text("돌 \(board.stoneCount)개"))
    }

    private func point(_ index: Int, _ cell: CGFloat) -> CGPoint {
        CGPoint(x: (CGFloat(Board.col(index)) + 0.5) * cell, y: (CGFloat(Board.row(index)) + 0.5) * cell)
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private func draw(in context: inout GraphicsContext, side: CGFloat, cell: CGFloat) {
        // 판
        let frame = CGRect(x: 0, y: 0, width: side, height: side)
        context.fill(Path(roundedRect: frame, cornerRadius: 4), with: .color(Theme.wood))

        // 줄
        var grid = Path()
        let first = cell / 2, last = side - cell / 2
        for i in 0..<Board.size {
            let p = (CGFloat(i) + 0.5) * cell
            grid.move(to: CGPoint(x: first, y: p))
            grid.addLine(to: CGPoint(x: last, y: p))
            grid.move(to: CGPoint(x: p, y: first))
            grid.addLine(to: CGPoint(x: p, y: last))
        }
        context.stroke(grid, with: .color(Theme.woodLine), lineWidth: 0.6)

        // 화점
        for r in [3, 9, 15] {
            for c in [3, 9, 15] {
                context.fill(circle(at: point(Board.index(r, c), cell), radius: cell * 0.11), with: .color(Theme.woodLine))
            }
        }

        // 돌
        let radius = cell * 0.46
        for index in 0..<Board.count {
            guard let owner = board[index] else { continue }
            let center = point(index, cell)
            let shape = circle(at: center, radius: radius)
            context.fill(circle(at: CGPoint(x: center.x + 0.5, y: center.y + 1), radius: radius),
                         with: .color(.black.opacity(0.22)))
            if owner == .black {
                context.fill(shape, with: .radialGradient(
                    Gradient(colors: [Color(white: 0.34), Theme.ink]),
                    center: CGPoint(x: center.x - radius * 0.35, y: center.y - radius * 0.35),
                    startRadius: 0, endRadius: radius * 1.1))
            } else {
                context.fill(shape, with: .radialGradient(
                    Gradient(colors: [.white, Color(white: 0.86)]),
                    center: CGPoint(x: center.x - radius * 0.35, y: center.y - radius * 0.35),
                    startRadius: 0, endRadius: radius * 1.3))
                context.stroke(shape, with: .color(Theme.ink.opacity(0.35)), lineWidth: 0.5)
            }
        }

        // 방금 놓인 돌
        for index in justPlaced {
            context.stroke(circle(at: point(index, cell), radius: radius + 1), with: .color(Theme.accent), lineWidth: 2)
        }

        // 고르는 중인 칸
        for index in selection {
            let center = point(index, cell)
            context.fill(circle(at: center, radius: radius), with: .color(Theme.accent.opacity(0.85)))
        }

        // 정해진 세 칸: 글자를 단 주홍 원
        for (k, index) in labeled.enumerated() where board.isEmpty(index) {
            let center = point(index, cell)
            context.fill(circle(at: center, radius: radius), with: .color(Theme.accent))
            let letter = Text(BoardView.letters[k])
                .font(.system(size: cell * 0.62, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            context.draw(letter, at: center)
        }
        // 돌이 놓인 뒤에도 어느 칸이었는지 알 수 있게 글자를 남긴다
        for (k, index) in labeled.enumerated() {
            guard let owner = board[index] else { continue }
            let letter = Text(BoardView.letters[k])
                .font(.system(size: cell * 0.55, weight: .heavy, design: .rounded))
                .foregroundColor(owner == .black ? .white : Theme.ink)
            context.draw(letter, at: point(index, cell))
        }

        // 이긴 줄
        for run in winningRuns {
            guard let a = run.first, let b = run.last else { continue }
            var line = Path()
            line.move(to: point(a, cell))
            line.addLine(to: point(b, cell))
            context.stroke(line, with: .color(Theme.accent.opacity(0.9)),
                           style: StrokeStyle(lineWidth: cell * 0.28, lineCap: .round))
        }
    }
}
