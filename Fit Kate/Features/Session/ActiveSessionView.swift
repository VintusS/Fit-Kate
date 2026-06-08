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
                assignments
                controls
            } else {
                bigDisplayControls
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
    }

    private var landscapeLayout: some View {
        HStack(spacing: 24) {
            VStack {
                topBar
                Spacer()
                if !bigDisplay { assignments }
            }
            .frame(maxWidth: .infinity)
            VStack {
                Spacer()
                timerCore
                Spacer()
                if bigDisplay { bigDisplayControls } else { controls }
            }
            .frame(maxWidth: .infinity)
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
            .accessibilityLabel(bigDisplay ? "Exit big display" : "Big display")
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
                Text(phase.kind.rawValue.uppercased())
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
                .accessibilityValue(DurationFormatter.compact(engine.displaySeconds))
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

    @ViewBuilder
    private var assignments: some View {
        if let phase = engine.currentPhase, !phase.assignments.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                Text("CLIENT ROTATION").font(.caption.weight(.bold)).tracking(1)
                    .foregroundStyle(FitKateTheme.textSecondary)
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(phase.assignments) { assignment in
                            assignmentRow(assignment)
                        }
                    }
                }
                .frame(maxHeight: 180)
            }
            .fitKateCard()
            .padding(.bottom, 12)
        }
    }

    private func assignmentRow(_ assignment: ParticipantAssignment) -> some View {
        let state = engine.completionByAssignment[assignment.id]
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(assignment.participantName).font(.subheadline.bold())
                Text("\(assignment.stationName) • \(assignment.exerciseName)")
                    .font(.caption).foregroundStyle(FitKateTheme.textSecondary)
            }
            Spacer()
            Menu {
                Button("Completed", systemImage: "checkmark.circle") { engine.markAssignment(assignment.id, as: .completed) }
                Button("Modified", systemImage: "slider.horizontal.3") { engine.markAssignment(assignment.id, as: .modified) }
                Button("Skipped", systemImage: "forward.end") { engine.markAssignment(assignment.id, as: .skipped) }
                Divider()
                Button("Disable \(assignment.stationName)", systemImage: "nosign", role: .destructive) {
                    engine.disableStation(assignment.stationID)
                }
            } label: {
                Image(systemName: statusIcon(state))
                    .foregroundStyle(statusColor(state))
                    .font(.title3)
            }
        }
        .padding(.vertical, 3)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                smallControl("-10", icon: "gobackward.10") { engine.adjustTime(by: -10) }
                smallControl("Previous", icon: "backward.end.fill") { engine.previous() }
                smallControl("Restart", icon: "arrow.counterclockwise") { engine.restartPhase() }
                smallControl("+10", icon: "goforward.10") { engine.adjustTime(by: 10) }
            }
            HStack(spacing: 12) {
                Button {
                    if engine.state == .ready { engine.start() } else { engine.togglePause() }
                } label: {
                    Label(primaryTitle, systemImage: primaryIcon)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .background(FitKateTheme.heroGradient, in: RoundedRectangle(cornerRadius: 17))
                }
                Button {
                    engine.skip()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.title3)
                        .frame(width: 58, height: 54)
                        .background(FitKateTheme.raisedSurface, in: RoundedRectangle(cornerRadius: 17))
                }
                .accessibilityLabel("Skip phase")
            }
        }
    }

    private var bigDisplayControls: some View {
        HStack(spacing: 16) {
            Button {
                if engine.state == .ready { engine.start() } else { engine.togglePause() }
            } label: {
                Image(systemName: primaryIcon)
                    .font(.title)
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(FitKateTheme.heroGradient, in: Circle())
            }
            Button { engine.skip() } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
                    .frame(width: 64, height: 64)
                    .background(FitKateTheme.raisedSurface, in: Circle())
            }
        }
    }

    private func smallControl(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.headline)
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(FitKateTheme.raisedSurface, in: RoundedRectangle(cornerRadius: 13))
        }
        .accessibilityLabel(title)
    }

    private var primaryTitle: String {
        switch engine.state {
        case .ready: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        case .completed, .stopped: "Finished"
        }
    }

    private var primaryIcon: String {
        engine.state == .running ? "pause.fill" : "play.fill"
    }

    private func statusIcon(_ status: StationCompletion?) -> String {
        switch status {
        case .completed: "checkmark.circle.fill"
        case .modified: "slider.horizontal.3"
        case .skipped: "forward.end.circle.fill"
        case nil: "circle"
        }
    }

    private func statusColor(_ status: StationCompletion?) -> Color {
        switch status {
        case .completed: FitKateTheme.success
        case .modified: FitKateTheme.transition
        case .skipped: FitKateTheme.warning
        case nil: FitKateTheme.textSecondary
        }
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
                        Text(container.sessionCoordinator.completionStatus == .completed ? "Session complete" : "Session stopped")
                            .font(.system(.largeTitle, design: .rounded, weight: .black))
                        if let engine = container.sessionCoordinator.engine {
                            HStack {
                                reviewMetric("\(engine.currentIndex + 1)", "Phases")
                                reviewMetric("\(engine.compiled.participants.count)", "Clients")
                                reviewMetric(
                                    DurationFormatter.compact(
                                        Int((engine.endedAt ?? Date()).timeIntervalSince(engine.startedAt ?? Date()))
                                    ),
                                    "Elapsed"
                                )
                            }
                            .fitKateCard()
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Session notes").font(.headline)
                            TextEditor(text: $notes)
                                .frame(minHeight: 130)
                                .padding(8)
                                .background(FitKateTheme.raisedSurface, in: RoundedRectangle(cornerRadius: 14))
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

    private func reviewMetric(_ value: String, _ label: String) -> some View {
        VStack {
            Text(value).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(FitKateTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}
