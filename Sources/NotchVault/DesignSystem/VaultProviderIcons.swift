import SwiftUI
import NotchVaultCore

public struct VaultProviderBrand: Equatable, Sendable {
    public let name: String
    public let backgroundHex: String
    public let foregroundHex: String
    public let style: MarkStyle

    public enum MarkStyle: Equatable, Sendable {
        case monogram(String)
        case symbol(String)
        case triangleUp
        case anthropicMark
        case openaiMark
        case stripeMark
    }

    public static func detect(title: String, maskedPreview: String? = nil, kindLabel: String? = nil) -> VaultProviderBrand {
        let lowerTitle = title.lowercased()
        let lowerMask = (maskedPreview ?? "").lowercased()
        let combined = lowerTitle + " " + lowerMask

        // AI & LLM Providers
        if combined.contains("anthropic") || combined.contains("claude") || lowerMask.hasPrefix("sk-ant") {
            return VaultProviderBrand(name: "Anthropic", backgroundHex: "#D97757", foregroundHex: "#FFFFFF", style: .anthropicMark)
        }
        if combined.contains("openai") || combined.contains("chatgpt") || combined.contains("gpt") || lowerMask.hasPrefix("sk-proj") {
            return VaultProviderBrand(name: "OpenAI", backgroundHex: "#10A37F", foregroundHex: "#FFFFFF", style: .openaiMark)
        }
        if combined.contains("gemini") || combined.contains("google") || combined.contains("gcp") || lowerMask.hasPrefix("aiza") {
            return VaultProviderBrand(name: "Google", backgroundHex: "#2563EB", foregroundHex: "#FFFFFF", style: .symbol("sparkles"))
        }
        if combined.contains("firebase") {
            return VaultProviderBrand(name: "Firebase", backgroundHex: "#F59E0B", foregroundHex: "#FFFFFF", style: .symbol("flame.fill"))
        }
        if combined.contains("hugging") || lowerTitle.contains("hf ") || lowerMask.hasPrefix("hf_") {
            return VaultProviderBrand(name: "Hugging Face", backgroundHex: "#FACC15", foregroundHex: "#1F2937", style: .monogram("HF"))
        }
        if combined.contains("groq") {
            return VaultProviderBrand(name: "Groq", backgroundHex: "#F55036", foregroundHex: "#FFFFFF", style: .monogram("Gq"))
        }
        if combined.contains("mistral") {
            return VaultProviderBrand(name: "Mistral", backgroundHex: "#FA520F", foregroundHex: "#FFFFFF", style: .monogram("M"))
        }
        if combined.contains("cohere") {
            return VaultProviderBrand(name: "Cohere", backgroundHex: "#39594D", foregroundHex: "#FFFFFF", style: .monogram("Co"))
        }
        if combined.contains("perplexity") {
            return VaultProviderBrand(name: "Perplexity", backgroundHex: "#0891B2", foregroundHex: "#FFFFFF", style: .symbol("sparkle"))
        }
        if combined.contains("elevenlabs") || combined.contains("eleven labs") {
            return VaultProviderBrand(name: "ElevenLabs", backgroundHex: "#111827", foregroundHex: "#FFFFFF", style: .monogram("11"))
        }
        if combined.contains("replicate") {
            return VaultProviderBrand(name: "Replicate", backgroundHex: "#18181B", foregroundHex: "#FFFFFF", style: .monogram("R8"))
        }

        // Cloud Infrastructure
        if combined.contains("aws") || combined.contains("amazon") || combined.contains("bedrock") || combined.contains("s3") || lowerMask.hasPrefix("akia") {
            return VaultProviderBrand(name: "AWS", backgroundHex: "#FF9900", foregroundHex: "#111827", style: .monogram("AWS"))
        }
        if combined.contains("azure") || combined.contains("microsoft") || combined.contains("entra") {
            return VaultProviderBrand(name: "Azure", backgroundHex: "#0078D4", foregroundHex: "#FFFFFF", style: .symbol("cloud.fill"))
        }
        if combined.contains("cloudflare") || combined.contains("workers") || combined.contains(" r2") {
            return VaultProviderBrand(name: "Cloudflare", backgroundHex: "#F38020", foregroundHex: "#FFFFFF", style: .symbol("cloud.bolt.fill"))
        }
        if combined.contains("vercel") {
            return VaultProviderBrand(name: "Vercel", backgroundHex: "#0F172A", foregroundHex: "#FFFFFF", style: .triangleUp)
        }
        if combined.contains("netlify") {
            return VaultProviderBrand(name: "Netlify", backgroundHex: "#00C7B7", foregroundHex: "#0F172A", style: .monogram("N"))
        }
        if combined.contains("digitalocean") || combined.contains("digital ocean") {
            return VaultProviderBrand(name: "DigitalOcean", backgroundHex: "#0080FF", foregroundHex: "#FFFFFF", style: .monogram("DO"))
        }
        if combined.contains("fly.io") || combined.contains("flyio") {
            return VaultProviderBrand(name: "Fly.io", backgroundHex: "#7C3AED", foregroundHex: "#FFFFFF", style: .symbol("paperplane.fill"))
        }
        if combined.contains("heroku") {
            return VaultProviderBrand(name: "Heroku", backgroundHex: "#430098", foregroundHex: "#FFFFFF", style: .monogram("H"))
        }
        if combined.contains("render") {
            return VaultProviderBrand(name: "Render", backgroundHex: "#111827", foregroundHex: "#FFFFFF", style: .monogram("Re"))
        }

        // Source Control & Packages
        if combined.contains("github") || lowerMask.hasPrefix("ghp_") || lowerMask.hasPrefix("gho_") || lowerMask.hasPrefix("github_pat") {
            return VaultProviderBrand(name: "GitHub", backgroundHex: "#24292F", foregroundHex: "#FFFFFF", style: .symbol("chevron.left.forwardslash.chevron.right"))
        }
        if combined.contains("gitlab") || lowerMask.hasPrefix("glpat") {
            return VaultProviderBrand(name: "GitLab", backgroundHex: "#FC6D26", foregroundHex: "#FFFFFF", style: .monogram("GL"))
        }
        if combined.contains("bitbucket") {
            return VaultProviderBrand(name: "Bitbucket", backgroundHex: "#0052CC", foregroundHex: "#FFFFFF", style: .monogram("BB"))
        }
        if combined.contains("npm") || lowerMask.hasPrefix("npm_") {
            return VaultProviderBrand(name: "npm", backgroundHex: "#CB3837", foregroundHex: "#FFFFFF", style: .monogram("npm"))
        }
        if combined.contains("docker") {
            return VaultProviderBrand(name: "Docker", backgroundHex: "#2496ED", foregroundHex: "#FFFFFF", style: .symbol("shippingbox.fill"))
        }

        // Payments, Auth & SaaS
        if combined.contains("stripe") || lowerMask.hasPrefix("sk_live") || lowerMask.hasPrefix("rk_live") || lowerMask.hasPrefix("pk_live") || lowerMask.hasPrefix("whsec") {
            return VaultProviderBrand(name: "Stripe", backgroundHex: "#635BFF", foregroundHex: "#FFFFFF", style: .stripeMark)
        }
        if combined.contains("shopify") {
            return VaultProviderBrand(name: "Shopify", backgroundHex: "#95BF47", foregroundHex: "#FFFFFF", style: .symbol("bag.fill"))
        }
        if combined.contains("auth0") {
            return VaultProviderBrand(name: "Auth0", backgroundHex: "#EB5424", foregroundHex: "#FFFFFF", style: .monogram("A0"))
        }
        if combined.contains("clerk") {
            return VaultProviderBrand(name: "Clerk", backgroundHex: "#6C47FF", foregroundHex: "#FFFFFF", style: .symbol("person.badge.key.fill"))
        }
        if combined.contains("apple") || combined.contains("icloud") || combined.contains("app store") {
            return VaultProviderBrand(name: "Apple", backgroundHex: "#1F2937", foregroundHex: "#FFFFFF", style: .symbol("apple.logo"))
        }
        if combined.contains("meta") || combined.contains("facebook") || combined.contains("instagram") || combined.contains("whatsapp") {
            return VaultProviderBrand(name: "Meta", backgroundHex: "#0668E1", foregroundHex: "#FFFFFF", style: .symbol("infinity"))
        }

        // Databases & Storage
        if combined.contains("supabase") {
            return VaultProviderBrand(name: "Supabase", backgroundHex: "#3ECF8E", foregroundHex: "#0F172A", style: .symbol("bolt.fill"))
        }
        if combined.contains("neon") {
            return VaultProviderBrand(name: "Neon", backgroundHex: "#00E599", foregroundHex: "#0F172A", style: .monogram("N"))
        }
        if combined.contains("mongo") || combined.contains("atlas") {
            return VaultProviderBrand(name: "MongoDB", backgroundHex: "#00ED64", foregroundHex: "#001E2B", style: .symbol("leaf.fill"))
        }
        if combined.contains("redis") || combined.contains("upstash") {
            return VaultProviderBrand(name: "Redis", backgroundHex: "#DC382D", foregroundHex: "#FFFFFF", style: .symbol("memorychip.fill"))
        }
        if combined.contains("postgres") || combined.contains("mysql") || combined.contains("database") || lowerTitle.contains(" db") || lowerTitle.hasPrefix("db ") || combined.contains("sql") || combined.contains("rds") {
            return VaultProviderBrand(name: "Database", backgroundHex: "#336791", foregroundHex: "#FFFFFF", style: .symbol("cylinder.split.1x2.fill"))
        }

        // Messaging, Monitoring & Productivity
        if combined.contains("slack") || lowerMask.hasPrefix("xoxb") || lowerMask.hasPrefix("xoxp") {
            return VaultProviderBrand(name: "Slack", backgroundHex: "#4A154B", foregroundHex: "#FFFFFF", style: .symbol("number"))
        }
        if combined.contains("discord") {
            return VaultProviderBrand(name: "Discord", backgroundHex: "#5865F2", foregroundHex: "#FFFFFF", style: .symbol("bubble.left.and.bubble.right.fill"))
        }
        if combined.contains("twilio") {
            return VaultProviderBrand(name: "Twilio", backgroundHex: "#F22F46", foregroundHex: "#FFFFFF", style: .symbol("phone.fill"))
        }
        if combined.contains("sendgrid") || combined.contains("resend") || combined.contains("postmark") || combined.contains("mailgun") {
            return VaultProviderBrand(name: "Email", backgroundHex: "#2563EB", foregroundHex: "#FFFFFF", style: .symbol("paperplane.fill"))
        }
        if combined.contains("sentry") {
            return VaultProviderBrand(name: "Sentry", backgroundHex: "#362D59", foregroundHex: "#FFFFFF", style: .symbol("exclamationmark.triangle.fill"))
        }
        if combined.contains("datadog") {
            return VaultProviderBrand(name: "Datadog", backgroundHex: "#632CA6", foregroundHex: "#FFFFFF", style: .symbol("waveform.path.ecg"))
        }
        if combined.contains("linear") {
            return VaultProviderBrand(name: "Linear", backgroundHex: "#5E6AD2", foregroundHex: "#FFFFFF", style: .monogram("L"))
        }
        if combined.contains("notion") {
            return VaultProviderBrand(name: "Notion", backgroundHex: "#111827", foregroundHex: "#FFFFFF", style: .monogram("N"))
        }
        if combined.contains("figma") {
            return VaultProviderBrand(name: "Figma", backgroundHex: "#A259FF", foregroundHex: "#FFFFFF", style: .monogram("F"))
        }
        if combined.contains("ssh") || combined.contains("gpg") || combined.contains("pem") || combined.contains("rsa") || (kindLabel ?? "").lowercased().contains("private") {
            return VaultProviderBrand(name: "Private Key", backgroundHex: "#7C3AED", foregroundHex: "#FFFFFF", style: .symbol("key.horizontal.fill"))
        }
        if (kindLabel ?? "").lowercased().contains("password") || lowerTitle.contains("password") || lowerTitle.contains("login") {
            return VaultProviderBrand(name: "Password", backgroundHex: "#4F46E5", foregroundHex: "#FFFFFF", style: .symbol("key.fill"))
        }

        // OpenAI generic `sk-` fallback only after Anthropic (`sk-ant`) & Stripe (`sk_live`)
        if lowerMask.hasPrefix("sk-") {
            return VaultProviderBrand(name: "OpenAI", backgroundHex: "#10A37F", foregroundHex: "#FFFFFF", style: .openaiMark)
        }

        return VaultProviderBrand(name: "Vault", backgroundHex: "#10B981", foregroundHex: "#FFFFFF", style: .symbol("lock.shield.fill"))
    }
}

public struct VaultProviderIconView: View {
    public let title: String
    public var maskedPreview: String?
    public var kindLabel: String?
    public var size: CGFloat

    public init(title: String, maskedPreview: String? = nil, kindLabel: String? = nil, size: CGFloat = 38) {
        self.title = title
        self.maskedPreview = maskedPreview
        self.kindLabel = kindLabel
        self.size = size
    }

    public var body: some View {
        let brand = VaultProviderBrand.detect(title: title, maskedPreview: maskedPreview, kindLabel: kindLabel)
        let bg = Color(hex: brand.backgroundHex)
        let fg = Color(hex: brand.foregroundHex)
        let radius = size * 0.25

        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [bg.opacity(0.92), bg],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6)
                )
                .shadow(color: bg.opacity(0.24), radius: size * 0.12, y: size * 0.04)

            markView(brand.style, foreground: fg)
        }
        .help(brand.name == "Vault" ? "Encrypted Vault Secret" : "\(brand.name) Secret")
    }

    @ViewBuilder
    private func markView(_ style: VaultProviderBrand.MarkStyle, foreground: Color) -> some View {
        switch style {
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(foreground)

        case .monogram(let text):
            let factor: CGFloat = text.count >= 3 ? 0.27 : (text.count == 2 ? 0.34 : 0.44)
            Text(text)
                .font(.system(size: size * factor, weight: .heavy, design: .rounded))
                .foregroundStyle(foreground)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

        case .triangleUp:
            Path { p in
                let w = size * 0.44
                let h = size * 0.38
                p.move(to: CGPoint(x: w / 2, y: 0))
                p.addLine(to: CGPoint(x: w, y: h))
                p.addLine(to: CGPoint(x: 0, y: h))
                p.closeSubpath()
            }
            .fill(foreground)
            .frame(width: size * 0.44, height: size * 0.38)

        case .anthropicMark:
            Text("A\\")
                .font(.system(size: size * 0.37, weight: .black, design: .serif))
                .tracking(-1.0)
                .foregroundStyle(foreground)

        case .openaiMark:
            Image(systemName: "hexagon.fill")
                .font(.system(size: size * 0.46, weight: .bold))
                .foregroundStyle(foreground.opacity(0.25))
                .overlay(
                    Image(systemName: "asterisk")
                        .font(.system(size: size * 0.40, weight: .black))
                        .foregroundStyle(foreground)
                )

        case .stripeMark:
            Text("S")
                .font(.system(size: size * 0.48, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(foreground)
        }
    }
}
