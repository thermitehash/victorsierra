import SwiftUI
import StationCore

extension Mastery {
    /// Never the only sign of the level: the icon, the four steps and the name say it too.
    var ink: Color {
        switch self {
        case .trainee: Color(red: 0.66, green: 0.77, blue: 0.83)
        case .crew: Color(red: 1, green: 0.76, blue: 0.52)
        case .coxswain: .white
        case .surfman: Color(red: 1, green: 0.84, blue: 0.36)
        }
    }
}

/// The icon of a level over its four steps, as Heather approved them. All four are drawn for this game, and none copies a real pin.
struct MasteryMark: View {
    let level: Mastery
    var body: some View {
        VStack(spacing: 3) {
            MasteryIcon(level: level).fill(level.ink).frame(width: 29, height: 29)
            HStack(spacing: 2.5) { ForEach(Mastery.allCases, id: \.self) { Capsule().fill($0 <= level ? level.ink : .white.opacity(0.18)).frame(width: 6, height: 4) } }
        }.fixedSize().accessibilityHidden(true)
    }
}

/// A check sheet, a life ring, a wheel and a breaking wave. Drawn on a square of 64.
struct MasteryIcon: Shape {
    let level: Mastery
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 64
        return drawn.applying(CGAffineTransform(translationX: rect.midX - 32 * s, y: rect.midY - 32 * s).scaledBy(x: s, y: s))
    }
    private var drawn: Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func line(_ w: CGFloat, _ make: (inout Path) -> Void) -> Path { var q = Path(); make(&q); return q.strokedPath(StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
        var all = Path()
        switch level {
        case .trainee:
            all.addPath(line(4) { $0.addRoundedRect(in: CGRect(x: 15, y: 12, width: 34, height: 44), cornerSize: CGSize(width: 4, height: 4)) })
            all.addRoundedRect(in: CGRect(x: 24, y: 7, width: 16, height: 9), cornerSize: CGSize(width: 3, height: 3))
            all.addPath(line(3.4) { q in
                q.move(to: p(23, 27)); q.addLine(to: p(26, 30)); q.addLine(to: p(31, 24))
                for (a, b, y) in [(37, 43, 28), (23, 26, 38), (33, 43, 38), (23, 26, 47), (33, 43, 47)] as [(CGFloat, CGFloat, CGFloat)] { q.move(to: p(a, y)); q.addLine(to: p(b, y)) }
            })
        case .crew:
            // Four quarters of a ring, with the bands left open between them.
            for i in 0..<4 {
                let mid = Double(i) * 90
                all.addPath(Path { q in
                    q.addArc(center: p(32, 32), radius: 25, startAngle: .degrees(mid - 39), endAngle: .degrees(mid + 39), clockwise: false)
                    q.addArc(center: p(32, 32), radius: 12, startAngle: .degrees(mid + 33), endAngle: .degrees(mid - 33), clockwise: true); q.closeSubpath()
                })
            }
        case .coxswain:
            all.addPath(line(4) { q in
                q.addEllipse(in: CGRect(x: 15, y: 15, width: 34, height: 34))
                for i in 0..<8 { let a = CGFloat(i) * .pi / 4 + .pi / 8; q.move(to: p(32 + cos(a) * 5, 32 + sin(a) * 5)); q.addLine(to: p(32 + cos(a) * 25.5, 32 + sin(a) * 25.5)) }
            })
            all.addEllipse(in: CGRect(x: 26.9, y: 26.9, width: 10.2, height: 10.2))
        case .surfman:
            all.move(to: p(4, 54)); all.addCurve(to: p(40, 10), control1: p(10, 28), control2: p(22, 10)); all.addCurve(to: p(59, 27), control1: p(52, 10), control2: p(59, 18))
            all.addCurve(to: p(48, 39), control1: p(59, 34), control2: p(54, 39)); all.addCurve(to: p(39, 31), control1: p(43, 39), control2: p(39, 35))
            all.addCurve(to: p(44, 25), control1: p(39, 28), control2: p(41, 25)); all.addCurve(to: p(26, 40), control1: p(34, 22), control2: p(26, 30))
            all.addCurve(to: p(38, 54), control1: p(26, 47), control2: p(31, 52)); all.closeSubpath()
            all.addPath(line(4) { $0.move(to: p(4, 59)); $0.addLine(to: p(60, 59)) })
        }
        return all
    }
}
