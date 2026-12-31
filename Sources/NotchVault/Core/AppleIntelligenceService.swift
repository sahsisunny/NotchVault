import Foundation
import NotchVaultCore

#if canImport(FoundationModels)
import FoundationModels
#endif

public enum AppleIntelligenceStatus: Equatable, Sendable {
    case available
    case unavailable(reason: String)

    public var label: String {
        switch self {
        case .available:
            return "Available on this Mac (On-Device)"
        case .unavailable(let reason):
            return reason
        }
    }
}

public enum AppleIntelligenceAction: String, CaseIterable, Identifiable, Sendable {
    case summarize = "Summarize"
    case smartTitle = "Smart Title"
    case classify = "Classify"
    case explain = "Explain"
    case addComments = "Add Comments"
    case explainSchema = "Explain Schema"
    case generateModel = "Generate Model"
    case askAI = "Ask AI"
    case explainFlags = "Explain Flags"
    case checkSafety = "Check Safety"
    case describeAltText = "Describe (Alt Text)"
    case redactSensitive = "Redact Sensitive"
    case keyPoints = "Key Points"
    case renameSuggestion = "Rename Suggestion"
    case polishIndianEnglish = "Polish"
    case rewritePolish = "Rewrite / Polish"
    case fixGrammar = "Fix Grammar"
    case suggestPalette = "Suggest Palette"
    case accessibilityCheck = "Accessibility Check"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .summarize: return "doc.text.magnifyingglass"
        case .smartTitle: return "tag"
        case .classify: return "folder.badge.gearshape"
        case .explain: return "text.bubble"
        case .addComments: return "text.alignleft"
        case .explainSchema: return "tablecells"
        case .generateModel: return "chevron.left.forwardslash.chevron.right"
        case .askAI: return "bubble.left.and.text.bubble.right"
        case .explainFlags: return "flag"
        case .checkSafety: return "shield.lefthalf.filled"
        case .describeAltText: return "eye"
        case .redactSensitive: return "eye.slash"
        case .keyPoints: return "list.bullet"
        case .renameSuggestion: return "character.cursor.ibeam"
        case .polishIndianEnglish: return "character.bubble"
        case .rewritePolish: return "wand.and.stars"
        case .fixGrammar: return "textformat.abc"
        case .suggestPalette: return "paintpalette"
        case .accessibilityCheck: return "accessibility"
        }
    }

    public var isReplaceableResult: Bool {
        switch self {
        case .addComments, .polishIndianEnglish, .rewritePolish, .fixGrammar, .generateModel:
            return true
        default:
            return false
        }
    }

    public static func actions(for item: ClipboardItem) -> [AppleIntelligenceAction] {
        if item.isVaultSecret { return [] }
        switch item.kind {
        case .url:
            return [.summarize, .smartTitle, .classify]
        case .json:
            return [.explainSchema, .generateModel]
        case .shell:
            return [.explainFlags, .checkSafety]
        case .code, .sql, .html, .css, .xml:
            return [.explain, .addComments]
        case .image:
            return [.describeAltText, .smartTitle, .redactSensitive]
        case .fileReference:
            let paths = item.filePaths ?? []
            if paths.count == 1 && ClipboardIntelligence.isDocumentPath(paths[0]) {
                return [.summarize, .keyPoints, .classify]
            }
            return [.renameSuggestion, .classify]
        case .hexColor:
            return [.suggestPalette, .accessibilityCheck]
        default:
            return [.summarize, .polishIndianEnglish, .rewritePolish, .smartTitle, .fixGrammar]
        }
    }
}

public enum TextRephraseStyle: String, CaseIterable, Identifiable, Sendable {
    case clear = "Clear"
    case formal = "Formal"
    case concise = "Concise"
    case casual = "Casual"

    public var id: String { rawValue }

    public var shortLabel: String { rawValue }

    public var systemImage: String {
        switch self {
        case .clear: return "text.badge.checkmark"
        case .formal: return "briefcase"
        case .concise: return "scissors"
        case .casual: return "face.smiling"
        }
    }

    public var instructionHint: String {
        switch self {
        case .clear:
            return "Rephrase the text so it reads clearly, naturally, and smoothly while keeping the exact same meaning."
        case .formal:
            return "Rephrase the text into polite, respectful, formal workplace prose suitable for emails or leadership updates."
        case .concise:
            return "Rephrase the text to be noticeably shorter, tighter, and more direct without dropping any key fact or action."
        case .casual:
            return "Rephrase the text into warm, friendly, conversational prose while staying respectful and clear."
        }
    }
}

public struct TextPolishResult: Equatable, Sendable {
    public let originalText: String
    public let polishedText: String
    public let usedOnDeviceModel: Bool
    public let didChange: Bool
    public let unavailableReason: String?

    public init(
        originalText: String,
        polishedText: String,
        usedOnDeviceModel: Bool,
        didChange: Bool,
        unavailableReason: String? = nil
    ) {
        self.originalText = originalText
        self.polishedText = polishedText
        self.usedOnDeviceModel = usedOnDeviceModel
        self.didChange = didChange
        self.unavailableReason = unavailableReason
    }
}

public struct AppleIntelligenceInsight: Equatable, Sendable {
    public let action: AppleIntelligenceAction
    public let text: String
    public let usedOnDeviceModel: Bool
    public let suggestedCollectionName: String?
    public let question: String?
    public let isError: Bool

    public init(
        action: AppleIntelligenceAction,
        text: String,
        usedOnDeviceModel: Bool,
        suggestedCollectionName: String? = nil,
        question: String? = nil,
        isError: Bool = false
    ) {
        self.action = action
        self.text = text
        self.usedOnDeviceModel = usedOnDeviceModel
        self.suggestedCollectionName = suggestedCollectionName
        self.question = question
        self.isError = isError
    }
}

/// 100% on-device Apple Intelligence integration via `FoundationModels`.
/// Zero clipboard data ever leaves the Mac. Falls back cleanly to deterministic analysis
/// when Apple Intelligence is unavailable or disabled.
@MainActor
public final class AppleIntelligenceService {
    public static let shared = AppleIntelligenceService()

    private init() {}

    public var status: AppleIntelligenceStatus {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .available
            case .unavailable:
                return .unavailable(reason: "Apple Intelligence not enabled in System Settings")
            }
        }
        return .unavailable(reason: "Requires macOS 26+ with Apple Intelligence")
        #else
        return .unavailable(reason: "This build was compiled without FoundationModels (requires macOS 26+ SDK)")
        #endif
    }

    /// Checks live Apple Intelligence support for a polish language on this Mac.
    /// `.hinglish` and `.hindi` run best-effort whenever the on-device model is available.
    public func isLanguageSupported(_ language: TextPolishLanguage) -> Bool {
        let effective = language.resolved()
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if effective.isBestEffort {
                if case .available = SystemLanguageModel.default.availability {
                    return true
                }
                return false
            }
            return SystemLanguageModel.default.supportsLocale(Locale(identifier: effective.localeIdentifier))
        }
        return false
        #else
        return false
        #endif
    }

    public func autoCategorize(
        item: ClipboardItem,
        collections: [ClipboardCollection],
        enabled: Bool
    ) async -> (kind: ContentKind?, collectionID: UUID?, tags: [String]) {
        // Always produce instant deterministic baseline
        let deterministicCol = SmartCollectionMatcher.suggestedCollection(for: item, in: collections)?.id
        let deterministicTags = SmartTagger.suggestTags(for: item)

        #if canImport(FoundationModels)
        guard enabled, #available(macOS 26.0, *), case .available = SystemLanguageModel.default.availability else {
            return (nil, deterministicCol, deterministicTags)
        }

        let summaryText: String
        if item.kind == .fileReference, let paths = item.filePaths, !paths.isEmpty {
            let names = paths.prefix(8).map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ", ")
            summaryText = "Copied file(s): \(names)"
        } else if item.kind == .image {
            summaryText = "Copied image \(item.imageWidth ?? 0)x\(item.imageHeight ?? 0) from \(item.sourceApp ?? "App")"
        } else {
            summaryText = String(item.content.prefix(1200))
        }

        let colNames = collections.map(\.name).joined(separator: ", ")
        let kindNames = ContentKind.allCases.map(\.rawValue).joined(separator: ", ")

        let prompt = """
        Assign this clipboard item to EXACTLY ONE collection from the list below (use "Other" if none fit strongly).
        Collections: [\(colNames)]
        Types: [\(kindNames)]
        Source app: \(item.sourceApp ?? "Unknown")
        Content:
        \(summaryText)

        Reply strictly in three lines:
        COLLECTION: <exact collection name from Collections above, or Other>
        TYPE: <exact type name or NONE>
        TAGS: <up to 3 short specific tags separated by commas, e.g. Swift, JSON, Git, Invoice, Link, or NONE. Do NOT output placeholder phrases like "coding language", "security", or "topic".>
        """

        do {
            let session = LanguageModelSession(
                instructions: "You classify and tag clipboard items and copied files. Output strictly the three requested lines only, no markdown or extra commentary."
            )
            let response = try await session.respond(to: prompt)
            let lines = response.content.components(separatedBy: .newlines)

            var matchedCollectionID: UUID? = deterministicCol
            var refinedKind: ContentKind? = nil
            var aiTags: [String] = []
            let bannedMetaTags: Set<String> = ["coding language", "language", "security", "topic", "none", "unknown", "other", "general", "snippet", "text", "item"]

            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.uppercased().hasPrefix("COLLECTION:") {
                    let value = String(trimmed.dropFirst("COLLECTION:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if value.uppercased() != "NONE",
                       let col = collections.first(where: { $0.name.caseInsensitiveCompare(value) == .orderedSame || value.localizedCaseInsensitiveContains($0.name) }) {
                        matchedCollectionID = col.id
                    }
                } else if trimmed.uppercased().hasPrefix("TYPE:"), item.kind == .plainText {
                    let value = String(trimmed.dropFirst("TYPE:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if value.uppercased() != "NONE",
                       let kind = ContentKind.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(value) == .orderedSame }) {
                        refinedKind = kind
                    }
                } else if trimmed.uppercased().hasPrefix("TAGS:") {
                    let rawTags = String(trimmed.dropFirst("TAGS:".count))
                        .split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty && !bannedMetaTags.contains($0.lowercased()) }
                    aiTags = rawTags
                }
            }

            let merged = SmartTagger.mergeTags(existing: deterministicTags, incoming: aiTags, limit: 4)
            return (refinedKind, matchedCollectionID, merged)
        } catch {
            return (nil, deterministicCol, deterministicTags)
        }
        #else
        return (nil, deterministicCol, deterministicTags)
        #endif
    }

    public func run(
        _ action: AppleIntelligenceAction,
        for item: ClipboardItem,
        collections: [ClipboardCollection],
        enabled: Bool,
        extractedContext: String? = nil,
        customQuestion: String? = nil,
        polishLanguage: TextPolishLanguage = .system
    ) async -> AppleIntelligenceInsight {
        guard !item.isVaultSecret else {
            return AppleIntelligenceInsight(
                action: action,
                text: "AI processing is strictly disabled for Vault secrets.",
                usedOnDeviceModel: false
            )
        }

        let trimmedQuestion = customQuestion?.trimmingCharacters(in: .whitespacesAndNewlines)
        if action == .askAI, (trimmedQuestion?.isEmpty ?? true) {
            return AppleIntelligenceInsight(
                action: .askAI,
                text: "Enter a question about this clip to ask Apple Intelligence.",
                usedOnDeviceModel: false
            )
        }

        let effectiveText = (extractedContext?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? extractedContext! : item.content)
        let snippet = String(effectiveText.prefix(2400))

        if action == .polishIndianEnglish {
            let result = await polishText(snippet, language: polishLanguage, enabled: enabled)
            if let reason = result.unavailableReason {
                return AppleIntelligenceInsight(
                    action: .polishIndianEnglish,
                    text: reason,
                    usedOnDeviceModel: false,
                    isError: true
                )
            }
            return AppleIntelligenceInsight(
                action: .polishIndianEnglish,
                text: result.didChange ? result.polishedText : result.originalText,
                usedOnDeviceModel: result.usedOnDeviceModel
            )
        }

        // Fast deterministic classification when requested
        if action == .classify {
            if let smart = SmartCollectionMatcher.suggestedCollection(for: item, in: collections) {
                return AppleIntelligenceInsight(
                    action: action,
                    text: "Best match: \(smart.name) — \(SmartCollectionMatcher.ruleSummary(for: smart.name)).",
                    usedOnDeviceModel: false,
                    suggestedCollectionName: smart.name
                )
            }
        }

        // Fast exact local color accessibility calculation
        if action == .accessibilityCheck, let c = ClipboardIntelligence.parseColor(item.content) {
            let whiteRatio = String(format: "%.2f", c.contrastAgainstWhite)
            let blackRatio = String(format: "%.2f", c.contrastAgainstBlack)
            let rec = c.prefersWhiteText ? "Use white text" : "Use dark text"
            return AppleIntelligenceInsight(
                action: action,
                text: "WCAG \(c.wcagGrade) · Contrast vs white: \(whiteRatio):1 · vs black: \(blackRatio):1. \(rec) for best legibility.",
                usedOnDeviceModel: false
            )
        }

        // Always handle empty/media/file gracefully when no extracted text exists
        if snippet.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return fallback(action: action, item: item, collections: collections, snippet: snippet, reason: nil, customQuestion: trimmedQuestion)
        }

        #if canImport(FoundationModels)
        if enabled, #available(macOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            do {
                let prompt = buildPrompt(action: action, item: item, snippet: snippet, collections: collections, customQuestion: trimmedQuestion)
                let session = LanguageModelSession(
                    instructions: "You are a concise, accurate macOS assistant inside NotchVault. Never repeat secrets. Return clean plain text only without markdown headings."
                )
                let response = try await session.respond(to: prompt)
                let cleaned = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                let matchedCol = action == .classify
                    ? collections.first { cleaned.localizedCaseInsensitiveContains($0.name) }?.name
                    : nil
                return AppleIntelligenceInsight(
                    action: action,
                    text: cleaned,
                    usedOnDeviceModel: true,
                    suggestedCollectionName: matchedCol,
                    question: action == .askAI ? trimmedQuestion : nil
                )
            } catch {
                return fallback(action: action, item: item, collections: collections, snippet: snippet, reason: "On-device model busy", customQuestion: trimmedQuestion)
            }
        }
        #endif

        return fallback(action: action, item: item, collections: collections, snippet: snippet, reason: nil, customQuestion: trimmedQuestion)
    }

    public func polishText(
        _ text: String,
        language: TextPolishLanguage = .system,
        enabled: Bool
    ) async -> TextPolishResult {
        let effectiveLanguage = language.resolved()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return TextPolishResult(
                originalText: text,
                polishedText: text,
                usedOnDeviceModel: false,
                didChange: false
            )
        }

        if PrivacyManager.inspect(text).isSensitive {
            return TextPolishResult(
                originalText: text,
                polishedText: text,
                usedOnDeviceModel: false,
                didChange: false,
                unavailableReason: TextPolishSkipReason.sensitive.rawValue
            )
        }

        guard enabled else {
            return TextPolishResult(
                originalText: text,
                polishedText: text,
                usedOnDeviceModel: false,
                didChange: false,
                unavailableReason: "Enable Apple Intelligence in Settings → Behavior"
            )
        }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            let targetLocale = Locale(identifier: effectiveLanguage.localeIdentifier)
            guard effectiveLanguage.isBestEffort || SystemLanguageModel.default.supportsLocale(targetLocale) else {
                return TextPolishResult(
                    originalText: text,
                    polishedText: text,
                    usedOnDeviceModel: false,
                    didChange: false,
                    unavailableReason: "\(effectiveLanguage.rawValue) is not supported by Apple Intelligence on this Mac"
                )
            }
            let snippet = String(trimmed.prefix(TextPolishPolicy.maximumCharacterCount))
            let languageGuidance: String = {
                switch effectiveLanguage {
                case .system, .indianEnglish:
                    return """
                    Write in natural, polite, formal Indian English.
                    Use British/Indian English spelling (colour, favour, organise, analyse, centre, programme, behaviour, cancelled, travelling, realise, apologise).
                    Preserve Indian terms (lakh, crore, IST, EOD, UPI, ₹).
                    """
                case .usEnglish:
                    return """
                    Write in natural, polite, formal US English.
                    Use American English spelling (color, favor, organize, analyze, center, program, behavior, canceled, traveling, realize, apologize).
                    """
                case .ukEnglish:
                    return """
                    Write in natural, polite, formal UK British English.
                    Use British English spelling (colour, favour, organise, analyse, centre, programme, behaviour, cancelled, travelling, realise, apologise).
                    """
                case .australianEnglish:
                    return """
                    Write in natural, polite, formal Australian English.
                    Use Australian/British English spelling (colour, favour, organise, analyse, centre, programme, behaviour, cancelled, travelling, realise, apologise).
                    """
                case .hinglish:
                    return """
                    Write in natural, polite, respectful Hinglish using the Roman (Latin) alphabet only (do not switch to Devanagari script).
                    Blend Hindi and English smoothly the way educated professionals write, using respectful phrasing (for example "aap", "please", "ji"), correct sentence capitalisation, and clean punctuation. Avoid repeating words.
                    """
                case .hindi:
                    return """
                    Write in natural, polite, formal Hindi using Devanagari script (use respectful "आप" tone).
                    Use proper Hindi grammar and punctuation, avoid repeating words (never repeat "कृपया"), and keep proper names, URLs, @mentions, #channels, numbers, and technical terms intact.
                    """
                default:
                    return """
                    Write in natural, polite, formal \(effectiveLanguage.rawValue) suitable for respectful everyday and workplace communication.
                    Use accurate grammar, natural honorifics or polite register for \(effectiveLanguage.rawValue), and correct capitalisation and punctuation.
                    """
                }
            }()
            let instructions = """
            You are a human editor refining messages for professional and polite communication.
            \(languageGuidance)
            Rewrite the text so it is polished, polite, respectful, grammatically accurate, and properly capitalised (sentence starts, "I" in English, proper nouns, and standard acronyms like PR, API, EOD, IST).
            Make it sound genuinely human-written, never AI-generated:
            - Keep it natural, concise, and direct.
            - Do NOT use em-dashes (—), en-dashes (–), or double hyphens (--). Use commas or full stops instead.
            - Do NOT add emojis, decorative symbols, or bullet points unless they were already in the original text.
            - Do NOT add robotic filler or clichés (avoid "I hope this message finds you well", "Certainly!", "Kindly be informed", "Please do not hesitate to", "I would be delighted", "delve", "seamless", "leverage").
            - Preserve exact facts, names, dates, numbers, line breaks, @mentions, #channels, URLs, and inline `code`.
            Return ONLY the final polished text with no quotes, headings, labels, markdown fences, or explanations.
            """
            let prompt = "Rewrite this into polished, polite, formal, human-sounding \(effectiveLanguage.rawValue) with correct capitalisation and punctuation (no dashes, no added emojis):\n\n\(snippet)"
            do {
                let session = LanguageModelSession(instructions: instructions)
                let response = try await session.respond(to: prompt)
                let cleaned = TextPolishPolicy.sanitizeModelOutput(response.content, original: snippet)
                guard TextPolishPolicy.isPlausibleRewrite(original: snippet, polished: cleaned) else {
                    return TextPolishResult(
                        originalText: text,
                        polishedText: text,
                        usedOnDeviceModel: true,
                        didChange: false
                    )
                }
                let changed = TextPolishPolicy.isMeaningfulChange(original: snippet, polished: cleaned)
                return TextPolishResult(
                    originalText: text,
                    polishedText: changed ? cleaned : text,
                    usedOnDeviceModel: true,
                    didChange: changed
                )
            } catch {
                return TextPolishResult(
                    originalText: text,
                    polishedText: text,
                    usedOnDeviceModel: false,
                    didChange: false,
                    unavailableReason: "On-device model is busy, please try again"
                )
            }
        }
        #endif

        let reason: String
        switch status {
        case .available:
            reason = "Apple Intelligence unavailable"
        case .unavailable(let detail):
            reason = detail
        }
        return TextPolishResult(
            originalText: text,
            polishedText: text,
            usedOnDeviceModel: false,
            didChange: false,
            unavailableReason: reason
        )
    }

    public func rephraseText(
        _ text: String,
        style: TextRephraseStyle,
        language: TextPolishLanguage = .system,
        enabled: Bool
    ) async -> TextPolishResult {
        let effectiveLanguage = language.resolved()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return TextPolishResult(
                originalText: text,
                polishedText: text,
                usedOnDeviceModel: false,
                didChange: false
            )
        }

        if PrivacyManager.inspect(text).isSensitive {
            return TextPolishResult(
                originalText: text,
                polishedText: text,
                usedOnDeviceModel: false,
                didChange: false,
                unavailableReason: TextPolishSkipReason.sensitive.rawValue
            )
        }

        guard enabled else {
            return TextPolishResult(
                originalText: text,
                polishedText: text,
                usedOnDeviceModel: false,
                didChange: false,
                unavailableReason: "Enable Apple Intelligence in Settings → Behavior"
            )
        }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            let targetLocale = Locale(identifier: effectiveLanguage.localeIdentifier)
            guard effectiveLanguage.isBestEffort || SystemLanguageModel.default.supportsLocale(targetLocale) else {
                return TextPolishResult(
                    originalText: text,
                    polishedText: text,
                    usedOnDeviceModel: false,
                    didChange: false,
                    unavailableReason: "\(effectiveLanguage.rawValue) is not supported by Apple Intelligence on this Mac"
                )
            }
            let snippet = String(trimmed.prefix(TextPolishPolicy.maximumCharacterCount))
            let instructions = """
            You are a human editor rephrasing text inside NotchVault.
            Language: \(effectiveLanguage.rawValue).
            Goal: \(style.instructionHint)
            Rules:
            - Keep it natural and genuinely human-written, never robotic.
            - Do NOT add emojis unless already present in the original text.
            - Do NOT use em-dashes (—), en-dashes (–), or double hyphens (--). Use commas or full stops.
            - Preserve exact facts, names, dates, numbers, line breaks, @mentions, #channels, URLs, and inline `code`.
            Return ONLY the final rephrased text with no quotes, headings, labels, markdown fences, or explanations.
            """
            let prompt = "Rephrase this text (\(style.rawValue) style) in \(effectiveLanguage.rawValue):\n\n\(snippet)"
            do {
                let session = LanguageModelSession(instructions: instructions)
                let response = try await session.respond(to: prompt)
                let cleaned = TextPolishPolicy.sanitizeModelOutput(response.content, original: snippet)
                guard TextPolishPolicy.isPlausibleRewrite(original: snippet, polished: cleaned) else {
                    return TextPolishResult(
                        originalText: text,
                        polishedText: text,
                        usedOnDeviceModel: true,
                        didChange: false
                    )
                }
                let changed = TextPolishPolicy.isMeaningfulChange(original: snippet, polished: cleaned)
                return TextPolishResult(
                    originalText: text,
                    polishedText: changed ? cleaned : text,
                    usedOnDeviceModel: true,
                    didChange: changed
                )
            } catch {
                return TextPolishResult(
                    originalText: text,
                    polishedText: text,
                    usedOnDeviceModel: false,
                    didChange: false,
                    unavailableReason: "On-device model is busy, please try again"
                )
            }
        }
        #endif

        let reason: String
        switch status {
        case .available:
            reason = "Apple Intelligence unavailable"
        case .unavailable(let detail):
            reason = detail
        }
        return TextPolishResult(
            originalText: text,
            polishedText: text,
            usedOnDeviceModel: false,
            didChange: false,
            unavailableReason: reason
        )
    }

    private func buildPrompt(
        action: AppleIntelligenceAction,
        item: ClipboardItem,
        snippet: String,
        collections: [ClipboardCollection],
        customQuestion: String? = nil
    ) -> String {
        switch action {
        case .summarize:
            return "Summarize this \(item.kind.rawValue) in 1–2 crisp sentences:\n\n\(snippet)"
        case .smartTitle:
            return "Suggest a crisp 3–5 word title for this \(item.kind.rawValue). Reply with ONLY the title, no quotes:\n\n\(snippet)"
        case .classify:
            let names = collections.map(\.name).joined(separator: ", ")
            return "Pick the single best collection from [\(names)] for this item. Reply with ONLY the exact collection name and a 4-word reason:\n\n\(snippet)"
        case .explain:
            return "Explain what this \(item.kind.rawValue) snippet does in 1–2 concise sentences:\n\n\(snippet)"
        case .addComments:
            return "Add concise inline comments explaining the intent of this \(item.kind.rawValue) snippet. Return ONLY the code with no markdown fences:\n\n\(snippet)"
        case .explainSchema:
            return "Briefly explain the structure, key fields, and data types of this JSON payload:\n\n\(snippet)"
        case .generateModel:
            return "Generate complete, valid Swift Codable structs matching this JSON payload. Return ONLY the Swift code with no markdown code fences or commentary:\n\n\(snippet)"
        case .askAI:
            let q = customQuestion ?? ""
            return """
            Help the user with this \(item.kind.rawValue) clip. Fulfill their request directly — whether it is a question about the content OR a conversion, rewrite, translation, or code/data generation task (for example, converting Swift structs to example JSON, changing languages, or formatting).
            Only refuse if the request genuinely cannot be fulfilled. If returning code or JSON, return clean, complete, valid output directly with no markdown headings or extra commentary.

            Request: \(q)

            Clip content:
            \(snippet)
            """
        case .explainFlags:
            return "Explain each command, subcommand, and flag in this shell command concisely:\n\n\(snippet)"
        case .checkSafety:
            return "Check this shell command for destructive actions, sudo risk, or security concerns in 1–2 sentences:\n\n\(snippet)"
        case .describeAltText:
            return "Write crisp accessible alt text describing an image containing this OCR text and metadata (\(item.imageWidth ?? 0)x\(item.imageHeight ?? 0)):\n\n\(snippet)"
        case .redactSensitive:
            return "List any sensitive items (emails, phone numbers, tokens, keys, addresses) found in this text that should be redacted, or say None found:\n\n\(snippet)"
        case .keyPoints:
            return "Extract 3–4 short bullet key points from this document:\n\n\(snippet)"
        case .renameSuggestion:
            let names = (item.filePaths ?? []).map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ", ")
            return "Suggest a clean, descriptive lowercase-hyphenated filename for: \(names). Reply with ONLY the filename."
        case .polishIndianEnglish:
            return "Rewrite this into polished, polite, formal, human-sounding Indian English with correct capitalisation and punctuation (no em-dashes, no double hyphens, no added emojis):\n\n\(snippet)"
        case .rewritePolish:
            return "Rewrite this text so it is clearer and more polished, keeping the exact meaning:\n\n\(snippet)"
        case .fixGrammar:
            return "Fix spelling, punctuation, and grammar errors in this text. Return ONLY the corrected text:\n\n\(snippet)"
        case .suggestPalette:
            return "Suggest 3 harmonious companion HEX colors (accent, muted surface, dark ink) for \(snippet) with 3-word roles."
        case .accessibilityCheck:
            return "Check WCAG contrast accessibility for \(snippet)."
        }
    }

    private func fallback(
        action: AppleIntelligenceAction,
        item: ClipboardItem,
        collections: [ClipboardCollection],
        snippet: String,
        reason: String?,
        customQuestion: String? = nil
    ) -> AppleIntelligenceInsight {
        let prefix = reason.map { "(\($0)) " } ?? ""
        switch action {
        case .summarize:
            if item.kind == .url {
                return AppleIntelligenceInsight(action: action, text: prefix + "Link to \(ClipboardIntelligence.urlHumanTitle(item.content)).", usedOnDeviceModel: false)
            }
            let words = ClipboardIntelligence.wordCount(snippet)
            return AppleIntelligenceInsight(action: action, text: prefix + "\(words) word(s) across \(item.lineCount) line(s).", usedOnDeviceModel: false)
        case .smartTitle:
            let base: String = {
                switch item.kind {
                case .url: return ClipboardIntelligence.urlHumanTitle(item.content)
                case .sql: return "SQL Query"
                case .json: return "JSON Payload"
                case .shell: return "Shell Command"
                case .image: return "Screenshot \(item.imageWidth ?? 0)×\(item.imageHeight ?? 0)"
                default: return "\(item.kind.rawValue) Clip"
                }
            }()
            return AppleIntelligenceInsight(action: action, text: base, usedOnDeviceModel: false)
        case .classify:
            let match = SmartCollectionMatcher.suggestedCollection(for: item, in: collections)
            return AppleIntelligenceInsight(
                action: action,
                text: match.map { "Suggested: \($0.name)" } ?? "No matching smart rule found.",
                usedOnDeviceModel: false,
                suggestedCollectionName: match?.name
            )
        case .explain:
            let detail = item.kind == .sql
                ? "SQL query operating on relational data (\(item.lineCount) line(s))."
                : "Detected as \(item.kind.rawValue) (\(item.language ?? "code"), \(item.lineCount) line(s))."
            return AppleIntelligenceInsight(action: action, text: prefix + detail, usedOnDeviceModel: false)
        case .addComments:
            return AppleIntelligenceInsight(action: action, text: prefix + "// \(item.kind.rawValue) snippet\n" + item.content, usedOnDeviceModel: false)
        case .explainSchema:
            if let data = item.content.data(using: .utf8),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return AppleIntelligenceInsight(action: action, text: "Object with \(dict.count) top-level keys: \(dict.keys.sorted().prefix(8).joined(separator: ", ")).", usedOnDeviceModel: false)
            }
            return AppleIntelligenceInsight(action: action, text: "Valid JSON value (\(item.characterCount) chars).", usedOnDeviceModel: false)
        case .generateModel:
            let code = ClipboardIntelligence.jsonToSwiftStruct(item.content) ?? "// Unable to infer model"
            return AppleIntelligenceInsight(action: action, text: code, usedOnDeviceModel: false)
        case .askAI:
            let message = snippet.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "This clip doesn't have readable text for Apple Intelligence to inspect."
                : prefix + "Enable Apple Intelligence in System Settings (macOS 26+) to ask custom questions about this clip."
            return AppleIntelligenceInsight(action: action, text: message, usedOnDeviceModel: false, question: customQuestion)
        case .explainFlags:
            let flags = item.content.split(separator: " ").filter { $0.hasPrefix("-") }.joined(separator: ", ")
            return AppleIntelligenceInsight(action: action, text: flags.isEmpty ? "No CLI flags detected in this command." : "Flags used: \(flags)", usedOnDeviceModel: false)
        case .checkSafety:
            let lower = item.content.lowercased()
            let risky = ["rm -rf", "sudo ", "--force", "drop table", "chmod 777", "curl | sh"].filter { lower.contains($0) }
            let msg = risky.isEmpty ? "Looks low risk — no destructive flags detected." : "Caution: contains potentially risky pattern(s): \(risky.joined(separator: ", "))."
            return AppleIntelligenceInsight(action: action, text: msg, usedOnDeviceModel: false)
        case .describeAltText:
            return AppleIntelligenceInsight(action: action, text: "Image (\(item.imageWidth ?? 0)×\(item.imageHeight ?? 0) px) captured from \(item.sourceApp ?? "macOS").", usedOnDeviceModel: false)
        case .redactSensitive:
            let check = PrivacyManager.inspect(snippet)
            return AppleIntelligenceInsight(action: action, text: check.isSensitive ? "Potential sensitive data detected: \(check.reason ?? "Secret")." : "No common API keys, tokens, or passwords detected.", usedOnDeviceModel: false)
        case .keyPoints:
            let firstLines = snippet.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(3)
            return AppleIntelligenceInsight(action: action, text: firstLines.isEmpty ? "No extractable text found in document." : firstLines.map { "• \($0)" }.joined(separator: "\n"), usedOnDeviceModel: false)
        case .renameSuggestion:
            let base = (item.filePaths?.first).map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent } ?? "file"
            let ext = (item.filePaths?.first).map { URL(fileURLWithPath: $0).pathExtension } ?? ""
            let slug = ClipboardIntelligence.transformCase(base, to: .snakeCase).replacingOccurrences(of: "_", with: "-")
            return AppleIntelligenceInsight(action: action, text: ext.isEmpty ? slug : "\(slug).\(ext)", usedOnDeviceModel: false)
        case .polishIndianEnglish:
            return AppleIntelligenceInsight(action: action, text: "Enable Apple Intelligence in System Settings to polish text.", usedOnDeviceModel: false, isError: true)
        case .rewritePolish, .fixGrammar:
            return AppleIntelligenceInsight(action: action, text: item.content.trimmingCharacters(in: .whitespacesAndNewlines), usedOnDeviceModel: false)
        case .suggestPalette:
            if let c = ClipboardIntelligence.parseColor(item.content) {
                let comp = ColorComponents(red: 1 - c.red, green: 1 - c.green, blue: 1 - c.blue, alpha: 1)
                return AppleIntelligenceInsight(action: action, text: "Primary: \(c.hex) · Complement: \(comp.hex) · Text: \(c.prefersWhiteText ? "#FFFFFF" : "#111827")", usedOnDeviceModel: false)
            }
            return AppleIntelligenceInsight(action: action, text: "Parse a HEX or RGB color to suggest companions.", usedOnDeviceModel: false)
        case .accessibilityCheck:
            return AppleIntelligenceInsight(action: action, text: "Parse a HEX or RGB color to compute WCAG contrast.", usedOnDeviceModel: false)
        }
    }
}
