import SwiftUI
import UniformTypeIdentifiers
import AVFoundation

extension UTType {
    static let fitKateBackup = UTType(exportedAs: "com.vintuss.fitkate.backup")
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.fitKateBackup] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.dismiss) private var dismiss

    @State private var backupPassword = ""
    @State private var backupDocument = BackupDocument()
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var backupStatus: SettingsOperationStatus?
    @State private var isWorking = false
    @State private var showDeleteConfirmation = false

    var body: some View {
        @Bindable var settings = container.settings

        Form {
            Section("Language") {
                Picker("App language", selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                }
            }

            Section("Voice announcements") {
                Toggle("Voice cues", isOn: $settings.speechEnabled)
                Toggle("Countdown 3, 2, 1", isOn: $settings.countdownEnabled)
                Toggle("Haptics", isOn: $settings.hapticsEnabled)
                Picker("Voice", selection: $settings.voiceIdentifier) {
                    Text("System default").tag(String?.none)
                    ForEach(settings.availableVoices) { voice in
                        (
                            Text(verbatim: voice.name) +
                            Text(" • ") +
                            Text(verbatim: voice.quality.title(in: settings.language))
                        )
                        .tag(String?.some(voice.id))
                    }
                }
                LabeledContent("Rate") {
                    Slider(
                        value: Binding(
                            get: { Double(settings.speechRate) },
                            set: { settings.speechRate = Float($0) }
                        ),
                        in: 0.35...0.62
                    )
                    .frame(width: 150)
                }
                Button("Preview voice") {
                    container.speechService.speak(settings.cuePhrases.work)
                }
            }

            Section("Workout sounds") {
                Picker("Exercise change sound", selection: $settings.exerciseChangeSound) {
                    ForEach(ExerciseChangeSound.allCases) { sound in
                        Text(verbatim: sound.title(in: settings.language)).tag(sound)
                    }
                }
                Button("Preview sound") {
                    container.speechService.playExerciseChangeSound()
                }
            }

            Section("Custom phrases") {
                phraseField("Prepare", keyPath: \.prepare)
                phraseField("Work", keyPath: \.work)
                phraseField("Rest", keyPath: \.rest)
                phraseField("10 seconds", keyPath: \.tenSeconds)
                phraseField("Halfway", keyPath: \.halfway)
                phraseField("Complete", keyPath: \.complete)
                Button("Reset for selected language") { settings.resetCuePhrases() }
            }

            Section {
                SecureField("Backup password", text: $backupPassword)
                    .textContentType(.newPassword)
                Button {
                    Task { await createBackup() }
                } label: {
                    Label("Export encrypted backup", systemImage: "square.and.arrow.up")
                }
                .disabled(backupDisabled)
                Button {
                    showImporter = true
                } label: {
                    Label("Restore encrypted backup", systemImage: "square.and.arrow.down")
                }
                .disabled(backupDisabled)
                if isWorking { ProgressView("Working securely") }
                if let backupStatus {
                    Text(backupStatus.message)
                        .font(.caption)
                        .foregroundStyle(backupStatus.isError ? .red : FitKateTheme.success)
                }
            } header: {
                Text("Local backup")
            } footer: {
                Text("The password is never stored and cannot be recovered. Restore validates the backup, then replaces all data on this iPhone.")
            }

            Section("Privacy") {
                Label("All records stay on this iPhone", systemImage: "iphone.gen3")
                Label("No account, analytics, ads, or tracking", systemImage: "hand.raised.fill")
                Label("No health or injury data requested", systemImage: "heart.slash")
            }

            Section {
                Button("Delete all local data", role: .destructive) {
                    showDeleteConfirmation = true
                }
                .disabled(container.sessionCoordinator.isSessionRunning)
            } footer: {
                Text("Starter workout templates are restored after deletion.")
            }

            Section {
                LabeledContent("Version", value: "1.0")
                LabeledContent("Storage", value: "Local only")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .fileExporter(
            isPresented: $showExporter,
            document: backupDocument,
            contentType: .fitKateBackup,
            defaultFilename: "Fit Kate Backup.fitkatebackup"
        ) { result in
            switch result {
            case .success:
                backupStatus = .success(localized("Backup exported successfully."))
            case .failure(let error):
                backupStatus = .failure(localizedError(error))
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.fitKateBackup, .data]) { result in
            switch result {
            case .success(let url):
                Task { await restoreBackup(url) }
            case .failure(let error):
                backupStatus = .failure(localizedError(error))
            }
        }
        .confirmationDialog("Delete all Fit Kate data?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) {
                container.store.deleteAllUserData()
                Task { await container.mediaStorage.removeAll() }
            }
        } message: {
            Text("Clients, notes, custom exercises, media, sessions, and workout changes will be permanently removed.")
        }
        .onAppear {
            settings.validateSelectedVoice()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVSpeechSynthesizer.availableVoicesDidChangeNotification)) { _ in
            settings.validateSelectedVoice()
        }
    }

    private var backupDisabled: Bool {
        backupPassword.isEmpty || isWorking || container.sessionCoordinator.isSessionRunning
    }

    private func phraseField(
        _ label: LocalizedStringKey,
        keyPath: WritableKeyPath<CuePhrases, String>
    ) -> some View {
        TextField(label, text: Binding(
            get: { container.settings.cuePhrases[keyPath: keyPath] },
            set: { value in
                var phrases = container.settings.cuePhrases
                phrases[keyPath: keyPath] = value
                container.settings.cuePhrases = phrases
            }
        ))
    }

    private func createBackup() async {
        isWorking = true
        backupStatus = nil
        do {
            let data = try await container.backupService.export(
                store: container.store,
                settings: container.settings,
                mediaStorage: container.mediaStorage,
                password: backupPassword
            )
            backupDocument = BackupDocument(data: data)
            showExporter = true
        } catch {
            backupStatus = .failure(localizedError(error))
        }
        isWorking = false
    }

    private func restoreBackup(_ url: URL) async {
        isWorking = true
        backupStatus = nil
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            try await container.backupService.restore(
                data: data,
                password: backupPassword,
                store: container.store,
                settings: container.settings,
                mediaStorage: container.mediaStorage
            )
            backupStatus = .success(localized("Backup restored successfully."))
        } catch {
            backupStatus = .failure(localizedError(error))
        }
        isWorking = false
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        String(localized: key, locale: container.settings.locale)
    }

    private func localizedError(_ error: Error) -> String {
        if let backupError = error as? BackupError {
            return backupError.localizedDescription(locale: container.settings.locale)
        }
        return error.localizedDescription
    }
}

private enum SettingsOperationStatus {
    case success(String)
    case failure(String)

    var message: String {
        switch self {
        case .success(let message), .failure(let message): message
        }
    }

    var isError: Bool {
        if case .failure = self { return true }
        return false
    }
}
