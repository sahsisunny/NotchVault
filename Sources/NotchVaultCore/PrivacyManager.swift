import Foundation

public struct SensitivityCheckResult: Sendable, Equatable {
    public let isSensitive: Bool
    public let reason: String?
    public let label: String?

    public init(isSensitive: Bool, reason: String? = nil, label: String? = nil) {
        self.isSensitive = isSensitive
        self.reason = reason
        self.label = label
    }

    public static let safe = SensitivityCheckResult(isSensitive: false, reason: nil, label: nil)
}

public enum PrivacyManager {
    private static let patterns: [(pattern: String, reason: String, label: String)] = [
        ("-----BEGIN (?:RSA |EC |OPENSSH |PGP )?PRIVATE KEY-----", "Private cryptographic key", "Private Key"),
        ("\\bsk-(?:proj-|ant-|live-|test-)?[A-Za-z0-9_-]{12,}", "API secret key", "API Key"),
        ("\\brk_(?:live|test)_[A-Za-z0-9]{12,}", "Stripe restricted API key", "API Key"),
        ("\\bwhsec_[A-Za-z0-9]{12,}", "Webhook signing secret", "API Key"),
        ("\\bgh[pousr]_[A-Za-z0-9_]{12,}", "GitHub access token", "Token"),
        ("\\bgithub_pat_[A-Za-z0-9_]{16,}", "GitHub fine-grained token", "Token"),
        ("\\bglpat-[A-Za-z0-9_-]{12,}", "GitLab access token", "Token"),
        ("\\bxox[baprs]-[A-Za-z0-9-]{10,}", "Slack token", "Token"),
        ("\\bnpm_[A-Za-z0-9]{16,}", "npm access token", "Token"),
        ("\\bhf_[A-Za-z0-9]{16,}", "Hugging Face token", "Token"),
        ("\\bAKIA[0-9A-Z]{16}\\b", "AWS access key ID", "API Key"),
        ("\\bAIza[0-9A-Za-z_-]{20,}", "Google API key", "API Key"),
        ("(?i)\\bbearer\\s+[A-Za-z0-9._\\-]{16,}", "Bearer access token", "Token"),
        ("(?i)\\b(api_key|apikey|secret_key|client_secret)\\s*[:=]\\s*['\"]?[^\\s'\"]{6,}", "API key assignment", "API Key"),
        ("(?i)\\b(access_token|auth_token|refresh_token)\\s*[:=]\\s*['\"]?[^\\s'\"]{6,}", "Token assignment", "Token"),
        ("(?i)\\b(password|passwd|pwd|db_password|secret)\\s*[:=]\\s*['\"]?[^\\s'\"]{6,}", "Password assignment", "Password")
    ]

    public static func inspect(_ text: String) -> SensitivityCheckResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .safe }

        for entry in patterns {
            if trimmed.range(of: entry.pattern, options: .regularExpression) != nil {
                return SensitivityCheckResult(isSensitive: true, reason: entry.reason, label: entry.label)
            }
        }

        // Conservative standalone password heuristic: single token (no whitespace/URL/path/UUID/code)
        // with length 10..64 containing upper, lower, digit, and a password symbol.
        if isLikelyStandalonePassword(trimmed) {
            return SensitivityCheckResult(isSensitive: true, reason: "Detected password", label: "Password")
        }

        return .safe
    }

    private static func isLikelyStandalonePassword(_ text: String) -> Bool {
        guard text.count >= 10, text.count <= 64 else { return false }
        guard !text.contains(" "), !text.contains("\n"), !text.contains("\t") else { return false }
        let lower = text.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || text.hasPrefix("/") || text.hasPrefix("~") || text.hasPrefix("#") {
            return false
        }
        if UUID(uuidString: text) != nil { return false }
        // Reject common code syntax
        if text.contains("()") || text.contains("{") || text.contains("}") || text.contains(";") || text.contains("->") || text.contains("::") {
            return false
        }
        let hasUpper = text.range(of: "[A-Z]", options: .regularExpression) != nil
        let hasLower = text.range(of: "[a-z]", options: .regularExpression) != nil
        let hasDigit = text.range(of: "[0-9]", options: .regularExpression) != nil
        let hasSpecial = text.range(of: "[!@#$%^&*?+=~]", options: .regularExpression) != nil
        return hasUpper && hasLower && hasDigit && hasSpecial
    }

    public static func isAppExcluded(bundleID: String?, settings: AppSettings) -> Bool {
        guard let bundleID else { return false }
        return settings.excludedBundleIDs.contains { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
    }
}
