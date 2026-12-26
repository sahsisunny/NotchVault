import Foundation

public struct SemanticVersion: Comparable, Equatable, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: [String]

    public init?(_ raw: String) {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
            cleaned.removeFirst()
        }
        // Strip build metadata (+...)
        if let plusIdx = cleaned.firstIndex(of: "+") {
            cleaned = String(cleaned[..<plusIdx])
        }
        let preParts = cleaned.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreParts = preParts[0].split(separator: ".", omittingEmptySubsequences: false)
        guard !coreParts.isEmpty, coreParts.count <= 3 else { return nil }

        let nums = coreParts.compactMap { Int($0) }
        guard nums.count == coreParts.count, nums.allSatisfy({ $0 >= 0 }) else { return nil }

        self.major = nums[0]
        self.minor = nums.count > 1 ? nums[1] : 0
        self.patch = nums.count > 2 ? nums[2] : 0
        if preParts.count == 2, !preParts[1].isEmpty {
            self.prerelease = preParts[1].split(separator: ".").map(String.init)
        } else {
            self.prerelease = []
        }
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        // Release version (empty prerelease) is newer than any prerelease of the same core version.
        if lhs.prerelease.isEmpty && rhs.prerelease.isEmpty { return false }
        if lhs.prerelease.isEmpty { return false }
        if rhs.prerelease.isEmpty { return true }

        let count = min(lhs.prerelease.count, rhs.prerelease.count)
        for i in 0..<count {
            let l = lhs.prerelease[i]
            let r = rhs.prerelease[i]
            if l == r { continue }
            if let li = Int(l), let ri = Int(r) {
                return li < ri
            }
            if Int(l) != nil { return true }
            if Int(r) != nil { return false }
            return l < r
        }
        return lhs.prerelease.count < rhs.prerelease.count
    }
}

public struct AppReleaseNoteGroup: Equatable, Sendable {
    public let title: String
    public let items: [String]

    public init(title: String, items: [String]) {
        self.title = title
        self.items = items
    }
}

public struct AppReleaseInfo: Equatable, Sendable {
    public let tagName: String
    public let version: String
    public let title: String
    public let notes: [String]
    public let noteGroups: [AppReleaseNoteGroup]
    public let publishedAt: Date?
    public let releaseURL: URL
    public let zipAssetName: String
    public let zipAssetURL: URL
    public let zipSizeBytes: Int64
    public let checksumURL: URL?

    public init(
        tagName: String,
        version: String,
        title: String,
        notes: [String],
        noteGroups: [AppReleaseNoteGroup] = [],
        publishedAt: Date?,
        releaseURL: URL,
        zipAssetName: String,
        zipAssetURL: URL,
        zipSizeBytes: Int64,
        checksumURL: URL?
    ) {
        self.tagName = tagName
        self.version = version
        self.title = title
        self.notes = notes
        self.noteGroups = noteGroups
        self.publishedAt = publishedAt
        self.releaseURL = releaseURL
        self.zipAssetName = zipAssetName
        self.zipAssetURL = zipAssetURL
        self.zipSizeBytes = zipSizeBytes
        self.checksumURL = checksumURL
    }
}

public enum AppUpdateLogic {
    public static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/sahsisunny/NotchVault/releases/latest")!
    public static let releasesPageURL = URL(string: "https://github.com/sahsisunny/NotchVault/releases")!

    private static let allowedAssetHosts: Set<String> = [
        "github.com",
        "api.github.com",
        "objects.githubusercontent.com",
        "release-assets.githubusercontent.com"
    ]

    public static func isAllowedUpdateURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased() else {
            return false
        }
        return allowedAssetHosts.contains(host)
    }

    public static func isNewerVersion(_ remote: String, than current: String) -> Bool {
        guard let remoteVer = SemanticVersion(remote),
              let currentVer = SemanticVersion(current) else {
            return false
        }
        return remoteVer > currentVer
    }

    public static func parseSHA256(forFileName fileName: String, from manifest: String) -> String? {
        for rawLine in manifest.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count >= 2 else { continue }
            let hash = String(parts[0]).lowercased()
            let candidateName = String(parts.last!).trimmingCharacters(in: CharacterSet(charactersIn: "*"))
            guard hash.count == 64,
                  hash.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) }),
                  candidateName == fileName else {
                continue
            }
            return hash
        }
        return nil
    }

    public static func parseReleaseNotes(from body: String?) -> [String] {
        parseReleaseNoteGroups(from: body).flatMap(\.items)
    }

    /// Converts GitHub Markdown release notes into clean, human-readable groups
    /// with no Markdown syntax, fenced code blocks, raw URLs, or checksum noise.
    public static func parseReleaseNoteGroups(from body: String?) -> [AppReleaseNoteGroup] {
        guard let body else { return [] }

        var inCodeBlock = false
        var currentTitle = "Highlights"
        var currentItems: [String] = []
        var groups: [AppReleaseNoteGroup] = []
        var seenItems = Set<String>()
        var totalCount = 0

        func flushCurrent() {
            if !currentItems.isEmpty {
                groups.append(AppReleaseNoteGroup(title: currentTitle, items: currentItems))
                currentItems = []
            }
        }

        for rawLine in body.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                continue
            }
            if inCodeBlock || trimmed.isEmpty { continue }

            let lower = trimmed.lowercased()
            if lower.contains("full changelog:") {
                break
            }

            // Handle Markdown headings cleanly and stop before Downloads / Installation boilerplate.
            if trimmed.hasPrefix("#") {
                let heading = trimmed.drop(while: { $0 == "#" || $0 == " " })
                let headingLower = heading.lowercased()
                if headingLower.contains("download")
                    || headingLower.contains("checksum")
                    || headingLower.contains("installation")
                    || headingLower.contains("install ") {
                    break
                }
                flushCurrent()
                currentTitle = humanReadableSectionTitle(String(heading))
                continue
            }

            // Only keep bullet/list entries, or short readable summary lines when no list exists yet.
            let isBullet = trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ")
                || trimmed.range(of: #"^\d+\.\s+"#, options: .regularExpression) != nil
            guard isBullet else { continue }

            let cleaned = humanizeReleaseLine(trimmed)
            guard !cleaned.isEmpty else { continue }
            let dedupeKey = cleaned.lowercased()
            guard seenItems.insert(dedupeKey).inserted else { continue }

            currentItems.append(cleaned)
            totalCount += 1
            if totalCount >= 16 { break }
        }

        flushCurrent()
        return groups
    }

    private static func humanReadableSectionTitle(_ raw: String) -> String {
        let stripped = stripMarkdown(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = stripped.lowercased()
        if lower == "added" || lower.contains("new feature") { return "New" }
        if lower == "fixed" || lower.contains("bug fix") { return "Fixed" }
        if lower == "changed" || lower == "improved" || lower == "enhancements" { return "Improved" }
        if lower == "removed" { return "Removed" }
        if lower == "security" { return "Security" }
        if lower.contains("what's changed") || lower.contains("whats changed") { return "Changes" }
        if lower.hasPrefix("notchvault ") { return "Highlights" }
        return stripped.isEmpty ? "Highlights" : stripped
    }

    private static func humanizeReleaseLine(_ rawLine: String) -> String {
        var text = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        // Remove leading bullet or numbered list marker.
        if let range = text.range(of: #"^(?:[-*•]|\d+\.)\s+"#, options: .regularExpression) {
            text.removeSubrange(range)
        }

        let rawLower = text.lowercased()
        if rawLower.contains("sha-256:") || rawLower.contains("sha256sums.txt")
            || rawLower.contains("xattr -dr") || rawLower.contains("com.apple.quarantine") {
            return ""
        }
        if rawLower.hasPrefix("ui:") && rawLower.contains("right-click") {
            return ""
        }
        if rawLower.hasPrefix("terminal:") {
            return ""
        }

        text = stripMarkdown(text)

        // Remove GitHub PR attribution suffixes ("by @user in https://..." / "by @user").
        if let range = text.range(of: #"\s+by\s+@[A-Za-z0-9-]+(?:\s+in\s+\S+)?\s*$"#, options: [.regularExpression, .caseInsensitive]) {
            text.removeSubrange(range)
        }
        // Remove trailing PR numbers like "(#12)" or standalone URLs.
        text = text.replacingOccurrences(of: #"\s*\(#\d+\)\s*$"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: #"https?://\S+"#, with: "", options: .regularExpression)
        // Remove conventional-commit prefixes like "feat(ui): " or "fix: ".
        text = text.replacingOccurrences(
            of: #"^(?:feat|fix|chore|refactor|perf|docs|style|ci|test)(?:\([^)]+\))?!?:\s*"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        // Skip bare shell/command lines.
        let lowerAfter = text.trimmingCharacters(in: .whitespaces).lowercased()
        if lowerAfter.hasPrefix("git ") || lowerAfter.hasPrefix("cd ") || lowerAfter.hasPrefix("./")
            || lowerAfter.hasPrefix("brew ") || lowerAfter.hasPrefix("xattr ") {
            return ""
        }

        // Collapse duplicate spaces and tidy trailing separators.
        text = text.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        text = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "—–-·")))
        guard !text.isEmpty else { return "" }

        // Capitalize first letter for polished readable prose.
        let first = text.prefix(1).uppercased()
        return first + text.dropFirst()
    }

    private static func stripMarkdown(_ input: String) -> String {
        var text = input
        // Markdown links: [Label](https://...) -> Label
        text = text.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)
        // Inline HTML tags
        text = text.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        // Emphasis / code / strikethrough markers
        for marker in ["**", "__", "~~", "`"] {
            text = text.replacingOccurrences(of: marker, with: "")
        }
        // Single-asterisk / underscore emphasis wrapping text (e.g. *word* or _word_)
        text = text.replacingOccurrences(of: #"\*([^*\n]+)\*"#, with: "$1", options: .regularExpression)
        text = text.replacingOccurrences(of: #"(?<!\w)_([^_\n]+)_(?!\w)"#, with: "$1", options: .regularExpression)
        // Escaped punctuation (e.g. \* \_ \` \#)
        text = text.replacingOccurrences(of: #"\\([_*`#])"#, with: "$1", options: .regularExpression)
        return text
    }

    public static func parseLatestRelease(jsonData: Data) -> AppReleaseInfo? {
        struct RawAsset: Decodable {
            let name: String
            let browser_download_url: String
            let size: Int64?
        }
        struct RawRelease: Decodable {
            let tag_name: String
            let name: String?
            let draft: Bool?
            let prerelease: Bool?
            let published_at: String?
            let html_url: String?
            let body: String?
            let assets: [RawAsset]?
        }

        guard let raw = try? JSONDecoder().decode(RawRelease.self, from: jsonData) else {
            return nil
        }
        if raw.draft == true || raw.prerelease == true {
            return nil
        }

        let tagName = raw.tag_name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tagName.isEmpty, SemanticVersion(tagName) != nil else { return nil }
        let version = tagName.hasPrefix("v") || tagName.hasPrefix("V") ? String(tagName.dropFirst()) : tagName

        let assets = raw.assets ?? []
        guard let zipAsset = assets.first(where: { $0.name.lowercased().hasSuffix(".zip") && $0.name.lowercased().contains("macos") })
            ?? assets.first(where: { $0.name.lowercased().hasSuffix(".zip") }),
              let zipURL = URL(string: zipAsset.browser_download_url),
              isAllowedUpdateURL(zipURL) else {
            return nil
        }

        let checksumURL: URL? = assets.first(where: { $0.name == "SHA256SUMS.txt" })
            .flatMap { URL(string: $0.browser_download_url) }
            .flatMap { isAllowedUpdateURL($0) ? $0 : nil }

        let releaseURL = raw.html_url
            .flatMap(URL.init(string:))
            .flatMap { isAllowedUpdateURL($0) ? $0 : nil }
            ?? releasesPageURL

        let publishedDate: Date? = raw.published_at.flatMap { str in
            let iso = ISO8601DateFormatter()
            return iso.date(from: str)
        }

        let noteGroups = parseReleaseNoteGroups(from: raw.body)
        return AppReleaseInfo(
            tagName: tagName,
            version: version,
            title: raw.name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? raw.name!.trimmingCharacters(in: .whitespacesAndNewlines)
                : "NotchVault \(tagName)",
            notes: noteGroups.flatMap(\.items),
            noteGroups: noteGroups,
            publishedAt: publishedDate,
            releaseURL: releaseURL,
            zipAssetName: zipAsset.name,
            zipAssetURL: zipURL,
            zipSizeBytes: zipAsset.size ?? 0,
            checksumURL: checksumURL
        )
    }
}
