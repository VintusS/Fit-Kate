import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class AppContainer {
    let modelContainer: ModelContainer
    let settings: AppSettings
    let store: DataStore
    let exerciseCatalog = ExerciseCatalog()
    let mediaStorage = MediaStorage()
    let backupService = BackupService()
    let speechService: SpeechService
    let sessionCoordinator: SessionCoordinator

    init(inMemory: Bool = false) {
        do {
            let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
            modelContainer = try ModelContainer(
                for: Schema(versionedSchema: FitKateSchemaV1.self),
                migrationPlan: FitKateMigrationPlan.self,
                configurations: configuration
            )
        } catch {
            fatalError("Unable to create Fit Kate data store: \(error.localizedDescription)")
        }
        let appSettings = AppSettings()
        settings = appSettings
        let dataStore = DataStore(
            context: modelContainer.mainContext,
            languageProvider: { appSettings.language }
        )
        dataStore.localizeStarterPlans(to: appSettings.language)
        store = dataStore
        speechService = SpeechService(settings: settings)
        sessionCoordinator = SessionCoordinator(store: store, speech: speechService, settings: settings)
    }
}
