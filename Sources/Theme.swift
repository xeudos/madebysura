import SwiftUI
import UIKit

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system = "System", light = "Light", dark = "Dark"
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum Theme {
    static let gutter: CGFloat = 20
    static let rowGap: CGFloat = 12
    static let corner: CGFloat = 14
    static let background = Color(uiColor: .systemBackground)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let elevated = Color(uiColor: .tertiarySystemBackground)
    static let border = Color(uiColor: .separator)
    static let cream = Color.primary
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.53, green: 0.75, blue: 1, alpha: 1)
            : UIColor(red: 0.04, green: 0.34, blue: 0.72, alpha: 1)
    })
    // Reserve status colours for feedback and warnings.
    static let red = Color(uiColor: .systemRed)
    static let orange = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemOrange : UIColor(red: 0.61, green: 0.32, blue: 0, alpha: 1)
    })
    static let success = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGreen : UIColor(red: 0.06, green: 0.44, blue: 0.26, alpha: 1)
    })
    static let lime = success
    static let purple = Color.purple
    static let mint = Color.mint
    static let blue = accent
    static let work = accent
    static let rest = accent
    static let ready = orange
    static let recover = accent
    static let calm = accent
    static let stretch = accent

    static func color(_ kind: PhaseKind) -> Color {
        switch kind {
        case .work: return work
        case .rest: return rest
        case .recover: return recover
        case .prepare: return ready
        case .warmup, .cooldown: return calm
        case .stretch: return stretch
        }
    }
    static func icon(_ kind: PhaseKind) -> String {
        switch kind {
        case .warmup: return "sunrise"
        case .prepare: return "hourglass"
        case .work: return "bolt.fill"
        case .rest: return "wind"
        case .recover: return "arrow.triangle.2.circlepath"
        case .cooldown: return "moon"
        case .stretch: return "figure.flexibility"
        }
    }

    static func numerals(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        if size <= 14 { return .footnote.weight(.medium) }
        if size <= 17 { return .body.weight(.medium) }
        if size <= 22 { return .title3.weight(.medium) }
        return .system(size: size, weight: .medium)
    }
}

struct BigButton: View {
    let title: String
    var icon: String = "play.fill"
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.corner))
                .opacity(enabled ? 1 : 0.45).tapArea()
        }.buttonStyle(PressStyle())
    }
}

struct SecondaryButton: View {
    let title: String
    var width: CGFloat? = 106
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.body.weight(.medium)).foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .frame(width: width).frame(maxWidth: width == nil ? .infinity : nil, minHeight: 54)
                .controlSurface()
        }.buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SmallLabel: View {
    let title: String
    var body: some View {
        Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
    }
}

extension View {
    func controlSurface() -> some View {
        background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner)).tapArea()
    }
    func dividedRow() -> some View {
        padding(.vertical, Theme.rowGap).tapArea().overlay(alignment: .bottom) { Divider() }
    }
}

struct PhaseLabel: View {
    let title: String
    let color: Color
    var body: some View {
        Text(title.uppercased()).font(.subheadline.weight(.semibold))
            .tracking(1).foregroundStyle(color)
    }
}

/// Big progress ring with content in the middle.
struct ProgressRing<Content: View>: View {
    let progress: Double
    let color: Color
    var lineWidth: CGFloat = 14
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.13), lineWidth: lineWidth)
            Circle().trim(from: 0, to: max(0.0001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.2), value: progress)
            content
        }
    }
}

struct RoundIconButton: View {
    let icon: String
    var size: CGFloat = 44
    var tint: Color = .primary
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: max(16, size * 0.36), weight: .medium))
                .foregroundStyle(tint)
                .frame(width: max(44, size), height: max(44, size)).tapArea()
        }.buttonStyle(PressStyle())
    }
}

extension View {
    /// Makes the whole frame of a label tappable, not just its text.
    func tapArea() -> some View { contentShape(Rectangle()) }
}

/// A short burst of pastel confetti for a positive moment. Purely visual.
struct ConfettiBurst: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    var trigger: Int
    @State private var start: Date?
    @State private var pieces: [Piece] = []
    private let duration = 3.0

    private struct Piece {
        let vx: Double, vy: Double, spin: Double, size: Double, color: Color, round: Bool
    }

    var body: some View {
        Group {
            if let start {
                TimelineView(.animation) { context in
                    Canvas { ctx, size in
                        let t = context.date.timeIntervalSince(start)
                        guard t >= 0, t < duration else { return }
                        let fade = t > duration - 0.8 ? max(0, (duration - t) / 0.8) : 1
                        for piece in pieces {
                            let x = size.width / 2 + piece.vx * t
                            let y = size.height * 0.3 + piece.vy * t + 0.5 * 980 * t * t
                            var c = ctx
                            c.translateBy(x: x, y: y)
                            c.rotate(by: .degrees(piece.spin * t))
                            let rect = CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)
                            let path = piece.round ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: 1.5)
                            c.fill(path, with: .color(piece.color.opacity(fade)))
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fire() }
        .onChange(of: trigger) { _, _ in fire() }
    }

    private func fire() {
        guard !reduced else { return }
        let colors = [Theme.lime, Theme.orange, Theme.blue, Theme.red, Theme.purple, Theme.mint]
        pieces = (0..<90).map { i in
            Piece(vx: Double.random(in: -320...320), vy: Double.random(in: -820 ... -320),
                  spin: Double.random(in: -540...540), size: Double.random(in: 7...13),
                  color: colors[i % colors.count], round: i % 3 == 0)
        }
        let now = Date()
        start = now
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            if start == now { start = nil }
        }
    }
}

/// The positive moments of a session, appearing one after another.
struct CelebrationCards: View {
    let celebrations: [Celebration]
    @State private var shown = false

    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(celebrations.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 14) {
                    Image(systemName: item.icon).font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.accent).frame(width: 28)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.body.weight(.medium))
                        Text(item.detail).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .dividedRow()
                .opacity(shown ? 1 : 0)
                .animation(reduced ? nil : .easeOut(duration: 0.2).delay(Double(index) * 0.08), value: shown)
            }
        }
        .onAppear { shown = true }
    }
}
