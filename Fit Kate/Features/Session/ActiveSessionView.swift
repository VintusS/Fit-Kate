import SwiftUI
import UIKit

struct ActiveSessionView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var engine: SessionEngine

    @State private var bigDisplay = false
    @State private var showStopConfirmation = false
    @State private var reviewNotes = ""
    @State private var previousIdleTimerDisabled: Bool?

    var body: some View {
        GeometryReader { proxy in
            let landscape = proxy.size.width > proxy.size.height
            ZStack {
                phaseBackground
                if landscape {
                    landscapeLayout
                } else {
                    portraitLayout
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: engine.currentIndex)
        }
        .statusBarHidden(bigDisplay)
        .onAppear {
            if previousIdleTimerDisabled == nil {
                previousIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
            }
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = previousIdleTimerDisabled ?? false
            previousIdleTimerDisabled = nil
        }
        .sheet(isPresented: Binding(
            get: { container.sessionCoordinator.completionStatus != nil },
            set: { _ in }
        )) {
            SessionReviewView(notes: $reviewNotes)
                .interactiveDismissDisabled()
        }
        .confirmationDialog("Stop this session?", isPresented: $showStopConfirmation, titleVisibility: .visible) {
            Button("Stop and review", role: .destructive) { engine.stop() }
            Button("Keep training", role: .cancel) {}
        } message: {
            Text("Completed station history is kept.")
        }
    }

    private var phaseBackground: some View {
        let color = engine.currentPhase.map { FitKateTheme.phaseColor($0.kind) } ?? FitKateTheme.accent
        return ZStack {
            FitKateTheme.background.ignoresSafeArea()
            RadialGradient(
                colors: [color.opacity(0.3), .clear],
                center: .top,
                startRadius: 30,
                endRadius: 520
            )
            .ignoresSafeArea()
        }
    }

    private var portraitLayout: some View {
        VStack(spacing: 0) {
            topBar
            Spacer(minLength: 12)
            timerCore
            Spacer(minLength: 14)
            if !bigDisplay {
                controls
            } else {
                bigDisplayControls
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
    }

    private var landscapeLayout: some View {
        VStack(spacing: 0) {
            topBar
            Spacer(minLength: 8)
            timerCore
            Spacer(minLength: 10)
            if bigDisplay { bigDisplayControls } else { controls }
        }
        .padding(18)
    }

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.compiled.plan.title)
                    .font(.headline)
                    .lineLimit(1)
                Text("Phase \(min(engine.currentIndex + 1, engine.phases.count)) of \(engine.phases.count)")
                    .font(.caption)
                    .foregroundStyle(FitKateTheme.textSecondary)
            }
            Spacer()
            Button {
                bigDisplay.toggle()
            } label: {
                Image(systemName: bigDisplay ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.1), in: Circle())
            }
            .accessibilityLabel(
                bigDisplay
                    ? container.settings.language.localized("Exit big display")
                    : container.settings.language.localized("Big display")
            )
            if !bigDisplay {
                Button { showStopConfirmation = true } label: {
                    Image(systemName: "xmark")
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .accessibilityLabel("Stop workout")
            }
        }
    }

    private var timerCore: some View {
        VStack(spacing: 12) {
            if let phase = engine.currentPhase {
                Text(phase.kind.title(in: container.settings.language).uppercased())
                    .font(.caption.weight(.black))
                    .tracking(2)
                    .foregroundStyle(FitKateTheme.phaseColor(phase.kind))
                Text(phase.title)
                    .font(.system(bigDisplay ? .largeTitle : .title, design: .rounded, weight: .black))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                if let subtitle = phase.subtitle {
                    Text(subtitle)
                        .font(.headline)
                        .foregroundStyle(FitKateTheme.textSecondary)
                }
            }
            Text(DurationFormatter.clock(engine.displaySeconds))
                .font(.system(size: bigDisplay ? 112 : 86, weight: .black, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.45)
                .lineLimit(1)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityLabel("Time remaining")
                .accessibilityValue(DurationFormatter.compact(
                    engine.displaySeconds,
                    locale: container.settings.locale
                ))
            ProgressView(value: engine.progress)
                .tint(engine.currentPhase.map { FitKateTheme.phaseColor($0.kind) } ?? FitKateTheme.accent)
                .scaleEffect(y: 1.8)
            if let next = engine.nextPhase {
                Text("NEXT  \(next.title)")
                    .font(.caption.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(FitKateTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        sessionControls
    }

    private var bigDisplayControls: some View {
        sessionControls
    }

    private var sessionControls: some View {
        HStack(spacing: 8) {
            compactControl("+10", icon: "goforward.10", accessibilityLabel: "Add 10 seconds") {
                engine.adjustTime(by: 10)
            }
            compactControl(
                "Previous",
                icon: "backward.end.fill",
                accessibilityLabel: "Previous phase",
                disabled: engine.currentIndex == 0
            ) {
                engine.previous()
            }
            Button {
                if engine.state == .ready { engine.start() } else { engine.togglePause() }
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: primaryIcon).font(.title3)
                    Text(primaryTitle).font(.caption.bold())
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 62)
                .background(FitKateTheme.heroGradient, in: RoundedRectangle(cornerRadius: 17))
            }
            .accessibilityLabel(Text(primaryTitle))
            compactControl("Next", icon: "forward.end.fill", accessibilityLabel: "Next phase") {
                engine.skip()
            }
            compactControl("-10", icon: "gobackward.10", accessibilityLabel: "Subtract 10 seconds") {
                engine.adjustTime(by: -10)
            }
        }
    }

    private func compactControl(
        _ title: LocalizedStringKey,
        icon: String,
        accessibilityLabel: LocalizedStringKey,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.headline)
                Text(title).font(.system(size: 9, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 50, height: 58)
            .background(FitKateTheme.raisedSurface, in: RoundedRectangle(cornerRadius: 13))
        }
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
        .accessibilityLabel(Text(accessibilityLabel))
    }

    private var primaryTitle: String {
        switch engine.state {
        case .ready: container.settings.language.localized("Start")
        case .running: container.settings.language.localized("Pause")
        case .paused: container.settings.language.localized("Resume")
        case .completed, .stopped: container.settings.language.localized("Finished")
        }
    }

    private var primaryIcon: String {
        engine.state == .running ? "pause.fill" : "play.fill"
    }

}

struct SessionReviewView: View {
    @Environment(AppContainer.self) private var container
    @Binding var notes: String

    var body: some View {
        NavigationStack {
            ZStack {
                FitKateTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 22) {
                        Image(systemName: container.sessionCoordinator.completionStatus == .completed ? "checkmark.circle.fill" : "stop.circle.fill")
                            .font(.system(size: 76))
                            .foregroundStyle(container.sessionCoordinator.completionStatus == .completed ? FitKateTheme.success : FitKateTheme.warning)
                        Text(
                            container.sessionCoordinator.completionStatus == .completed
                                ? container.settings.language.localized("Session complete")
                                : container.settings.language.localized("Session stopped")
                        )
                            .font(.system(.largeTitle, design: .rounded, weight: .black))
                        if let engine = container.sessionCoordinator.engine {
                            HStack {
                                reviewMetric("\(engine.currentIndex + 1)", "Phases")
                                reviewMetric("\(engine.compiled.participants.count)", "Clients")
                                reviewMetric(
                                    DurationFormatter.compact(
                                        Int((engine.endedAt ?? Date()).timeIntervalSince(engine.startedAt ?? Date())),
                                        locale: container.settings.locale
                                    ),
                                    "Elapsed"
                                )
                            }
                            .fitKateCard()
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Session notes").font(.headline)
                            TextEditor(text: $notes)
                                .scrollContentBackground(.hidden)
                                .padding(8)
                                .frame(minHeight: 130)
                                .background(FitKateTheme.raisedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .fitKateCard()
                        Button {
                            container.sessionCoordinator.finishReview(notes: notes)
                        } label: {
                            Text("Save session")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(FitKateTheme.heroGradient, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                    .padding(22)
                }
            }
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func reviewMetric(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack {
            Text(value).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(FitKateTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}
