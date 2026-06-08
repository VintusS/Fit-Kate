import SwiftUI

struct HomeView: View {
    @Environment(AppContainer.self) private var container
    @State private var launchPlan: WorkoutPlan?
    @State private var showSettings = false
    @State private var showAssistant = false

    private var favorites: [WorkoutPlan] {
        Array(container.store.plans.filter(\.isFavorite).prefix(4))
    }

    var body: some View {
        ZStack {
            FitKateTheme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    header
                    startCard
                    stats
                    favoritesSection
                    recentSection
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $launchPlan) { plan in
            SessionSetupView(plan: plan)
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView() }
        }
        .sheet(isPresented: $showAssistant) {
            NavigationStack { TrainerAssistantView() }
        }
    }

    private var header: some View {
        HStack(spacing: 13) {
            FKMonogram(size: 50)
            VStack(alignment: .leading, spacing: 2) {
                Text("FIT KATE")
                    .font(.system(.title2, design: .rounded, weight: .black))
                Text("Trainer command center")
                    .font(.subheadline)
                    .foregroundStyle(FitKateTheme.textSecondary)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(FitKateTheme.surface, in: Circle())
            }
            .accessibilityLabel("Settings")
        }
        .padding(.top, 12)
    }

    private var startCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("READY WHEN YOU ARE")
                .font(.caption.weight(.bold))
                .tracking(1.5)
                .foregroundStyle(.white.opacity(0.78))
            Text("Run the room.\nKeep every client moving.")
                .font(.system(.title, design: .rounded, weight: .black))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Button {
                    launchPlan = favorites.first ?? container.store.plans.first
                } label: {
                    Label("Quick start", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(FitKateTheme.accent)
                }
                Button {
                    showAssistant = true
                } label: {
                    Image(systemName: "person.3.sequence.fill")
                        .font(.title3)
                        .frame(width: 52, height: 48)
                        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("Trainer Assistant")
            }
        }
        .padding(22)
        .background(FitKateTheme.heroGradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 72, weight: .black))
                .foregroundStyle(.white.opacity(0.08))
                .padding(20)
        }
    }

    private var stats: some View {
        HStack(spacing: 10) {
            stat(value: "\(container.store.sessions.count)", label: "Sessions", icon: "checkmark.circle.fill")
            stat(value: "\(container.store.clients.count)", label: "Clients", icon: "person.fill")
            stat(
                value: DurationFormatter.compact(container.store.sessions.reduce(0) { $0 + $1.elapsedSeconds }),
                label: "Coached",
                icon: "clock.fill"
            )
        }
    }

    private func stat(value: String, label: String, icon: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .foregroundStyle(FitKateTheme.accent)
            Text(value)
                .font(.headline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(FitKateTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(FitKateTheme.surface, in: RoundedRectangle(cornerRadius: 17))
    }

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Favorites", detail: "One tap from setup")
            if favorites.isEmpty {
                Text("Favorite a workout to keep it close.")
                    .foregroundStyle(FitKateTheme.textSecondary)
                    .fitKateCard()
            } else {
                ForEach(favorites) { plan in
                    Button { launchPlan = plan } label: {
                        WorkoutRow(plan: plan, compact: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Recent activity", detail: "Last completed sessions")
            if container.store.sessions.isEmpty {
                Text("Your completed sessions will appear here.")
                    .foregroundStyle(FitKateTheme.textSecondary)
                    .fitKateCard()
            } else {
                ForEach(container.store.sessions.prefix(3)) { session in
                    HStack(spacing: 12) {
                        Image(systemName: session.status == .completed ? "checkmark" : "stop.fill")
                            .font(.headline)
                            .foregroundStyle(session.status == .completed ? FitKateTheme.success : FitKateTheme.warning)
                            .frame(width: 40, height: 40)
                            .background(FitKateTheme.raisedSurface, in: Circle())
                        VStack(alignment: .leading) {
                            Text(session.planSnapshot.title).font(.headline)
                            Text(session.startedAt, format: .dateTime.day().month().hour().minute())
                                .font(.caption)
                                .foregroundStyle(FitKateTheme.textSecondary)
                        }
                        Spacer()
                        Text(DurationFormatter.compact(session.elapsedSeconds))
                            .font(.caption.monospacedDigit())
                    }
                    .fitKateCard()
                }
            }
        }
    }

    private func sectionTitle(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.title3.bold())
            Text(detail).font(.caption).foregroundStyle(FitKateTheme.textSecondary)
        }
    }
}

struct WorkoutRow: View {
    let plan: WorkoutPlan
    var compact = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13)
                    .fill(categoryColor.opacity(0.16))
                Image(systemName: categoryIcon)
                    .font(.title3)
                    .foregroundStyle(categoryColor)
            }
            .frame(width: compact ? 46 : 52, height: compact ? 46 : 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.title)
                    .font(.headline)
                    .foregroundStyle(FitKateTheme.textPrimary)
                HStack(spacing: 7) {
                    Text(plan.category.title)
                    Text("•")
                    Text(DurationFormatter.compact(plan.estimatedDuration))
                    Text("•")
                    Text("\(plan.blocks.count) blocks")
                }
                .font(.caption)
                .foregroundStyle(FitKateTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "play.fill")
                .foregroundStyle(FitKateTheme.accent)
        }
        .fitKateCard()
    }

    private var categoryColor: Color {
        switch plan.category {
        case .hiit, .boxing: FitKateTheme.accent
        case .strength: FitKateTheme.transition
        case .circuit: FitKateTheme.success
        case .mobility, .recovery: FitKateTheme.rest
        case .custom: FitKateTheme.paused
        }
    }

    private var categoryIcon: String {
        switch plan.category {
        case .hiit: "bolt.fill"
        case .strength: "dumbbell.fill"
        case .circuit: "arrow.triangle.2.circlepath"
        case .boxing: "figure.boxing"
        case .mobility: "figure.flexibility"
        case .recovery: "leaf.fill"
        case .custom: "slider.horizontal.3"
        }
    }
}

