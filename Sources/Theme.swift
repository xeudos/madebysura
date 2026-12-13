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
    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 255) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
    // The original 1.x palette: calm near-black, soft pastels.
    static let background = adaptive(light: 0xF4F5F8, dark: 0x101114)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x1B1D22)
    static let elevated = adaptive(light: 0xEDEFF4, dark: 0x25282F)
    static let border = adaptive(light: 0xE4E6EC, dark: 0x30333A)
    static let cream = Color.primary

    static let lime = adaptive(light: 0x176D3E, dark: 0xA7E8A0)
    static let orange = adaptive(light: 0x905308, dark: 0xF1BE79)
    static let blue = adaptive(light: 0x3267B4, dark: 0x9FBFFF)
    static let red = adaptive(light: 0xBA4D54, dark: 0xF39CA3)
    static let purple = adaptive(light: 0x7953A9, dark: 0xC5A6ED)
    static let mint = adaptive(light: 0x176A5C, dark: 0x9EDFD2)

    /// Main tint of the app.
    static let accent = lime
    static let work = lime
    static let rest = red
    static let ready = orange
    static let recover = purple
    static let calm = blue
    static let stretch = mint
    static let success = lime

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
        return .system(size: size, weight: .medium, design: .rounded)
    }
}

struct BigButton: View {
    let title: String
    var icon: String = "play.fill"
    var color: Color = Theme.accent
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                .background(color, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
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
                .glass(radius: 19)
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
            .padding(.horizontal, 15).padding(.vertical, 7).glass(color, radius: 18)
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
            Circle().trim(from: 0, to: max(0, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .opacity(progress > 0 ? 1 : 0)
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
                .frame(width: size, height: size)
                .background(Theme.elevated, in: Circle())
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

extension View {
    /// Liquid Glass on iOS 26, frosted glass before that.
    @ViewBuilder func glass(_ tint: Color? = nil, radius: CGFloat = 26, interactive: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let base: Glass = tint.map { Glass.regular.tint($0.opacity(0.14)) } ?? .regular
            self.glassEffect(interactive ? base.interactive() : base, in: shape).contentShape(shape)
        } else {
            self.modifier(FrostedGlass(tint: tint, radius: radius)).contentShape(shape)
        }
        #else
        self.modifier(FrostedGlass(tint: tint, radius: radius)).contentShape(shape)
        #endif
    }

}
struct FrostedGlass: ViewModifier {
    let tint: Color?
    let radius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background(.thinMaterial, in: shape)
            .overlay(shape.fill((tint ?? .clear).opacity(0.055)).allowsHitTesting(false))
            .overlay(shape.stroke(Theme.border, lineWidth: 0.6).allowsHitTesting(false))
            .contentShape(shape)
    }
}

struct ActivityMark: View {
    let icon: String
    let tint: Color
    var body: some View {
        Image(systemName: icon).font(.system(size: 19, weight: .medium))
            .foregroundStyle(tint).frame(width: 42, height: 42)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            .accessibilityHidden(true)
    }
}

/// Width follows elapsed time. Taller sections are running or work intervals.
struct WorkoutProfile: View {
    let workout: Workout
    var body: some View {
        let phases = workout.phases.filter { $0.exerciseID == nil }
        let total = CGFloat(max(1, phases.reduce(0) { $0 + $1.duration }))
        Canvas { context, size in
            var cursor: CGFloat = 0
            for phase in phases {
                let kind: PhaseKind = phase.isStretch ? .stretch : phase.kind
                let height: CGFloat
                switch kind {
                case .work: height = 1
                case .prepare: height = 0.62
                case .stretch: height = 0.52
                case .warmup, .cooldown: height = 0.34
                case .rest, .recover: height = 0.24
                }
                let span = size.width * CGFloat(phase.duration) / total
                let gap = min(3, span * 0.16)
                let rect = CGRect(x: cursor + gap / 2, y: size.height * (1 - height),
                                  width: span - gap, height: size.height * height)
                let radius = min(5, rect.width / 2, rect.height / 2)
                let path = Path(roundedRect: rect, cornerRadius: radius)
                context.fill(path, with: .color(Theme.color(kind)))
                cursor += span
            }
        }.accessibilityHidden(true)
    }
}
