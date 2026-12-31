import Foundation

public struct DetectionResult: Sendable {
    public let kind: ContentKind
    public let language: String?

    public init(kind: ContentKind, language: String? = nil) {
        self.kind = kind
        self.language = language
    }
}

public struct JWTDecoded: Sendable {
    public let headerJSON: String
    public let payloadJSON: String
    public let expirationDate: Date?
    public let issuedAtDate: Date?
    public let subject: String?
    public let isExpired: Bool
}

public struct ColorComponents: Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    public var hex: String {
        let r = Int(round(max(0, min(1, red)) * 255))
        let g = Int(round(max(0, min(1, green)) * 255))
        let b = Int(round(max(0, min(1, blue)) * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    public var rgbString: String {
        let r = Int(round(max(0, min(1, red)) * 255))
        let g = Int(round(max(0, min(1, green)) * 255))
        let b = Int(round(max(0, min(1, blue)) * 255))
        if alpha < 1.0 {
            return String(format: "rgba(%d, %d, %d, %.2f)", r, g, b, alpha)
        }
        return "rgb(\(r), \(g), \(b))"
    }

    public var hslString: String {
        let maxC = max(red, green, blue)
        let minC = min(red, green, blue)
        let delta = maxC - minC
        let l = (maxC + minC) / 2.0
        var h: Double = 0
        var s: Double = 0

        if delta != 0 {
            s = delta / (1.0 - abs(2.0 * l - 1.0))
            if maxC == red {
                h = 60.0 * (((green - blue) / delta).truncatingRemainder(dividingBy: 6.0))
            } else if maxC == green {
                h = 60.0 * (((blue - red) / delta) + 2.0)
            } else {
                h = 60.0 * (((red - green) / delta) + 4.0)
            }
            if h < 0 { h += 360.0 }
        }
        return String(format: "hsl(%.0f, %.0f%%, %.0f%%)", h, s * 100, l * 100)
    }

    public var swiftUIString: String {
        String(format: "Color(red: %.2f, green: %.2f, blue: %.2f)", red, green, blue)
    }

    public var cssString: String {
        "--color-accent: \(hex);"
    }

    public var relativeLuminance: Double {
        func linear(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    public var contrastAgainstWhite: Double {
        (1.0 + 0.05) / (relativeLuminance + 0.05)
    }

    public var contrastAgainstBlack: Double {
        (relativeLuminance + 0.05) / (0.0 + 0.05)
    }

    public var prefersWhiteText: Bool {
        contrastAgainstWhite >= contrastAgainstBlack
    }

    public var bestContrastRatio: Double {
        max(contrastAgainstWhite, contrastAgainstBlack)
    }

    public var wcagGrade: String {
        let r = bestContrastRatio
        if r >= 7.0 { return "AAA" }
        if r >= 4.5 { return "AA" }
        if r >= 3.0 { return "AA Large" }
        return "Low"
    }
}

public enum TextCaseMode: String, CaseIterable, Identifiable, Sendable {
    case uppercase = "UPPERCASE"
    case lowercase = "lowercase"
    case titleCase = "Title Case"
    case sentenceCase = "Sentence case"
    case camelCase = "camelCase"
    case snakeCase = "snake_case"

    public var id: String { rawValue }
}

public enum SyntaxTokenKind: Sendable, Equatable {
    case plain
    case keyword
    case string
    case key
    case number
    case boolean
    case comment
    case punctuation
    case flag
}

public struct SyntaxToken: Sendable, Equatable {
    public let text: String
    public let kind: SyntaxTokenKind

    public init(text: String, kind: SyntaxTokenKind) {
        self.text = text
        self.kind = kind
    }
}

public enum SyntaxHighlighter {
    private static let sqlKeywords: Set<String> = [
        "SELECT", "FROM", "WHERE", "INSERT", "INTO", "VALUES", "UPDATE", "SET",
        "DELETE", "CREATE", "TABLE", "ALTER", "DROP", "INDEX", "INNER", "LEFT",
        "RIGHT", "OUTER", "FULL", "JOIN", "ON", "AND", "OR", "NOT", "NULL", "IS",
        "IN", "LIKE", "BETWEEN", "AS", "GROUP", "BY", "ORDER", "ASC", "DESC",
        "HAVING", "LIMIT", "OFFSET", "UNION", "DISTINCT", "COUNT", "SUM", "AVG",
        "MIN", "MAX", "CASE", "WHEN", "THEN", "ELSE", "END", "TRUE", "FALSE"
    ]

    private static let codeKeywords: Set<String> = [
        "import", "struct", "class", "enum", "protocol", "extension", "func", "def",
        "fn", "let", "var", "const", "return", "if", "else", "switch", "case",
        "for", "while", "in", "guard", "try", "catch", "throw", "throws", "async",
        "await", "public", "private", "internal", "fileprivate", "static", "final",
        "export", "default", "interface", "type", "package", "mut", "self", "nil",
        "null", "undefined", "true", "false", "None", "True", "False"
    ]

    public static func tokenize(_ text: String, kind: ContentKind) -> [SyntaxToken] {
        switch kind {
        case .json:
            return tokenizeJSON(text)
        case .sql:
            return tokenizeWords(text, keywords: sqlKeywords, caseInsensitive: true)
        case .shell:
            return tokenizeShell(text)
        case .code, .css:
            return tokenizeWords(text, keywords: codeKeywords, caseInsensitive: false)
        default:
            return [SyntaxToken(text: text, kind: .plain)]
        }
    }

    private static func tokenizeJSON(_ text: String) -> [SyntaxToken] {
        var tokens: [SyntaxToken] = []
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch == "\"" {
                let start = i
                i += 1
                while i < chars.count {
                    if chars[i] == "\\" && i + 1 < chars.count {
                        i += 2
                        continue
                    }
                    if chars[i] == "\"" {
                        i += 1
                        break
                    }
                    i += 1
                }
                let str = String(chars[start..<i])
                // Look ahead ignoring whitespace to see if this is an object key
                var j = i
                while j < chars.count && chars[j].isWhitespace { j += 1 }
                let isKey = j < chars.count && chars[j] == ":"
                tokens.append(SyntaxToken(text: str, kind: isKey ? .key : .string))
            } else if ch.isNumber || (ch == "-" && i + 1 < chars.count && chars[i + 1].isNumber) {
                let start = i
                i += 1
                while i < chars.count && (chars[i].isNumber || chars[i] == "." || chars[i] == "e" || chars[i] == "E" || chars[i] == "+" || chars[i] == "-") {
                    i += 1
                }
                tokens.append(SyntaxToken(text: String(chars[start..<i]), kind: .number))
            } else if ch.isLetter {
                let start = i
                while i < chars.count && chars[i].isLetter { i += 1 }
                let word = String(chars[start..<i])
                if word == "true" || word == "false" || word == "null" {
                    tokens.append(SyntaxToken(text: word, kind: .boolean))
                } else {
                    tokens.append(SyntaxToken(text: word, kind: .plain))
                }
            } else if "{}[]:,".contains(ch) {
                tokens.append(SyntaxToken(text: String(ch), kind: .punctuation))
                i += 1
            } else {
                let start = i
                i += 1
                while i < chars.count && !chars[i].isLetter && !chars[i].isNumber && !"\"{}[]:,-".contains(chars[i]) {
                    i += 1
                }
                tokens.append(SyntaxToken(text: String(chars[start..<i]), kind: .plain))
            }
        }
        return tokens
    }

    private static func tokenizeShell(_ text: String) -> [SyntaxToken] {
        var tokens: [SyntaxToken] = []
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        for (lineIdx, lineSub) in lines.enumerated() {
            let line = String(lineSub)
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("#") {
                tokens.append(SyntaxToken(text: line, kind: .comment))
            } else {
                let parts = line.split(separator: " ", omittingEmptySubsequences: false)
                for (partIdx, partSub) in parts.enumerated() {
                    let word = String(partSub)
                    if partIdx == 0 && !word.isEmpty {
                        tokens.append(SyntaxToken(text: word, kind: .keyword))
                    } else if word.hasPrefix("-") {
                        tokens.append(SyntaxToken(text: word, kind: .flag))
                    } else if word.hasPrefix("\"") || word.hasPrefix("'") {
                        tokens.append(SyntaxToken(text: word, kind: .string))
                    } else if word == "&&" || word == "||" || word == "|" || word == ">" || word == ">>" {
                        tokens.append(SyntaxToken(text: word, kind: .punctuation))
                    } else {
                        tokens.append(SyntaxToken(text: word, kind: .plain))
                    }
                    if partIdx < parts.count - 1 {
                        tokens.append(SyntaxToken(text: " ", kind: .plain))
                    }
                }
            }
            if lineIdx < lines.count - 1 {
                tokens.append(SyntaxToken(text: "\n", kind: .plain))
            }
        }
        return tokens
    }

    private static func tokenizeWords(_ text: String, keywords: Set<String>, caseInsensitive: Bool) -> [SyntaxToken] {
        var tokens: [SyntaxToken] = []
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch == "\"" || ch == "'" {
                let quote = ch
                let start = i
                i += 1
                while i < chars.count {
                    if chars[i] == "\\" && i + 1 < chars.count {
                        i += 2
                        continue
                    }
                    if chars[i] == quote {
                        i += 1
                        break
                    }
                    i += 1
                }
                tokens.append(SyntaxToken(text: String(chars[start..<i]), kind: .string))
            } else if ch == "/" && i + 1 < chars.count && chars[i + 1] == "/" {
                let start = i
                while i < chars.count && chars[i] != "\n" { i += 1 }
                tokens.append(SyntaxToken(text: String(chars[start..<i]), kind: .comment))
            } else if ch == "-" && i + 1 < chars.count && chars[i + 1] == "-" {
                let start = i
                while i < chars.count && chars[i] != "\n" { i += 1 }
                tokens.append(SyntaxToken(text: String(chars[start..<i]), kind: .comment))
            } else if ch.isLetter || ch == "_" {
                let start = i
                while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_") {
                    i += 1
                }
                let word = String(chars[start..<i])
                let lookup = caseInsensitive ? word.uppercased() : word
                if keywords.contains(lookup) {
                    tokens.append(SyntaxToken(text: word, kind: .keyword))
                } else {
                    tokens.append(SyntaxToken(text: word, kind: .plain))
                }
            } else if ch.isNumber {
                let start = i
                while i < chars.count && (chars[i].isNumber || chars[i] == ".") { i += 1 }
                tokens.append(SyntaxToken(text: String(chars[start..<i]), kind: .number))
            } else {
                tokens.append(SyntaxToken(text: String(ch), kind: .plain))
                i += 1
            }
        }
        return tokens
    }
}

public enum ClipboardIntelligence {
    public static func detect(_ raw: String) -> DetectionResult {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return DetectionResult(kind: .plainText) }

        if isValidJSON(trimmed) {
            return DetectionResult(kind: .json, language: "json")
        }

        if isJWT(trimmed) {
            return DetectionResult(kind: .jwt, language: "json")
        }

        if isUUID(trimmed) {
            return DetectionResult(kind: .uuid)
        }

        if parseColor(trimmed) != nil {
            return DetectionResult(kind: .hexColor)
        }

        if isURL(trimmed) {
            return DetectionResult(kind: .url)
        }

        if isEmail(trimmed) {
            return DetectionResult(kind: .email)
        }

        if isUnixTimestamp(trimmed) {
            return DetectionResult(kind: .timestamp)
        }

        if isSQL(trimmed) {
            return DetectionResult(kind: .sql, language: "sql")
        }

        if isHTML(trimmed) {
            return DetectionResult(kind: .html, language: "html")
        }

        if isXML(trimmed) {
            return DetectionResult(kind: .xml, language: "xml")
        }

        if isShellCommand(trimmed) {
            return DetectionResult(kind: .shell, language: "bash")
        }

        if isCSS(trimmed) {
            return DetectionResult(kind: .css, language: "css")
        }

        if let lang = detectCodeLanguage(trimmed) {
            return DetectionResult(kind: .code, language: lang)
        }

        if isMarkdown(trimmed) {
            return DetectionResult(kind: .markdown, language: "markdown")
        }

        if isBase64(trimmed) {
            return DetectionResult(kind: .base64)
        }

        if isPhone(trimmed) {
            return DetectionResult(kind: .phone)
        }

        return DetectionResult(kind: .plainText)
    }

    // MARK: - JSON
    public static func isValidJSON(_ text: String) -> Bool {
        guard (text.hasPrefix("{") && text.hasSuffix("}")) || (text.hasPrefix("[") && text.hasSuffix("]")) else {
            return false
        }
        guard let data = text.data(using: .utf8) else { return false }
        return (try? JSONSerialization.jsonObject(with: data)) != nil
    }

    public static func jsonValidationError(_ text: String) -> String? {
        guard let data = text.data(using: .utf8) else { return "Invalid UTF-8 encoding." }
        do {
            _ = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    public static func formatJSON(_ text: String) throws -> String {
        guard let data = text.data(using: .utf8) else {
            throw NSError(domain: "NotchVault", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid UTF-8 text"])
        }
        let obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        let pretty = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
        return String(data: pretty, encoding: .utf8) ?? text
    }

    public static func minifyJSON(_ text: String) throws -> String {
        guard let data = text.data(using: .utf8) else {
            throw NSError(domain: "NotchVault", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid UTF-8 text"])
        }
        let obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        let compact = try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
        return String(data: compact, encoding: .utf8) ?? text
    }

    // MARK: - Base64
    public static func encodeBase64(_ text: String) -> String {
        Data(text.utf8).base64EncodedString()
    }

    public static func decodeBase64(_ text: String) -> String? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = Data(base64Encoded: cleaned, options: .ignoreUnknownCharacters),
              let decoded = String(data: data, encoding: .utf8) else {
            return nil
        }
        return decoded
    }

    public static func isBase64(_ text: String) -> Bool {
        guard text.count >= 16, !text.contains(" "), !text.contains("\n"), text.count % 4 == 0 else {
            return false
        }
        let pattern = "^[A-Za-z0-9+/]+={0,2}$"
        guard text.range(of: pattern, options: .regularExpression) != nil else { return false }
        guard let decoded = decodeBase64(text) else { return false }
        return decoded.unicodeScalars.allSatisfy { $0.value >= 32 || $0 == "\n" || $0 == "\t" }
    }

    // MARK: - JWT
    public static func isJWT(_ text: String) -> Bool {
        let parts = text.split(separator: ".")
        guard parts.count == 3 else { return false }
        return parts.allSatisfy { part in
            part.count >= 8 && part.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil
        }
    }

    public static func decodeJWT(_ token: String) -> JWTDecoded? {
        let parts = token.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
        guard parts.count == 3 else { return nil }
        guard let headerData = base64URLDecode(String(parts[0])),
              let payloadData = base64URLDecode(String(parts[1])) else { return nil }

        let headerJSON = (try? JSONSerialization.jsonObject(with: headerData))
            .flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.prettyPrinted, .sortedKeys]) }
            .flatMap { String(data: $0, encoding: .utf8) } ?? String(data: headerData, encoding: .utf8) ?? "{}"

        var expDate: Date?
        var iatDate: Date?
        var sub: String?
        if let payloadObj = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any] {
            if let exp = payloadObj["exp"] as? TimeInterval {
                expDate = Date(timeIntervalSince1970: exp)
            }
            if let iat = payloadObj["iat"] as? TimeInterval {
                iatDate = Date(timeIntervalSince1970: iat)
            }
            sub = payloadObj["sub"] as? String
        }

        let payloadJSON = (try? JSONSerialization.jsonObject(with: payloadData))
            .flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.prettyPrinted, .sortedKeys]) }
            .flatMap { String(data: $0, encoding: .utf8) } ?? String(data: payloadData, encoding: .utf8) ?? "{}"

        let isExpired = expDate.map { $0 < Date() } ?? false
        return JWTDecoded(
            headerJSON: headerJSON,
            payloadJSON: payloadJSON,
            expirationDate: expDate,
            issuedAtDate: iatDate,
            subject: sub,
            isExpired: isExpired
        )
    }

    private static func base64URLDecode(_ value: String) -> Data? {
        var base64 = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: base64)
    }

    // MARK: - SQL
    public static func isSQL(_ text: String) -> Bool {
        let upper = text.uppercased()
        let keywords = ["SELECT ", "INSERT INTO ", "UPDATE ", "DELETE FROM ", "CREATE TABLE ", "ALTER TABLE ", "DROP TABLE "]
        return keywords.contains { upper.hasPrefix($0) || upper.contains("\n" + $0) }
    }

    public static func formatSQL(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let clauseKeywords = [
            "SELECT", "FROM", "WHERE", "INNER JOIN", "LEFT JOIN", "RIGHT JOIN", "JOIN",
            "GROUP BY", "ORDER BY", "HAVING", "LIMIT", "OFFSET", "VALUES", "SET", "UNION"
        ]
        for keyword in clauseKeywords {
            let pattern = "\\b\(keyword)\\b"
            result = result.replacingOccurrences(
                of: pattern,
                with: "\n\(keyword)",
                options: [.regularExpression, .caseInsensitive]
            )
        }
        result = result.replacingOccurrences(of: "\\bAND\\b", with: "\n  AND", options: [.regularExpression, .caseInsensitive])
        result = result.replacingOccurrences(of: "\\bOR\\b", with: "\n  OR", options: [.regularExpression, .caseInsensitive])
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - URL
    public static func isURL(_ text: String) -> Bool {
        guard !text.contains(" "), !text.contains("\n") else { return false }
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased() else { return false }
        return ["http", "https", "ftp", "ssh", "ws", "wss"].contains(scheme) && url.host != nil
    }

    public static func urlDomain(_ text: String) -> String? {
        URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines))?.host
    }

    public static func urlQueryItems(_ text: String) -> [(name: String, value: String)] {
        guard let comps = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let items = comps.queryItems else { return [] }
        return items.map { ($0.name, $0.value ?? "") }
    }

    public static func stripURLQuery(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isURL(trimmed), var components = URLComponents(string: trimmed) else {
            return nil
        }
        components.query = nil
        components.fragment = nil
        return components.string
    }

    private static let trackingParamPrefixes = ["utm_", "mc_", "pk_", "ga_", "hsa_"]
    private static let trackingParamExact: Set<String> = [
        "fbclid", "gclid", "dclid", "msclkid", "yclid", "twclid", "igshid",
        "ref", "ref_src", "ref_url", "spm", "si", "feature", "source"
    ]

    /// Strips tracking query parameters while keeping functional parameters intact.
    public static func stripURLTracking(_ text: String) -> String? {
        guard var components = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        if let items = components.queryItems, !items.isEmpty {
            let kept = items.filter { item in
                let lower = item.name.lowercased()
                if trackingParamExact.contains(lower) { return false }
                return !trackingParamPrefixes.contains { lower.hasPrefix($0) }
            }
            components.queryItems = kept.isEmpty ? nil : kept
        }
        return components.string
    }

    public static func urlHumanTitle(_ text: String) -> String {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let host = url.host else { return text }
        let cleanHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        let last = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }.last
        if let last, last.count <= 40, last.range(of: "^[0-9a-f-]{16,}$", options: [.regularExpression, .caseInsensitive]) == nil {
            let readable = last
                .replacingOccurrences(of: "-", with: " ")
                .replacingOccurrences(of: "_", with: " ")
                .capitalized
            return "\(readable) — \(cleanHost)"
        }
        return cleanHost
    }

    public static func markdownLink(_ text: String, title: String? = nil) -> String? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isURL(cleaned) else { return nil }
        let label = (title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? urlHumanTitle(cleaned)
        return "[\(label)](\(cleaned))"
    }

    // MARK: - JSON -> TypeScript / Swift Codegen
    public static func jsonToTypeScript(_ text: String, rootName: String = "RootModel") -> String? {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var output: [String] = []

        func inferTS(_ value: Any, name: String) -> String {
            if let dict = value as? [String: Any] {
                let typeName = safeTypeName(name)
                var fields: [String] = []
                for key in dict.keys.sorted() {
                    let fieldType = inferTS(dict[key]!, name: key)
                    fields.append("  \(key): \(fieldType);")
                }
                output.append("export interface \(typeName) {\n\(fields.joined(separator: "\n"))\n}")
                return typeName
            }
            if let arr = value as? [Any] {
                guard let first = arr.first else { return "unknown[]" }
                return "\(inferTS(first, name: name + "Item"))[]"
            }
            if let num = value as? NSNumber {
                if CFGetTypeID(num) == CFBooleanGetTypeID() { return "boolean" }
                return "number"
            }
            if value is String { return "string" }
            if value is NSNull { return "null" }
            return "unknown"
        }

        if let dict = obj as? [String: Any] {
            _ = inferTS(dict, name: rootName)
            return output.reversed().joined(separator: "\n\n")
        } else if let arr = obj as? [Any], let first = arr.first as? [String: Any] {
            _ = inferTS(first, name: rootName)
            return output.reversed().joined(separator: "\n\n") + "\n\nexport type \(rootName)List = \(rootName)[];"
        }
        return nil
    }

    public static func jsonToSwiftStruct(_ text: String, rootName: String = "RootModel") -> String? {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var output: [String] = []

        func inferSwift(_ value: Any, name: String) -> String {
            if let dict = value as? [String: Any] {
                let typeName = safeTypeName(name)
                var fields: [String] = []
                for key in dict.keys.sorted() {
                    let fieldType = inferSwift(dict[key]!, name: key)
                    fields.append("    let \(safeSwiftProp(key)): \(fieldType)")
                }
                output.append("struct \(typeName): Codable {\n\(fields.joined(separator: "\n"))\n}")
                return typeName
            }
            if let arr = value as? [Any] {
                guard let first = arr.first else { return "[String]" }
                return "[\(inferSwift(first, name: name + "Item"))]"
            }
            if let num = value as? NSNumber {
                if CFGetTypeID(num) == CFBooleanGetTypeID() { return "Bool" }
                return num.doubleValue.rounded() == num.doubleValue ? "Int" : "Double"
            }
            if value is String { return "String" }
            if value is NSNull { return "String?" }
            return "String"
        }

        if let dict = obj as? [String: Any] {
            _ = inferSwift(dict, name: rootName)
            return output.reversed().joined(separator: "\n\n")
        } else if let arr = obj as? [Any], let first = arr.first as? [String: Any] {
            _ = inferSwift(first, name: rootName)
            return output.reversed().joined(separator: "\n\n")
        }
        return nil
    }

    private static func safeTypeName(_ raw: String) -> String {
        let parts = raw.split { !$0.isLetter && !$0.isNumber }.map { part -> String in
            guard let first = part.first else { return "" }
            return String(first).uppercased() + part.dropFirst()
        }
        let joined = parts.joined()
        return joined.isEmpty ? "Item" : joined
    }

    private static func safeSwiftProp(_ raw: String) -> String {
        let parts = raw.split { $0 == "_" || $0 == "-" }
        guard let first = parts.first else { return raw }
        return String(first) + parts.dropFirst().map { $0.capitalized }.joined()
    }

    // MARK: - Code Formatting & Plain Text Helpers
    public static func formatCodeBasic(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
        var indent = 0
        var out: [String] = []
        for raw in lines {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("}") || trimmed.hasPrefix("]") || trimmed.hasPrefix(")") {
                indent = max(0, indent - 1)
            }
            out.append(trimmed.isEmpty ? "" : String(repeating: "    ", count: indent) + trimmed)
            if trimmed.hasSuffix("{") || trimmed.hasSuffix("[") {
                indent += 1
            }
        }
        return out.joined(separator: "\n")
    }

    public static func transformCase(_ text: String, to mode: TextCaseMode) -> String {
        switch mode {
        case .uppercase:
            return text.uppercased()
        case .lowercase:
            return text.lowercased()
        case .titleCase:
            return text.capitalized
        case .sentenceCase:
            guard let first = text.first else { return text }
            return String(first).uppercased() + text.dropFirst().lowercased()
        case .camelCase:
            let parts = text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
            guard let first = parts.first else { return text }
            return first.lowercased() + parts.dropFirst().map { $0.capitalized }.joined()
        case .snakeCase:
            return text.split { !$0.isLetter && !$0.isNumber }.map { $0.lowercased() }.joined(separator: "_")
        }
    }

    public static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    public static func isPDFPath(_ path: String) -> Bool {
        URL(fileURLWithPath: path).pathExtension.lowercased() == "pdf"
    }

    public static func isDocumentPath(_ path: String) -> Bool {
        let ext = URL(fileURLWithPath: path).pathExtension.lowercased()
        return ["pdf", "doc", "docx", "txt", "md", "rtf", "pages", "csv", "xls", "xlsx", "ppt", "pptx", "key", "numbers"].contains(ext)
    }

    public static func humanByteSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }

    // MARK: - UUID
    public static func isUUID(_ text: String) -> Bool {
        UUID(uuidString: text) != nil
    }

    public static func generateUUID() -> String {
        UUID().uuidString.lowercased()
    }

    // MARK: - Timestamp
    public static func isUnixTimestamp(_ text: String) -> Bool {
        guard let val = Double(text), text.range(of: "^[0-9]{10,13}$", options: .regularExpression) != nil else {
            return false
        }
        return val > 946_684_800 // After year 2000
    }

    public static func timestampDate(_ text: String) -> (date: Date, isMilliseconds: Bool)? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw = Double(cleaned) else { return nil }
        let isMilliseconds = cleaned.count >= 13
        let seconds = isMilliseconds ? raw / 1000.0 : raw
        return (Date(timeIntervalSince1970: seconds), isMilliseconds)
    }

    public static func convertTimestamp(_ text: String) -> String? {
        guard let info = timestampDate(text) else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withTimeZone]
        let local = DateFormatter()
        local.dateStyle = .medium
        local.timeStyle = .long
        return "\(local.string(from: info.date))\nISO: \(formatter.string(from: info.date)) (\(info.isMilliseconds ? "ms" : "s"))"
    }

    // MARK: - Colors
    public static func parseColor(_ text: String) -> ColorComponents? {
        if let hex = parseHexColor(text) { return hex }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if cleaned.hasPrefix("rgb") {
            let nums = cleaned.components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted)
                .compactMap { Double($0) }
            if nums.count >= 3 {
                let a = nums.count >= 4 ? min(1, max(0, nums[3])) : 1.0
                return ColorComponents(
                    red: min(1, max(0, nums[0] / 255.0)),
                    green: min(1, max(0, nums[1] / 255.0)),
                    blue: min(1, max(0, nums[2] / 255.0)),
                    alpha: a
                )
            }
        }
        return nil
    }

    public static func parseHexColor(_ text: String) -> ColorComponents? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.range(of: "^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$", options: .regularExpression) != nil else {
            return nil
        }
        var hex = String(cleaned.dropFirst())
        if hex.count == 3 {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        guard let value = UInt64(hex, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return ColorComponents(red: r, green: g, blue: b, alpha: 1.0)
    }

    // MARK: - Misc Detectors
    public static func isEmail(_ text: String) -> Bool {
        text.range(of: "^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$", options: [.regularExpression, .caseInsensitive]) != nil
    }

    public static func isPhone(_ text: String) -> Bool {
        text.range(of: "^[+]?[(]?[0-9]{1,4}[)]?[-\\s./0-9]{6,15}$", options: .regularExpression) != nil
    }

    public static func isHTML(_ text: String) -> Bool {
        text.range(of: "<(html|div|span|section|main|header|footer|button|a|p|h[1-6]|script|style)[^>]*>", options: [.regularExpression, .caseInsensitive]) != nil
    }

    public static func isXML(_ text: String) -> Bool {
        text.hasPrefix("<?xml") || (text.hasPrefix("<") && text.hasSuffix(">") && text.contains("</"))
    }

    public static func isCSS(_ text: String) -> Bool {
        text.contains("{") && text.contains("}") && text.contains(":") &&
        (text.contains("color:") || text.contains("display:") || text.contains("margin:") || text.contains("padding:") || text.contains("background:"))
    }

    public static func isShellCommand(_ text: String) -> Bool {
        let prefixes = ["git ", "npm ", "pnpm ", "yarn ", "docker ", "kubectl ", "curl ", "brew ", "swift ", "cargo ", "python3 ", "cd ", "ls ", "sudo ", "ssh ", "export "]
        return prefixes.contains { text.hasPrefix($0) }
    }

    public static func isMarkdown(_ text: String) -> Bool {
        text.hasPrefix("# ") || text.hasPrefix("## ") || text.contains("```") || (text.contains("[") && text.contains("]("))
    }

    public static func detectCodeLanguage(_ text: String) -> String? {
        if (text.contains("func ") && (text.contains("->") || text.contains("struct ") || text.contains("import SwiftUI") || text.contains("import Foundation")))
            || (text.contains("struct ") && (text.contains(": Codable") || text.contains(": Decodable") || text.contains(": Encodable") || text.contains(": View") || text.contains(": Identifiable") || text.contains("let ") || text.contains("var ")))
            || text.contains("import SwiftUI")
            || text.contains("import Foundation") {
            return "swift"
        }
        if text.contains("interface ") && (text.contains("export ") || text.contains(": string") || text.contains(": number") || text.contains(": boolean")) {
            return "typescript"
        }
        if text.contains("const ") || text.contains("let ") || text.contains("=>") || text.contains("export default") {
            return text.contains(": string") || text.contains("interface ") ? "typescript" : "javascript"
        }
        if text.contains("def ") && text.contains(":") && (text.contains("import ") || text.contains("return ")) {
            return "python"
        }
        if text.contains("fn ") && text.contains("let mut ") {
            return "rust"
        }
        if text.contains("func ") && text.contains("package ") {
            return "go"
        }
        return nil
    }
}
