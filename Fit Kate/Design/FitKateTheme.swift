import SwiftUI

enum FitKateTheme {
    static let background = Color(red: 0.055, green: 0.06, blue: 0.075)
    static let surface = Color(red: 0.095, green: 0.105, blue: 0.13)
    static let raisedSurface = Color(red: 0.13, green: 0.14, blue: 0.17)
    static let accent = Color(red: 1, green: 0.25, blue: 0.42)
    static let accentSoft = Color(red: 1, green: 0.42, blue: 0.54)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.66)
    static let work = Color(red: 1, green: 0.25, blue: 0.42)
    static let rest = Color(red: 0.18, green: 0.7, blue: 0.92)
    static let transition = Color(red: 1, green: 0.68, blue: 0.16)
    static let paused = Color(red: 0.66, green: 0.55, blue: 0.95)
    static let success = Color(red: 0.28, green: 0.82, blue: 0.55)
    static let warning = Color(red: 1, green: 0.52, blue: 0.2)

    static let heroGradient = LinearGradient(
        colors: [accent, Color(red: 0.75, green: 0.08, blue: 0.36)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func phaseColor(_ kind: RuntimePhaseKind) -> Color {
        switch kind {
        case .prepare, .announcement: accent
        case .work: work
        case .rest: rest
        case .transition: transition
        case .complete: success
        }
    }
}

struct FKCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(FitKateTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.07))
            }
    }
}

extension View {
    func fitKateCard() -> some View {
        modifier(FKCardModifier())
    }
}

struct FKMonogram: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(FitKateTheme.heroGradient)
            Text("FK")
                .font(.system(size: size * 0.36, weight: .black, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Fit Kate")
    }
}
