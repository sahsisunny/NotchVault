import Foundation

public struct ResolvedClipboardSource: Equatable, Sendable {
    public let sourceApp: String?
    public let sourceBundleID: String?
    public let isRemote: Bool
    public let isMobile: Bool
    public let extraTags: [String]

    public init(
        sourceApp: String?,
        sourceBundleID: String?,
        isRemote: Bool,
        isMobile: Bool,
        extraTags: [String]
    ) {
        self.sourceApp = sourceApp
        self.sourceBundleID = sourceBundleID
        self.isRemote = isRemote
        self.isMobile = isMobile
        self.extraTags = extraTags
    }
}

/// Resolves clipboard origin accurately across local macOS copies and Apple Universal Clipboard
/// (Handoff) copies from iPhone, iPad, or another nearby Mac.
///
/// Note on macOS privacy boundaries: Apple intentionally strips the remote iOS/iPadOS source app
/// name and device model from Universal Clipboard by default, exposing only
/// `com.apple.is-remote-clipboard`. When an app or pasteboard also provides
/// `org.nspasteboard.source` or an app-specific UTI, we resolve that app name; otherwise we
/// attribute the item to `"Universal Clipboard"` / `"iPhone / iPad"` instead of falsely using
/// the Mac's frontmost active window.
public enum ClipboardSourceResolver {
    public static let remoteClipboardType = "com.apple.is-remote-clipboard"
    public static let sourceBundleIDType = "org.nspasteboard.source"
    public static let handoffTag = "Handoff"
    public static let mobileTag = "Mobile"

    private struct KnownApp {
        let prefix: String
        let displayName: String
        let isMobile: Bool
    }

    private static let knownApps: [KnownApp] = [
        // Apple iOS / iPadOS system apps
        KnownApp(prefix: "com.apple.mobilesafari", displayName: "Safari", isMobile: true),
        KnownApp(prefix: "com.apple.MobileSMS", displayName: "Messages", isMobile: true),
        KnownApp(prefix: "com.apple.mobilenotes", displayName: "Notes", isMobile: true),
        KnownApp(prefix: "com.apple.mobilemail", displayName: "Mail", isMobile: true),
        KnownApp(prefix: "com.apple.mobileslideshow", displayName: "Photos", isMobile: true),
        KnownApp(prefix: "com.apple.DocumentsApp", displayName: "Files", isMobile: true),
        KnownApp(prefix: "com.apple.mobilecal", displayName: "Calendar", isMobile: true),
        KnownApp(prefix: "com.apple.reminders", displayName: "Reminders", isMobile: true),
        KnownApp(prefix: "com.apple.AppStore", displayName: "App Store", isMobile: true),
        KnownApp(prefix: "com.apple.Maps", displayName: "Maps", isMobile: true),

        // Popular cross-platform & iOS apps that emit recognizable bundle IDs or UTIs
        KnownApp(prefix: "net.whatsapp.WhatsApp", displayName: "WhatsApp", isMobile: true),
        KnownApp(prefix: "com.burbn.instagram", displayName: "Instagram", isMobile: true),
        KnownApp(prefix: "ph.telegra.Telegraph", displayName: "Telegram", isMobile: true),
        KnownApp(prefix: "com.atebits.Tweetie2", displayName: "X", isMobile: true),
        KnownApp(prefix: "com.reddit.Reddit", displayName: "Reddit", isMobile: true),
        KnownApp(prefix: "com.google.chrome.ios", displayName: "Chrome", isMobile: true),
        KnownApp(prefix: "com.google.ios.youtube", displayName: "YouTube", isMobile: true),
        KnownApp(prefix: "com.google.Gmail", displayName: "Gmail", isMobile: true),
        KnownApp(prefix: "com.google.Drive", displayName: "Google Drive", isMobile: true),
        KnownApp(prefix: "com.tinyspeck.chatlyio", displayName: "Slack", isMobile: true),
        KnownApp(prefix: "com.hammerandchisel.discord", displayName: "Discord", isMobile: true),
        KnownApp(prefix: "com.openai.chat", displayName: "ChatGPT", isMobile: true),
        KnownApp(prefix: "com.anthropic.claude", displayName: "Claude", isMobile: true),
        KnownApp(prefix: "notion.id", displayName: "Notion", isMobile: true),
        KnownApp(prefix: "com.microsoft.Office.Outlook", displayName: "Outlook", isMobile: true),
        KnownApp(prefix: "com.linkedin.LinkedIn", displayName: "LinkedIn", isMobile: true),
        KnownApp(prefix: "com.spotify.client", displayName: "Spotify", isMobile: true),
    ]

    public static func resolve(
        pasteboardTypes: [String],
        explicitSourceBundleID: String?,
        frontmostAppName: String?,
        frontmostBundleID: String?,
        appNameLookup: ((String) -> String?)? = nil
    ) -> ResolvedClipboardSource {
        let lowerTypes = pasteboardTypes.map { $0.lowercased() }
        let isRemote = lowerTypes.contains { type in
            type == remoteClipboardType ||
            type.contains("remote-clipboard") ||
            type.contains("continuitypasteboard") ||
            type.contains("handoff.pasteboard")
        }

        let cleanedExplicit = explicitSourceBundleID?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let explicit = (cleanedExplicit?.isEmpty == false) ? cleanedExplicit : nil

        if isRemote {
            // Priority 1: Explicit source bundle ID (`org.nspasteboard.source`)
            if let explicit {
                if let known = matchKnownApp(identifier: explicit) {
                    return remoteResult(
                        appName: known.displayName,
                        bundleID: explicit,
                        isMobile: known.isMobile
                    )
                }
                if let lookedUp = appNameLookup?(explicit)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !lookedUp.isEmpty {
                    let isMobile = hasMobileMarker(in: lowerTypes) || hasMobileBundleMarker(explicit)
                    return remoteResult(
                        appName: lookedUp,
                        bundleID: explicit,
                        isMobile: isMobile
                    )
                }
                let fallbackName = humanizeBundleID(explicit)
                let isMobile = hasMobileMarker(in: lowerTypes) || hasMobileBundleMarker(explicit)
                return remoteResult(
                    appName: fallbackName,
                    bundleID: explicit,
                    isMobile: isMobile
                )
            }

            // Priority 2: Recognizable app UTI embedded in pasteboard types
            if let matched = matchKnownApp(in: pasteboardTypes) {
                return remoteResult(
                    appName: matched.app.displayName,
                    bundleID: matched.app.prefix,
                    isMobile: matched.app.isMobile
                )
            }

            // Priority 3: Generic mobile marker vs generic Universal Clipboard (never Mac frontmost app)
            if hasMobileMarker(in: lowerTypes) {
                return ResolvedClipboardSource(
                    sourceApp: "iPhone / iPad",
                    sourceBundleID: remoteClipboardType,
                    isRemote: true,
                    isMobile: true,
                    extraTags: [handoffTag, mobileTag]
                )
            }

            return ResolvedClipboardSource(
                sourceApp: "Universal Clipboard",
                sourceBundleID: remoteClipboardType,
                isRemote: true,
                isMobile: false,
                extraTags: [handoffTag]
            )
        }

        // Local copy on this Mac
        if let explicit {
            if let frontmostBundleID,
               explicit.caseInsensitiveCompare(frontmostBundleID) == .orderedSame {
                return ResolvedClipboardSource(
                    sourceApp: frontmostAppName,
                    sourceBundleID: frontmostBundleID,
                    isRemote: false,
                    isMobile: false,
                    extraTags: []
                )
            }
            if let lookedUp = appNameLookup?(explicit)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !lookedUp.isEmpty {
                return ResolvedClipboardSource(
                    sourceApp: lookedUp,
                    sourceBundleID: explicit,
                    isRemote: false,
                    isMobile: false,
                    extraTags: []
                )
            }
            if let known = matchKnownApp(identifier: explicit) {
                return ResolvedClipboardSource(
                    sourceApp: known.displayName,
                    sourceBundleID: explicit,
                    isRemote: false,
                    isMobile: false,
                    extraTags: []
                )
            }
            return ResolvedClipboardSource(
                sourceApp: humanizeBundleID(explicit),
                sourceBundleID: explicit,
                isRemote: false,
                isMobile: false,
                extraTags: []
            )
        }

        return ResolvedClipboardSource(
            sourceApp: frontmostAppName,
            sourceBundleID: frontmostBundleID,
            isRemote: false,
            isMobile: false,
            extraTags: []
        )
    }

    /// Returns true if an already-saved clipboard item originated from Universal Clipboard / Handoff.
    public static func isRemote(item: ClipboardItem) -> Bool {
        if item.sourceBundleID?.caseInsensitiveCompare(remoteClipboardType) == .orderedSame {
            return true
        }
        if item.allTags.contains(where: { $0.caseInsensitiveCompare(handoffTag) == .orderedSame }) {
            return true
        }
        if let app = item.sourceApp {
            return app.localizedCaseInsensitiveContains("Universal Clipboard")
                || app.localizedCaseInsensitiveContains("iPhone / iPad")
                || app.localizedCaseInsensitiveContains("iPhone/iPad")
                || app.localizedCaseInsensitiveContains("· Handoff")
        }
        return false
    }

    /// Returns true if an item carries mobile device attribution metadata.
    public static func isMobile(item: ClipboardItem) -> Bool {
        if item.allTags.contains(where: { $0.caseInsensitiveCompare(mobileTag) == .orderedSame }) {
            return true
        }
        if let app = item.sourceApp {
            return app.localizedCaseInsensitiveContains("iPhone")
                || app.localizedCaseInsensitiveContains("iPad")
        }
        return false
    }

    /// SF Symbol representing remote/mobile origin, or `nil` for regular local Mac copies.
    public static func symbolName(for item: ClipboardItem) -> String? {
        if isMobile(item: item) { return "iphone" }
        if isRemote(item: item) { return "laptopcomputer.and.iphone" }
        return nil
    }

    private static func remoteResult(
        appName: String,
        bundleID: String,
        isMobile: Bool
    ) -> ResolvedClipboardSource {
        let suffix = isMobile ? "iPhone/iPad" : "Handoff"
        let tags = isMobile ? [handoffTag, mobileTag] : [handoffTag]
        return ResolvedClipboardSource(
            sourceApp: "\(appName) · \(suffix)",
            sourceBundleID: bundleID,
            isRemote: true,
            isMobile: isMobile,
            extraTags: tags
        )
    }

    private static func matchKnownApp(identifier: String) -> KnownApp? {
        let lower = identifier.lowercased()
        return knownApps.first { app in
            let prefix = app.prefix.lowercased()
            return lower == prefix || lower.hasPrefix(prefix + ".")
        }
    }

    private static func matchKnownApp(in pasteboardTypes: [String]) -> (app: KnownApp, rawType: String)? {
        for rawType in pasteboardTypes {
            if let app = matchKnownApp(identifier: rawType) {
                return (app, rawType)
            }
        }
        return nil
    }

    private static func hasMobileMarker(in lowerTypes: [String]) -> Bool {
        lowerTypes.contains { type in
            type.hasPrefix("com.apple.mobile")
                || type.hasPrefix("com.apple.uikit")
                || type.contains(".ios.")
                || type.contains("com.apple.iphone")
                || type.contains("com.apple.ipad")
        }
    }

    private static func hasMobileBundleMarker(_ bundleID: String) -> Bool {
        let lower = bundleID.lowercased()
        return lower.hasPrefix("com.apple.mobile")
            || lower.contains(".ios.")
            || lower.hasSuffix(".ios")
    }

    private static func humanizeBundleID(_ bundleID: String) -> String {
        let segments = bundleID.split(separator: ".").map(String.init)
        guard let last = segments.last, !last.isEmpty else {
            return bundleID
        }
        return last
    }
}
