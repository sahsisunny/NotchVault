import Foundation

public enum TrayItemKind: String, Codable, Sendable, CaseIterable {
    case file
    case image
    case text
    case url
}

public struct TrayItem: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var kind: TrayItemKind
    public var title: String
    public var textContent: String?
    public var filePath: String?
    public var imageFileName: String?
    public var byteSize: Int64?
    public var addedAt: Date

    public init(
        id: UUID = UUID(),
        kind: TrayItemKind,
        title: String,
        textContent: String? = nil,
        filePath: String? = nil,
        imageFileName: String? = nil,
        byteSize: Int64? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.textContent = textContent
        self.filePath = filePath
        self.imageFileName = imageFileName
        self.byteSize = byteSize
        self.addedAt = addedAt
    }

    public var fileExists: Bool {
        guard let filePath, !filePath.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: filePath)
    }

    public var subtitle: String {
        switch kind {
        case .file:
            if let byteSize {
                return ClipboardIntelligence.humanByteSize(byteSize)
            }
            if let filePath {
                let ext = URL(fileURLWithPath: filePath).pathExtension
                if !ext.isEmpty {
                    return "\(ext.uppercased()) file"
                }
            }
            return "File"
        case .image:
            if let meta = textContent?.trimmingCharacters(in: .whitespacesAndNewlines), !meta.isEmpty {
                return meta
            }
            if let byteSize {
                return ClipboardIntelligence.humanByteSize(byteSize)
            }
            return "Image"
        case .url:
            let candidate = textContent?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let candidate, let domain = ClipboardIntelligence.urlDomain(candidate) {
                return domain
            }
            if let domain = ClipboardIntelligence.urlDomain(title) {
                return domain
            }
            return "URL"
        case .text:
            let source = (textContent ?? title).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !source.isEmpty else { return "Empty text" }
            if source.count == 1 { return "1 char" }
            return "\(source.count) chars"
        }
    }
}

public struct PasteQueueEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let itemID: UUID
    public let label: String
    public let preview: String
    public let kind: ContentKind

    public init(
        id: UUID = UUID(),
        itemID: UUID,
        label: String,
        preview: String,
        kind: ContentKind
    ) {
        self.id = id
        self.itemID = itemID
        self.label = label
        self.preview = preview
        self.kind = kind
    }
}

public enum BurnDuration: Int, CaseIterable, Identifiable, Sendable {
    case thirtySeconds = 30
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900

    public var id: Int { rawValue }

    public var shortLabel: String {
        switch self {
        case .thirtySeconds: return "30s"
        case .oneMinute: return "1m"
        case .fiveMinutes: return "5m"
        case .fifteenMinutes: return "15m"
        }
    }

    public var displayName: String {
        switch self {
        case .thirtySeconds: return "30 seconds"
        case .oneMinute: return "1 minute"
        case .fiveMinutes: return "5 minutes"
        case .fifteenMinutes: return "15 minutes"
        }
    }
}

public struct ScratchpadNote: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var content: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        content: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.content = content
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isBlank: Bool {
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Derives a concise tab title from the first non-empty line, stripping any list marker.
    public var displayTitle: String {
        for rawLine in content.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let stripped = ScratchpadFormatting.stripListPrefix(from: trimmed)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let candidate = stripped.isEmpty ? trimmed : stripped
            if candidate.count <= 18 {
                return candidate
            }
            return String(candidate.prefix(17)) + "…"
        }
        return "Untitled"
    }
}

public enum ScratchpadListKind: Equatable, Sendable {
    case bullet
    case numbered
}

/// Pure UTF-16 (`NSRange`) safe list formatting helpers shared by `NotchScratchpadView` and tests.
public enum ScratchpadFormatting {
    public static let bulletPrefix = "• "

    public struct ListMatch: Equatable, Sendable {
        public let kind: ScratchpadListKind
        public let indent: String
        public let marker: String
        public let number: Int?
        public let body: String

        public var prefixLengthUTF16: Int {
            ((indent + marker) as NSString).length
        }

        public var indentLengthUTF16: Int {
            (indent as NSString).length
        }
    }

    public static func matchListPrefix(in line: String) -> ListMatch? {
        let indentChars = line.prefix(while: { $0 == " " || $0 == "\t" })
        let indent = String(indentChars)
        let rest = String(line.dropFirst(indentChars.count))

        for bullet in ["• ", "- ", "* "] where rest.hasPrefix(bullet) {
            return ListMatch(
                kind: .bullet,
                indent: indent,
                marker: bullet,
                number: nil,
                body: String(rest.dropFirst(bullet.count))
            )
        }

        var digitEnd = rest.startIndex
        while digitEnd < rest.endIndex && rest[digitEnd].isASCII && rest[digitEnd].isNumber {
            digitEnd = rest.index(after: digitEnd)
        }
        if digitEnd > rest.startIndex, digitEnd < rest.endIndex {
            let delimiter = rest[digitEnd]
            let afterDelimiter = rest.index(after: digitEnd)
            if (delimiter == "." || delimiter == ")"),
               afterDelimiter < rest.endIndex,
               rest[afterDelimiter] == " ",
               let number = Int(rest[..<digitEnd]) {
                let markerEnd = rest.index(after: afterDelimiter)
                return ListMatch(
                    kind: .numbered,
                    indent: indent,
                    marker: String(rest[..<markerEnd]),
                    number: number,
                    body: String(rest[markerEnd...])
                )
            }
        }
        return nil
    }

    public static func stripListPrefix(from line: String) -> String {
        guard let match = matchListPrefix(in: line) else { return line }
        return match.indent + match.body
    }

    public static func currentLineListKind(in text: String, selectedRange: NSRange) -> ScratchpadListKind? {
        let ns = text as NSString
        let clampedLoc = max(0, min(selectedRange.location, ns.length))
        let lineRange = ns.lineRange(for: NSRange(location: clampedLoc, length: 0))
        var line = ns.substring(with: lineRange)
        if line.hasSuffix("\n") { line.removeLast() }
        if line.hasSuffix("\r") { line.removeLast() }
        return matchListPrefix(in: line)?.kind
    }

    public static func toggleBullets(in text: String, selectedRange: NSRange) -> (text: String, selectedRange: NSRange) {
        if text.isEmpty {
            return (bulletPrefix, NSRange(location: (bulletPrefix as NSString).length, length: 0))
        }
        let ns = text as NSString
        let span = expandedLineSpan(in: ns, selectedRange: selectedRange)
        let lines = splitLinesPreservingNewlines(ns.substring(with: span))
        let nonEmptyIndices = lines.indices.filter { !lines[$0].content.trimmingCharacters(in: .whitespaces).isEmpty }
        let targetIndices = nonEmptyIndices.isEmpty ? Array(lines.indices) : nonEmptyIndices

        let allBulleted = targetIndices.allSatisfy { matchListPrefix(in: lines[$0].content)?.kind == .bullet }
        var updated = lines
        for idx in targetIndices {
            let line = updated[idx].content
            if allBulleted {
                updated[idx].content = stripListPrefix(from: line)
            } else {
                let indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
                let stripped = stripListPrefix(from: line)
                let body = String(stripped.dropFirst(indent.count))
                updated[idx].content = indent + bulletPrefix + body
            }
        }
        return rebuild(ns: ns, span: span, lines: updated, originalRange: selectedRange)
    }

    public static func toggleNumbering(in text: String, selectedRange: NSRange) -> (text: String, selectedRange: NSRange) {
        if text.isEmpty {
            let prefix = "1. "
            return (prefix, NSRange(location: (prefix as NSString).length, length: 0))
        }
        let ns = text as NSString
        let span = expandedLineSpan(in: ns, selectedRange: selectedRange)
        let lines = splitLinesPreservingNewlines(ns.substring(with: span))
        let nonEmptyIndices = lines.indices.filter { !lines[$0].content.trimmingCharacters(in: .whitespaces).isEmpty }
        let targetIndices = nonEmptyIndices.isEmpty ? Array(lines.indices) : nonEmptyIndices

        let allNumbered = targetIndices.allSatisfy { matchListPrefix(in: lines[$0].content)?.kind == .numbered }
        var updated = lines
        if allNumbered {
            for idx in targetIndices {
                updated[idx].content = stripListPrefix(from: updated[idx].content)
            }
        } else {
            var nextNumber = 1
            if targetIndices.count == 1, let prevNum = precedingLineNumber(in: ns, beforeLocation: span.location) {
                nextNumber = prevNum + 1
            }
            for idx in targetIndices {
                let line = updated[idx].content
                let indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
                let stripped = stripListPrefix(from: line)
                let body = String(stripped.dropFirst(indent.count))
                updated[idx].content = indent + "\(nextNumber). " + body
                nextNumber += 1
            }
        }
        return rebuild(ns: ns, span: span, lines: updated, originalRange: selectedRange)
    }

    /// Continues a bulleted or numbered list on Enter, or exits the list when the current item is empty.
    public static func handleReturn(in text: String, caretLocation: Int) -> (text: String, selectedRange: NSRange)? {
        let ns = text as NSString
        let loc = max(0, min(caretLocation, ns.length))
        let lineRange = ns.lineRange(for: NSRange(location: loc, length: 0))
        let rawLine = ns.substring(with: lineRange)
        let lineEnding: String = rawLine.hasSuffix("\r\n") ? "\r\n" : (rawLine.hasSuffix("\n") ? "\n" : (rawLine.hasSuffix("\r") ? "\r" : ""))
        let lineContent = String(rawLine.dropLast(lineEnding.count))

        guard let match = matchListPrefix(in: lineContent) else { return nil }

        // Only exit the list when the item body itself is empty (whitespace-only).
        if match.body.trimmingCharacters(in: .whitespaces).isEmpty {
            let removeRange = NSRange(location: lineRange.location + match.indentLengthUTF16, length: (match.marker as NSString).length)
            let updated = ns.replacingCharacters(in: removeRange, with: "")
            return (updated, NSRange(location: lineRange.location + match.indentLengthUTF16, length: 0))
        }

        // Only auto-continue when caret is at or past the prefix.
        let prefixEnd = lineRange.location + match.prefixLengthUTF16
        guard loc >= prefixEnd else { return nil }

        let nextPrefix: String
        switch match.kind {
        case .bullet:
            nextPrefix = match.indent + match.marker
        case .numbered:
            let nextNum = (match.number ?? 0) + 1
            nextPrefix = match.indent + "\(nextNum). "
        }

        let insertion = "\n" + nextPrefix
        var updated = ns.replacingCharacters(in: NSRange(location: loc, length: 0), with: insertion)
        let newCaret = loc + (insertion as NSString).length

        // Renumber contiguous following numbered lines at the same indentation.
        if match.kind == .numbered, let currentNum = match.number {
            updated = renumberFollowingLines(in: updated, startingAfterCaret: newCaret, expectedIndent: match.indent, startNumber: currentNum + 2)
        }
        return (updated, NSRange(location: newCaret, length: 0))
    }

    private struct LinePiece {
        var content: String
        let ending: String
    }

    private static func expandedLineSpan(in ns: NSString, selectedRange: NSRange) -> NSRange {
        let clampedLoc = max(0, min(selectedRange.location, ns.length))
        let clampedLen = max(0, min(selectedRange.length, ns.length - clampedLoc))
        var effective = NSRange(location: clampedLoc, length: clampedLen)
        // If selection ends cleanly at the start of a new line (common after Shift+Down), exclude that trailing line.
        if effective.length > 0 {
            let end = effective.location + effective.length
            let prevChar = ns.substring(with: NSRange(location: end - 1, length: 1))
            if prevChar == "\n" || prevChar == "\r" {
                effective.length -= 1
            }
        }
        return ns.lineRange(for: effective)
    }

    private static func splitLinesPreservingNewlines(_ substring: String) -> [LinePiece] {
        guard !substring.isEmpty else {
            return [LinePiece(content: "", ending: "")]
        }
        var pieces: [LinePiece] = []
        let ns = substring as NSString
        var cursor = 0
        while cursor < ns.length {
            let range = ns.lineRange(for: NSRange(location: cursor, length: 0))
            let raw = ns.substring(with: range)
            let ending: String = raw.hasSuffix("\r\n") ? "\r\n" : (raw.hasSuffix("\n") ? "\n" : (raw.hasSuffix("\r") ? "\r" : ""))
            let content = String(raw.dropLast(ending.count))
            pieces.append(LinePiece(content: content, ending: ending))
            cursor = range.location + range.length
        }
        return pieces
    }

    private static func precedingLineNumber(in ns: NSString, beforeLocation location: Int) -> Int? {
        guard location > 0 else { return nil }
        let prevRange = ns.lineRange(for: NSRange(location: location - 1, length: 0))
        var line = ns.substring(with: prevRange)
        while line.hasSuffix("\n") || line.hasSuffix("\r") { line.removeLast() }
        guard let match = matchListPrefix(in: line), match.kind == .numbered else { return nil }
        return match.number
    }

    private static func renumberFollowingLines(
        in text: String,
        startingAfterCaret caret: Int,
        expectedIndent: String,
        startNumber: Int
    ) -> String {
        let ns = NSMutableString(string: text)
        let currentLineRange = ns.lineRange(for: NSRange(location: min(caret, ns.length), length: 0))
        var cursor = currentLineRange.location + currentLineRange.length
        var expected = startNumber
        while cursor < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
            let raw = ns.substring(with: lineRange)
            let ending: String = raw.hasSuffix("\r\n") ? "\r\n" : (raw.hasSuffix("\n") ? "\n" : (raw.hasSuffix("\r") ? "\r" : ""))
            let content = String(raw.dropLast(ending.count))
            guard let match = matchListPrefix(in: content),
                  match.kind == .numbered,
                  match.indent == expectedIndent else {
                break
            }
            let newLine = match.indent + "\(expected). " + match.body + ending
            ns.replaceCharacters(in: lineRange, with: newLine)
            cursor = lineRange.location + (newLine as NSString).length
            expected += 1
        }
        return ns as String
    }

    private static func rebuild(
        ns: NSString,
        span: NSRange,
        lines: [LinePiece],
        originalRange: NSRange
    ) -> (text: String, selectedRange: NSRange) {
        let replacement = lines.map { $0.content + $0.ending }.joined()
        let updated = ns.replacingCharacters(in: span, with: replacement)
        let repLen = (replacement as NSString).length
        let newRange: NSRange
        if originalRange.length == 0 && lines.count == 1 {
            let oldLen = span.length
            let delta = repLen - oldLen
            let target = max(span.location, min(span.location + repLen, originalRange.location + delta))
            newRange = NSRange(location: target, length: 0)
        } else {
            let trimmedLen = max(0, repLen - (lines.last?.ending as NSString? ?? "").length)
            newRange = NSRange(location: span.location, length: trimmedLen)
        }
        return (updated, newRange)
    }
}
