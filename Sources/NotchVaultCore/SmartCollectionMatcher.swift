import Foundation

public enum SmartCollectionMatcher {
    /// Checks whether a clipboard item belongs to a collection either explicitly
    /// (user assigned `collectionID`) or via deterministic smart collection rules.
    public static func matches(item: ClipboardItem, collection: ClipboardCollection) -> Bool {
        if item.collectionID == collection.id {
            return true
        }
        guard item.collectionID == nil else { return false }
        return matchesSmartRule(item: item, collectionName: collection.name)
    }

    public static func suggestedCollection(
        for item: ClipboardItem,
        in collections: [ClipboardCollection]
    ) -> ClipboardCollection? {
        if let existingID = item.collectionID,
           let match = collections.first(where: { $0.id == existingID }) {
            return match
        }
        let broadBuckets: Set<String> = [
            "other", "notes & definitions", "docs & notes", "notes & quotes", "typography & copy"
        ]
        // 1. Check high-signal specific buckets first
        if let specific = collections.first(where: {
            !broadBuckets.contains($0.name.lowercased()) &&
            matchesSmartRule(item: item, collectionName: $0.name)
        }) {
            return specific
        }
        // 2. Check broad note/copy buckets next
        if let broad = collections.first(where: {
            let lower = $0.name.lowercased()
            return lower != "other" && broadBuckets.contains(lower) &&
                matchesSmartRule(item: item, collectionName: $0.name)
        }) {
            return broad
        }
        // 3. Guaranteed fallback to "Other"
        return collections.first(where: { $0.name.caseInsensitiveCompare("Other") == .orderedSame })
    }

    public static func matchesSmartRule(item: ClipboardItem, collectionName: String) -> Bool {
        let name = collectionName.lowercased()
        let content = item.content.lowercased()
        let extensions: Set<String> = Set(
            (item.filePaths ?? []).map { URL(fileURLWithPath: $0).pathExtension.lowercased() }
        )
        let fileNames: [String] = (item.filePaths ?? []).map {
            URL(fileURLWithPath: $0).lastPathComponent.lowercased()
        }

        // --- SHARED BUCKETS ---
        if name == "images & media" {
            if item.kind == .image { return true }
            return !extensions.isDisjoint(with: ["png", "jpg", "jpeg", "heic", "heif", "webp", "gif", "bmp", "tiff", "mp4", "mov", "mkv", "avi", "webm", "mp3", "wav", "m4a", "aac", "flac"])
        }

        if name == "links & urls" {
            return item.kind == .url
        }

        if name == "files & documents" {
            if item.kind == .fileReference {
                let codeOrMedia: Set<String> = ["png", "jpg", "jpeg", "heic", "heif", "webp", "gif", "bmp", "tiff", "mp4", "mov", "mp3", "wav", "svg", "sql", "json", "yaml", "yml", "env", "swift", "py", "js", "ts", "tsx", "jsx"]
                return extensions.isDisjoint(with: codeOrMedia) || !extensions.isDisjoint(with: ["pdf", "doc", "docx", "txt", "md", "rtf", "csv", "xls", "xlsx", "ppt", "pptx", "key", "pages", "numbers", "zip", "dmg"])
            }
            return false
        }

        if name == "other" {
            return false // Only matched as fallback when nothing else fits
        }

        // --- DEVELOPER ---
        if name == "queries & database" {
            if item.kind == .sql { return true }
            if !extensions.isDisjoint(with: ["sql", "sqlite", "db", "prisma", "psql"]) { return true }
            let sqlSignals = ["select ", "insert into ", "update ", "delete from ", "create table", "alter table", "inner join", "left join", "where ", "group by", "order by", "migration", "prisma."]
            return sqlSignals.contains { content.contains($0) }
        }

        if name == "errors & logs" {
            let logSignals = ["traceback", "exception", "fatal:", "error:", "warning:", "stack trace", "at line ", "segfault", "nullpointer", "typeerror:", "referenceerror:", "syntaxerror:", "panic:", "errno", "http 500", "http 404"]
            return logSignals.contains { content.contains($0) }
        }

        if name == "config & environment" {
            if !extensions.isDisjoint(with: ["yaml", "yml", "toml", "ini", "conf", "env", "plist"]) { return true }
            if fileNames.contains(where: { $0 == ".env" || $0.hasPrefix(".env.") || $0 == ".gitignore" || $0.contains("config") }) { return true }
            if content.contains("export ") && content.contains("=") { return true }
            if content.range(of: "^[A-Z][A-Z0-9_]{2,}\\s*=", options: .regularExpression) != nil { return true }
            return false
        }

        if name == "api & data" {
            if item.kind == .json || item.kind == .jwt || item.kind == .xml || item.kind == .base64 { return true }
            if !extensions.isDisjoint(with: ["json", "xml", "graphql", "gql", "har"]) { return true }
            if fileNames.contains(where: { $0.contains("openapi") || $0.contains("swagger") || $0.contains("postman") }) { return true }
            if content.hasPrefix("curl ") || content.contains("graphql") || content.contains("authorization: bearer") || content.contains("http/1.1") { return true }
            return false
        }

        if name == "terminal & git" {
            if item.kind == .shell { return true }
            if !extensions.isDisjoint(with: ["sh", "zsh", "bash"]) { return true }
            if fileNames.contains(where: { $0.contains("dockerfile") || $0.contains("compose") || $0.contains("makefile") }) { return true }
            let cliSignals = ["git ", "docker ", "kubectl ", "npm ", "pnpm ", "yarn ", "brew ", "cargo ", "swift build", "swift test", "ssh ", "scp ", "rsync ", "chmod ", "sudo "]
            return cliSignals.contains { content.contains($0) }
        }

        if name == "code & snippets" || name == "code & lab work" {
            if item.kind == .code || item.kind == .html || item.kind == .css { return true }
            if !extensions.isDisjoint(with: ["swift", "py", "js", "ts", "tsx", "jsx", "css", "scss", "html", "rs", "go", "java", "cpp", "c", "h", "rb", "php", "kt", "ipynb"]) { return true }
            let codeSignals = ["import ", "func ", "struct ", "class ", "def ", "const ", "let ", "function ", "return ", "=>", "#include"]
            return codeSignals.contains { content.contains($0) }
        }

        if name == "docs & notes" {
            return item.kind == .markdown || (item.kind == .plainText && content.count >= 40)
        }

        // --- DESIGNER ---
        if name == "colors & tokens" {
            return item.kind == .hexColor || item.kind == .css || content.contains("rgb(") || content.contains("hsl(") || content.contains("--color-")
        }

        if name == "assets & vector" {
            return !extensions.isDisjoint(with: ["svg", "fig", "sketch", "ai", "eps", "ico", "lottie"]) || content.contains("<svg")
        }

        if name == "specs & layout" {
            let layoutSignals = ["px", "rem", "em", "padding", "margin", "gap:", "grid", "flexbox", "width:", "height:", "border-radius"]
            return layoutSignals.contains { content.contains($0) }
        }

        if name == "accessibility notes" {
            let a11ySignals = ["aria-", "wcag", "contrast", "voiceover", "screen reader", "alt=", "a11y", "focus ring", "tabindex"]
            return a11ySignals.contains { content.contains($0) }
        }

        if name == "prompts & ideas" {
            let promptSignals = ["midjourney", "prompt", "imagine", "concept", "idea:", "moodboard", "style:"]
            return promptSignals.contains { content.contains($0) }
        }

        if name == "typography & copy" {
            let typoSignals = ["font-family", "sf pro", "inter", "headline", "line-height", "letter-spacing", "tracking"]
            return typoSignals.contains { content.contains($0) } || (item.kind == .plainText && content.count < 160)
        }

        // --- STUDENT ---
        if name == "formulas & equations" {
            let mathSignals = ["=", "∑", "∫", "√", "π", "Δ", "lim ", "sin(", "cos(", "log(", "^2", "f(x)", "\\frac"]
            return mathSignals.filter { content.contains($0) }.count >= 2 || content.contains("\\frac") || content.contains("∑")
        }

        if name == "citations & references" {
            let citeSignals = ["doi:", "isbn", "et al.", "retrieved from", "http", "bibliography", "vol.", "pp.", "(20"]
            return citeSignals.contains { content.contains($0) } && (content.contains(".") || content.contains(","))
        }

        if name == "study & assignments" {
            let studySignals = ["assignment", "homework", "exam", "quiz", "deadline", "lecture", "chapter", "syllabus", "submit", "due "]
            return studySignals.contains { content.contains($0) }
        }

        if name == "writing & drafts" {
            return item.kind == .markdown || (item.kind == .plainText && content.count >= 180)
        }

        if name == "notes & definitions" {
            return item.kind == .plainText || item.isSnippet
        }

        // --- GENERAL ---
        if name == "messages & email" {
            return item.kind == .email || content.contains("hi ") || content.contains("hello ") || content.contains("regards,") || content.contains("subject:")
        }

        if name == "contacts & numbers" {
            return item.kind == .phone || item.kind == .uuid
        }

        if name == "travel & bookings" {
            let travelSignals = ["flight", "pnr", "booking", "hotel", "check-in", "gate ", "seat ", "train", "boarding", "reservation", "itinerary"]
            return travelSignals.contains { content.contains($0) }
        }

        if name == "receipts & ids" {
            let receiptSignals = ["invoice", "receipt", "order #", "order id", "txn", "transaction", "tracking", "subtotal", "total:", "₹", "$", "€", "£"]
            return receiptSignals.contains { content.contains($0) }
        }

        if name == "addresses & places" {
            let addrSignals = ["street", "st.", "ave", "avenue", "road", "rd.", "blvd", "sector", "floor", "pin code", "zip", "apartment", "suite", "maps.google", "maps.apple"]
            return addrSignals.contains { content.contains($0) }
        }

        if name == "notes & quotes" {
            return item.kind == .plainText || item.kind == .markdown || item.isSnippet
        }

        return false
    }

    public static func ruleSummary(for collectionName: String) -> String {
        switch collectionName.lowercased() {
        case "images & media": return "Screenshots, images, video & audio"
        case "files & documents": return "PDFs, Word, spreadsheets & archives"
        case "links & urls": return "Web URLs & bookmarks"
        case "other": return "Everything else that doesn't fit above"
        case "code & snippets": return "Source code, UI, scripts & CSS"
        case "api & data": return "JSON, cURL, GraphQL, JWT & payloads"
        case "queries & database": return "SQL queries, filters & migrations"
        case "terminal & git": return "CLI, shell, Git & Docker commands"
        case "config & environment": return "YAML, .env, regex & settings"
        case "errors & logs": return "Stack traces, exceptions & debug logs"
        case "docs & notes": return "Markdown, READMEs & technical notes"
        case "colors & tokens": return "HEX, RGB, HSL & color variables"
        case "typography & copy": return "Fonts, headings & microcopy"
        case "specs & layout": return "Spacing, sizes & grid notes"
        case "assets & vector": return "SVGs, icons & design files"
        case "prompts & ideas": return "Prompts, concepts & creative ideas"
        case "accessibility notes": return "ARIA, contrast & WCAG notes"
        case "notes & definitions": return "Study notes & key definitions"
        case "formulas & equations": return "Math formulas & LaTeX equations"
        case "citations & references": return "Citations, DOIs & references"
        case "writing & drafts": return "Essays, paragraphs & drafts"
        case "code & lab work": return "Lab scripts, notebooks & code"
        case "study & assignments": return "Deadlines, tasks & exam prep"
        case "messages & email": return "Emails, replies & chat snippets"
        case "addresses & places": return "Street addresses & map links"
        case "contacts & numbers": return "Phone numbers & contact IDs"
        case "receipts & ids": return "Invoices, order IDs & tracking"
        case "travel & bookings": return "Flights, PNRs & hotel bookings"
        case "notes & quotes": return "Quick notes & saved quotes"
        default: return "Custom collection"
        }
    }
}

/// Fast deterministic local tagger producing concise semantic tags immediately on copy
/// (coding language, security type like Token/API Key/Password, file type, or topic).
public enum SmartTagger {
    public static func suggestTags(for item: ClipboardItem) -> [String] {
        var result: [String] = []
        let lower = item.content.lowercased()

        func add(_ tag: String) {
            let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, result.count < 4 else { return }
            if !result.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                result.append(trimmed)
            }
        }

        // 1. Security / Token / Password tags
        if item.kind == .jwt || lower.contains("bearer ") || lower.contains("ghp_") || lower.contains("github_pat_") || lower.contains("xox") {
            add("Token")
        }
        if lower.contains("sk-") || lower.contains("aiza") || lower.contains("akia") || lower.contains("api_key") || lower.contains("apikey") {
            add("API Key")
        }
        if lower.contains("password") || lower.contains("passwd") || lower.contains("pwd=") || lower.contains("secret_key") {
            add("Password")
        }
        if lower.contains("begin rsa private key") || lower.contains("begin private key") || lower.contains("openssh private key") {
            add("Private Key")
        }

        // 2. Language / format tags
        if let lang = item.language, !lang.isEmpty {
            add(normalizedLanguage(lang))
        }

        switch item.kind {
        case .json: add("JSON")
        case .sql:
            add("SQL")
            if lower.contains("join") { add("Join") }
            if lower.contains("select ") { add("Query") }
        case .jwt: add("JWT"); add("Auth")
        case .shell:
            add("CLI")
            if lower.contains("git ") { add("Git") }
            if lower.contains("docker") { add("Docker") }
            if lower.contains("kubectl") { add("Kubernetes") }
        case .url:
            add("Link")
            if lower.contains("/api") || lower.contains("graphql") { add("API") }
        case .hexColor: add("Color")
        case .uuid: add("UUID")
        case .timestamp: add("Timestamp")
        case .base64: add("Base64")
        case .email: add("Email")
        case .phone: add("Phone")
        case .markdown: add("Markdown")
        case .html: add("HTML")
        case .css: add("CSS")
        case .xml: add("XML")
        case .image:
            add("Image")
            if (item.sourceApp ?? "").lowercased().contains("screenshot") || (item.sourceApp ?? "").lowercased().contains("preview") {
                add("Screenshot")
            }
        case .fileReference:
            for path in (item.filePaths ?? []).prefix(3) {
                let ext = URL(fileURLWithPath: path).pathExtension.lowercased()
                switch ext {
                case "swift": add("Swift")
                case "py": add("Python")
                case "js": add("JavaScript")
                case "ts", "tsx": add("TypeScript")
                case "jsx": add("React")
                case "rs": add("Rust")
                case "go": add("Go")
                case "java": add("Java")
                case "cpp", "cc", "hpp": add("C++")
                case "sql", "db", "sqlite": add("SQL")
                case "json": add("JSON")
                case "yaml", "yml": add("YAML")
                case "pdf": add("PDF")
                case "doc", "docx", "pages", "rtf", "txt": add("Document")
                case "md": add("Markdown")
                case "csv", "xls", "xlsx", "numbers": add("Spreadsheet")
                case "png", "jpg", "jpeg", "heic", "webp", "gif", "svg": add("Image")
                case "mp4", "mov", "mkv", "webm": add("Video")
                case "mp3", "wav", "m4a", "flac": add("Audio")
                case "zip", "tar", "gz", "dmg": add("Archive")
                default:
                    if !ext.isEmpty { add(ext.uppercased()) }
                }
            }
            if result.isEmpty { add("File") }
        case .code:
            if lower.contains("swiftui") || (lower.contains("struct ") && lower.contains(": view")) { add("SwiftUI") }
            if lower.contains("usestate") || lower.contains("useeffect") || lower.contains("react") { add("React") }
        case .plainText:
            if lower.contains("http://") || lower.contains("https://") { add("Link") }
        }

        if item.kind == .plainText || item.kind == .code {
            if lower.contains("def ") && lower.contains(":") { add("Python") }
            if lower.contains("import swiftui") || lower.contains("import appkit") || (lower.contains("func ") && lower.contains("->")) { add("Swift") }
            if lower.contains("const ") && lower.contains("=>") { add("JavaScript") }
            if lower.contains("interface ") && lower.contains(": string") { add("TypeScript") }
            if lower.contains("public class ") && lower.contains("void ") { add("Java") }
            if lower.contains("#include <") { add("C++") }
        }

        return result
    }

    private static func normalizedLanguage(_ lang: String) -> String {
        switch lang.lowercased() {
        case "swift": return "Swift"
        case "python", "py": return "Python"
        case "javascript", "js": return "JavaScript"
        case "typescript", "ts": return "TypeScript"
        case "bash", "sh", "zsh": return "Shell"
        case "sql": return "SQL"
        case "json": return "JSON"
        case "html": return "HTML"
        case "css": return "CSS"
        case "xml": return "XML"
        case "rust", "rs": return "Rust"
        case "go": return "Go"
        case "markdown", "md": return "Markdown"
        default: return lang.capitalized
        }
    }

    public static func mergeTags(existing: [String], incoming: [String], limit: Int = 4) -> [String] {
        var merged: [String] = []
        for tag in existing + incoming {
            let cleaned = tag.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "#\"'")))
            guard !cleaned.isEmpty, cleaned.count <= 18 else { continue }
            if !merged.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) {
                merged.append(cleaned)
            }
            if merged.count >= limit { break }
        }
        return merged
    }
}
