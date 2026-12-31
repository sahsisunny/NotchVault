import Foundation

public enum ContentFilterGroup: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case code = "Code"
    case data = "Data"
    case web = "Web"
    case media = "Media"
    case system = "System"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .data: return "curlybraces"
        case .web: return "globe"
        case .media: return "photo.on.rectangle"
        case .system: return "terminal"
        }
    }
}

public enum ContentKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case plainText = "Plain Text"
    case code = "Code"
    case json = "JSON"
    case xml = "XML"
    case html = "HTML"
    case css = "CSS"
    case sql = "SQL"
    case url = "URL"
    case email = "Email"
    case phone = "Phone"
    case uuid = "UUID"
    case jwt = "JWT"
    case base64 = "Base64"
    case timestamp = "Timestamp"
    case hexColor = "Color"
    case shell = "Shell"
    case markdown = "Markdown"
    case image = "Image"
    case fileReference = "File"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .plainText: return "doc.plaintext"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .json: return "curlybraces"
        case .xml: return "chevron.left.slash.chevron.right"
        case .html: return "globe"
        case .css: return "paintbrush"
        case .sql: return "cylinder.split.1x2"
        case .url: return "link"
        case .email: return "envelope"
        case .phone: return "phone"
        case .uuid: return "number.square"
        case .jwt: return "key.viewfinder"
        case .base64: return "lock.doc"
        case .timestamp: return "clock"
        case .hexColor: return "paintpalette"
        case .shell: return "terminal"
        case .markdown: return "text.badge.checkmark"
        case .image: return "photo"
        case .fileReference: return "doc.fill"
        }
    }

    public var shortLabel: String {
        switch self {
        case .plainText: return "TEXT"
        case .code: return "CODE"
        case .json: return "JSON"
        case .xml: return "XML"
        case .html: return "HTML"
        case .css: return "CSS"
        case .sql: return "SQL"
        case .url: return "URL"
        case .email: return "EMAIL"
        case .phone: return "PHONE"
        case .uuid: return "UUID"
        case .jwt: return "JWT"
        case .base64: return "B64"
        case .timestamp: return "TIME"
        case .hexColor: return "COLOR"
        case .shell: return "SHELL"
        case .markdown: return "MD"
        case .image: return "IMG"
        case .fileReference: return "FILE"
        }
    }

    public var filterGroup: ContentFilterGroup {
        switch self {
        case .code, .html, .css, .markdown, .shell:
            return .code
        case .json, .xml, .sql, .jwt, .base64, .uuid, .timestamp:
            return .data
        case .url, .email, .phone:
            return .web
        case .image, .hexColor:
            return .media
        case .fileReference, .plainText:
            return .system
        }
    }
}

public struct ClipboardItem: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var content: String
    public var kind: ContentKind
    public var language: String?
    public var timestamp: Date
    public var sourceApp: String?
    public var sourceBundleID: String?
    public var isPinned: Bool
    public var isSensitive: Bool
    public var sensitiveReason: String?
    public var collectionID: UUID?
    public var imageFileName: String?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var filePaths: [String]?
    public var characterCount: Int
    public var isSnippet: Bool
    public var snippetTitle: String?
    public var copyCount: Int?
    public var tags: [String]?
    public var isEncrypted: Bool?
    public var maskedPreview: String?
    public var originalContent: String?
    public var polishedContent: String?
    public var expiresAt: Date?

    public init(
        id: UUID = UUID(),
        content: String,
        kind: ContentKind = .plainText,
        language: String? = nil,
        timestamp: Date = Date(),
        sourceApp: String? = nil,
        sourceBundleID: String? = nil,
        isPinned: Bool = false,
        isSensitive: Bool = false,
        sensitiveReason: String? = nil,
        collectionID: UUID? = nil,
        imageFileName: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        filePaths: [String]? = nil,
        isSnippet: Bool = false,
        snippetTitle: String? = nil,
        copyCount: Int? = 0,
        tags: [String]? = nil,
        isEncrypted: Bool? = nil,
        maskedPreview: String? = nil,
        originalContent: String? = nil,
        polishedContent: String? = nil,
        expiresAt: Date? = nil
    ) {
        self.id = id
        self.content = content
        self.kind = kind
        self.language = language
        self.timestamp = timestamp
        self.sourceApp = sourceApp
        self.sourceBundleID = sourceBundleID
        self.isPinned = isPinned
        self.isSensitive = isSensitive
        self.sensitiveReason = sensitiveReason
        self.collectionID = collectionID
        self.imageFileName = imageFileName
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.filePaths = filePaths
        self.characterCount = content.count
        self.isSnippet = isSnippet
        self.snippetTitle = snippetTitle
        self.copyCount = copyCount
        self.tags = tags
        self.isEncrypted = isEncrypted
        self.maskedPreview = maskedPreview
        self.originalContent = originalContent
        self.polishedContent = polishedContent
        self.expiresAt = expiresAt
    }

    public var isVaultSecret: Bool {
        isEncrypted == true
    }

    public var isBurnClip: Bool {
        expiresAt != nil
    }

    public func isExpired(relativeTo now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now
    }

    public func remainingBurnSeconds(relativeTo now: Date = Date()) -> Int? {
        guard let expiresAt else { return nil }
        return max(0, Int(ceil(expiresAt.timeIntervalSince(now))))
    }

    public func burnCountdownLabel(relativeTo now: Date = Date()) -> String? {
        guard let remaining = remainingBurnSeconds(relativeTo: now) else { return nil }
        return NotchQuickTransforms.formatCountdown(seconds: remaining)
    }

    public var hasPolishSuggestion: Bool {
        guard !isVaultSecret, let polishedContent, !polishedContent.isEmpty else { return false }
        return polishedContent != content
    }

    public var canRevertPolish: Bool {
        guard !isVaultSecret, let originalContent, !originalContent.isEmpty else { return false }
        return originalContent != content
    }

    public var allTags: [String] {
        tags ?? []
    }

    public var preview: String {
        if isVaultSecret {
            return maskedPreview ?? "••••••••••••"
        }
        if kind == .image {
            if let w = imageWidth, let h = imageHeight {
                return "Image · \(w)×\(h) px"
            }
            return imageFileName ?? "Copied Image"
        }
        if kind == .fileReference, let filePaths, !filePaths.isEmpty {
            if filePaths.count == 1 {
                return URL(fileURLWithPath: filePaths[0]).lastPathComponent
            }
            let first = URL(fileURLWithPath: filePaths[0]).lastPathComponent
            return "\(first) + \(filePaths.count - 1) more"
        }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "(Empty)"
        }
        let singleLine = trimmed
            .replacingOccurrences(of: "\n", with: " ↵ ")
            .replacingOccurrences(of: "\t", with: " ")
        if singleLine.count > 180 {
            return String(singleLine.prefix(180)) + "…"
        }
        return singleLine
    }

    public var lineCount: Int {
        guard !content.isEmpty else { return 0 }
        return content.components(separatedBy: .newlines).count
    }

    public var displayTitle: String {
        if let snippetTitle, !snippetTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return snippetTitle
        }
        return preview
    }

    /// Static snapshot relative label (never spawns a ticking 1-second SwiftUI timer).
    public func relativeTimeLabel(relativeTo now: Date = Date()) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(timestamp)))
        if seconds < 60 { return "Just now" }
        let minutes = seconds / 60
        if minutes == 1 { return "1 min ago" }
        if minutes < 60 { return "\(minutes) mins ago" }
        let hours = minutes / 60
        if hours == 1 { return "1 hr ago" }
        if hours < 24 { return "\(hours) hrs ago" }
        let days = hours / 24
        if days == 1 { return "Yesterday" }
        if days < 7 { return "\(days) days ago" }
        return timestamp.formatted(date: .abbreviated, time: .omitted)
    }
}

public struct ClipboardCollection: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var icon: String
    public var colorHex: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        icon: String = "folder.fill",
        colorHex: String = "#0A84FF",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.createdAt = createdAt
    }

    public static let defaults: [ClipboardCollection] = UserProfile.developer.defaultCollections

    public static let sharedCollections: [ClipboardCollection] = [
        ClipboardCollection(name: "Images & Media", icon: "photo.fill", colorHex: "#FF375F"),
        ClipboardCollection(name: "Files & Documents", icon: "doc.text.fill", colorHex: "#BF5AF2"),
        ClipboardCollection(name: "Links & URLs", icon: "link", colorHex: "#5AC8FA")
    ]

    public static let otherCollection = ClipboardCollection(name: "Other", icon: "tray.fill", colorHex: "#8E8E93")

    public static let catalogSections: [CollectionCatalogSection] = [
        CollectionCatalogSection(id: "shared", title: "Shared", profile: nil, collections: sharedCollections),
        CollectionCatalogSection(id: "developer", title: "Developer", profile: .developer, collections: UserProfile.developer.profileSpecificCollections),
        CollectionCatalogSection(id: "designer", title: "Designer", profile: .designer, collections: UserProfile.designer.profileSpecificCollections),
        CollectionCatalogSection(id: "student", title: "Student", profile: .student, collections: UserProfile.student.profileSpecificCollections),
        CollectionCatalogSection(id: "general", title: "General", profile: .general, collections: UserProfile.general.profileSpecificCollections),
        CollectionCatalogSection(id: "fallback", title: "Fallback", profile: nil, collections: [otherCollection])
    ]

    public static let allCatalogCollections: [ClipboardCollection] = catalogSections.flatMap(\.collections)

    public static func recommendedNames(for profile: UserProfile) -> Set<String> {
        Set(profile.defaultCollections.map { $0.name.lowercased() })
    }

    /// Legacy collection names from earlier versions that are cleanly migrated on launch.
    public static let legacyDefaultNames: Set<String> = [
        "api responses", "git commands", "database queries", "react & ui",
        "docker & ops", "documents", "study notes", "research & links",
        "colors & styles", "ui references", "quick notes", "links", "react"
    ]
}

public struct CollectionCatalogSection: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let profile: UserProfile?
    public let collections: [ClipboardCollection]

    public init(id: String, title: String, profile: UserProfile?, collections: [ClipboardCollection]) {
        self.id = id
        self.title = title
        self.profile = profile
        self.collections = collections
    }
}

public enum UserProfile: String, Codable, CaseIterable, Identifiable, Sendable {
    case developer = "Developer"
    case student = "Student"
    case designer = "Designer"
    case general = "General"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .student: return "graduationcap.fill"
        case .designer: return "paintpalette.fill"
        case .general: return "person.crop.circle.fill"
        }
    }

    public var subtitle: String {
        switch self {
        case .developer: return "Code, JSON, JWT, SQL & API collections"
        case .student: return "Study notes, PDFs, research links & AI summaries"
        case .designer: return "Colors, images, screenshots & UI references"
        case .general: return "Simple history, files, links & quick notes"
        }
    }

    public var visibleFilterGroups: [ContentFilterGroup] {
        switch self {
        case .developer:
            return ContentFilterGroup.allCases
        case .student:
            return [.all, .web, .media, .system]
        case .designer:
            return [.all, .media, .web, .system]
        case .general:
            return [.all, .web, .media, .system]
        }
    }

    public var profileSpecificCollections: [ClipboardCollection] {
        switch self {
        case .developer:
            return [
                ClipboardCollection(name: "Code & Snippets", icon: "chevron.left.forwardslash.chevron.right", colorHex: "#5E5CE6"),
                ClipboardCollection(name: "API & Data", icon: "network", colorHex: "#0A84FF"),
                ClipboardCollection(name: "Queries & Database", icon: "cylinder.split.1x2", colorHex: "#30D158"),
                ClipboardCollection(name: "Terminal & Git", icon: "terminal.fill", colorHex: "#FF9F0A"),
                ClipboardCollection(name: "Config & Environment", icon: "gearshape.2.fill", colorHex: "#64D2FF"),
                ClipboardCollection(name: "Errors & Logs", icon: "exclamationmark.triangle.fill", colorHex: "#FF453A"),
                ClipboardCollection(name: "Docs & Notes", icon: "note.text", colorHex: "#AC8E68")
            ]
        case .designer:
            return [
                ClipboardCollection(name: "Colors & Tokens", icon: "paintpalette.fill", colorHex: "#FF375F"),
                ClipboardCollection(name: "Typography & Copy", icon: "textformat", colorHex: "#5E5CE6"),
                ClipboardCollection(name: "Specs & Layout", icon: "ruler.fill", colorHex: "#0A84FF"),
                ClipboardCollection(name: "Assets & Vector", icon: "scribble.variable", colorHex: "#30D158"),
                ClipboardCollection(name: "Prompts & Ideas", icon: "sparkles", colorHex: "#FF9F0A"),
                ClipboardCollection(name: "Accessibility Notes", icon: "accessibility", colorHex: "#64D2FF")
            ]
        case .student:
            return [
                ClipboardCollection(name: "Notes & Definitions", icon: "book.fill", colorHex: "#0A84FF"),
                ClipboardCollection(name: "Formulas & Equations", icon: "function", colorHex: "#5E5CE6"),
                ClipboardCollection(name: "Citations & References", icon: "quote.opening", colorHex: "#FF9F0A"),
                ClipboardCollection(name: "Writing & Drafts", icon: "pencil.line", colorHex: "#30D158"),
                ClipboardCollection(name: "Code & Lab Work", icon: "chevron.left.forwardslash.chevron.right", colorHex: "#64D2FF"),
                ClipboardCollection(name: "Study & Assignments", icon: "checklist", colorHex: "#BF5AF2")
            ]
        case .general:
            return [
                ClipboardCollection(name: "Messages & Email", icon: "envelope.fill", colorHex: "#0A84FF"),
                ClipboardCollection(name: "Addresses & Places", icon: "mappin.and.ellipse", colorHex: "#FF375F"),
                ClipboardCollection(name: "Contacts & Numbers", icon: "person.crop.circle.fill", colorHex: "#30D158"),
                ClipboardCollection(name: "Receipts & IDs", icon: "doc.plaintext.fill", colorHex: "#FF9F0A"),
                ClipboardCollection(name: "Travel & Bookings", icon: "airplane", colorHex: "#5E5CE6"),
                ClipboardCollection(name: "Notes & Quotes", icon: "note.text", colorHex: "#64D2FF")
            ]
        }
    }

    public var defaultCollections: [ClipboardCollection] {
        ClipboardCollection.sharedCollections + profileSpecificCollections + [ClipboardCollection.otherCollection]
    }
}

public enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

public enum TextPolishLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "System Language"

    // English variants (verified in Apple Intelligence `supportedLanguages`)
    case indianEnglish = "Indian English"
    case usEnglish = "US English"
    case ukEnglish = "UK English"
    case australianEnglish = "Australian English"

    // Hindi & Hinglish (best-effort on Apple Intelligence; `hi_IN` not yet officially listed)
    case hinglish = "Hinglish"
    case hindi = "Hindi"

    // Popular global languages (verified in Apple Intelligence `supportedLanguages`)
    case spanish = "Spanish"
    case french = "French"
    case german = "German"
    case italian = "Italian"
    case portuguese = "Portuguese"
    case dutch = "Dutch"
    case turkish = "Turkish"
    case vietnamese = "Vietnamese"
    case japanese = "Japanese"
    case korean = "Korean"
    case chineseSimplified = "Chinese (Simplified)"
    case chineseTraditional = "Chinese (Traditional)"
    case danish = "Danish"
    case norwegian = "Norwegian"
    case swedish = "Swedish"

    public var id: String { rawValue }

    public static let englishLanguages: [TextPolishLanguage] = [
        .indianEnglish, .usEnglish, .ukEnglish, .australianEnglish
    ]

    public static let indianLanguages: [TextPolishLanguage] = [
        .hinglish, .hindi
    ]

    public static let globalLanguages: [TextPolishLanguage] = [
        .spanish, .french, .german, .italian, .portuguese,
        .dutch, .turkish, .vietnamese, .japanese, .korean,
        .chineseSimplified, .chineseTraditional,
        .danish, .norwegian, .swedish
    ]

    /// All explicit languages users can pick manually (excluding `.system`).
    public static let selectableLanguages: [TextPolishLanguage] = englishLanguages + indianLanguages + globalLanguages

    /// True for options that run best-effort on Apple Intelligence (not yet in `supportedLanguages`).
    public var isBestEffort: Bool {
        self == .hinglish || self == .hindi
    }

    public var localeIdentifier: String {
        switch self {
        case .system: return resolved().localeIdentifier
        case .indianEnglish: return "en_IN"
        case .usEnglish: return "en_US"
        case .ukEnglish: return "en_GB"
        case .australianEnglish: return "en_AU"
        case .hinglish: return "en_IN"
        case .hindi: return "hi_IN"
        case .spanish: return "es_ES"
        case .french: return "fr_FR"
        case .german: return "de_DE"
        case .italian: return "it_IT"
        case .portuguese: return "pt_BR"
        case .dutch: return "nl_NL"
        case .turkish: return "tr_TR"
        case .vietnamese: return "vi_VN"
        case .japanese: return "ja_JP"
        case .korean: return "ko_KR"
        case .chineseSimplified: return "zh_CN"
        case .chineseTraditional: return "zh_TW"
        case .danish: return "da_DK"
        case .norwegian: return "nb_NO"
        case .swedish: return "sv_SE"
        }
    }

    public var shortCode: String {
        switch self {
        case .system: return resolved().shortCode
        case .indianEnglish: return "EN-IN"
        case .usEnglish: return "EN-US"
        case .ukEnglish: return "EN-GB"
        case .australianEnglish: return "EN-AU"
        case .hinglish: return "HI-EN"
        case .hindi: return "HI"
        case .spanish: return "ES"
        case .french: return "FR"
        case .german: return "DE"
        case .italian: return "IT"
        case .portuguese: return "PT"
        case .dutch: return "NL"
        case .turkish: return "TR"
        case .vietnamese: return "VI"
        case .japanese: return "JA"
        case .korean: return "KO"
        case .chineseSimplified: return "ZH-CN"
        case .chineseTraditional: return "ZH-TW"
        case .danish: return "DA"
        case .norwegian: return "NB"
        case .swedish: return "SV"
        }
    }

    /// Detects the best Apple Intelligence-supported language from macOS settings.
    public static func systemSuggested(
        preferredLanguageIdentifier: String? = Locale.preferredLanguages.first,
        locale: Locale = .current
    ) -> TextPolishLanguage {
        let normalized = (preferredLanguageIdentifier ?? locale.identifier)
            .replacingOccurrences(of: "_", with: "-")
            .lowercased()
        let parts = normalized.split(separator: "-").map(String.init)
        let languageCode = parts.first ?? ""
        let hasHant = parts.contains("hant")
        let regionFromTag = parts.dropFirst().first { $0.count == 2 }?.uppercased()
        let region = regionFromTag ?? locale.region?.identifier.uppercased()

        switch languageCode {
        case "en":
            switch region {
            case "US": return .usEnglish
            case "GB", "UK": return .ukEnglish
            case "AU": return .australianEnglish
            default: return .indianEnglish
            }
        case "hi": return .hindi
        case "es": return .spanish
        case "fr": return .french
        case "de": return .german
        case "it": return .italian
        case "pt": return .portuguese
        case "nl": return .dutch
        case "tr": return .turkish
        case "vi": return .vietnamese
        case "ja": return .japanese
        case "ko": return .korean
        case "zh":
            if hasHant || region == "TW" || region == "HK" || region == "MO" {
                return .chineseTraditional
            }
            return .chineseSimplified
        case "da": return .danish
        case "nb", "nn", "no": return .norwegian
        case "sv": return .swedish
        default:
            return .indianEnglish
        }
    }

    /// Resolves `.system` to the concrete Apple Intelligence-supported language.
    public func resolved(
        preferredLanguageIdentifier: String? = Locale.preferredLanguages.first,
        locale: Locale = .current
    ) -> TextPolishLanguage {
        if self == .system {
            return Self.systemSuggested(
                preferredLanguageIdentifier: preferredLanguageIdentifier,
                locale: locale
            )
        }
        return self
    }
}

public enum TextPolishMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case suggestOnCopy = "Suggest on Copy"
    case manualOnly = "Manual Only"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .suggestOnCopy:
            return "Keeps your original clipboard until you click Use & Copy. Hotkey always works."
        case .manualOnly:
            return "Polish only when you press the hotkey or click the Polish action."
        }
    }
}

public enum NotchQuickAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case copy = "Copy"
    case pin = "Pin"
    case smartTitle = "Fix Title"
    case polish = "Polish"
    case delete = "Delete"
    case moveToVault = "Vault"
    case open = "Open"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .copy: return "doc.on.doc"
        case .pin: return "pin"
        case .smartTitle: return "sparkles"
        case .polish: return "character.bubble"
        case .delete: return "trash"
        case .moveToVault: return "lock.shield"
        case .open: return "arrow.up.right.square"
        }
    }

    public var subtitle: String {
        switch self {
        case .copy: return "Copy clip"
        case .pin: return "Pin / unpin"
        case .smartTitle: return "AI smart title"
        case .polish: return "Polite rewrite"
        case .delete: return "Remove clip"
        case .moveToVault: return "Encrypt to Vault"
        case .open: return "Open or reveal"
        }
    }

    public static let defaults: [NotchQuickAction] = [.copy, .pin]
}

public enum NotchAppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case matchApp = "Match App"
    case light = "Light"
    case dark = "Dark"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .matchApp: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}

public enum NotchCopyAnimationStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "None"
    case auroraIngest = "Aurora Ingest"
    case contourPulse = "Contour Pulse"
    case shockwaveRipple = "Shockwave Ripple"
    case minimalSlide = "Minimal Slide"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .none: return "Instant banner, zero capture effects."
        case .auroraIngest: return "Magnetic comet streams & liquid aurora."
        case .contourPulse: return "Racing neon rim, sonar & sparkles."
        case .shockwaveRipple: return "Expanding concentric light ripples."
        case .minimalSlide: return "Clean hairline sheen, zero particles."
        }
    }

    public var systemImage: String {
        switch self {
        case .none: return "circle.slash"
        case .auroraIngest: return "sparkles"
        case .contourPulse: return "rays"
        case .shockwaveRipple: return "dot.radiowaves.left.and.right"
        case .minimalSlide: return "minus"
        }
    }
}

public enum NotchOpenAnimationStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "None"
    case fluidSpring = "Fluid Spring"
    case elasticBounce = "Elastic Bounce"
    case origamiUnfold = "Origami Unfold"
    case curtainReveal = "Curtain Reveal"
    case snappyCrisp = "Snappy Crisp"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .none: return "Instant open & close, zero motion."
        case .fluidSpring: return "Smooth Dynamic Island morph."
        case .elasticBounce: return "Lively rubbery overshoot pop."
        case .origamiUnfold: return "3D hinge unfold from top bezel."
        case .curtainReveal: return "Silky vertical drop-down curtain."
        case .snappyCrisp: return "Fast, taut utility glide."
        }
    }

    public var systemImage: String {
        switch self {
        case .none: return "circle.slash"
        case .fluidSpring: return "waveform.path"
        case .elasticBounce: return "circle.dotted"
        case .origamiUnfold: return "rectangle.3.group"
        case .curtainReveal: return "arrow.down.to.line"
        case .snappyCrisp: return "bolt.fill"
        }
    }
}

public enum DeleteAnimationStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "None"
    case fadeOut = "Fade Out"
    case particleVanish = "Particle Dust"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .none: return "Remove instantly with zero delay."
        case .fadeOut: return "Quick, calm opacity fade."
        case .particleVanish: return "Directional dust disintegration."
        }
    }

    public var systemImage: String {
        switch self {
        case .none: return "circle.slash"
        case .fadeOut: return "circle.lefthalf.filled"
        case .particleVanish: return "sparkles"
        }
    }
}

/// Portable representation of a global macOS hotkey binding (Carbon keyCode + modifier mask).
public struct ShortcutBinding: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    public var displayString: String

    // Standard Carbon HIToolbox modifier bitmasks (avoids importing Carbon inside NotchVaultCore).
    public static let cmdMask: UInt32 = 1 << 8      // cmdKey (256)
    public static let shiftMask: UInt32 = 1 << 9    // shiftKey (512)
    public static let optionMask: UInt32 = 1 << 11  // optionKey (2048)
    public static let controlMask: UInt32 = 1 << 12 // controlKey (4096)

    public static let defaultQuickPopup = ShortcutBinding(
        keyCode: 9, // kVK_ANSI_V
        carbonModifiers: cmdMask | shiftMask,
        displayString: "⌘⇧V"
    )

    public static let defaultWorkspace = ShortcutBinding(
        keyCode: 49, // kVK_Space
        carbonModifiers: cmdMask | shiftMask,
        displayString: "⌘⇧Space"
    )

    public static let defaultPolishText = ShortcutBinding(
        keyCode: 35, // kVK_ANSI_P
        carbonModifiers: cmdMask | shiftMask,
        displayString: "⌘⇧P"
    )

    public init(keyCode: UInt32, carbonModifiers: UInt32, displayString: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.displayString = displayString
    }

    public func conflicts(with other: ShortcutBinding) -> Bool {
        keyCode == other.keyCode && carbonModifiers == other.carbonModifiers
    }

    /// Detects common macOS system shortcuts that would disrupt standard editing or window switching.
    public var systemConflictWarning: String? {
        let m = carbonModifiers
        let onlyCmd = m == Self.cmdMask
        let cmdShift = m == (Self.cmdMask | Self.shiftMask)
        if onlyCmd {
            switch keyCode {
            case 8: return "Conflicts with Copy (⌘C)"
            case 9: return "Conflicts with Paste (⌘V)"
            case 7: return "Conflicts with Cut (⌘X)"
            case 6: return "Conflicts with Undo (⌘Z)"
            case 0: return "Conflicts with Select All (⌘A)"
            case 12: return "Conflicts with Quit (⌘Q)"
            case 13: return "Conflicts with Close Window (⌘W)"
            case 48: return "Conflicts with App Switcher (⌘Tab)"
            case 49: return "Conflicts with Spotlight (⌘Space)"
            default: break
            }
        }
        if cmdShift {
            switch keyCode {
            case 20: return "Conflicts with Screenshot (⌘⇧3)"
            case 21: return "Conflicts with Screenshot Selection (⌘⇧4)"
            case 23: return "Conflicts with Screenshot Toolbar (⌘⇧5)"
            default: break
            }
        }
        return nil
    }
}

public struct AppSettings: Codable, Sendable {
    public var historyLimit: Int
    public var retentionDays: Int
    public var isMonitoringPaused: Bool
    public var excludeSensitiveContent: Bool
    public var hideFromScreenSharing: Bool
    public var excludedBundleIDs: [String]
    public var showNotchPill: Bool
    public var showLiveCopyPulseInNotch: Bool
    public var expandNotchOnHover: Bool
    public var notchExpandedWidth: Double
    public var notchExpandedHeight: Double
    public var reduceMotionOverride: Bool
    public var hasCompletedOnboarding: Bool
    public var quickPopupShortcutDisplay: String
    public var workspaceShortcutDisplay: String
    public var polishTextShortcutDisplay: String
    public var quickPopupShortcut: ShortcutBinding
    public var workspaceShortcut: ShortcutBinding
    public var polishTextShortcut: ShortcutBinding
    public var showLineNumbersInPreview: Bool
    public var wrapCodeInPreview: Bool
    public var enableAppleIntelligence: Bool
    public var textPolishMode: TextPolishMode
    public var textPolishLanguage: TextPolishLanguage
    public var autoOrganizeCollections: Bool
    public var appearanceMode: AppearanceMode
    public var notchAppearanceMode: NotchAppearanceMode
    public var notchCopyAnimationStyle: NotchCopyAnimationStyle
    public var notchOpenAnimationStyle: NotchOpenAnimationStyle
    public var deleteAnimationStyle: DeleteAnimationStyle
    public var enableCopySounds: Bool
    public var soundVolume: Double
    public var notchQuickActions: [NotchQuickAction]
    public var followSystemLanguage: Bool
    public var userProfile: UserProfile
    public var storeSecretsInVault: Bool
    public var autoCheckUpdates: Bool
    public var autoInstallUpdates: Bool

    public init(
        historyLimit: Int = 500,
        retentionDays: Int = 30,
        isMonitoringPaused: Bool = false,
        excludeSensitiveContent: Bool = true,
        hideFromScreenSharing: Bool = true,
        excludedBundleIDs: [String] = [
            "com.1password.1password",
            "com.agilebits.onepassword7",
            "com.bitwarden.desktop",
            "com.apple.keychainaccess",
            "com.dashlane.dashlanephonefinal"
        ],
        showNotchPill: Bool = true,
        showLiveCopyPulseInNotch: Bool = true,
        expandNotchOnHover: Bool = false,
        notchExpandedWidth: Double = 468,
        notchExpandedHeight: Double = 316,
        reduceMotionOverride: Bool = false,
        hasCompletedOnboarding: Bool = false,
        quickPopupShortcutDisplay: String = "⌘⇧V",
        workspaceShortcutDisplay: String = "⌘⇧Space",
        polishTextShortcutDisplay: String = "⌘⇧P",
        quickPopupShortcut: ShortcutBinding = .defaultQuickPopup,
        workspaceShortcut: ShortcutBinding = .defaultWorkspace,
        polishTextShortcut: ShortcutBinding = .defaultPolishText,
        showLineNumbersInPreview: Bool = true,
        wrapCodeInPreview: Bool = true,
        enableAppleIntelligence: Bool = true,
        textPolishMode: TextPolishMode = .suggestOnCopy,
        textPolishLanguage: TextPolishLanguage = .system,
        autoOrganizeCollections: Bool = true,
        appearanceMode: AppearanceMode = .system,
        notchAppearanceMode: NotchAppearanceMode = .matchApp,
        notchCopyAnimationStyle: NotchCopyAnimationStyle = .none,
        notchOpenAnimationStyle: NotchOpenAnimationStyle = .none,
        deleteAnimationStyle: DeleteAnimationStyle = .none,
        enableCopySounds: Bool = false,
        soundVolume: Double = 0.45,
        notchQuickActions: [NotchQuickAction] = NotchQuickAction.defaults,
        followSystemLanguage: Bool = true,
        userProfile: UserProfile = .developer,
        storeSecretsInVault: Bool = true,
        autoCheckUpdates: Bool = true,
        autoInstallUpdates: Bool = false
    ) {
        self.historyLimit = historyLimit
        self.retentionDays = retentionDays
        self.isMonitoringPaused = isMonitoringPaused
        self.excludeSensitiveContent = excludeSensitiveContent
        self.hideFromScreenSharing = hideFromScreenSharing
        self.excludedBundleIDs = excludedBundleIDs
        self.showNotchPill = showNotchPill
        self.showLiveCopyPulseInNotch = showLiveCopyPulseInNotch
        self.expandNotchOnHover = expandNotchOnHover
        self.notchExpandedWidth = notchExpandedWidth
        self.notchExpandedHeight = notchExpandedHeight
        self.reduceMotionOverride = reduceMotionOverride
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.quickPopupShortcutDisplay = quickPopupShortcutDisplay
        self.workspaceShortcutDisplay = workspaceShortcutDisplay
        self.polishTextShortcutDisplay = polishTextShortcutDisplay
        self.quickPopupShortcut = quickPopupShortcut
        self.workspaceShortcut = workspaceShortcut
        self.polishTextShortcut = polishTextShortcut
        self.showLineNumbersInPreview = showLineNumbersInPreview
        self.wrapCodeInPreview = wrapCodeInPreview
        self.enableAppleIntelligence = enableAppleIntelligence
        self.textPolishMode = textPolishMode
        self.textPolishLanguage = textPolishLanguage
        self.autoOrganizeCollections = autoOrganizeCollections
        self.appearanceMode = appearanceMode
        self.notchAppearanceMode = notchAppearanceMode
        self.notchCopyAnimationStyle = notchCopyAnimationStyle
        self.notchOpenAnimationStyle = notchOpenAnimationStyle
        self.deleteAnimationStyle = deleteAnimationStyle
        self.enableCopySounds = enableCopySounds
        self.soundVolume = soundVolume
        self.notchQuickActions = notchQuickActions
        self.followSystemLanguage = followSystemLanguage
        self.userProfile = userProfile
        self.storeSecretsInVault = storeSecretsInVault
        self.autoCheckUpdates = autoCheckUpdates
        self.autoInstallUpdates = autoInstallUpdates
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        historyLimit = try c.decodeIfPresent(Int.self, forKey: .historyLimit) ?? 500
        retentionDays = try c.decodeIfPresent(Int.self, forKey: .retentionDays) ?? 30
        isMonitoringPaused = try c.decodeIfPresent(Bool.self, forKey: .isMonitoringPaused) ?? false
        excludeSensitiveContent = try c.decodeIfPresent(Bool.self, forKey: .excludeSensitiveContent) ?? true
        hideFromScreenSharing = try c.decodeIfPresent(Bool.self, forKey: .hideFromScreenSharing) ?? true
        excludedBundleIDs = try c.decodeIfPresent([String].self, forKey: .excludedBundleIDs) ?? [
            "com.1password.1password",
            "com.agilebits.onepassword7",
            "com.bitwarden.desktop",
            "com.apple.keychainaccess",
            "com.dashlane.dashlanephonefinal"
        ]
        showNotchPill = try c.decodeIfPresent(Bool.self, forKey: .showNotchPill) ?? true
        showLiveCopyPulseInNotch = try c.decodeIfPresent(Bool.self, forKey: .showLiveCopyPulseInNotch) ?? true
        expandNotchOnHover = try c.decodeIfPresent(Bool.self, forKey: .expandNotchOnHover) ?? false
        notchExpandedWidth = try c.decodeIfPresent(Double.self, forKey: .notchExpandedWidth) ?? 468
        notchExpandedHeight = try c.decodeIfPresent(Double.self, forKey: .notchExpandedHeight) ?? 316
        reduceMotionOverride = try c.decodeIfPresent(Bool.self, forKey: .reduceMotionOverride) ?? false
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
        quickPopupShortcut = try c.decodeIfPresent(ShortcutBinding.self, forKey: .quickPopupShortcut) ?? .defaultQuickPopup
        workspaceShortcut = try c.decodeIfPresent(ShortcutBinding.self, forKey: .workspaceShortcut) ?? .defaultWorkspace
        polishTextShortcut = try c.decodeIfPresent(ShortcutBinding.self, forKey: .polishTextShortcut) ?? .defaultPolishText
        quickPopupShortcutDisplay = try c.decodeIfPresent(String.self, forKey: .quickPopupShortcutDisplay) ?? quickPopupShortcut.displayString
        workspaceShortcutDisplay = try c.decodeIfPresent(String.self, forKey: .workspaceShortcutDisplay) ?? workspaceShortcut.displayString
        polishTextShortcutDisplay = try c.decodeIfPresent(String.self, forKey: .polishTextShortcutDisplay) ?? polishTextShortcut.displayString
        showLineNumbersInPreview = try c.decodeIfPresent(Bool.self, forKey: .showLineNumbersInPreview) ?? true
        wrapCodeInPreview = try c.decodeIfPresent(Bool.self, forKey: .wrapCodeInPreview) ?? true
        enableAppleIntelligence = try c.decodeIfPresent(Bool.self, forKey: .enableAppleIntelligence) ?? true
        textPolishMode = try c.decodeIfPresent(TextPolishMode.self, forKey: .textPolishMode) ?? .suggestOnCopy
        if let rawLang = try c.decodeIfPresent(String.self, forKey: .textPolishLanguage),
           let parsedLang = TextPolishLanguage(rawValue: rawLang) {
            textPolishLanguage = parsedLang
        } else {
            textPolishLanguage = .system
        }
        autoOrganizeCollections = try c.decodeIfPresent(Bool.self, forKey: .autoOrganizeCollections) ?? true
        appearanceMode = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? .system
        notchAppearanceMode = try c.decodeIfPresent(NotchAppearanceMode.self, forKey: .notchAppearanceMode) ?? .matchApp
        notchCopyAnimationStyle = try c.decodeIfPresent(NotchCopyAnimationStyle.self, forKey: .notchCopyAnimationStyle) ?? .none
        notchOpenAnimationStyle = try c.decodeIfPresent(NotchOpenAnimationStyle.self, forKey: .notchOpenAnimationStyle) ?? .none
        deleteAnimationStyle = try c.decodeIfPresent(DeleteAnimationStyle.self, forKey: .deleteAnimationStyle) ?? .none
        enableCopySounds = try c.decodeIfPresent(Bool.self, forKey: .enableCopySounds) ?? false
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? 0.45
        notchQuickActions = try c.decodeIfPresent([NotchQuickAction].self, forKey: .notchQuickActions) ?? NotchQuickAction.defaults
        followSystemLanguage = try c.decodeIfPresent(Bool.self, forKey: .followSystemLanguage) ?? true
        userProfile = try c.decodeIfPresent(UserProfile.self, forKey: .userProfile) ?? .developer
        storeSecretsInVault = try c.decodeIfPresent(Bool.self, forKey: .storeSecretsInVault) ?? true
        autoCheckUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckUpdates) ?? true
        autoInstallUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoInstallUpdates) ?? false
    }
}
