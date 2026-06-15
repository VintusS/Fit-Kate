import SwiftUI

struct RootView: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        @Bindable var coordinator = container.sessionCoordinator

        TabView {
            Tab("Home", systemImage: "house.fill") {
                NavigationStack { HomeView() }
            }
            Tab("Workouts", systemImage: "figure.highintensity.intervaltraining") {
                NavigationStack { WorkoutsView() }
            }
            Tab("Clients", systemImage: "person.2.fill") {
                NavigationStack { ClientsView() }
            }
            Tab("Exercises", systemImage: "dumbbell.fill") {
                NavigationStack { ExercisesView() }
            }
        }
        .tint(FitKateTheme.accent)
        .fullScreenCover(isPresented: $coordinator.isPresentingSession) {
            if let engine = coordinator.engine {
                ActiveSessionView(engine: engine)
                    .interactiveDismissDisabled()
            }
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { !container.settings.hasCompletedOnboarding },
                set: { if !$0 { container.settings.hasCompletedOnboarding = true } }
            )
        ) {
            OnboardingView()
        }
        .alert(
            "Fit Kate",
            isPresented: Binding(
                get: { container.store.lastError != nil || coordinator.lastError != nil },
                set: { _ in
                    container.store.lastError = nil
                    coordinator.lastError = nil
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(container.store.lastError ?? coordinator.lastError ?? "")
        }
        .onChange(of: container.settings.language) { _, language in
            container.store.localizeStarterPlans(to: language)
        }
    }
}
