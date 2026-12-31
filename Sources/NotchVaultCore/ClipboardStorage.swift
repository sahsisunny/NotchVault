import Foundation

public struct StoredImageInfo: Identifiable, Sendable, Equatable {
    public let fileName: String
    public let url: URL
    public let sizeBytes: Int64
    public let modifiedAt: Date?

    public var id: String { fileName }

    public init(fileName: String, url: URL, sizeBytes: Int64, modifiedAt: Date? = nil) {
        self.fileName = fileName
        self.url = url
        self.sizeBytes = sizeBytes
        self.modifiedAt = modifiedAt
    }
}

public struct StorageUsage: Sendable, Equatable {
    public let totalBytes: Int64
    public let historyBytes: Int64
    public let collectionsBytes: Int64
    public let settingsBytes: Int64
    public let imagesBytes: Int64
    public let otherBytes: Int64
    public let images: [StoredImageInfo]

    public var metadataBytes: Int64 {
        collectionsBytes + settingsBytes
    }

    public var imageCount: Int {
        images.count
    }

    public init(
        totalBytes: Int64,
        historyBytes: Int64,
        collectionsBytes: Int64,
        settingsBytes: Int64,
        imagesBytes: Int64,
        otherBytes: Int64,
        images: [StoredImageInfo]
    ) {
        self.totalBytes = totalBytes
        self.historyBytes = historyBytes
        self.collectionsBytes = collectionsBytes
        self.settingsBytes = settingsBytes
        self.imagesBytes = imagesBytes
        self.otherBytes = otherBytes
        self.images = images
    }

    public static let empty = StorageUsage(
        totalBytes: 0,
        historyBytes: 0,
        collectionsBytes: 0,
        settingsBytes: 0,
        imagesBytes: 0,
        otherBytes: 0,
        images: []
    )
}

public struct HistoryEnvelope: Codable, Sendable {
    public var schemaVersion: Int
    public var items: [ClipboardItem]

    public init(schemaVersion: Int = ClipboardStorage.currentSchemaVersion, items: [ClipboardItem]) {
        self.schemaVersion = schemaVersion
        self.items = items
    }
}

public final class ClipboardStorage: @unchecked Sendable {
    public static let currentSchemaVersion = 2

    public let baseDirectory: URL
    public let imagesDirectory: URL
    private let fileURL: URL
    private let collectionsURL: URL
    private let settingsURL: URL
    private let trayURL: URL
    private let scratchpadURL: URL
    private let notesURL: URL
    private let queue = DispatchQueue(label: "com.notchvault.storage", qos: .utility)
    private let errorLock = NSLock()
    private var _lastError: String?

    public private(set) var lastError: String? {
        get {
            errorLock.lock()
            defer { errorLock.unlock() }
            return _lastError
        }
        set {
            errorLock.lock()
            defer { errorLock.unlock() }
            _lastError = newValue
        }
    }

    public init(directory: URL? = nil) {
        let baseDir = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("NotchVault", isDirectory: true)
        let imgDir = baseDir.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: imgDir, withIntermediateDirectories: true)
        self.baseDirectory = baseDir
        self.imagesDirectory = imgDir
        self.fileURL = baseDir.appendingPathComponent("history.json")
        self.collectionsURL = baseDir.appendingPathComponent("collections.json")
        self.settingsURL = baseDir.appendingPathComponent("settings.json")
        self.trayURL = baseDir.appendingPathComponent("tray.json")
        self.scratchpadURL = baseDir.appendingPathComponent("scratchpad.txt")
        self.notesURL = baseDir.appendingPathComponent("notes.json")
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func writeHistoryEnvelope(items: [ClipboardItem], to url: URL) throws {
        let envelope = HistoryEnvelope(schemaVersion: currentSchemaVersion, items: items)
        let data = try makeEncoder().encode(envelope)
        try data.write(to: url, options: .atomic)
    }

    private func backupCorruptFile(at sourceURL: URL, prefix: String) -> String? {
        let fm = FileManager.default
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())

        var candidateName = "\(prefix).corrupt-\(stamp).json"
        var backupURL = baseDirectory.appendingPathComponent(candidateName)
        var suffix = 1
        while fm.fileExists(atPath: backupURL.path) {
            candidateName = "\(prefix).corrupt-\(stamp)-\(suffix).json"
            backupURL = baseDirectory.appendingPathComponent(candidateName)
            suffix += 1
        }

        do {
            try fm.copyItem(at: sourceURL, to: backupURL)
            return candidateName
        } catch {
            return nil
        }
    }

    public func loadHistoryResult() -> (items: [ClipboardItem], migrated: Bool, error: String?) {
        queue.sync { [fileURL] in
            let fm = FileManager.default
            guard fm.fileExists(atPath: fileURL.path) else {
                lastError = nil
                return (items: [], migrated: false, error: nil)
            }

            let data: Data
            do {
                data = try Data(contentsOf: fileURL)
            } catch {
                let message = "Could not read clipboard history: \(error.localizedDescription)"
                lastError = message
                return (items: [], migrated: false, error: message)
            }

            let decoder = Self.makeDecoder()

            if let envelope = try? decoder.decode(HistoryEnvelope.self, from: data) {
                if envelope.schemaVersion < Self.currentSchemaVersion {
                    do {
                        try Self.writeHistoryEnvelope(items: envelope.items, to: fileURL)
                        lastError = nil
                        return (items: envelope.items, migrated: true, error: nil)
                    } catch {
                        let message = "Could not migrate clipboard history: \(error.localizedDescription)"
                        lastError = message
                        return (items: envelope.items, migrated: false, error: message)
                    }
                }
                lastError = nil
                return (items: envelope.items, migrated: false, error: nil)
            }

            if let legacyItems = try? decoder.decode([ClipboardItem].self, from: data) {
                do {
                    try Self.writeHistoryEnvelope(items: legacyItems, to: fileURL)
                    lastError = nil
                    return (items: legacyItems, migrated: true, error: nil)
                } catch {
                    let message = "Could not migrate legacy clipboard history: \(error.localizedDescription)"
                    lastError = message
                    return (items: legacyItems, migrated: false, error: message)
                }
            }

            let backupName = backupCorruptFile(at: fileURL, prefix: "history")
            let message: String
            if let backupName {
                message = "Could not read clipboard history (backed up to \(backupName))"
            } else {
                message = "Could not read clipboard history (backup failed)"
            }
            lastError = message
            return (items: [], migrated: false, error: message)
        }
    }

    public func loadHistory() -> [ClipboardItem] {
        loadHistoryResult().items
    }

    public func saveHistory(_ items: [ClipboardItem]) {
        queue.async { [weak self, fileURL] in
            do {
                try Self.writeHistoryEnvelope(items: items, to: fileURL)
            } catch {
                self?.lastError = "Could not save clipboard history: \(error.localizedDescription)"
            }
        }
    }

    public func loadCollections() -> [ClipboardCollection] {
        queue.sync { [collectionsURL] in
            guard let data = try? Data(contentsOf: collectionsURL),
                  let decoded = try? JSONDecoder().decode([ClipboardCollection].self, from: data),
                  !decoded.isEmpty else {
                return ClipboardCollection.defaults
            }
            return decoded
        }
    }

    public func saveCollections(_ collections: [ClipboardCollection]) {
        queue.async { [collectionsURL] in
            guard let data = try? JSONEncoder().encode(collections) else { return }
            try? data.write(to: collectionsURL, options: .atomic)
        }
    }

    public func loadSettings() -> AppSettings {
        queue.sync { [settingsURL] in
            guard FileManager.default.fileExists(atPath: settingsURL.path),
                  let data = try? Data(contentsOf: settingsURL) else {
                return AppSettings()
            }
            guard let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
                _ = backupCorruptFile(at: settingsURL, prefix: "settings")
                return AppSettings()
            }
            return decoded
        }
    }

    public func saveSettings(_ settings: AppSettings) {
        queue.async { [settingsURL] in
            guard let data = try? JSONEncoder().encode(settings) else { return }
            try? data.write(to: settingsURL, options: .atomic)
        }
    }

    /// Waits for all queued background writes to finish before process exit.
    public func flush() {
        queue.sync {}
    }

    // MARK: - Shelf Tray & Scratchpad
    public func loadTray() -> [TrayItem] {
        queue.sync { [trayURL] in
            guard FileManager.default.fileExists(atPath: trayURL.path),
                  let data = try? Data(contentsOf: trayURL) else {
                return []
            }
            guard let decoded = try? Self.makeDecoder().decode([TrayItem].self, from: data) else {
                _ = backupCorruptFile(at: trayURL, prefix: "tray")
                return []
            }
            return decoded
        }
    }

    public func saveTray(_ items: [TrayItem]) {
        queue.async { [weak self, trayURL] in
            do {
                let data = try Self.makeEncoder().encode(items)
                try data.write(to: trayURL, options: .atomic)
            } catch {
                self?.lastError = "Could not save tray items: \(error.localizedDescription)"
            }
        }
    }

    public func loadScratchpad() -> String {
        queue.sync { [scratchpadURL] in
            guard FileManager.default.fileExists(atPath: scratchpadURL.path),
                  let text = try? String(contentsOf: scratchpadURL, encoding: .utf8) else {
                return ""
            }
            return text
        }
    }

    public func saveScratchpad(_ text: String) {
        queue.async { [weak self, scratchpadURL] in
            do {
                guard let data = text.data(using: .utf8) else { return }
                try data.write(to: scratchpadURL, options: .atomic)
            } catch {
                self?.lastError = "Could not save scratchpad: \(error.localizedDescription)"
            }
        }
    }

    public func loadNotes() -> [ScratchpadNote] {
        queue.sync { [weak self, notesURL, scratchpadURL] in
            let fm = FileManager.default
            if fm.fileExists(atPath: notesURL.path),
               let data = try? Data(contentsOf: notesURL) {
                if let decoded = try? Self.makeDecoder().decode([ScratchpadNote].self, from: data),
                   !decoded.isEmpty {
                    return decoded
                }
                _ = self?.backupCorruptFile(at: notesURL, prefix: "notes")
            }
            if fm.fileExists(atPath: scratchpadURL.path),
               let legacy = try? String(contentsOf: scratchpadURL, encoding: .utf8),
               !legacy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return [ScratchpadNote(content: legacy)]
            }
            return [ScratchpadNote()]
        }
    }

    public func saveNotes(_ notes: [ScratchpadNote]) {
        queue.async { [weak self, notesURL] in
            do {
                let data = try Self.makeEncoder().encode(notes)
                try data.write(to: notesURL, options: .atomic)
            } catch {
                self?.lastError = "Could not save notes: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Images
    public func saveImageData(_ pngData: Data, id: UUID = UUID()) -> String? {
        let name = "\(id.uuidString).png"
        let url = imagesDirectory.appendingPathComponent(name)
        do {
            try pngData.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    public func imageURL(for fileName: String) -> URL {
        imagesDirectory.appendingPathComponent(fileName)
    }

    public func deleteImage(fileName: String) {
        let url = imagesDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: url)
    }

    public func exportHistoryJSON(_ items: [ClipboardItem]) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(items)
    }

    /// Removes all persisted history, collections, settings, backups, and saved images,
    /// then recreates clean empty base & images directories.
    public func wipeAllData() throws {
        var caughtError: Error?
        queue.sync { [baseDirectory, imagesDirectory] in
            let fm = FileManager.default
            do {
                if fm.fileExists(atPath: baseDirectory.path) {
                    let contents = try fm.contentsOfDirectory(
                        at: baseDirectory,
                        includingPropertiesForKeys: nil,
                        options: []
                    )
                    for entry in contents {
                        try fm.removeItem(at: entry)
                    }
                }
                try fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
                try fm.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
                lastError = nil
            } catch {
                caughtError = error
            }
        }
        if let caughtError {
            throw caughtError
        }
    }

    // MARK: - Storage Usage
    public func calculateStorageUsage() -> StorageUsage {
        queue.sync { [baseDirectory, imagesDirectory, fileURL, collectionsURL, settingsURL] in
            let fm = FileManager.default
            let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
            guard let enumerator = fm.enumerator(
                at: baseDirectory,
                includingPropertiesForKeys: Array(keys),
                options: [.skipsHiddenFiles]
            ) else {
                return .empty
            }

            let historyPath = fileURL.resolvingSymlinksInPath().path
            let collectionsPath = collectionsURL.resolvingSymlinksInPath().path
            let settingsPath = settingsURL.resolvingSymlinksInPath().path
            let imagesPrefix = imagesDirectory.resolvingSymlinksInPath().path + "/"

            var historyBytes: Int64 = 0
            var collectionsBytes: Int64 = 0
            var settingsBytes: Int64 = 0
            var imagesBytes: Int64 = 0
            var otherBytes: Int64 = 0
            var images: [StoredImageInfo] = []

            for case let url as URL in enumerator {
                guard let values = try? url.resourceValues(forKeys: keys),
                      values.isRegularFile == true else {
                    continue
                }
                let size = Int64(values.fileSize ?? 0)
                let resolvedPath = url.resolvingSymlinksInPath().path

                if resolvedPath == historyPath {
                    historyBytes += size
                } else if resolvedPath == collectionsPath {
                    collectionsBytes += size
                } else if resolvedPath == settingsPath {
                    settingsBytes += size
                } else if resolvedPath.hasPrefix(imagesPrefix) {
                    imagesBytes += size
                    images.append(
                        StoredImageInfo(
                            fileName: url.lastPathComponent,
                            url: url,
                            sizeBytes: size,
                            modifiedAt: values.contentModificationDate
                        )
                    )
                } else {
                    otherBytes += size
                }
            }

            images.sort { lhs, rhs in
                if lhs.sizeBytes != rhs.sizeBytes {
                    return lhs.sizeBytes > rhs.sizeBytes
                }
                return lhs.fileName < rhs.fileName
            }

            let totalBytes = historyBytes + collectionsBytes + settingsBytes + imagesBytes + otherBytes
            return StorageUsage(
                totalBytes: totalBytes,
                historyBytes: historyBytes,
                collectionsBytes: collectionsBytes,
                settingsBytes: settingsBytes,
                imagesBytes: imagesBytes,
                otherBytes: otherBytes,
                images: images
            )
        }
    }
}
