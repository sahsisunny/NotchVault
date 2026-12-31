import AppKit
import Combine
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import NotchVaultCore

public struct NotchLiveEvent: Equatable, Sendable {
    public let id: UUID
    public let label: String
    public let kind: ContentKind
    public let itemID: UUID?

    public init(id: UUID = UUID(), label: String, kind: ContentKind, itemID: UUID? = nil) {
        self.id = id
        self.label = label
        self.kind = kind
        self.itemID = itemID
    }
}

public struct NoteRephraseFeedback: Equatable, Sendable {
    public let id: UUID
    public let noteID: UUID
    public let message: String
    public let isError: Bool

    public init(id: UUID = UUID(), noteID: UUID, message: String, isError: Bool) {
        self.id = id
        self.noteID = noteID
        self.message = message
        self.isError = isError
    }
}

public struct PolishBannerState: Equatable, Sendable {
    public enum Mode: Equatable, Sendable {
        case working
        case suggestion
        case applied
        case noChanges
        case unavailable(String)
    }

    public let id: UUID
    public let itemID: UUID?
    public let mode: Mode
    public let originalText: String
    public let polishedText: String
    public let sourceApp: String?
    public let languageCode: String

    public init(
        id: UUID = UUID(),
        itemID: UUID? = nil,
        mode: Mode,
        originalText: String,
        polishedText: String,
        sourceApp: String? = nil,
        languageCode: String = TextPolishLanguage.indianEnglish.shortCode
    ) {
        self.id = id
        self.itemID = itemID
        self.mode = mode
        self.originalText = originalText
        self.polishedText = polishedText
        self.sourceApp = sourceApp
        self.languageCode = languageCode
    }
}

@MainActor
public final class ClipboardStore: ObservableObject {
    @Published public var items: [ClipboardItem] = []
    @Published public var collections: [ClipboardCollection] = []
    @Published public var settings: AppSettings
    @Published public var searchQuery: String = ""
    @Published public var activeFilterGroup: ContentFilterGroup = .all
    @Published public var selectedItemID: UUID?
    @Published public var toastMessage: String?
    @Published public var lastError: String?
    @Published public var lastCopiedPulse: Bool = false
    @Published public private(set) var categorizingItemIDs: Set<UUID> = []
    @Published public private(set) var polishingItemIDs: Set<UUID> = []
    @Published public var polishBanner: PolishBannerState?
    public var onShortcutsChanged: ((ShortcutBinding, ShortcutBinding, ShortcutBinding) -> Void)?
    public var onWillShowLiveNotchEvent: (() -> Void)?
    @Published public var liveNotchEvent: NotchLiveEvent?
    @Published public var recentlyCopiedItemID: UUID?
    @Published public var deletingItemIDs: Set<UUID> = []
    @Published public var isNotchExpanded: Bool = false
    @Published public var isPreviewingNotchSize: Bool = false
    /// Tracks the Notch Dimensions card bounds so clicks inside its controls do not dismiss preview on mouse-down.
    public weak var notchDimensionsAnchorView: NSView?
    @Published public var requestedSettingsNavigation: Bool = false
    @Published public var requestedAboutNavigation: Bool = false
    @Published public private(set) var storageUsage: StorageUsage = .empty
    @Published public private(set) var isCalculatingStorage: Bool = false
    @Published public private(set) var trayItems: [TrayItem] = []
    @Published public private(set) var notes: [ScratchpadNote] = [ScratchpadNote()]
    @Published public var activeNoteID: UUID = UUID()
    @Published public var scratchpadText: String = ""
    @Published public private(set) var rephrasingNoteIDs: Set<UUID> = []
    @Published public private(set) var noteRephraseBackups: [UUID: String] = [:]
    @Published public var noteRephraseFeedback: NoteRephraseFeedback?
    @Published public private(set) var pasteQueue: [PasteQueueEntry] = []
    @Published public private(set) var pasteQueueCursor: Int = 0
    @Published public private(set) var ocrInProgressIDs: Set<UUID> = []
    @Published public private(set) var rephrasingItemIDs: Set<UUID> = []

    public var isPolishWorking: Bool {
        polishBanner?.mode == .working
    }

    public var activeBurnCount: Int {
        items.reduce(0) { $0 + ($1.expiresAt != nil ? 1 : 0) }
    }

    public var isPasteQueueActive: Bool {
        !pasteQueue.isEmpty && pasteQueueCursor < pasteQueue.count
    }

    public var currentPasteQueueNext: PasteQueueEntry? {
        guard pasteQueueCursor < pasteQueue.count else { return nil }
        return pasteQueue[pasteQueueCursor]
    }

    public let storage = ClipboardStorage()
    private let pasteboard = NSPasteboard.general
    private var lastChangeCount: Int
    private var lastActiveClipboardItem: (id: UUID, changeCount: Int)?
    private var monitorTimer: Timer?
    private var burnExpiryTimer: Timer?
    private var ignoringNextChange = false
    private var imageCache: [String: NSImage] = [:]
    private var ocrCache: [UUID: String] = [:]
    private var polishBannerDismissTask: Task<Void, Never>?
    private var scratchpadSaveTask: Task<Void, Never>?
    private var noteFeedbackDismissTask: Task<Void, Never>?
    private var activePolishRequestID: UUID?
    private var isPolishBannerHovered = false

    public init() {
        let loadedSettings = storage.loadSettings()
        self.settings = loadedSettings
        let catalogNames = Set(ClipboardCollection.allCatalogCollections.map { $0.name.lowercased() })
        var loadedCols = storage.loadCollections().filter { col in
            let lower = col.name.lowercased()
            return !ClipboardCollection.legacyDefaultNames.contains(lower) && catalogNames.contains(lower)
        }
        if loadedCols.isEmpty {
            loadedCols = loadedSettings.userProfile.defaultCollections
        }
        self.collections = loadedCols
        self.storage.saveCollections(loadedCols)
        self.lastChangeCount = pasteboard.changeCount

        let validColIDs = Set(loadedCols.map(\.id))
        let historyResult = storage.loadHistoryResult()
        let loadedItems = historyResult.items
        if let loadErr = historyResult.error {
            self.items = []
            self.lastError = loadErr
        } else if loadedItems.isEmpty {
            self.items = []
        } else {
            self.items = loadedItems.map { item in
                var copy = item
                if let cid = copy.collectionID, !validColIDs.contains(cid) {
                    copy.collectionID = nil
                }
                return copy
            }
            if loadedSettings.autoOrganizeCollections {
                let changed = autoOrganizeUnassigned()
                if changed > 0 {
                    self.storage.saveHistory(self.items)
                }
            }
            if historyResult.migrated {
                self.toastMessage = "Updated local history format"
            }
        }
        if loadedSettings.storeSecretsInVault {
            let migrated = migrateExistingSecretsToVault()
            if migrated > 0 {
                self.storage.saveHistory(self.items)
            }
        }
        self.trayItems = storage.loadTray()
        let loadedNotes = storage.loadNotes()
        let initialNotes = loadedNotes.isEmpty ? [ScratchpadNote()] : loadedNotes
        self.notes = initialNotes
        self.activeNoteID = initialNotes[0].id
        self.scratchpadText = initialNotes[0].content
        pruneExpiredBurnClips(silent: true)
        self.selectedItemID = self.workspaceItems.first?.id

        syncBurnExpiryTimer()
        startMonitoring()
    }

    public var workspaceItems: [ClipboardItem] {
        applySearch(items.filter { !$0.isVaultSecret }, includeFilterGroup: false)
    }

    public var workspacePinnedItems: [ClipboardItem] {
        applySearch(items.filter { $0.isPinned && !$0.isVaultSecret }, includeFilterGroup: false)
    }

    public var workspaceVaultItems: [ClipboardItem] {
        applySearch(items.filter(\.isVaultSecret), includeFilterGroup: false)
    }

    public var filteredItems: [ClipboardItem] {
        applySearch(items.filter { !$0.isVaultSecret }, includeFilterGroup: true)
    }

    public var snippets: [ClipboardItem] {
        applySearch(items.filter { ($0.isSnippet || $0.isPinned) && !$0.isVaultSecret }, includeFilterGroup: true)
    }

    public var activeProfile: UserProfile {
        settings.userProfile
    }

    /// All user-enabled collections across any profile (profile only determines initial recommendations).
    public var visibleCollections: [ClipboardCollection] {
        collections
    }

    public var nonEmptyVisibleCollections: [ClipboardCollection] {
        collections.filter { itemCount(in: $0) > 0 }
    }

    public func switchProfile(to profile: UserProfile, replaceWithRecommendations: Bool = false) {
        updateSettings { $0.userProfile = profile }
        if replaceWithRecommendations {
            applySelectedCollections(names: ClipboardCollection.recommendedNames(for: profile), showFeedback: false)
        } else {
            for defaultCol in profile.defaultCollections {
                if !collections.contains(where: { $0.name.caseInsensitiveCompare(defaultCol.name) == .orderedSame }) {
                    collections.append(defaultCol)
                }
            }
            storage.saveCollections(collections)
            if settings.autoOrganizeCollections {
                _ = autoOrganizeUnassigned()
                storage.saveHistory(items)
            }
        }
        if !profile.visibleFilterGroups.contains(activeFilterGroup) {
            activeFilterGroup = .all
        }
        showToast("Switched to \(profile.rawValue) recommendations")
    }

    public func applySelectedCollections(names: Set<String>, showFeedback: Bool = true) {
        let lowerSelected = Set(names.map { $0.lowercased() })
        let existingByName = Dictionary(
            collections.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        var updatedCols: [ClipboardCollection] = []
        for catalogCol in ClipboardCollection.allCatalogCollections {
            let key = catalogCol.name.lowercased()
            guard lowerSelected.contains(key) else { continue }
            updatedCols.append(existingByName[key] ?? catalogCol)
        }

        let validIDs = Set(updatedCols.map(\.id))
        withAnimation(NotchVaultMotion.crisp) {
            collections = updatedCols
            for i in items.indices where !items[i].isVaultSecret {
                if let cid = items[i].collectionID, !validIDs.contains(cid) {
                    items[i].collectionID = nil
                }
            }
        }
        let reorganized = settings.autoOrganizeCollections ? autoOrganizeUnassigned() : 0
        storage.saveCollections(collections)
        storage.saveHistory(items)
        if showFeedback {
            if reorganized > 0 {
                showToast("Enabled \(collections.count) categories · organized \(reorganized) clip\(reorganized == 1 ? "" : "s")")
            } else {
                showToast("Enabled \(collections.count) categor\(collections.count == 1 ? "y" : "ies")")
            }
        }
    }

    public func potentialItemCount(for catalogCollection: ClipboardCollection) -> Int {
        items.filter { !$0.isVaultSecret && SmartCollectionMatcher.matchesSmartRule(item: $0, collectionName: catalogCollection.name) }.count
    }

    public func items(in collection: ClipboardCollection) -> [ClipboardItem] {
        applySearch(items.filter { !$0.isVaultSecret && SmartCollectionMatcher.matches(item: $0, collection: collection) }, includeFilterGroup: false)
    }

    public func itemCount(in collection: ClipboardCollection) -> Int {
        items.filter { !$0.isVaultSecret && SmartCollectionMatcher.matches(item: $0, collection: collection) }.count
    }

    @discardableResult
    public func autoOrganizeUnassigned() -> Int {
        var updated = 0
        for i in items.indices {
            if items[i].isVaultSecret { continue }
            if items[i].collectionID == nil,
               let match = SmartCollectionMatcher.suggestedCollection(for: items[i], in: visibleCollections) ?? SmartCollectionMatcher.suggestedCollection(for: items[i], in: collections) {
                items[i].collectionID = match.id
                updated += 1
            }
            if items[i].allTags.isEmpty {
                let suggested = SmartTagger.suggestTags(for: items[i])
                if !suggested.isEmpty {
                    items[i].tags = suggested
                    updated += 1
                }
            }
        }
        return updated
    }

    public func runAutoOrganizeWithFeedback() {
        let count = autoOrganizeUnassigned()
        if count > 0 {
            storage.saveHistory(items)
            showToast("Smart-organized \(count) item\(count == 1 ? "" : "s")")
        } else {
            showToast("All matching clips are already organized")
        }
    }

    private func applySearch(_ source: [ClipboardItem], includeFilterGroup: Bool) -> [ClipboardItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return source.filter { item in
            if includeFilterGroup {
                let matchesGroup = (activeFilterGroup == .all) || (item.kind.filterGroup == activeFilterGroup)
                guard matchesGroup else { return false }
            }
            guard !query.isEmpty else { return true }
            let contentMatches = !item.isVaultSecret && item.content.localizedCaseInsensitiveContains(query)
            return contentMatches ||
                item.kind.rawValue.localizedCaseInsensitiveContains(query) ||
                item.kind.shortLabel.localizedCaseInsensitiveContains(query) ||
                item.allTags.contains { $0.localizedCaseInsensitiveContains(query) } ||
                (item.language?.localizedCaseInsensitiveContains(query) ?? false) ||
                (item.sourceApp?.localizedCaseInsensitiveContains(query) ?? false) ||
                (item.snippetTitle?.localizedCaseInsensitiveContains(query) ?? false) ||
                (item.sensitiveReason?.localizedCaseInsensitiveContains(query) ?? false) ||
                (item.maskedPreview?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    public var selectedItem: ClipboardItem? {
        if let id = selectedItemID, let match = items.first(where: { $0.id == id && !$0.isVaultSecret }) {
            return match
        }
        return filteredItems.first
    }

    public func loadImage(for item: ClipboardItem) -> NSImage? {
        guard let name = item.imageFileName else { return nil }
        return loadImage(fileName: name)
    }

    public func loadImage(fileName: String) -> NSImage? {
        if let cached = imageCache[fileName] { return cached }
        let url = storage.imageURL(for: fileName)
        guard let img = NSImage(contentsOf: url) else { return nil }
        imageCache[fileName] = img
        return img
    }

    public func refreshStorageUsage() {
        isCalculatingStorage = true
        let storageRef = storage
        Task.detached(priority: .utility) {
            let usage = storageRef.calculateStorageUsage()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.storageUsage = usage
                self.isCalculatingStorage = false
            }
        }
    }

    public func deleteStoredImage(_ info: StoredImageInfo) {
        if let linkedItem = items.first(where: { $0.imageFileName == info.fileName }) {
            deleteItem(linkedItem)
            return
        }
        imageCache.removeValue(forKey: info.fileName)
        storage.deleteImage(fileName: info.fileName)
        showToast("Deleted image")
        refreshStorageUsage()
    }

    public func count(for group: ContentFilterGroup) -> Int {
        let nonVault = items.filter { !$0.isVaultSecret }
        if group == .all { return nonVault.count }
        return nonVault.filter { $0.kind.filterGroup == group }.count
    }

    public func matchingCount(for group: ContentFilterGroup) -> Int {
        let matches = applySearch(items.filter { !$0.isVaultSecret }, includeFilterGroup: false)
        if group == .all { return matches.count }
        return matches.filter { $0.kind.filterGroup == group }.count
    }

    // MARK: - Monitoring
    public func startMonitoring() {
        monitorTimer?.invalidate()
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkPasteboard()
            }
        }
        timer.tolerance = 0.08
        RunLoop.main.add(timer, forMode: .common)
        monitorTimer = timer
    }

    public func stopMonitoring() {
        monitorTimer?.invalidate()
        monitorTimer = nil
        burnExpiryTimer?.invalidate()
        burnExpiryTimer = nil
        if scratchpadSaveTask != nil {
            scratchpadSaveTask?.cancel()
            scratchpadSaveTask = nil
            storage.saveScratchpad(scratchpadText)
        }
    }

    private func checkPasteboard() {
        guard !settings.isMonitoringPaused else { return }
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if ignoringNextChange {
            ignoringNextChange = false
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication
        let pasteboardTypes = pasteboard.types?.map(\.rawValue) ?? []
        let explicitSource = pasteboard.string(forType: NSPasteboard.PasteboardType(ClipboardSourceResolver.sourceBundleIDType))
        let resolved = ClipboardSourceResolver.resolve(
            pasteboardTypes: pasteboardTypes,
            explicitSourceBundleID: explicitSource,
            frontmostAppName: frontApp?.localizedName,
            frontmostBundleID: frontApp?.bundleIdentifier,
            appNameLookup: { [weak self] id in self?.resolveLocalAppName(for: id) }
        )
        let bundleID = resolved.sourceBundleID
        let appName = resolved.sourceApp
        let extraTags = resolved.extraTags.isEmpty ? nil : resolved.extraTags

        // Do not suppress an anonymous Universal Clipboard copy just because an excluded app
        // happens to be frontmost on the Mac; still honor exclusions for known bundle IDs.
        let shouldCheckExclusion = !resolved.isRemote
            || (bundleID != nil && bundleID != ClipboardSourceResolver.remoteClipboardType)
        if shouldCheckExclusion, PrivacyManager.isAppExcluded(bundleID: bundleID, settings: settings) {
            return
        }

        // 1. Check file references FIRST because Finder also puts the filename as .string
        if let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], !urls.isEmpty {
            let paths = urls.map(\.path)
            let content = paths.joined(separator: "\n")
            if let first = items.first, first.kind == .fileReference, first.filePaths == paths {
                lastActiveClipboardItem = (first.id, currentCount)
                lastCopiedPulse.toggle()
                emitLiveNotchEvent(label: first.allTags.first?.uppercased() ?? first.kind.shortLabel, kind: first.kind, itemID: first.id)
                return
            }
            let item = ClipboardItem(
                content: content,
                kind: .fileReference,
                timestamp: Date(),
                sourceApp: appName,
                sourceBundleID: bundleID,
                filePaths: paths,
                tags: extraTags
            )
            lastActiveClipboardItem = (item.id, currentCount)
            insertItem(item)
            return
        }

        // 2. Check images (screenshots, browser copy image, Figma exports)
        if let image = NSImage(pasteboard: pasteboard),
           pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            captureImage(image, sourceApp: appName, bundleID: bundleID, extraTags: extraTags, pasteboardChangeCount: currentCount)
            return
        }

        // 3. Check text / code / structured formats
        if let text = pasteboard.string(forType: .string) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }

            if let first = items.first, !first.isVaultSecret, first.content == text, first.kind != .image {
                lastActiveClipboardItem = (first.id, currentCount)
                lastCopiedPulse.toggle()
                emitLiveNotchEvent(label: first.allTags.first?.uppercased() ?? first.kind.shortLabel, kind: first.kind, itemID: first.id)
                return
            }

            let sensitivity = PrivacyManager.inspect(text)
            if sensitivity.isSensitive {
                if settings.storeSecretsInVault {
                    if let first = items.first, first.isVaultSecret, SecretVault.shared.open(first.content) == text {
                        lastActiveClipboardItem = (first.id, currentCount)
                        lastCopiedPulse.toggle()
                        emitLiveNotchEvent(label: "VAULT", kind: .jwt, itemID: first.id)
                        return
                    }
                    saveSecretToVault(
                        plaintext: text,
                        title: nil,
                        reason: sensitivity.reason ?? "Secret",
                        label: sensitivity.label,
                        sourceApp: appName,
                        bundleID: bundleID,
                        extraTags: resolved.extraTags,
                        pasteboardChangeCount: currentCount
                    )
                    return
                } else if settings.excludeSensitiveContent {
                    showToast("Blocked sensitive item (\(sensitivity.reason ?? "Secret"))")
                    emitLiveNotchEvent(label: "Blocked", kind: .jwt)
                    return
                }
            }

            let detected = ClipboardIntelligence.detect(text)
            let newItem = ClipboardItem(
                content: text,
                kind: detected.kind,
                language: detected.language,
                timestamp: Date(),
                sourceApp: appName,
                sourceBundleID: bundleID,
                isSensitive: sensitivity.isSensitive,
                sensitiveReason: sensitivity.reason,
                tags: extraTags
            )
            lastActiveClipboardItem = (newItem.id, currentCount)
            insertItem(newItem)
            return
        }

        // 4. Fallback image check if text wasn't matched
        if let image = NSImage(pasteboard: pasteboard) {
            captureImage(image, sourceApp: appName, bundleID: bundleID, extraTags: extraTags, pasteboardChangeCount: currentCount)
        }
    }

    private func resolveLocalAppName(for bundleID: String) -> String? {
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first,
           let name = app.localizedName, !name.isEmpty {
            return name
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return nil
        }
        if let bundle = Bundle(url: url),
           let display = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String),
           !display.isEmpty {
            return display
        }
        return url.deletingPathExtension().lastPathComponent
    }

    private func captureImage(
        _ image: NSImage,
        sourceApp: String?,
        bundleID: String?,
        extraTags: [String]? = nil,
        pasteboardChangeCount: Int? = nil
    ) {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            return
        }
        let id = UUID()
        guard let fileName = storage.saveImageData(pngData, id: id) else {
            reportError("Could not save copied image to disk")
            return
        }
        imageCache[fileName] = image
        let item = ClipboardItem(
            id: id,
            content: "",
            kind: .image,
            timestamp: Date(),
            sourceApp: sourceApp,
            sourceBundleID: bundleID,
            imageFileName: fileName,
            imageWidth: bitmap.pixelsWide,
            imageHeight: bitmap.pixelsHigh,
            tags: extraTags
        )
        if let pasteboardChangeCount {
            lastActiveClipboardItem = (item.id, pasteboardChangeCount)
        }
        insertItem(item)
        refreshStorageUsage()
    }

    public func saveSecretToVault(
        plaintext: String,
        title: String?,
        reason: String = "Secret",
        label: String? = nil,
        sourceApp: String? = "NotchVault Vault",
        bundleID: String? = nil,
        extraTags: [String] = [],
        pasteboardChangeCount: Int? = nil
    ) {
        let trimmed = plaintext.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let sealed = SecretVault.shared.seal(plaintext) else { return }
        let mask = SecretVault.mask(plaintext)
        let labelTag: String = {
            if let label, !label.isEmpty { return label }
            if let detected = PrivacyManager.inspect(trimmed).label { return detected }
            let r = reason.lowercased()
            if r.contains("private") { return "Private Key" }
            if r.contains("api") { return "API Key" }
            if r.contains("password") { return "Password" }
            return "Token"
        }()
        let vaultTags = SmartTagger.mergeTags(existing: [labelTag, "Encrypted"], incoming: extraTags, limit: 4)
        let item = ClipboardItem(
            content: sealed,
            kind: labelTag == "Token" ? .jwt : .plainText,
            timestamp: Date(),
            sourceApp: sourceApp,
            sourceBundleID: bundleID,
            isPinned: true,
            isSensitive: true,
            sensitiveReason: reason,
            snippetTitle: title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? title : labelTag,
            tags: vaultTags,
            isEncrypted: true,
            maskedPreview: mask
        )
        if let pasteboardChangeCount {
            lastActiveClipboardItem = (item.id, pasteboardChangeCount)
        }
        withAnimation(NotchVaultMotion.crisp) {
            items.insert(item, at: 0)
        }
        storage.saveHistory(items)
        lastCopiedPulse.toggle()
        emitLiveNotchEvent(label: "VAULT", kind: .jwt, itemID: item.id)
        showToast("Encrypted & saved to Vault")
    }

    @discardableResult
    public func migrateExistingSecretsToVault() -> Int {
        var migrated = 0
        for i in items.indices {
            let candidate = items[i]
            guard !candidate.isVaultSecret,
                  candidate.sensitiveReason != "User restored",
                  candidate.kind != .image,
                  candidate.kind != .fileReference else { continue }
            let sensitivity = PrivacyManager.inspect(candidate.content)
            guard sensitivity.isSensitive,
                  let sealed = SecretVault.shared.seal(candidate.content) else { continue }
            let mask = SecretVault.mask(candidate.content)
            let labelTag = sensitivity.label ?? "Token"
            items[i] = ClipboardItem(
                id: candidate.id,
                content: sealed,
                kind: labelTag == "Token" ? .jwt : .plainText,
                timestamp: candidate.timestamp,
                sourceApp: candidate.sourceApp,
                sourceBundleID: candidate.sourceBundleID,
                isPinned: true,
                isSensitive: true,
                sensitiveReason: sensitivity.reason,
                collectionID: nil,
                snippetTitle: candidate.snippetTitle ?? labelTag,
                copyCount: candidate.copyCount,
                tags: [labelTag, "Encrypted"],
                isEncrypted: true,
                maskedPreview: mask
            )
            migrated += 1
        }
        return migrated
    }

    public func moveVaultItemToHistory(_ item: ClipboardItem) {
        guard item.isVaultSecret, let plaintext = SecretVault.shared.open(item.content) else {
            showToast("Could not decrypt Vault item")
            return
        }
        let detected = ClipboardIntelligence.detect(plaintext)
        let restored = ClipboardItem(
            id: item.id,
            content: plaintext,
            kind: detected.kind,
            language: detected.language,
            timestamp: item.timestamp,
            sourceApp: item.sourceApp,
            sourceBundleID: item.sourceBundleID,
            isPinned: false,
            isSensitive: false,
            sensitiveReason: "User restored",
            copyCount: item.copyCount
        )
        withAnimation(NotchVaultMotion.crisp) {
            items.removeAll { $0.id == item.id }
        }
        insertItem(restored)
        showToast("Moved back to History")
    }

    public func revealSecretResult(_ item: ClipboardItem) -> Result<String, SecretVaultError> {
        guard item.isVaultSecret else { return .success(item.content) }
        return SecretVault.shared.openResult(item.content)
    }

    public func copySecretWithAutoClear(_ item: ClipboardItem, seconds: Int = 30) {
        guard item.isVaultSecret, let plaintext = SecretVault.shared.open(item.content) else {
            showToast("Could not decrypt Vault item")
            return
        }
        bumpCopyCount(item.id)
        markRecentlyCopied(item.id)
        copyToClipboard(plaintext, label: "Copied secret (clears in \(seconds)s)")
        let targetChangeCount = pasteboard.changeCount
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
            guard let self, self.pasteboard.changeCount == targetChangeCount else { return }
            self.ignoringNextChange = true
            self.pasteboard.clearContents()
            self.lastChangeCount = self.pasteboard.changeCount
            self.showToast("Cleared secret from clipboard")
        }
    }

    public func moveItemToVault(_ item: ClipboardItem) {
        guard !item.isVaultSecret, item.kind != .image, item.kind != .fileReference else { return }
        let plaintext = item.content
        guard !plaintext.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let reason = PrivacyManager.inspect(plaintext).reason ?? item.kind.rawValue
        saveSecretToVault(
            plaintext: plaintext,
            title: item.snippetTitle,
            reason: reason,
            sourceApp: item.sourceApp ?? "NotchVault",
            bundleID: item.sourceBundleID
        )
        withAnimation(NotchVaultMotion.crisp) {
            items.removeAll { $0.id == item.id }
            if selectedItemID == item.id {
                selectedItemID = workspaceItems.first?.id
            }
        }
        storage.saveHistory(items)
        showToast("Moved & encrypted in Vault")
    }

    public func updateItemContent(
        _ item: ClipboardItem,
        content: String,
        label: String = "Updated clip",
        suggestedKind: ContentKind? = nil,
        suggestedLanguage: String? = nil,
        recordOriginalForPolish: Bool = false
    ) {
        guard !item.isVaultSecret, let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        if recordOriginalForPolish, items[idx].content != content {
            items[idx].originalContent = items[idx].originalContent ?? items[idx].content
            items[idx].polishedContent = nil
        } else if items[idx].content != content {
            items[idx].polishedContent = nil
        }
        items[idx].content = content
        items[idx].characterCount = content.count

        let detected = ClipboardIntelligence.detect(content)
        let newKind = suggestedKind ?? detected.kind
        let newLanguage = suggestedLanguage ?? detected.language
        let kindChanged = (items[idx].kind != newKind) || (items[idx].language != newLanguage)

        items[idx].kind = newKind
        items[idx].language = newLanguage

        if kindChanged {
            let remoteMetaTags = items[idx].allTags.filter {
                $0.caseInsensitiveCompare(ClipboardSourceResolver.handoffTag) == .orderedSame
                    || $0.caseInsensitiveCompare(ClipboardSourceResolver.mobileTag) == .orderedSame
            }
            let refreshedTags = SmartTagger.suggestTags(for: items[idx])
            items[idx].tags = SmartTagger.mergeTags(existing: refreshedTags, incoming: remoteMetaTags, limit: 6)

            if settings.autoOrganizeCollections {
                items[idx].collectionID = SmartCollectionMatcher.suggestedCollection(for: items[idx], in: visibleCollections)?.id
            }
        }

        storage.saveHistory(items)
        showToast(label)
    }

    public func updateItemTitle(_ item: ClipboardItem, title: String) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].snippetTitle = cleaned
        storage.saveHistory(items)
        showToast("Updated title")
    }

    public func insertItem(_ item: ClipboardItem) {
        var enriched = item
        // 1. Instant deterministic tags (language, Token, Password, API Key, file type) in 0ms.
        // Keep origin metadata tags (Handoff, Mobile) after content tags so the notch pill stays focused on content type.
        let instantTags = SmartTagger.suggestTags(for: enriched)
        let remoteMetaTags = enriched.allTags.filter {
            $0.caseInsensitiveCompare(ClipboardSourceResolver.handoffTag) == .orderedSame
                || $0.caseInsensitiveCompare(ClipboardSourceResolver.mobileTag) == .orderedSame
        }
        let nonRemoteExisting = enriched.allTags.filter { tag in
            !remoteMetaTags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
        }
        let contentLimit = max(1, 4 - remoteMetaTags.count)
        let contentTags = SmartTagger.mergeTags(existing: instantTags, incoming: nonRemoteExisting, limit: contentLimit)
        let combinedTags = SmartTagger.mergeTags(existing: contentTags, incoming: remoteMetaTags, limit: 4)
        if !combinedTags.isEmpty {
            enriched.tags = combinedTags
        }
        // 2. Instant smart collection assignment
        if settings.autoOrganizeCollections && enriched.collectionID == nil {
            enriched.collectionID = SmartCollectionMatcher.suggestedCollection(for: enriched, in: visibleCollections)?.id
                ?? SmartCollectionMatcher.suggestedCollection(for: enriched, in: collections)?.id
        }
        withAnimation(NotchVaultMotion.crisp) {
            items.insert(enriched, at: 0)
            applyRetentionAndLimit()
            selectedItemID = enriched.id
        }
        storage.saveHistory(items)
        lastCopiedPulse.toggle()
        emitLiveNotchEvent(label: enriched.allTags.first?.uppercased() ?? enriched.kind.shortLabel, kind: enriched.kind, itemID: enriched.id)

        // 3. Immediate non-blocking on-device Apple Intelligence refinement for EVERY copy
        if settings.enableAppleIntelligence {
            let targetID = enriched.id
            let snapshotItem = enriched
            let snapshotCollections = visibleCollections
            categorizingItemIDs.insert(targetID)
            Task { @MainActor [weak self] in
                guard let self else { return }
                defer { self.categorizingItemIDs.remove(targetID) }
                let result = await AppleIntelligenceService.shared.autoCategorize(
                    item: snapshotItem,
                    collections: snapshotCollections,
                    enabled: self.settings.enableAppleIntelligence
                )
                guard let idx = self.items.firstIndex(where: { $0.id == targetID }) else { return }
                var changed = false
                if self.settings.autoOrganizeCollections,
                   let newCol = result.collectionID,
                   self.items[idx].collectionID == nil {
                    self.items[idx].collectionID = newCol
                    changed = true
                }
                if let newKind = result.kind, self.items[idx].kind == .plainText {
                    self.items[idx].kind = newKind
                    changed = true
                }
                if !result.tags.isEmpty {
                    let merged = SmartTagger.mergeTags(existing: self.items[idx].allTags, incoming: result.tags, limit: 4)
                    if merged != self.items[idx].allTags {
                        self.items[idx].tags = merged
                        changed = true
                    }
                }
                if changed {
                    self.storage.saveHistory(self.items)
                }
            }
        }

        // 4. Optional non-destructive Indian English polish suggestion (never overwrites clipboard)
        if settings.enableAppleIntelligence,
           settings.textPolishMode == .suggestOnCopy,
           !enriched.isVaultSecret,
           case .available = AppleIntelligenceService.shared.status,
           TextPolishPolicy.evaluate(item: enriched, excludedBundleIDs: settings.excludedBundleIDs) == nil {
            schedulePolishSuggestion(for: enriched)
        }
    }

    // MARK: - Indian English Text Polish (On-Device Apple Intelligence)
    private func schedulePolishSuggestion(for item: ClipboardItem) {
        let targetID = item.id
        let originalText = item.content
        let sourceApp = item.sourceApp
        let language = settings.textPolishLanguage.resolved()
        let requestID = UUID()
        activePolishRequestID = requestID
        polishingItemIDs.insert(targetID)
        presentPolishBanner(
            PolishBannerState(
                itemID: targetID,
                mode: .working,
                originalText: originalText,
                polishedText: originalText,
                sourceApp: sourceApp,
                languageCode: language.shortCode
            ),
            autoDismissSeconds: nil
        )

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.polishingItemIDs.remove(targetID) }
            let result = await AppleIntelligenceService.shared.polishText(
                originalText,
                language: language,
                enabled: self.settings.enableAppleIntelligence
            )
            guard self.activePolishRequestID == requestID,
                  self.settings.enableAppleIntelligence,
                  self.settings.textPolishMode == .suggestOnCopy else {
                return
            }
            if let reason = result.unavailableReason {
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: targetID,
                        mode: .unavailable(reason),
                        originalText: originalText,
                        polishedText: originalText,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 4.0
                )
                return
            }
            guard let idx = self.items.firstIndex(where: { $0.id == targetID }),
                  !self.items[idx].isVaultSecret,
                  self.items[idx].content == originalText else {
                if self.polishBanner?.mode == .working {
                    self.dismissPolishBanner()
                }
                return
            }
            guard result.usedOnDeviceModel, result.didChange else {
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: targetID,
                        mode: .noChanges,
                        originalText: originalText,
                        polishedText: originalText,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 2.0
                )
                return
            }
            self.items[idx].polishedContent = result.polishedText
            self.storage.saveHistory(self.items)
            self.presentPolishBanner(
                PolishBannerState(
                    itemID: targetID,
                    mode: .suggestion,
                    originalText: originalText,
                    polishedText: result.polishedText,
                    sourceApp: sourceApp,
                    languageCode: language.shortCode
                ),
                autoDismissSeconds: 10.0
            )
        }
    }

    public func polishCurrentClipboard() {
        let startChangeCount = pasteboard.changeCount
        guard let text = pasteboard.string(forType: .string) else {
            showToast("Copy plain text first to polish")
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication
        let detected = ClipboardIntelligence.detect(text)
        let matchingItem = items.first(where: { !$0.isVaultSecret && $0.content == text && $0.kind != .image })
        let bundleID = matchingItem?.sourceBundleID ?? frontApp?.bundleIdentifier
        let sourceApp = matchingItem?.sourceApp ?? frontApp?.localizedName
        let language = settings.textPolishLanguage.resolved()

        if let skip = TextPolishPolicy.evaluate(
            text: text,
            kind: matchingItem?.kind ?? detected.kind,
            sourceBundleID: bundleID,
            excludedBundleIDs: settings.excludedBundleIDs
        ) {
            showToast("Skipped: \(skip.rawValue)")
            return
        }

        guard settings.enableAppleIntelligence else {
            presentPolishBanner(
                PolishBannerState(
                    itemID: matchingItem?.id,
                    mode: .unavailable("Enable Apple Intelligence in Settings → Behavior"),
                    originalText: text,
                    polishedText: text,
                    sourceApp: sourceApp,
                    languageCode: language.shortCode
                ),
                autoDismissSeconds: 4.5
            )
            return
        }

        if case .unavailable(let reason) = AppleIntelligenceService.shared.status {
            presentPolishBanner(
                PolishBannerState(
                    itemID: matchingItem?.id,
                    mode: .unavailable(reason),
                    originalText: text,
                    polishedText: text,
                    sourceApp: sourceApp,
                    languageCode: language.shortCode
                ),
                autoDismissSeconds: 4.5
            )
            return
        }

        // Reuse background suggestion immediately if it already finished
        if let item = matchingItem, item.hasPolishSuggestion, let readyText = item.polishedContent {
            applyPolishedText(
                itemID: item.id,
                originalText: text,
                polishedText: readyText,
                sourceApp: sourceApp,
                languageCode: language.shortCode,
                replacePasteboard: true
            )
            return
        }

        let requestID = UUID()
        activePolishRequestID = requestID
        if let id = matchingItem?.id {
            polishingItemIDs.insert(id)
        }
        presentPolishBanner(
            PolishBannerState(
                itemID: matchingItem?.id,
                mode: .working,
                originalText: text,
                polishedText: text,
                sourceApp: sourceApp,
                languageCode: language.shortCode
            ),
            autoDismissSeconds: nil
        )

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if let id = matchingItem?.id {
                    self.polishingItemIDs.remove(id)
                }
            }
            let result = await AppleIntelligenceService.shared.polishText(
                text,
                language: language,
                enabled: self.settings.enableAppleIntelligence
            )
            guard self.activePolishRequestID == requestID else { return }

            if let reason = result.unavailableReason {
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: matchingItem?.id,
                        mode: .unavailable(reason),
                        originalText: text,
                        polishedText: text,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 4.5
                )
                return
            }

            guard result.didChange else {
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: matchingItem?.id,
                        mode: .noChanges,
                        originalText: text,
                        polishedText: text,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 2.6
                )
                return
            }

            // Never clobber a newer clipboard entry if the user copied something else while waiting
            let clipboardUnchanged = (self.pasteboard.changeCount == startChangeCount)
            if clipboardUnchanged {
                self.applyPolishedText(
                    itemID: matchingItem?.id,
                    originalText: text,
                    polishedText: result.polishedText,
                    sourceApp: sourceApp,
                    languageCode: language.shortCode,
                    replacePasteboard: true
                )
            } else {
                if let id = matchingItem?.id, let idx = self.items.firstIndex(where: { $0.id == id && !$0.isVaultSecret && $0.content == text }) {
                    self.items[idx].polishedContent = result.polishedText
                    self.storage.saveHistory(self.items)
                }
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: matchingItem?.id,
                        mode: .suggestion,
                        originalText: text,
                        polishedText: result.polishedText,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 10.0
                )
            }
        }
    }

    public func polishItem(_ item: ClipboardItem, replacePasteboard: Bool = true) {
        guard !item.isVaultSecret else {
            showToast("Vault secrets are never polished")
            return
        }
        let language = settings.textPolishLanguage.resolved()
        if let skip = TextPolishPolicy.evaluate(item: item, excludedBundleIDs: settings.excludedBundleIDs) {
            showToast("Skipped: \(skip.rawValue)")
            return
        }
        if item.hasPolishSuggestion, let readyText = item.polishedContent {
            applyPolishedText(
                itemID: item.id,
                originalText: item.content,
                polishedText: readyText,
                sourceApp: item.sourceApp,
                languageCode: language.shortCode,
                replacePasteboard: replacePasteboard
            )
            return
        }
        guard settings.enableAppleIntelligence else {
            presentPolishBanner(
                PolishBannerState(
                    itemID: item.id,
                    mode: .unavailable("Enable Apple Intelligence in Settings → Behavior"),
                    originalText: item.content,
                    polishedText: item.content,
                    sourceApp: item.sourceApp,
                    languageCode: language.shortCode
                ),
                autoDismissSeconds: 4.5
            )
            return
        }
        if case .unavailable(let reason) = AppleIntelligenceService.shared.status {
            presentPolishBanner(
                PolishBannerState(
                    itemID: item.id,
                    mode: .unavailable(reason),
                    originalText: item.content,
                    polishedText: item.content,
                    sourceApp: item.sourceApp,
                    languageCode: language.shortCode
                ),
                autoDismissSeconds: 4.5
            )
            return
        }

        let targetID = item.id
        let originalText = item.content
        let sourceApp = item.sourceApp
        let requestID = UUID()
        activePolishRequestID = requestID
        polishingItemIDs.insert(targetID)
        presentPolishBanner(
            PolishBannerState(
                itemID: targetID,
                mode: .working,
                originalText: originalText,
                polishedText: originalText,
                sourceApp: sourceApp,
                languageCode: language.shortCode
            ),
            autoDismissSeconds: nil
        )

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.polishingItemIDs.remove(targetID) }
            let result = await AppleIntelligenceService.shared.polishText(
                originalText,
                language: language,
                enabled: self.settings.enableAppleIntelligence
            )
            guard self.activePolishRequestID == requestID else { return }
            if let reason = result.unavailableReason {
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: targetID,
                        mode: .unavailable(reason),
                        originalText: originalText,
                        polishedText: originalText,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 4.5
                )
                return
            }
            guard result.didChange else {
                self.presentPolishBanner(
                    PolishBannerState(
                        itemID: targetID,
                        mode: .noChanges,
                        originalText: originalText,
                        polishedText: originalText,
                        sourceApp: sourceApp,
                        languageCode: language.shortCode
                    ),
                    autoDismissSeconds: 2.6
                )
                return
            }
            self.applyPolishedText(
                itemID: targetID,
                originalText: originalText,
                polishedText: result.polishedText,
                sourceApp: sourceApp,
                languageCode: language.shortCode,
                replacePasteboard: replacePasteboard
            )
        }
    }

    public func applyPolishSuggestion(from banner: PolishBannerState) {
        applyPolishedText(
            itemID: banner.itemID,
            originalText: banner.originalText,
            polishedText: banner.polishedText,
            sourceApp: banner.sourceApp,
            languageCode: banner.languageCode,
            replacePasteboard: true
        )
    }

    public func applyPolishSuggestion(for item: ClipboardItem) {
        guard item.hasPolishSuggestion, let readyText = item.polishedContent else { return }
        applyPolishedText(
            itemID: item.id,
            originalText: item.content,
            polishedText: readyText,
            sourceApp: item.sourceApp,
            languageCode: settings.textPolishLanguage.resolved().shortCode,
            replacePasteboard: true
        )
    }

    private func applyPolishedText(
        itemID: UUID?,
        originalText: String,
        polishedText: String,
        sourceApp: String?,
        languageCode: String,
        replacePasteboard: Bool
    ) {
        if let itemID, let idx = items.firstIndex(where: { $0.id == itemID && !$0.isVaultSecret }) {
            if items[idx].originalContent == nil {
                items[idx].originalContent = originalText
            }
            items[idx].content = polishedText
            items[idx].characterCount = polishedText.count
            items[idx].polishedContent = nil
            storage.saveHistory(items)
        }
        if replacePasteboard {
            copyToClipboard(polishedText, label: "Polished (\(languageCode)) · copied")
            if let itemID {
                lastActiveClipboardItem = (itemID, lastChangeCount)
                markRecentlyCopied(itemID)
            }
        }
        presentPolishBanner(
            PolishBannerState(
                itemID: itemID,
                mode: .applied,
                originalText: originalText,
                polishedText: polishedText,
                sourceApp: sourceApp,
                languageCode: languageCode
            ),
            autoDismissSeconds: 7.0
        )
    }

    public func undoPolish(for itemID: UUID?, originalText: String) {
        var resolvedOriginal = originalText
        if let itemID, let idx = items.firstIndex(where: { $0.id == itemID && !$0.isVaultSecret }) {
            if let storedOriginal = items[idx].originalContent, !storedOriginal.isEmpty {
                resolvedOriginal = storedOriginal
            }
            items[idx].content = resolvedOriginal
            items[idx].characterCount = resolvedOriginal.count
            items[idx].originalContent = nil
            items[idx].polishedContent = nil
            storage.saveHistory(items)
        }
        copyToClipboard(resolvedOriginal, label: "Restored original text")
        if let itemID {
            lastActiveClipboardItem = (itemID, lastChangeCount)
        }
        dismissPolishBanner()
    }

    public func revertPolish(for item: ClipboardItem) {
        guard item.canRevertPolish, let orig = item.originalContent else { return }
        undoPolish(for: item.id, originalText: orig)
    }

    public func dismissPolishBanner() {
        if polishBanner?.mode == .working {
            activePolishRequestID = nil
            if let itemID = polishBanner?.itemID {
                polishingItemIDs.remove(itemID)
            }
        }
        polishBannerDismissTask?.cancel()
        polishBannerDismissTask = nil
        isPolishBannerHovered = false
        let animate = !settings.reduceMotionOverride && settings.notchCopyAnimationStyle != .none
        if animate {
            withAnimation(NotchVaultMotion.notchMorph) {
                polishBanner = nil
            }
        } else {
            polishBanner = nil
        }
    }

    public func setPolishBannerHovered(_ hovering: Bool) {
        isPolishBannerHovered = hovering
        if hovering {
            polishBannerDismissTask?.cancel()
            polishBannerDismissTask = nil
        } else if let current = polishBanner {
            switch current.mode {
            case .suggestion:
                schedulePolishBannerDismiss(id: current.id, afterSeconds: 4.5)
            case .applied:
                schedulePolishBannerDismiss(id: current.id, afterSeconds: 4.0)
            case .noChanges:
                schedulePolishBannerDismiss(id: current.id, afterSeconds: 1.8)
            case .unavailable:
                schedulePolishBannerDismiss(id: current.id, afterSeconds: 2.5)
            case .working:
                break
            }
        }
    }

    private func presentPolishBanner(_ state: PolishBannerState, autoDismissSeconds: Double?) {
        polishBannerDismissTask?.cancel()
        polishBannerDismissTask = nil
        let animate = !settings.reduceMotionOverride && settings.notchCopyAnimationStyle != .none
        if animate {
            withAnimation(NotchVaultMotion.notchMorph) {
                polishBanner = state
            }
        } else {
            polishBanner = state
        }
        if let seconds = autoDismissSeconds, !isPolishBannerHovered {
            schedulePolishBannerDismiss(id: state.id, afterSeconds: seconds)
        }
    }

    private func schedulePolishBannerDismiss(id: UUID, afterSeconds: Double) {
        polishBannerDismissTask?.cancel()
        polishBannerDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(afterSeconds * 1_000_000_000))
            guard !Task.isCancelled, let self, self.polishBanner?.id == id, !self.isPolishBannerHovered else { return }
            self.dismissPolishBanner()
        }
    }

    public func previewNotchCaptureAnimation(label: String? = nil, kind: ContentKind? = nil) {
        if isPreviewingNotchSize {
            isPreviewingNotchSize = false
        }
        if isNotchExpanded {
            isNotchExpanded = false
        }
        let samples: [(String, ContentKind)] = [
            ("Code", .code),
            ("URL", .url),
            ("Image", .image),
            ("VAULT", .jwt)
        ]
        let chosen = (label != nil && kind != nil) ? (label!, kind!) : samples.randomElement()!
        SoundEffectsManager.shared.play(
            for: chosen.1,
            isVault: chosen.0.uppercased().contains("VAULT"),
            settings: settings
        )
        let event = NotchLiveEvent(label: chosen.0, kind: chosen.1)
        onWillShowLiveNotchEvent?()
        liveNotchEvent = event
        Task {
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            if self.liveNotchEvent?.id == event.id {
                self.liveNotchEvent = nil
            }
        }
    }

    public func endNotchSizePreview() {
        guard isPreviewingNotchSize else { return }
        isPreviewingNotchSize = false
        isNotchExpanded = false
    }

    public func previewNotchOpenAnimation() {
        isPreviewingNotchSize = false
        liveNotchEvent = nil
        if isNotchExpanded {
            isNotchExpanded = false
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 380_000_000)
                self.isNotchExpanded = true
                try? await Task.sleep(nanoseconds: 1_750_000_000)
                if !self.isPreviewingNotchSize {
                    self.isNotchExpanded = false
                }
            }
        } else {
            isNotchExpanded = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_750_000_000)
                if !self.isPreviewingNotchSize {
                    self.isNotchExpanded = false
                }
            }
        }
    }

    private func emitLiveNotchEvent(label: String, kind: ContentKind, itemID: UUID? = nil) {
        SoundEffectsManager.shared.play(
            for: kind,
            isVault: label.uppercased().contains("VAULT"),
            settings: settings
        )
        guard settings.showLiveCopyPulseInNotch else { return }
        let event = NotchLiveEvent(label: label, kind: kind, itemID: itemID)
        onWillShowLiveNotchEvent?()
        liveNotchEvent = event
        Task {
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            if self.liveNotchEvent?.id == event.id {
                self.liveNotchEvent = nil
            }
        }
    }

    // MARK: - Actions
    public func copyToClipboard(_ text: String, label: String = "Copied to clipboard") {
        ignoringNextChange = true
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        lastChangeCount = pasteboard.changeCount
        showToast(label)
    }

    public func copyItem(_ item: ClipboardItem) {
        if item.kind == .fileReference, let paths = item.filePaths, !paths.isEmpty {
            let urls = paths.map { URL(fileURLWithPath: $0) as NSURL }
            ignoringNextChange = true
            pasteboard.clearContents()
            pasteboard.writeObjects(urls)
            lastChangeCount = pasteboard.changeCount
            lastActiveClipboardItem = (item.id, lastChangeCount)
            bumpCopyCount(item.id)
            markRecentlyCopied(item.id)
            showToast(paths.count == 1 ? "Copied file" : "Copied \(paths.count) files")
            return
        }
        if item.kind == .image, let image = loadImage(for: item) {
            ignoringNextChange = true
            pasteboard.clearContents()
            pasteboard.writeObjects([image])
            lastChangeCount = pasteboard.changeCount
            lastActiveClipboardItem = (item.id, lastChangeCount)
            bumpCopyCount(item.id)
            markRecentlyCopied(item.id)
            showToast("Copied image")
            return
        }
        if item.isVaultSecret {
            if let plaintext = SecretVault.shared.open(item.content) {
                bumpCopyCount(item.id)
                markRecentlyCopied(item.id)
                copyToClipboard(plaintext, label: "Copied decrypted secret")
                lastActiveClipboardItem = (item.id, lastChangeCount)
            } else {
                showToast("Could not decrypt Vault item")
            }
            return
        }
        bumpCopyCount(item.id)
        markRecentlyCopied(item.id)
        copyToClipboard(item.content, label: "Copied \(item.kind.shortLabel)")
        lastActiveClipboardItem = (item.id, lastChangeCount)
    }

    public func copyTransformed(_ item: ClipboardItem) -> Bool {
        switch item.kind {
        case .json:
            if let formatted = try? ClipboardIntelligence.formatJSON(item.content) {
                copyToClipboard(formatted, label: "Copied formatted JSON")
                return true
            }
        case .sql:
            copyToClipboard(ClipboardIntelligence.formatSQL(item.content), label: "Copied formatted SQL")
            return true
        case .url:
            if let clean = ClipboardIntelligence.stripURLQuery(item.content) {
                copyToClipboard(clean, label: "Copied clean URL")
                return true
            }
        case .hexColor:
            if let c = ClipboardIntelligence.parseColor(item.content) {
                copyToClipboard(c.rgbString, label: "Copied \(c.rgbString)")
                return true
            }
        case .timestamp:
            if let converted = ClipboardIntelligence.convertTimestamp(item.content) {
                copyToClipboard(converted, label: "Copied converted date")
                return true
            }
        case .jwt:
            if let decoded = ClipboardIntelligence.decodeJWT(item.content) {
                copyToClipboard(decoded.payloadJSON, label: "Copied JWT payload")
                return true
            }
        default:
            break
        }
        return false
    }

    @discardableResult
    public func applyQuickTransform(_ transform: QuickTransform, to item: ClipboardItem) -> Bool {
        guard !item.isVaultSecret,
              let result = NotchQuickTransforms.apply(transform, to: item.content) else {
            return false
        }
        copyToClipboard(result, label: transform.toastLabel)
        emitLiveNotchEvent(label: transform.shortLabel, kind: item.kind, itemID: item.id)
        return true
    }

    // MARK: - Shelf Drop Tray
    public func addTrayFile(url: URL) {
        let added = appendTrayFileInternal(url: url)
        if added {
            storage.saveTray(trayItems)
            showToast("Added to Tray")
        } else {
            showToast("Already in Tray")
        }
    }

    @discardableResult
    private func appendTrayFileInternal(url: URL) -> Bool {
        let path = url.path
        guard !trayItems.contains(where: { $0.kind == .file && $0.filePath == path }) else {
            return false
        }
        let size = ClipMediaHelpers.fileSize(at: path)
        let trayItem = TrayItem(
            kind: .file,
            title: url.lastPathComponent,
            filePath: path,
            byteSize: size > 0 ? size : nil
        )
        withAnimation(NotchVaultMotion.crisp) {
            trayItems.insert(trayItem, at: 0)
        }
        return true
    }

    public func addTrayText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let isURL = ClipboardIntelligence.isURL(trimmed)
        let singleLine = trimmed
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
        let title = singleLine.count > 80 ? String(singleLine.prefix(80)) + "…" : singleLine
        let trayItem = TrayItem(
            kind: isURL ? .url : .text,
            title: title,
            textContent: trimmed
        )
        withAnimation(NotchVaultMotion.crisp) {
            trayItems.insert(trayItem, at: 0)
        }
        storage.saveTray(trayItems)
        showToast(isURL ? "Added URL to Tray" : "Added to Tray")
    }

    public func addTrayImage(_ image: NSImage, title: String? = nil) {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            reportError("Could not encode tray image")
            return
        }
        let id = UUID()
        guard let fileName = storage.saveImageData(pngData, id: id) else {
            reportError("Could not save tray image to disk")
            return
        }
        imageCache[fileName] = image
        let cleanedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = (cleanedTitle?.isEmpty == false ? cleanedTitle! : "Tray Image")
        let meta = "\(bitmap.pixelsWide)×\(bitmap.pixelsHigh) px"
        let trayItem = TrayItem(
            id: id,
            kind: .image,
            title: resolvedTitle,
            textContent: meta,
            imageFileName: fileName,
            byteSize: Int64(pngData.count)
        )
        withAnimation(NotchVaultMotion.crisp) {
            trayItems.insert(trayItem, at: 0)
        }
        storage.saveTray(trayItems)
        showToast("Added image to Tray")
        refreshStorageUsage()
    }

    public func addTrayFromClipboardItem(_ item: ClipboardItem) {
        guard !item.isVaultSecret else {
            showToast("Vault secrets cannot be added to Tray")
            return
        }
        if item.kind == .fileReference, let paths = item.filePaths, !paths.isEmpty {
            var addedCount = 0
            for path in paths.reversed() {
                if appendTrayFileInternal(url: URL(fileURLWithPath: path)) {
                    addedCount += 1
                }
            }
            if addedCount > 0 {
                storage.saveTray(trayItems)
                showToast(addedCount == 1 ? "Added to Tray" : "Added \(addedCount) files to Tray")
            } else {
                showToast("Already in Tray")
            }
            return
        }
        if item.kind == .image {
            guard let image = loadImage(for: item) else {
                showToast("Image file unavailable")
                return
            }
            addTrayImage(image, title: item.snippetTitle ?? item.displayTitle)
            return
        }
        addTrayText(item.content)
    }

    public func removeTrayItem(_ item: TrayItem) {
        withAnimation(NotchVaultMotion.crisp) {
            trayItems.removeAll { $0.id == item.id }
        }
        if let fileName = item.imageFileName,
           !items.contains(where: { $0.imageFileName == fileName }),
           !trayItems.contains(where: { $0.imageFileName == fileName }) {
            imageCache.removeValue(forKey: fileName)
            storage.deleteImage(fileName: fileName)
            refreshStorageUsage()
        }
        storage.saveTray(trayItems)
    }

    public func clearTray() {
        let removed = trayItems
        guard !removed.isEmpty else { return }
        withAnimation(NotchVaultMotion.crisp) {
            trayItems.removeAll()
        }
        var removedImage = false
        for item in removed {
            if let fileName = item.imageFileName,
               !items.contains(where: { $0.imageFileName == fileName }) {
                imageCache.removeValue(forKey: fileName)
                storage.deleteImage(fileName: fileName)
                removedImage = true
            }
        }
        storage.saveTray(trayItems)
        showToast("Cleared Tray")
        if removedImage {
            refreshStorageUsage()
        }
    }

    public func copyTrayItem(_ item: TrayItem) {
        switch item.kind {
        case .file:
            guard let path = item.filePath, FileManager.default.fileExists(atPath: path) else {
                showToast("File no longer exists")
                return
            }
            let url = URL(fileURLWithPath: path) as NSURL
            ignoringNextChange = true
            pasteboard.clearContents()
            pasteboard.writeObjects([url])
            lastChangeCount = pasteboard.changeCount
            showToast("Copied file")
        case .image:
            guard let fileName = item.imageFileName, let image = loadImage(fileName: fileName) else {
                showToast("Image unavailable")
                return
            }
            ignoringNextChange = true
            pasteboard.clearContents()
            pasteboard.writeObjects([image])
            lastChangeCount = pasteboard.changeCount
            showToast("Copied image")
        case .text, .url:
            let value = item.textContent ?? item.title
            guard !value.isEmpty else { return }
            copyToClipboard(value, label: item.kind == .url ? "Copied URL" : "Copied text")
        }
    }

    // MARK: - Shelf Scratchpad (Multiple Notes)
    public var hasAnyNoteContent: Bool {
        notes.contains { !$0.isBlank }
    }

    public var activeNote: ScratchpadNote {
        notes.first(where: { $0.id == activeNoteID }) ?? notes[0]
    }

    public func addNote() {
        flushPendingScratchpadSave()
        guard notes.count < 30 else {
            showToast("Notes limit reached (30)")
            return
        }
        let note = ScratchpadNote()
        notes.append(note)
        activeNoteID = note.id
        scratchpadText = note.content
        noteRephraseFeedback = nil
        storage.saveNotes(notes)
    }

    public func selectNote(_ id: UUID) {
        guard id != activeNoteID, let target = notes.first(where: { $0.id == id }) else { return }
        flushPendingScratchpadSave()
        activeNoteID = target.id
        scratchpadText = target.content
        if noteRephraseFeedback?.noteID != target.id {
            noteRephraseFeedback = nil
        }
    }

    public func deleteNote(_ id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        noteRephraseBackups.removeValue(forKey: id)
        if noteRephraseFeedback?.noteID == id {
            noteRephraseFeedback = nil
        }
        if notes.count <= 1 {
            clearScratchpad()
            return
        }
        if activeNoteID == id {
            scratchpadSaveTask?.cancel()
            scratchpadSaveTask = nil
        } else {
            flushPendingScratchpadSave()
        }
        notes.remove(at: index)
        if activeNoteID == id {
            let nextIndex = min(index, notes.count - 1)
            activeNoteID = notes[nextIndex].id
            scratchpadText = notes[nextIndex].content
        }
        storage.saveNotes(notes)
    }

    public func flushPendingScratchpadSave() {
        guard scratchpadSaveTask != nil else { return }
        scratchpadSaveTask?.cancel()
        scratchpadSaveTask = nil
        storage.saveNotes(notes)
    }

    public func updateScratchpad(_ text: String) {
        scratchpadText = text
        if let idx = notes.firstIndex(where: { $0.id == activeNoteID }) {
            notes[idx].content = text
            notes[idx].updatedAt = Date()
        } else {
            let fallback = ScratchpadNote(id: activeNoteID, content: text)
            notes.append(fallback)
        }
        if noteRephraseFeedback?.noteID == activeNoteID {
            noteRephraseFeedback = nil
        }
        scratchpadSaveTask?.cancel()
        scratchpadSaveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled, let self else { return }
            self.storage.saveNotes(self.notes)
            self.scratchpadSaveTask = nil
        }
    }

    public func copyScratchpad() {
        guard !scratchpadText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        copyToClipboard(scratchpadText, label: "Copied note")
    }

    public func saveScratchpadToClips() {
        let trimmed = scratchpadText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let detected = ClipboardIntelligence.detect(scratchpadText)
        let item = ClipboardItem(
            content: scratchpadText,
            kind: detected.kind,
            language: detected.language,
            timestamp: Date(),
            sourceApp: "NotchVault Notes"
        )
        insertItem(item)
        showToast("Saved note to clips")
    }

    public func clearScratchpad() {
        scratchpadSaveTask?.cancel()
        scratchpadSaveTask = nil
        let targetID = activeNoteID
        noteRephraseBackups.removeValue(forKey: targetID)
        if noteRephraseFeedback?.noteID == targetID {
            noteRephraseFeedback = nil
        }
        scratchpadText = ""
        if let idx = notes.firstIndex(where: { $0.id == targetID }) {
            notes[idx].content = ""
            notes[idx].updatedAt = Date()
        }
        storage.saveNotes(notes)
        showToast("Cleared note")
    }

    public func rephraseActiveNote(style: TextRephraseStyle) async {
        let targetID = activeNoteID
        guard let idx = notes.firstIndex(where: { $0.id == targetID }) else { return }
        let sourceText = notes[idx].content
        guard !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard !rephrasingNoteIDs.contains(targetID) else { return }

        rephrasingNoteIDs.insert(targetID)
        defer { rephrasingNoteIDs.remove(targetID) }

        let result = await AppleIntelligenceService.shared.rephraseText(
            sourceText,
            style: style,
            language: settings.textPolishLanguage,
            enabled: settings.enableAppleIntelligence
        )

        if let reason = result.unavailableReason {
            setNoteRephraseFeedback(noteID: targetID, message: reason, isError: true)
            showToast(reason)
            return
        }

        let rephrased = result.polishedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.didChange, !rephrased.isEmpty else {
            setNoteRephraseFeedback(noteID: targetID, message: "Already looks good", isError: false)
            showToast("Already looks good — no changes")
            return
        }

        guard let currentIdx = notes.firstIndex(where: { $0.id == targetID }) else { return }
        noteRephraseBackups[targetID] = notes[currentIdx].content
        notes[currentIdx].content = rephrased
        notes[currentIdx].updatedAt = Date()
        if activeNoteID == targetID {
            scratchpadText = rephrased
        }
        scratchpadSaveTask?.cancel()
        scratchpadSaveTask = nil
        storage.saveNotes(notes)
        setNoteRephraseFeedback(noteID: targetID, message: "Rephrased (\(style.rawValue))", isError: false)
    }

    public func undoNoteRephrase(for noteID: UUID) {
        guard let backup = noteRephraseBackups.removeValue(forKey: noteID),
              let idx = notes.firstIndex(where: { $0.id == noteID }) else {
            return
        }
        notes[idx].content = backup
        notes[idx].updatedAt = Date()
        if activeNoteID == noteID {
            scratchpadText = backup
        }
        scratchpadSaveTask?.cancel()
        scratchpadSaveTask = nil
        storage.saveNotes(notes)
        if noteRephraseFeedback?.noteID == noteID {
            noteRephraseFeedback = nil
        }
    }

    private func setNoteRephraseFeedback(noteID: UUID, message: String, isError: Bool) {
        let feedback = NoteRephraseFeedback(noteID: noteID, message: message, isError: isError)
        noteRephraseFeedback = feedback
        noteFeedbackDismissTask?.cancel()
        noteFeedbackDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled, let self, self.noteRephraseFeedback?.id == feedback.id else { return }
            self.noteRephraseFeedback = nil
        }
    }

    // MARK: - Paste Queue
    public func togglePasteQueueItem(_ item: ClipboardItem) {
        guard !item.isVaultSecret else {
            showToast("Vault secrets cannot be queued")
            return
        }
        if let idx = pasteQueue.firstIndex(where: { $0.itemID == item.id }) {
            pasteQueue.remove(at: idx)
            if pasteQueue.isEmpty {
                pasteQueueCursor = 0
            } else if idx < pasteQueueCursor {
                pasteQueueCursor = max(0, pasteQueueCursor - 1)
            } else if pasteQueueCursor > pasteQueue.count {
                pasteQueueCursor = pasteQueue.count
            }
            showToast("Removed from queue")
            return
        }
        guard pasteQueue.count < 20 else {
            showToast("Paste Queue limit reached (20)")
            return
        }
        if pasteQueue.isEmpty {
            pasteQueueCursor = 0
        }
        let entry = PasteQueueEntry(
            itemID: item.id,
            label: item.kind.shortLabel,
            preview: item.preview,
            kind: item.kind
        )
        pasteQueue.append(entry)
        showToast("Queued #\(pasteQueue.count)")
    }

    public func queuePosition(for itemID: UUID) -> Int? {
        guard let idx = pasteQueue.firstIndex(where: { $0.itemID == itemID }) else { return nil }
        return idx + 1
    }

    @discardableResult
    public func copyNextFromPasteQueue() -> Bool {
        guard !pasteQueue.isEmpty else { return false }
        guard pasteQueueCursor < pasteQueue.count else {
            showToast("Queue complete · Restart or Clear")
            return false
        }
        while pasteQueueCursor < pasteQueue.count {
            let entry = pasteQueue[pasteQueueCursor]
            guard let target = items.first(where: { $0.id == entry.itemID && !$0.isVaultSecret }) else {
                pasteQueue.remove(at: pasteQueueCursor)
                continue
            }
            copyItem(target)
            pasteQueueCursor += 1
            let step = pasteQueueCursor
            let total = pasteQueue.count
            let shortPreview = entry.preview.count > 26 ? String(entry.preview.prefix(26)) + "…" : entry.preview
            if pasteQueueCursor >= total {
                emitLiveNotchEvent(label: "Done \(step)/\(total)", kind: entry.kind, itemID: entry.itemID)
                showToast("Queue \(step)/\(total) · last item copied")
            } else {
                emitLiveNotchEvent(label: "Queue \(step)/\(total)", kind: entry.kind, itemID: entry.itemID)
                showToast("Queue \(step)/\(total) · \(shortPreview)")
            }
            return true
        }
        pasteQueueCursor = min(pasteQueueCursor, pasteQueue.count)
        return false
    }

    public func resetPasteQueue() {
        pasteQueueCursor = 0
        if !pasteQueue.isEmpty {
            showToast("Queue reset to #1")
        }
    }

    public func clearPasteQueue() {
        pasteQueue = []
        pasteQueueCursor = 0
    }

    /// Appends an item to the Paste Queue without toggling it off if already present.
    /// Returns the 1-based queue position, or nil if the item cannot be queued.
    @discardableResult
    private func enqueueItemInPasteQueue(_ item: ClipboardItem) -> Int? {
        guard !item.isVaultSecret else { return nil }
        if let existingIdx = pasteQueue.firstIndex(where: { $0.itemID == item.id }) {
            return existingIdx + 1
        }
        guard pasteQueue.count < 20 else {
            showToast("Paste Queue limit reached (20)")
            return nil
        }
        if pasteQueue.isEmpty {
            pasteQueueCursor = 0
        }
        let entry = PasteQueueEntry(
            itemID: item.id,
            label: item.kind.shortLabel,
            preview: item.preview,
            kind: item.kind
        )
        pasteQueue.append(entry)
        return pasteQueue.count
    }

    /// Rephrases an item on-device via Apple Intelligence, saves the result as a new clip
    /// (preserving the original), and automatically adds it to the Paste Queue.
    /// If the queue was empty, copies the rephrased text immediately so ⌘V pastes #1 right away
    /// and sets cursor to 1 so subsequent rephrased items advance cleanly via ⌥⌘V.
    @discardableResult
    public func rephraseAndQueueItem(
        _ item: ClipboardItem,
        style: TextRephraseStyle = .clear
    ) async -> ClipboardItem? {
        guard !item.isVaultSecret,
              item.kind != .image,
              item.kind != .fileReference else {
            showToast("Cannot rephrase this item type")
            return nil
        }
        let sourceText = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sourceText.isEmpty else {
            showToast("Nothing to rephrase")
            return nil
        }
        guard !rephrasingItemIDs.contains(item.id) else { return nil }

        rephrasingItemIDs.insert(item.id)
        defer { rephrasingItemIDs.remove(item.id) }

        let result = await AppleIntelligenceService.shared.rephraseText(
            item.content,
            style: style,
            language: settings.textPolishLanguage,
            enabled: settings.enableAppleIntelligence
        )

        if let reason = result.unavailableReason {
            showToast(reason)
            emitLiveNotchEvent(label: reason, kind: item.kind, itemID: item.id)
            return nil
        }

        let rephrased = result.polishedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.didChange, !rephrased.isEmpty else {
            showToast("Already looks good — no changes")
            emitLiveNotchEvent(label: "No changes needed", kind: item.kind, itemID: item.id)
            return nil
        }

        let wasQueueEmpty = pasteQueue.isEmpty
        let newItem = ClipboardItem(
            content: rephrased,
            kind: item.kind,
            language: item.language,
            timestamp: Date(),
            sourceApp: "Rephrase (\(style.rawValue))",
            sourceBundleID: nil,
            isPinned: false,
            isSensitive: false,
            collectionID: item.collectionID,
            tags: ["rephrased", style.rawValue.lowercased()],
            originalContent: item.content,
            polishedContent: rephrased
        )
        items.insert(newItem, at: 0)
        applyRetentionAndLimit()
        storage.saveHistory(items)

        let position = enqueueItemInPasteQueue(newItem)
        if wasQueueEmpty {
            copyToClipboard(rephrased, label: "Rephrased & ready (⌘V)")
            lastActiveClipboardItem = (newItem.id, lastChangeCount)
            pasteQueueCursor = 1
            emitLiveNotchEvent(label: "Rephrased · #1 Ready", kind: newItem.kind, itemID: newItem.id)
        } else if let position {
            showToast("Rephrased & queued #\(position) (⌥⌘V)")
            emitLiveNotchEvent(label: "Rephrased · Queued #\(position)", kind: newItem.kind, itemID: newItem.id)
        } else {
            copyToClipboard(rephrased, label: "Rephrased (queue full)")
            emitLiveNotchEvent(label: "Rephrased", kind: newItem.kind, itemID: newItem.id)
        }
        return newItem
    }

    private func removeItemsFromPasteQueue(_ ids: Set<UUID>) {
        guard !pasteQueue.isEmpty, !ids.isEmpty else { return }
        var removedBeforeCursor = 0
        var kept: [PasteQueueEntry] = []
        kept.reserveCapacity(pasteQueue.count)
        for (idx, entry) in pasteQueue.enumerated() {
            if ids.contains(entry.itemID) {
                if idx < pasteQueueCursor {
                    removedBeforeCursor += 1
                }
            } else {
                kept.append(entry)
            }
        }
        pasteQueue = kept
        pasteQueueCursor = min(max(0, pasteQueueCursor - removedBeforeCursor), pasteQueue.count)
    }

    // MARK: - Self-Destruct Burn Clips
    public func setBurnTimer(for item: ClipboardItem, duration: BurnDuration?) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].expiresAt = duration.map { Date().addingTimeInterval(TimeInterval($0.rawValue)) }
        storage.saveHistory(items)
        syncBurnExpiryTimer()
        if let duration {
            showToast("Auto-clears in \(duration.shortLabel)")
        } else {
            showToast("Burn timer cleared")
        }
    }

    private func syncBurnExpiryTimer() {
        let hasBurnClips = items.contains { $0.expiresAt != nil }
        if hasBurnClips {
            guard burnExpiryTimer == nil else { return }
            let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.pruneExpiredBurnClips()
                }
            }
            timer.tolerance = 0.1
            RunLoop.main.add(timer, forMode: .common)
            burnExpiryTimer = timer
        } else {
            burnExpiryTimer?.invalidate()
            burnExpiryTimer = nil
        }
    }

    private func pruneExpiredBurnClips(silent: Bool = false) {
        let now = Date()
        let expired = items.filter { $0.isExpired(relativeTo: now) }
        guard !expired.isEmpty else {
            syncBurnExpiryTimer()
            return
        }
        let expiredIDs = Set(expired.map(\.id))
        if !silent {
            _ = clearPasteboardIfMatching(anyOf: expired)
        }
        items.removeAll { expiredIDs.contains($0.id) }
        deletingItemIDs.subtract(expiredIDs)
        removeItemsFromPasteQueue(expiredIDs)
        var removedImage = false
        for item in expired {
            ocrCache.removeValue(forKey: item.id)
            if let fileName = item.imageFileName,
               !items.contains(where: { $0.imageFileName == fileName }),
               !trayItems.contains(where: { $0.imageFileName == fileName }) {
                imageCache.removeValue(forKey: fileName)
                storage.deleteImage(fileName: fileName)
                removedImage = true
            }
        }
        if let current = selectedItemID, expiredIDs.contains(current) {
            selectedItemID = workspaceItems.first?.id
        }
        storage.saveHistory(items)
        if removedImage && !silent {
            refreshStorageUsage()
        }
        syncBurnExpiryTimer()
        if !silent {
            emitLiveNotchEvent(
                label: expired.count == 1 ? "Burned" : "Burned \(expired.count)",
                kind: expired.first?.kind ?? .plainText
            )
            showToast(expired.count == 1 ? "Burned clip expired" : "\(expired.count) burned clips expired")
        }
    }

    // MARK: - On-Device Image OCR
    @discardableResult
    public func extractAndCopyOCR(for item: ClipboardItem) async -> String? {
        guard item.kind == .image else { return nil }
        if let cached = ocrCache[item.id] {
            copyToClipboard(cached, label: "OCR copied · \(cached.count) chars")
            emitLiveNotchEvent(label: "OCR", kind: .plainText, itemID: item.id)
            return cached
        }
        guard !ocrInProgressIDs.contains(item.id) else { return nil }
        guard let image = loadImage(for: item) else {
            showToast("Image file unavailable")
            return nil
        }
        ocrInProgressIDs.insert(item.id)
        defer { ocrInProgressIDs.remove(item.id) }
        guard let text = await ClipMediaHelpers.extractText(from: image), !text.isEmpty else {
            showToast("No text detected")
            return nil
        }
        ocrCache[item.id] = text
        copyToClipboard(text, label: "OCR copied · \(text.count) chars")
        emitLiveNotchEvent(label: "OCR", kind: .plainText, itemID: item.id)
        return text
    }

    private func bumpCopyCount(_ id: UUID) {
        if let idx = items.firstIndex(where: { $0.id == id }) {
            items[idx].copyCount = (items[idx].copyCount ?? 0) + 1
            storage.saveHistory(items)
        }
    }

    private func markRecentlyCopied(_ id: UUID) {
        recentlyCopiedItemID = id
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if self.recentlyCopiedItemID == id {
                self.recentlyCopiedItemID = nil
            }
        }
    }

    public func togglePin(_ item: ClipboardItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        withAnimation(NotchVaultMotion.crisp) {
            items[idx].isPinned.toggle()
        }
        storage.saveHistory(items)
        showToast(items[idx].isPinned ? "Pinned item" : "Unpinned item")
    }

    public func updateItemKind(_ item: ClipboardItem, to kind: ContentKind) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].kind = kind
        storage.saveHistory(items)
        showToast("Changed type to \(kind.rawValue)")
    }

    public func updateSnippet(_ item: ClipboardItem, title: String, content: String) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].snippetTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].content = content
        items[idx].characterCount = content.count
        items[idx].isSnippet = true
        items[idx].isPinned = true
        storage.saveHistory(items)
        showToast("Updated snippet")
    }

    public func deleteItem(_ item: ClipboardItem) {
        guard !deletingItemIDs.contains(item.id),
              items.contains(where: { $0.id == item.id }) else { return }

        // Clear the macOS system clipboard immediately if this deleted item is currently on it.
        let clearedClipboard = clearPasteboardIfMatching(anyOf: [item])

        let deleteStyle = settings.deleteAnimationStyle
        let performRemoval: @MainActor (Animation?) -> Void = { [weak self] collapseAnimation in
            guard let self else { return }
            let nextSelectedID = self.nextSelectionAfterDeleting(item)
            if let img = item.imageFileName, !self.trayItems.contains(where: { $0.imageFileName == img }) {
                self.imageCache.removeValue(forKey: img)
                self.storage.deleteImage(fileName: img)
            }
            self.ocrCache.removeValue(forKey: item.id)
            self.removeItemsFromPasteQueue([item.id])
            let applyRemoval = {
                self.deletingItemIDs.remove(item.id)
                self.items.removeAll { $0.id == item.id }
                if self.selectedItemID == item.id {
                    self.selectedItemID = nextSelectedID
                }
            }
            if let collapseAnimation {
                withAnimation(collapseAnimation) {
                    applyRemoval()
                }
            } else {
                applyRemoval()
            }
            self.syncBurnExpiryTimer()
            self.storage.saveHistory(self.items)
            self.showToast(clearedClipboard ? "Deleted item & cleared clipboard" : "Deleted item")
            if item.imageFileName != nil {
                self.refreshStorageUsage()
            }
        }

        SoundEffectsManager.shared.playDelete(settings: settings)
        switch deleteStyle {
        case .none:
            performRemoval(nil)
        case .fadeOut:
            withAnimation(.easeOut(duration: 0.16)) {
                _ = deletingItemIDs.insert(item.id)
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 180_000_000)
                performRemoval(.easeOut(duration: 0.14))
            }
        case .particleVanish:
            if settings.reduceMotionOverride {
                withAnimation(.easeOut(duration: 0.16)) {
                    _ = deletingItemIDs.insert(item.id)
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    performRemoval(.easeOut(duration: 0.14))
                }
            } else {
                withAnimation(NotchVaultMotion.vanish) {
                    _ = deletingItemIDs.insert(item.id)
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 780_000_000)
                    performRemoval(NotchVaultMotion.vanishCollapse)
                }
            }
        }
    }

    /// Clears `NSPasteboard.general` only when its live contents match one of the deleted items,
    /// so deleting older history never wipes something unrelated currently on the clipboard.
    @discardableResult
    private func clearPasteboardIfMatching(anyOf deletedItems: [ClipboardItem]) -> Bool {
        guard !deletedItems.isEmpty else { return false }
        let currentCount = pasteboard.changeCount
        let deletedIDs = Set(deletedItems.map(\.id))

        var matched = false
        if let active = lastActiveClipboardItem,
           active.changeCount == currentCount,
           deletedIDs.contains(active.id) {
            matched = true
        } else {
            let currentText = pasteboard.string(forType: .string)
            let currentFilePaths: [String]? = {
                guard let urls = pasteboard.readObjects(
                    forClasses: [NSURL.self],
                    options: [.urlReadingFileURLsOnly: true]
                ) as? [URL], !urls.isEmpty else {
                    return nil
                }
                return urls.map(\.path)
            }()
            let isRemoteLive = (pasteboard.types ?? []).contains {
                $0.rawValue.caseInsensitiveCompare(ClipboardSourceResolver.remoteClipboardType) == .orderedSame
            }
            let currentPNG: Data? = (!isRemoteLive && currentText == nil && currentFilePaths == nil)
                ? pasteboard.data(forType: .png)
                : nil

            for item in deletedItems {
                if item.kind == .fileReference,
                   let paths = item.filePaths, !paths.isEmpty,
                   currentFilePaths == paths {
                    matched = true
                    break
                }
                if item.kind == .image,
                   let currentPNG,
                   let fileName = item.imageFileName,
                   let savedPNG = try? Data(contentsOf: storage.imageURL(for: fileName)),
                   savedPNG == currentPNG {
                    matched = true
                    break
                }
                if item.isVaultSecret,
                   let currentText,
                   let plaintext = SecretVault.shared.open(item.content),
                   plaintext == currentText {
                    matched = true
                    break
                }
                if !item.isVaultSecret,
                   item.kind != .image,
                   item.kind != .fileReference,
                   let currentText,
                   item.content == currentText {
                    matched = true
                    break
                }
            }
        }

        guard matched else { return false }
        pasteboard.clearContents()
        lastChangeCount = pasteboard.changeCount
        lastActiveClipboardItem = nil
        return true
    }

    private func nextSelectionAfterDeleting(_ item: ClipboardItem) -> UUID? {
        let pool = item.isVaultSecret ? workspaceVaultItems : filteredItems
        guard let idx = pool.firstIndex(where: { $0.id == item.id }) else {
            return pool.first(where: { $0.id != item.id })?.id
        }
        if idx + 1 < pool.count {
            return pool[idx + 1].id
        }
        if idx - 1 >= 0 {
            return pool[idx - 1].id
        }
        return nil
    }

    public func deleteItems(_ targets: [ClipboardItem]) {
        let validIDs = Set(targets.map(\.id)).subtracting(deletingItemIDs)
        let matching = items.filter { validIDs.contains($0.id) }
        guard !matching.isEmpty else { return }

        let clearedClipboard = clearPasteboardIfMatching(anyOf: matching)

        let deleteStyle = settings.deleteAnimationStyle
        let performRemoval: @MainActor (Animation?) -> Void = { [weak self] collapseAnimation in
            guard let self else { return }
            let removeIDs = Set(matching.map(\.id))
            var removedImage = false
            for item in matching {
                self.ocrCache.removeValue(forKey: item.id)
                if let img = item.imageFileName, !self.trayItems.contains(where: { $0.imageFileName == img }) {
                    self.imageCache.removeValue(forKey: img)
                    self.storage.deleteImage(fileName: img)
                    removedImage = true
                }
            }
            self.removeItemsFromPasteQueue(removeIDs)
            let applyRemoval = {
                self.deletingItemIDs.subtract(removeIDs)
                self.items.removeAll { removeIDs.contains($0.id) }
                if let current = self.selectedItemID, removeIDs.contains(current) {
                    self.selectedItemID = self.workspaceItems.first?.id
                }
            }
            if let collapseAnimation {
                withAnimation(collapseAnimation) {
                    applyRemoval()
                }
            } else {
                applyRemoval()
            }
            self.syncBurnExpiryTimer()
            self.storage.saveHistory(self.items)
            let base = matching.count == 1 ? "Deleted item" : "Deleted \(matching.count) items"
            self.showToast(clearedClipboard ? "\(base) & cleared clipboard" : base)
            if removedImage {
                self.refreshStorageUsage()
            }
        }

        SoundEffectsManager.shared.playDelete(settings: settings)
        switch deleteStyle {
        case .none:
            performRemoval(nil)
        case .fadeOut:
            withAnimation(.easeOut(duration: 0.16)) {
                deletingItemIDs.formUnion(matching.map(\.id))
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 180_000_000)
                performRemoval(.easeOut(duration: 0.14))
            }
        case .particleVanish:
            if settings.reduceMotionOverride {
                withAnimation(.easeOut(duration: 0.16)) {
                    deletingItemIDs.formUnion(matching.map(\.id))
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    performRemoval(.easeOut(duration: 0.14))
                }
            } else {
                withAnimation(NotchVaultMotion.vanish) {
                    deletingItemIDs.formUnion(matching.map(\.id))
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 780_000_000)
                    performRemoval(NotchVaultMotion.vanishCollapse)
                }
            }
        }
    }

    public func reportError(_ message: String) {
        withAnimation(NotchVaultMotion.crisp) {
            lastError = message
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_600_000_000)
            if self.lastError == message {
                withAnimation(NotchVaultMotion.crisp) {
                    self.lastError = nil
                }
            }
        }
    }

    public func clearAllHistory(keepPinned: Bool = true) {
        let toRemove = keepPinned ? items.filter { !$0.isPinned } : items
        let removeIDs = Set(toRemove.map(\.id))
        guard !removeIDs.isEmpty else { return }

        let clearedClipboard = clearPasteboardIfMatching(anyOf: toRemove)

        let performClear: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            for item in toRemove {
                self.ocrCache.removeValue(forKey: item.id)
                if let img = item.imageFileName, !self.trayItems.contains(where: { $0.imageFileName == img }) {
                    self.imageCache.removeValue(forKey: img)
                    self.storage.deleteImage(fileName: img)
                }
            }
            self.removeItemsFromPasteQueue(removeIDs)
            withAnimation(self.settings.reduceMotionOverride ? .easeOut(duration: 0.14) : NotchVaultMotion.vanishCollapse) {
                self.deletingItemIDs.subtract(removeIDs)
                self.items.removeAll { removeIDs.contains($0.id) }
                self.selectedItemID = self.items.first?.id
            }
            self.syncBurnExpiryTimer()
            self.storage.saveHistory(self.items)
            let base = keepPinned ? "Cleared unpinned history" : "Cleared all history"
            self.showToast(clearedClipboard ? "\(base) & cleared clipboard" : base)
            self.refreshStorageUsage()
        }

        if settings.reduceMotionOverride {
            performClear()
            return
        }

        withAnimation(NotchVaultMotion.vanish) {
            deletingItemIDs.formUnion(removeIDs)
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 780_000_000)
            performClear()
        }
    }

    /// Permanently removes all history, secrets, Keychain key, saved images, collections,
    /// and resets every setting to factory defaults (including unregistering Launch at Login).
    public func factoryReset() {
        _ = clearPasteboardIfMatching(anyOf: items)

        imageCache.removeAll()
        ocrCache.removeAll()
        ocrInProgressIDs.removeAll()
        rephrasingItemIDs.removeAll()
        burnExpiryTimer?.invalidate()
        burnExpiryTimer = nil
        scratchpadSaveTask?.cancel()
        scratchpadSaveTask = nil
        noteFeedbackDismissTask?.cancel()
        noteFeedbackDismissTask = nil
        trayItems.removeAll()
        let emptyNote = ScratchpadNote()
        notes = [emptyNote]
        activeNoteID = emptyNote.id
        scratchpadText = ""
        rephrasingNoteIDs.removeAll()
        noteRephraseBackups.removeAll()
        noteRephraseFeedback = nil
        pasteQueue.removeAll()
        pasteQueueCursor = 0
        deletingItemIDs.removeAll()
        polishingItemIDs.removeAll()
        activePolishRequestID = nil
        polishBannerDismissTask?.cancel()
        polishBannerDismissTask = nil
        polishBanner = nil
        isPolishBannerHovered = false
        items.removeAll()
        selectedItemID = nil
        recentlyCopiedItemID = nil
        searchQuery = ""
        activeFilterGroup = .all
        lastError = nil
        isNotchExpanded = false
        isPreviewingNotchSize = false

        let freshSettings = AppSettings()
        settings = freshSettings
        collections = UserProfile.developer.defaultCollections

        do {
            try storage.wipeAllData()
        } catch {
            reportError("Could not delete all local files: \(error.localizedDescription)")
        }

        SecretVault.shared.resetKey()

        if LaunchAtLoginManager.shared.isBundledApp && LaunchAtLoginManager.shared.isEnabled {
            LaunchAtLoginManager.shared.setEnabled(false)
        }

        onShortcutsChanged?(
            freshSettings.quickPopupShortcut,
            freshSettings.workspaceShortcut,
            freshSettings.polishTextShortcut
        )
        refreshStorageUsage()
        showToast("Factory reset complete")
    }

    public func saveSnippet(title: String, content: String, collectionID: UUID? = nil) {
        let detected = ClipboardIntelligence.detect(content)
        let item = ClipboardItem(
            content: content,
            kind: detected.kind,
            language: detected.language,
            sourceApp: "NotchVault",
            isPinned: true,
            collectionID: collectionID,
            isSnippet: true,
            snippetTitle: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : title
        )
        insertItem(item)
        showToast("Saved snippet")
    }

    // MARK: - Collections
    public func deleteCollection(_ collection: ClipboardCollection) {
        withAnimation(NotchVaultMotion.crisp) {
            collections.removeAll { $0.id == collection.id }
            for i in items.indices where items[i].collectionID == collection.id {
                items[i].collectionID = nil
            }
        }
        storage.saveCollections(collections)
        storage.saveHistory(items)
        showToast("Deleted collection")
    }

    public func assignItem(_ item: ClipboardItem, to collectionID: UUID?) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].collectionID = collectionID
        storage.saveHistory(items)
        if let cid = collectionID, let col = collections.first(where: { $0.id == cid }) {
            showToast("Added to \(col.name)")
        } else {
            showToast("Removed from collection")
        }
    }

    // MARK: - Settings & Export
    public func updateSettings(_ block: (inout AppSettings) -> Void) {
        let oldQuick = settings.quickPopupShortcut
        let oldWorkspace = settings.workspaceShortcut
        let oldPolish = settings.polishTextShortcut
        let oldPolishLanguage = settings.textPolishLanguage
        block(&settings)
        settings.quickPopupShortcutDisplay = settings.quickPopupShortcut.displayString
        settings.workspaceShortcutDisplay = settings.workspaceShortcut.displayString
        settings.polishTextShortcutDisplay = settings.polishTextShortcut.displayString
        storage.saveSettings(settings)
        if oldPolishLanguage != settings.textPolishLanguage {
            activePolishRequestID = nil
            var clearedAny = false
            for i in items.indices where items[i].polishedContent != nil {
                items[i].polishedContent = nil
                clearedAny = true
            }
            if clearedAny {
                storage.saveHistory(items)
            }
            if polishBanner?.mode == .working || polishBanner?.mode == .suggestion {
                dismissPolishBanner()
            }
        }
        if oldQuick != settings.quickPopupShortcut
            || oldWorkspace != settings.workspaceShortcut
            || oldPolish != settings.polishTextShortcut {
            onShortcutsChanged?(
                settings.quickPopupShortcut,
                settings.workspaceShortcut,
                settings.polishTextShortcut
            )
        }
    }

    public func toggleMonitoring() {
        updateSettings { $0.isMonitoringPaused.toggle() }
        showToast(settings.isMonitoringPaused ? "Monitoring paused" : "Monitoring resumed")
    }

    public func addExcludedBundleID(_ bundleID: String) {
        let cleaned = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !settings.excludedBundleIDs.contains(cleaned) else { return }
        updateSettings { $0.excludedBundleIDs.append(cleaned) }
        showToast("Excluded \(cleaned)")
    }

    public func removeExcludedBundleID(_ bundleID: String) {
        updateSettings { $0.excludedBundleIDs.removeAll { $0 == bundleID } }
    }

    public func exportHistory() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "notchvault-history.json"
        if panel.runModal() == .OK, let url = panel.url {
            guard let data = storage.exportHistoryJSON(items) else {
                reportError("Could not encode clipboard history for export")
                return
            }
            do {
                try data.write(to: url, options: .atomic)
                showToast("Exported \(items.count) items")
            } catch {
                reportError("Export failed: \(error.localizedDescription)")
            }
        }
    }

    public func moveSelection(delta: Int, in list: [ClipboardItem]? = nil) {
        let active = list ?? filteredItems
        guard !active.isEmpty else { return }
        if let current = selectedItemID, let idx = active.firstIndex(where: { $0.id == current }) {
            let next = max(0, min(active.count - 1, idx + delta))
            selectedItemID = active[next].id
        } else {
            selectedItemID = active.first?.id
        }
    }

    private func applyRetentionAndLimit() {
        let pinned = items.filter(\.isPinned)
        var unpinned = items.filter { !$0.isPinned }
        if settings.retentionDays > 0 {
            let cutoff = Calendar.current.date(byAdding: .day, value: -settings.retentionDays, to: Date()) ?? .distantPast
            unpinned = unpinned.filter { $0.timestamp >= cutoff }
        }
        if settings.historyLimit > 0, unpinned.count > settings.historyLimit {
            unpinned = Array(unpinned.prefix(settings.historyLimit))
        }
        items = (pinned + unpinned).sorted { $0.timestamp > $1.timestamp }
    }

    public func showToast(_ message: String) {
        withAnimation(NotchVaultMotion.crisp) {
            toastMessage = message
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if self.toastMessage == message {
                withAnimation(NotchVaultMotion.crisp) {
                    self.toastMessage = nil
                }
            }
        }
    }
}
