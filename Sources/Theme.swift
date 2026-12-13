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

/// Interval 3 design: liquid glass. Floating glass cards over soft colour glows,
/// one strong colour per phase and rounded heavy numerals.
/// On iOS 26 this uses the system Liquid Glass; earlier versions get a frosted fallback.
enum Theme {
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

    static let lime = adaptive(light: 0x228849, dark: 0xA7E8A0)
    static let orange = adaptive(light: 0xA96A13, dark: 0xF1BE79)
    static let blue = adaptive(light: 0x3267B4, dark: 0x9FBFFF)
    static let red = adaptive(light: 0xBA4D54, dark: 0xF39CA3)
    static let purple = adaptive(light: 0x7953A9, dark: 0xC5A6ED)
    static let mint = adaptive(light: 0x23806F, dark: 0x9EDFD2)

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

    /// Calm rounded numerals: medium for big numbers, semibold for small ones.
    static func numerals(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: size >= 30 ? .medium : .semibold, design: .rounded)
    }
}

struct BigButton: View {
    let title: String
    var icon: String = "play.fill"
    var color: Color = Theme.accent
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 15, weight: .bold))
                Text(title).font(.system(size: 17, weight: .semibold))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 19)
            .foregroundStyle(scheme == .dark ? Color.black.opacity(0.85) : .white)
            .glassButton(color, radius: 22)
            .contentShape(Rectangle())
        }.buttonStyle(PressStyle())
    }
}

/// A secondary glass button, e.g. Skip.
struct GlassButton: View {
    let title: String
    let icon: String
    var width: CGFloat? = 106
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .semibold)).foregroundStyle(.primary)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: width, height: 60).frame(maxWidth: width == nil ? .infinity : nil)
                .glass(radius: 22)
        }.buttonStyle(PressStyle())
    }
}

/// Subtle press-down feedback for custom buttons.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SmallLabel: View {
    let title: String
    var body: some View {
        Text(title.uppercased()).font(.system(size: 10, weight: .semibold))
            .tracking(1.6).foregroundStyle(.secondary)
    }
}

struct Panel: ViewModifier {
    var radius: CGFloat = 26
    var tint: Color?
    func body(content: Content) -> some View { content.glass(tint, radius: radius) }
}
extension View {
    func panel(radius: CGFloat = 26, tint: Color? = nil) -> some View { modifier(Panel(radius: radius, tint: tint)) }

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

    /// A strongly tinted glass for primary buttons.
    @ViewBuilder func glassButton(_ color: Color, radius: CGFloat = 26) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.tint(color).interactive(), in: shape).contentShape(shape)
        } else {
            self.background(color.gradient, in: shape).contentShape(shape).contentShape(shape)
                .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 1))
        }
        #else
        self.background(color.gradient, in: shape).contentShape(shape)
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1))
        #endif
    }
}

/// The fallback look: material, a thin bright rim and a faint top highlight.
struct FrostedGlass: ViewModifier {
    var tint: Color?
    var radius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint.opacity(0.08)) }
                    shape.fill(LinearGradient(colors: [.white.opacity(0.06), .clear], startPoint: .top, endPoint: .center))
                }
            }
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.04)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
    }
}

/// The calm background: the original flat near-black with a barely-there wash of colour,
/// just enough for the glass to catch.
struct AmbientBackground: View {
    var primary: Color = Theme.lime
    var secondary: Color = Theme.blue
    var body: some View {
        ZStack {
            Theme.background
            LinearGradient(colors: [primary.opacity(0.07), .clear, secondary.opacity(0.05)],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// A colour-tinted pill, e.g. "GET READY".
struct PhasePill: View {
    let title: String
    let color: Color
    var icon: String?
    var body: some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon).font(.system(size: 11, weight: .bold)) }
            Text(title.uppercased()).font(.system(size: 12, weight: .semibold)).tracking(2)
        }
        .foregroundStyle(color).padding(.horizontal, 15).padding(.vertical, 9)
        .glass(color, radius: 20)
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
                .stroke(color.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.2), value: progress)
            content
        }
    }
}

/// A soft phase-coloured wash behind session screens.
struct PhaseBackdrop: View {
    let color: Color
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(colors: [color.opacity(0.12), color.opacity(0)], center: .top, startRadius: 10, endRadius: 480)
        }
        .animation(.easeInOut(duration: 0.6), value: color)
        .ignoresSafeArea()
    }
}

struct RoundIconButton: View {
    let icon: String
    var size: CGFloat = 44
    var tint: Color = .primary
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size * 0.33, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .glass(radius: size / 2, interactive: true)
        }.buttonStyle(PressStyle())
    }
}

extension View {
    /// Makes the whole frame of a label tappable, not just its text.
    func tapArea() -> some View { contentShape(Rectangle()) }
}

/// A short burst of pastel confetti for a positive moment. Purely visual.
struct ConfettiBurst: View {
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

    private func color(_ kind: Celebration.Kind) -> Color {
        switch kind {
        case .record: return Theme.orange
        case .streak: return Theme.red
        case .goal: return Theme.lime
        case .milestone: return Theme.purple
        case .first: return Theme.blue
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(celebrations.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 14) {
                    Image(systemName: item.icon).font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(color(item.kind)).frame(width: 46, height: 46)
                        .glass(color(item.kind), radius: 23)
                        .symbolEffect(.bounce, value: shown)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.system(size: 16, weight: .semibold))
                        Text(item.detail).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14).panel(radius: 22, tint: color(item.kind))
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 18)
                .scaleEffect(shown ? 1 : 0.96)
                .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(0.25 + Double(index) * 0.15), value: shown)
            }
        }
        .onAppear { shown = true }
    }
}

/// Long-press menu items to change an exercise into another one from the library.
struct ExercisePickerItems: View {
    let group: MuscleGroup?
    let excluding: Set<String>
    let onPick: (Exercise) -> Void

    private func options(_ group: MuscleGroup) -> [Exercise] {
        ExerciseLibrary.exercises(in: group).filter {
            !excluding.contains($0.name.lowercased()) && !ExerciseLibrary.notYet.contains($0.name.lowercased())
        }
    }

    var body: some View {
        if let group {
            Section("Change to · \(group.title)") {
                ForEach(options(group)) { template in
                    Button(template.name) { onPick(template) }
                }
            }
        }
        Menu(group == nil ? "Change to…" : "Other exercises") {
            ForEach(MuscleGroup.allCases.filter { $0 != group }) { other in
                Menu(other.title) {
                    ForEach(options(other)) { template in
                        Button(template.name) { onPick(template) }
                    }
                }
            }
        }
    }
}
