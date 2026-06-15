import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct MediaImportResult {
    var relativePath: String
    var type: ExerciseMediaType
}

enum MediaStorageError: LocalizedError {
    case unsupported
    case tooLarge
    case videoTooLong
    case invalidImage

    var errorDescription: String? {
        localizedDescription(locale: .current)
    }

    func localizedDescription(locale: Locale) -> String {
        switch self {
        case .unsupported:
            String(localized: "Choose an image, GIF, or video.", locale: locale)
        case .tooLarge:
            String(localized: "The selected media is too large.", locale: locale)
        case .videoTooLong:
            String(localized: "Videos must be 60 seconds or shorter.", locale: locale)
        case .invalidImage:
            String(localized: "The selected image could not be processed.", locale: locale)
        }
    }
}

actor MediaStorage {
    private let manager = FileManager.default

    private var mediaDirectory: URL {
        let applicationSupport = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport.appendingPathComponent("FitKateMedia", isDirectory: true)
    }

    func importMedia(data: Data, contentType: UTType) async throws -> MediaImportResult {
        try ensureDirectory()
        if contentType.conforms(to: .gif) {
            guard data.count <= 25 * 1_024 * 1_024 else { throw MediaStorageError.tooLarge }
            return try write(data: data, extension: "gif", type: .gif)
        }
        if contentType.conforms(to: .image) {
            let processed = try downsampleImage(data)
            return try write(data: processed, extension: "jpg", type: .image)
        }
        if contentType.conforms(to: .movie) {
            guard data.count <= 100 * 1_024 * 1_024 else { throw MediaStorageError.tooLarge }
            let temporary = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
            try data.write(to: temporary, options: .atomic)
            defer { try? manager.removeItem(at: temporary) }
            let duration = try await AVURLAsset(url: temporary).load(.duration)
            guard duration.seconds <= 60 else { throw MediaStorageError.videoTooLong }
            return try write(data: data, extension: "mov", type: .video)
        }
        throw MediaStorageError.unsupported
    }

    func url(for relativePath: String) -> URL {
        mediaDirectory.appendingPathComponent(relativePath)
    }

    func read(relativePath: String) throws -> Data {
        try Data(contentsOf: url(for: relativePath))
    }

    func snapshotAll() throws -> [BackupMediaFile] {
        guard manager.fileExists(atPath: mediaDirectory.path) else { return [] }
        let urls = try manager.contentsOfDirectory(
            at: mediaDirectory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        return try urls.compactMap { url in
            let values = try url.resourceValues(forKeys: [.isRegularFileKey])
            guard values.isRegularFile == true else { return nil }
            return BackupMediaFile(name: url.lastPathComponent, data: try Data(contentsOf: url))
        }
    }

    func remove(relativePath: String?) {
        guard let relativePath else { return }
        try? manager.removeItem(at: url(for: relativePath))
    }

    func replaceAll(with files: [BackupMediaFile]) throws {
        let parent = mediaDirectory.deletingLastPathComponent()
        try manager.createDirectory(at: parent, withIntermediateDirectories: true)
        let staging = parent.appendingPathComponent("FitKateMedia-staging-\(UUID().uuidString)", isDirectory: true)
        let rollback = parent.appendingPathComponent("FitKateMedia-rollback-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            for file in files {
                guard !file.name.contains("/"), !file.name.contains("..") else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                try file.data.write(to: staging.appendingPathComponent(file.name), options: .atomic)
            }
            if manager.fileExists(atPath: mediaDirectory.path) {
                try manager.moveItem(at: mediaDirectory, to: rollback)
            }
            do {
                try manager.moveItem(at: staging, to: mediaDirectory)
                try? manager.removeItem(at: rollback)
            } catch {
                if manager.fileExists(atPath: mediaDirectory.path) {
                    try? manager.removeItem(at: mediaDirectory)
                }
                if manager.fileExists(atPath: rollback.path) {
                    try? manager.moveItem(at: rollback, to: mediaDirectory)
                }
                throw error
            }
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
    }

    func removeAll() {
        try? manager.removeItem(at: mediaDirectory)
    }

    private func ensureDirectory() throws {
        try manager.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)
    }

    private func write(data: Data, extension fileExtension: String, type: ExerciseMediaType) throws -> MediaImportResult {
        let name = UUID().uuidString + "." + fileExtension
        try data.write(to: mediaDirectory.appendingPathComponent(name), options: .atomic)
        return MediaImportResult(relativePath: name, type: type)
    }

    private func downsampleImage(_ data: Data) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw MediaStorageError.invalidImage
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2_048
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destinationData = CFDataCreateMutable(nil, 0),
              let destination = CGImageDestinationCreateWithData(destinationData, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw MediaStorageError.invalidImage
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw MediaStorageError.invalidImage }
        return destinationData as Data
    }
}
