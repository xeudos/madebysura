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

/// Interval 2 design: near-black canvas, one strong colour per phase,
/// rounded heavy numerals and soft glass panels.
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

    static func color(_ kind: PhaseKind) -> Color {
        switch kind {
        case .work: return work
        case .rest: return rest
        case .recover: return recover
        case .prepare: return ready
        case .warmup, .cooldown: return calm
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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 16, weight: .bold))
                Text(title).font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 19)
            .foregroundStyle(scheme == .dark ? Color.black.opacity(0.88) : .white)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: color.opacity(enabled ? 0.35 : 0), radius: 16, y: 6)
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
    var radius: CGFloat = 24
    func body(content: Content) -> some View {
        content.background(Theme.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(Theme.border.opacity(0.7), lineWidth: 0.5))
    }
}
extension View {
    func panel(radius: CGFloat = 24) -> some View { modifier(Panel(radius: radius)) }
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
        .background(color.opacity(0.14), in: Capsule())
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
        ZStack {
            Theme.background
            RadialGradient(colors: [color.opacity(0.28), color.opacity(0)], center: .top,
                           startRadius: 10, endRadius: 520)
        }
        .animation(.easeInOut(duration: 0.5), value: color)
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
                .frame(width: size, height: size).background(Theme.elevated, in: Circle())
        }.buttonStyle(PressStyle())
    }
}
