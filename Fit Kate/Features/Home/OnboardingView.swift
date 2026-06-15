import SwiftUI

struct OnboardingView: View {
    @Environment(AppContainer.self) private var container
    @State private var page = 0

    private let pages: [(String, LocalizedStringKey, LocalizedStringKey)] = [
        ("bolt.fill", "Own the session", "Launch saved workouts, build full classes, and control every phase with trainer-sized controls."),
        ("speaker.wave.3.fill", "Coach without watching", "Fit Kate announces work, rest, countdowns, rounds, and station changes over your music."),
        ("lock.shield.fill", "Private by design", "Client notes and session history stay on this iPhone. Encrypted backups are always under your control.")
    ]

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            VStack(spacing: 30) {
                HStack {
                    FKMonogram(size: 54)
                    Spacer()
                    Text("\(page + 1) / \(pages.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(FitKateTheme.textSecondary)
                }
                .padding(.horizontal, 24)
                Spacer()
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { index in
                        VStack(spacing: 28) {
                            Image(systemName: pages[index].0)
                                .font(.system(size: 76, weight: .black))
                                .foregroundStyle(FitKateTheme.accent)
                                .frame(width: 164, height: 164)
                                .background(FitKateTheme.accent.opacity(0.12), in: Circle())
                            Text(pages[index].1)
                                .font(.system(.largeTitle, design: .rounded, weight: .black))
                                .multilineTextAlignment(.center)
                            Text(pages[index].2)
                                .font(.title3)
                                .foregroundStyle(FitKateTheme.textSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                        }
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                Spacer()
                Button {
                    if page < pages.count - 1 {
                        withAnimation { page += 1 }
                    } else {
                        container.settings.hasCompletedOnboarding = true
                    }
                } label: {
                    Text(
                        page == pages.count - 1
                            ? container.settings.language.localized("Start coaching")
                            : container.settings.language.localized("Continue")
                    )
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(FitKateTheme.heroGradient, in: RoundedRectangle(cornerRadius: 16))
                }
                .padding(24)
            }
        }
    }
}
