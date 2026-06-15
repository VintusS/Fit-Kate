import CommonCrypto
import CryptoKit
import Foundation
import SwiftData

struct WorkoutPlanBackup: Codable {
    var id: UUID
    var title: String
    var category: WorkoutCategory
    var isFavorite: Bool
    var isStarter: Bool
    var createdAt: Date
    var updatedAt: Date
    var blocks: [WorkoutBlockDefinition]
}

struct ClientBackup: Codable {
    var id: UUID
    var name: String
    var contact: String
    var tags: [String]
    var goals: String
    var coachingSummary: String
    var notes: [ClientNote]
    var createdAt: Date
    var updatedAt: Date
}

struct ExerciseBackup: Codable {
    var id: UUID
    var name: String
    var instructions: String
    var muscles: String
    var equipment: String
    var category: ExerciseCategory
    var mediaPath: String?
    var mediaType: ExerciseMediaType?
    var createdAt: Date
    var updatedAt: Date
}

struct SessionBackup: Codable {
    var id: UUID
    var plan: WorkoutPlanSnapshot
    var startedAt: Date
    var endedAt: Date
    var status: SessionCompletionStatus
    var participants: [SessionParticipant]
    var notes: String
    var elapsedSeconds: Int
    var wasInterrupted: Bool
}

struct BackupMediaFile: Codable {
    var name: String
    var data: Data
}

struct BackupPayload: Codable {
    var schemaVersion = 1
    var exportedAt = Date()
    var plans: [WorkoutPlanBackup]
    var clients: [ClientBackup]
    var exercises: [ExerciseBackup]
    var sessions: [SessionBackup]
    var settings: SettingsSnapshot
    var media: [BackupMediaFile]
}

private struct EncryptedBackupEnvelope: Codable {
    var format = "fitkatebackup"
    var version = 1
    var iterations: UInt32
    var salt: Data
    var nonce: Data
    var ciphertext: Data
    var tag: Data
}

enum BackupError: LocalizedError {
    case emptyPassword
    case invalidFormat
    case wrongPassword
    case unsupportedVersion
    case keyDerivationFailed
    case missingMedia(String)

    var errorDescription: String? {
        switch self {
        case .emptyPassword: "Enter a backup password."
        case .invalidFormat: "This is not a valid Fit Kate backup."
        case .wrongPassword: "The password is incorrect or the backup is damaged."
        case .unsupportedVersion: "This backup was created by an unsupported app version."
        case .keyDerivationFailed: "The encryption key could not be created."
        case .missingMedia(let name): "The backup could not include missing media: \(name)"
        }
    }

    func localizedDescription(locale: Locale) -> String {
        switch self {
        case .emptyPassword:
            String(localized: "Enter a backup password.", locale: locale)
        case .invalidFormat:
            String(localized: "This is not a valid Fit Kate backup.", locale: locale)
        case .wrongPassword:
            String(localized: "The password is incorrect or the backup is damaged.", locale: locale)
        case .unsupportedVersion:
            String(localized: "This backup was created by an unsupported app version.", locale: locale)
        case .keyDerivationFailed:
            String(localized: "The encryption key could not be created.", locale: locale)
        case .missingMedia(let name):
            String(localized: "The backup could not include missing media: \(name)", locale: locale)
        }
    }
}

@MainActor
final class BackupService {
    private let iterations: UInt32 = 210_000

    func export(
        store: DataStore,
        settings: AppSettings,
        mediaStorage: MediaStorage,
        password: String
    ) async throws -> Data {
        guard !password.isEmpty else { throw BackupError.emptyPassword }
        var media: [BackupMediaFile] = []
        for exercise in store.customExercises {
            if let path = exercise.mediaPath {
                do {
                    let data = try await mediaStorage.read(relativePath: path)
                    media.append(BackupMediaFile(name: path, data: data))
                } catch {
                    throw BackupError.missingMedia(path)
                }
            }
        }

        let payload = BackupPayload(
            plans: store.plans.map {
                WorkoutPlanBackup(
                    id: $0.id,
                    title: $0.title,
                    category: $0.category,
                    isFavorite: $0.isFavorite,
                    isStarter: $0.isStarter,
                    createdAt: $0.createdAt,
                    updatedAt: $0.updatedAt,
                    blocks: $0.blocks
                )
            },
            clients: store.clients.map {
                ClientBackup(
                    id: $0.id,
                    name: $0.name,
                    contact: $0.contact,
                    tags: $0.tags,
                    goals: $0.goals,
                    coachingSummary: $0.coachingSummary,
                    notes: $0.notes,
                    createdAt: $0.createdAt,
                    updatedAt: $0.updatedAt
                )
            },
            exercises: store.customExercises.map {
                ExerciseBackup(
                    id: $0.id,
                    name: $0.name,
                    instructions: $0.instructionsText,
                    muscles: $0.muscleGroupsText,
                    equipment: $0.equipmentText,
                    category: $0.category,
                    mediaPath: $0.mediaPath,
                    mediaType: $0.mediaType,
                    createdAt: $0.createdAt,
                    updatedAt: $0.updatedAt
                )
            },
            sessions: store.sessions.map {
                SessionBackup(
                    id: $0.id,
                    plan: $0.planSnapshot,
                    startedAt: $0.startedAt,
                    endedAt: $0.endedAt,
                    status: $0.status,
                    participants: $0.participants,
                    notes: $0.notes,
                    elapsedSeconds: $0.elapsedSeconds,
                    wasInterrupted: $0.wasInterrupted
                )
            },
            settings: settings.exportSnapshot(),
            media: media
        )
        return try encrypt(JSONEncoder.fitKate.encode(payload), password: password)
    }

    func restore(
        data: Data,
        password: String,
        store: DataStore,
        settings: AppSettings,
        mediaStorage: MediaStorage
    ) async throws {
        guard !password.isEmpty else { throw BackupError.emptyPassword }
        let decrypted = try decrypt(data, password: password)
        let payload: BackupPayload
        do {
            payload = try JSONDecoder.fitKate.decode(BackupPayload.self, from: decrypted)
        } catch {
            throw BackupError.invalidFormat
        }
        guard payload.schemaVersion == 1 else { throw BackupError.unsupportedVersion }
        let mediaNames = Set(payload.media.map(\.name))
        guard mediaNames.count == payload.media.count,
              payload.exercises.allSatisfy({ $0.mediaPath == nil || mediaNames.contains($0.mediaPath!) }) else {
            throw BackupError.invalidFormat
        }

        let context = store.contextForBackup
        let previousMedia = try await mediaStorage.snapshotAll()
        try await mediaStorage.replaceAll(with: payload.media)
        do {
            try context.transaction {
                try context.delete(model: TrainingSession.self)
                try context.delete(model: TrainerClient.self)
                try context.delete(model: CustomExercise.self)
                try context.delete(model: WorkoutPlan.self)

                payload.plans.forEach {
                    context.insert(WorkoutPlan(
                        id: $0.id,
                        title: $0.title,
                        category: $0.category,
                        isFavorite: $0.isFavorite,
                        isStarter: $0.isStarter,
                        blocks: $0.blocks,
                        createdAt: $0.createdAt,
                        updatedAt: $0.updatedAt
                    ))
                }
                payload.clients.forEach {
                    context.insert(TrainerClient(
                        id: $0.id,
                        name: $0.name,
                        contact: $0.contact,
                        tags: $0.tags,
                        goals: $0.goals,
                        coachingSummary: $0.coachingSummary,
                        notes: $0.notes,
                        createdAt: $0.createdAt,
                        updatedAt: $0.updatedAt
                    ))
                }
                payload.exercises.forEach {
                    context.insert(CustomExercise(
                        id: $0.id,
                        name: $0.name,
                        instructions: $0.instructions,
                        muscleGroups: $0.muscles,
                        equipment: $0.equipment,
                        category: $0.category,
                        mediaPath: $0.mediaPath,
                        mediaType: $0.mediaType,
                        createdAt: $0.createdAt,
                        updatedAt: $0.updatedAt
                    ))
                }
                payload.sessions.forEach {
                    context.insert(TrainingSession(
                        id: $0.id,
                        planSnapshot: $0.plan,
                        startedAt: $0.startedAt,
                        endedAt: $0.endedAt,
                        status: $0.status,
                        participants: $0.participants,
                        notes: $0.notes,
                        elapsedSeconds: $0.elapsedSeconds,
                        wasInterrupted: $0.wasInterrupted
                    ))
                }
                try context.save()
            }
        } catch {
            try? await mediaStorage.replaceAll(with: previousMedia)
            throw error
        }
        settings.apply(payload.settings)
        store.refresh()
    }

    private func encrypt(_ plaintext: Data, password: String) throws -> Data {
        let salt = randomData(count: 16)
        let keyData = try deriveKey(password: password, salt: salt, iterations: iterations)
        let key = SymmetricKey(data: keyData)
        let sealed = try AES.GCM.seal(plaintext, using: key)
        let envelope = EncryptedBackupEnvelope(
            iterations: iterations,
            salt: salt,
            nonce: sealed.nonce.withUnsafeBytes { Data($0) },
            ciphertext: sealed.ciphertext,
            tag: sealed.tag
        )
        return try JSONEncoder.fitKate.encode(envelope)
    }

    private func decrypt(_ data: Data, password: String) throws -> Data {
        guard let envelope = try? JSONDecoder.fitKate.decode(EncryptedBackupEnvelope.self, from: data),
              envelope.format == "fitkatebackup",
              envelope.version == 1 else {
            throw BackupError.invalidFormat
        }
        guard (100_000...2_000_000).contains(envelope.iterations) else {
            throw BackupError.invalidFormat
        }
        let keyData = try deriveKey(password: password, salt: envelope.salt, iterations: envelope.iterations)
        do {
            let nonce = try AES.GCM.Nonce(data: envelope.nonce)
            let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: envelope.ciphertext, tag: envelope.tag)
            return try AES.GCM.open(box, using: SymmetricKey(data: keyData))
        } catch {
            throw BackupError.wrongPassword
        }
    }

    private func deriveKey(password: String, salt: Data, iterations: UInt32) throws -> Data {
        let outputCount = 32
        var output = Data(count: outputCount)
        let status = output.withUnsafeMutableBytes { outputBytes in
            salt.withUnsafeBytes { saltBytes in
                password.withCString { passwordPointer in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordPointer,
                        password.utf8.count,
                        saltBytes.bindMemory(to: UInt8.self).baseAddress,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                        iterations,
                        outputBytes.bindMemory(to: UInt8.self).baseAddress,
                        outputCount
                    )
                }
            }
        }
        guard status == kCCSuccess else { throw BackupError.keyDerivationFailed }
        return output
    }

    private func randomData(count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }
}
