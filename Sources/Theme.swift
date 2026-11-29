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
    static let background = adaptive(light: 0xF3F1EE, dark: 0x0A0A0C)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x151519)
    static let elevated = adaptive(light: 0xE9E6E1, dark: 0x222228)
    static let border = adaptive(light: 0xE2DED8, dark: 0x2C2C33)
    static let cream = Color.primary

    /// Signature accent (Sura red-coral).
    static let accent = adaptive(light: 0xD9412F, dark: 0xFF6A55)
    static let work = accent
    static let rest = adaptive(light: 0x127F74, dark: 0x4FD8C8)
    static let ready = adaptive(light: 0xA86B00, dark: 0xFFC53D)
    static let recover = adaptive(light: 0x6A47CF, dark: 0xB39BFF)
    static let calm = adaptive(light: 0x2D6DB5, dark: 0x7DBBFF)
    static let success = adaptive(light: 0x23864A, dark: 0x7EE3A0)

    // Kept names used across the app.
    static let lime = success
    static let red = accent
    static let orange = ready
    static let blue = calm
    static let purple = recover

    static let stretch = adaptive(light: 0xB0407F, dark: 0xFF8AC8)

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

    static func numerals(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

struct BigButton: View {
    let title: String
    var icon: String = "play.fill"
    var color: Color = Theme.accent
    var action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 16, weight: .bold))
                Text(title).font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 19)
            .foregroundStyle(.white)
            .glassButton(color, radius: 26)
            .shadow(color: color.opacity(enabled ? 0.35 : 0), radius: 18, y: 8)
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
                .font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(.primary)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: width, height: 60).frame(maxWidth: width == nil ? .infinity : nil)
                .glass(radius: 26)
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
        Text(title.uppercased()).font(.system(size: 10.5, weight: .bold, design: .rounded))
            .tracking(1.4).foregroundStyle(.secondary)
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
            let base: Glass = tint.map { Glass.regular.tint($0.opacity(0.22)) } ?? .regular
            self.glassEffect(interactive ? base.interactive() : base, in: shape)
        } else {
            self.modifier(FrostedGlass(tint: tint, radius: radius))
        }
        #else
        self.modifier(FrostedGlass(tint: tint, radius: radius))
        #endif
    }

    /// A strongly tinted glass for primary buttons.
    @ViewBuilder func glassButton(_ color: Color, radius: CGFloat = 26) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.tint(color).interactive(), in: shape)
        } else {
            self.background(color.gradient, in: shape)
                .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 1))
        }
        #else
        self.background(color.gradient, in: shape)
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
                    if let tint { shape.fill(tint.opacity(0.12)) }
                    shape.fill(LinearGradient(colors: [.white.opacity(0.10), .clear], startPoint: .top, endPoint: .center))
                }
            }
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.04)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }
}

/// Soft colour glows behind the glass, so the glass has something to bend.
struct AmbientBackground: View {
    var primary: Color = Theme.accent
    var secondary: Color = Theme.rest
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.background
                Circle().fill(primary.opacity(0.32)).frame(width: geo.size.width * 0.9)
                    .blur(radius: 90).offset(x: -geo.size.width * 0.35, y: -geo.size.height * 0.32)
                Circle().fill(secondary.opacity(0.22)).frame(width: geo.size.width * 0.8)
                    .blur(radius: 100).offset(x: geo.size.width * 0.4, y: geo.size.height * 0.05)
                Circle().fill(Theme.recover.opacity(0.16)).frame(width: geo.size.width * 0.7)
                    .blur(radius: 110).offset(x: -geo.size.width * 0.2, y: geo.size.height * 0.42)
            }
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
            Text(title.uppercased()).font(.system(size: 12, weight: .heavy, design: .rounded)).tracking(1.8)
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

/// Soft phase-coloured glow behind session screens.
struct PhaseBackdrop: View {
    let color: Color
    var body: some View {
        AmbientBackground(primary: color, secondary: color.opacity(0.7))
            .animation(.easeInOut(duration: 0.6), value: color)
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
