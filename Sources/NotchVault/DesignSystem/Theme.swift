import SwiftUI
import NotchVaultCore

public enum NotchVaultMotion {
    /// Snappy, fluid spring for notch expansion and morphing (like Dynamic Island).
    public static let notchMorph = Animation.spring(response: 0.36, dampingFraction: 0.80, blendDuration: 0.08)
    /// Crisp interactive spring for filter pills, tabs, and selection slides.
    public static let pillSlide = Animation.spring(response: 0.28, dampingFraction: 0.84)
    /// Tactile spring for 3D card hover tilt & elevation.
    public static let cardTilt = Animation.interactiveSpring(response: 0.24, dampingFraction: 0.72)
    /// Gentle reset spring when pointer leaves a 3D card.
    public static let cardReset = Animation.spring(response: 0.45, dampingFraction: 0.74)
    /// Fast, non-blocking transition for list insertion, deletion, and toast banners.
    public static let crisp = Animation.spring(response: 0.26, dampingFraction: 0.86)
    /// Smooth, unhurried particle disintegration duration when an item vanishes upon deletion.
    public static let vanish = Animation.easeOut(duration: 0.76)
    /// Gentle collapse curve as neighboring rows slide in after an item finishes vanishing.
    public static let vanishCollapse = Animation.spring(response: 0.38, dampingFraction: 0.88)
}

public enum NotchVaultTheme {
    // Concept D palette: Porcelain White & Cool Ice paired with Vivid Royal Blue → Indigo
    public static let indigo = Color(hex: "#4F46E5")
    public static let blue = Color(hex: "#2563EB")
    public static let cyan = Color(hex: "#0EA5E9")
    public static let mint = Color(hex: "#10B981")
    public static let amber = Color(hex: "#F59E0B")
    public static let coral = Color(hex: "#F43F5E")
    public static let violet = Color(hex: "#7C3AED")

    public static func canvas(isLight: Bool) -> Color {
        isLight ? Color(hex: "#F2F6FC") : Color(hex: "#0D111A")
    }

    public static func listCanvas(isLight: Bool) -> Color {
        isLight ? Color(hex: "#F8FAFE") : Color(hex: "#111622")
    }

    public static func card(isLight: Bool) -> Color {
        isLight ? Color.white : Color(hex: "#171D2B")
    }

    public static func cardBorder(isLight: Bool) -> Color {
        isLight ? Color(hex: "#CBD5E1").opacity(0.75) : Color.white.opacity(0.10)
    }

    public static let aiGradient = LinearGradient(
        colors: [blue, indigo, Color(hex: "#7C3AED")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static func tagColor(for tag: String) -> Color {
        let lower = tag.lowercased()
        if lower.contains("password") || lower.contains("private key") || lower.contains("secret") {
            return coral
        }
        if lower.contains("token") || lower.contains("api key") || lower.contains("jwt") || lower.contains("auth") {
            return amber
        }
        if ["swift", "swiftui", "python", "javascript", "typescript", "rust", "go", "java", "c++", "react"].contains(lower) {
            return violet
        }
        if ["sql", "query", "join", "json", "xml", "yaml"].contains(lower) {
            return mint
        }
        if ["docker", "kubernetes", "git", "cli", "shell"].contains(lower) {
            return blue
        }
        return .secondary
    }

    // Semantic surfaces that automatically adapt to Light & Dark Mode
    public static let surfaceFill = Color(nsColor: .controlBackgroundColor)
    public static let subtleBorder = Color(nsColor: .separatorColor)
    public static let codeBackground = Color(nsColor: .textBackgroundColor)

    public static let brandGradient = LinearGradient(
        colors: [blue, indigo],
        startPoint: .top,
        endPoint: .bottom
    )

    public static let specularStroke = LinearGradient(
        colors: [
            Color.white.opacity(0.32),
            Color.white.opacity(0.08),
            Color.white.opacity(0.03),
            Color.white.opacity(0.14)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 3:
            (r, g, b, a) = (((int >> 8) * 17), ((int >> 4 & 0xF) * 17), ((int & 0xF) * 17), 255)
        case 6:
            (r, g, b, a) = (int >> 16, int >> 8 & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (10, 132, 255, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

public extension ContentKind {
    var badgeColor: Color {
        switch self {
        case .json: return Color(hex: "#30D158")
        case .jwt: return Color(hex: "#FF9F0A")
        case .sql: return Color(hex: "#0A84FF")
        case .url: return Color(hex: "#5AC8FA")
        case .hexColor: return Color(hex: "#FF375F")
        case .uuid: return Color(hex: "#5E5CE6")
        case .shell: return Color(hex: "#FF9F0A")
        case .code: return Color(hex: "#BF5AF2")
        case .timestamp: return Color(hex: "#64D2FF")
        case .base64: return Color(hex: "#BF5AF2")
        case .image: return Color(hex: "#FF375F")
        case .fileReference: return Color(hex: "#0A84FF")
        case .html, .xml: return Color(hex: "#FF9F0A")
        case .css: return Color(hex: "#5AC8FA")
        case .markdown: return Color(hex: "#30D158")
        case .email: return Color(hex: "#0A84FF")
        case .phone: return Color(hex: "#30D158")
        case .plainText: return .secondary
        }
    }
}

// MARK: - Native macOS Liquid Glass Modifiers

public struct LiquidGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    var interactive: Bool = false
    var highlighted: Bool = false
    var shadowRadius: CGFloat = 14
    var shadowY: CGFloat = 6

    public func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    interactive ? .regular.interactive() : .regular,
                    in: shape
                )
                .overlay(
                    shape.strokeBorder(
                        highlighted
                            ? AnyShapeStyle(Color.accentColor.opacity(0.65))
                            : AnyShapeStyle(NotchVaultTheme.specularStroke),
                        lineWidth: highlighted ? 1.15 : 0.7
                    )
                )
                .shadow(
                    color: Color.black.opacity(highlighted ? 0.30 : 0.20),
                    radius: shadowRadius,
                    x: 0,
                    y: shadowY
                )
        } else {
            fallbackSurface(content)
        }
        #else
        fallbackSurface(content)
        #endif
    }

    private func fallbackSurface(_ content: Content) -> some View {
        content
            .background(shape.fill(.ultraThinMaterial))
            .overlay(
                shape.strokeBorder(
                    highlighted
                        ? AnyShapeStyle(Color.accentColor.opacity(0.65))
                        : AnyShapeStyle(NotchVaultTheme.specularStroke),
                    lineWidth: highlighted ? 1.15 : 0.75
                )
            )
            .shadow(
                color: Color.black.opacity(highlighted ? 0.32 : 0.22),
                radius: shadowRadius,
                x: 0,
                y: shadowY
            )
    }
}

public extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 16,
        interactive: Bool = false,
        highlighted: Bool = false,
        shadowRadius: CGFloat = 12,
        shadowY: CGFloat = 5
    ) -> some View {
        modifier(
            LiquidGlassSurface(
                shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                interactive: interactive,
                highlighted: highlighted,
                shadowRadius: shadowRadius,
                shadowY: shadowY
            )
        )
    }

    func liquidGlassCapsule(interactive: Bool = false, highlighted: Bool = false) -> some View {
        modifier(
            LiquidGlassSurface(
                shape: Capsule(style: .continuous),
                interactive: interactive,
                highlighted: highlighted,
                shadowRadius: 10,
                shadowY: 4
            )
        )
    }

    func liquidGlassShape<S: InsettableShape>(
        _ shape: S,
        interactive: Bool = false,
        highlighted: Bool = false,
        shadowRadius: CGFloat = 18,
        shadowY: CGFloat = 10
    ) -> some View {
        modifier(
            LiquidGlassSurface(
                shape: shape,
                interactive: interactive,
                highlighted: highlighted,
                shadowRadius: shadowRadius,
                shadowY: shadowY
            )
        )
    }

    /// Native macOS 26+ Liquid Glass button style with clean fallback on macOS 14–15.
    @ViewBuilder
    func nativeGlassButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
        #else
        self.buttonStyle(.bordered)
        #endif
    }

    /// Native macOS 26+ prominent tinted Liquid Glass button style with clean fallback on macOS 14–15.
    @ViewBuilder
    func nativeGlassProminentButton() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
        #else
        self.buttonStyle(.borderedProminent)
        #endif
    }

    /// Native interactive Liquid Glass pill/chip with optional tint & morph ID.
    @ViewBuilder
    func nativeGlassChip(
        isActive: Bool,
        tint: Color = .accentColor,
        morphID: String? = nil,
        namespace: Namespace.ID? = nil
    ) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let base = self.glassEffect(
                isActive ? .regular.tint(tint.opacity(0.38)).interactive() : .regular.interactive(),
                in: Capsule(style: .continuous)
            )
            if let morphID, let namespace {
                base.glassEffectID(morphID, in: namespace)
            } else {
                base
            }
        } else {
            self.background(
                Capsule(style: .continuous)
                    .fill(isActive ? tint.opacity(0.22) : Color.primary.opacity(0.06))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(isActive ? tint.opacity(0.45) : Color.primary.opacity(0.10), lineWidth: 0.65)
            )
        }
        #else
        self.background(
            Capsule(style: .continuous)
                .fill(isActive ? tint.opacity(0.22) : Color.primary.opacity(0.06))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(isActive ? tint.opacity(0.45) : Color.primary.opacity(0.10), lineWidth: 0.65)
        )
        #endif
    }

    /// Subtle Liquid Glass container for text inputs & search bars.
    @ViewBuilder
    func glassInputField(cornerRadius: CGFloat = 12) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self
                .glassEffect(.regular.interactive(), in: shape)
                .overlay(
                    shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.65)
                )
        } else {
            self
                .background(shape.fill(.ultraThinMaterial))
                .overlay(
                    shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.7)
                )
        }
        #else
        self
            .background(shape.fill(.ultraThinMaterial))
            .overlay(
                shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.7)
            )
        #endif
    }
}

/// Wrapper around native macOS 26+ `GlassEffectContainer` so neighboring Liquid Glass
/// buttons, pills, and badges visually blend and morph smoothly.
public struct GlassGroup<Content: View>: View {
    public var spacing: CGFloat
    @ViewBuilder public var content: () -> Content

    public init(spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// Shared tactile sliding switch with smooth offset glide and subtle elastic pill stretch.
public struct NotchVaultToggle: View {
    @Binding public var isOn: Bool
    public var tint: Color
    public var isLight: Bool
    public var compact: Bool

    @State private var isStretching = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isOn: Binding<Bool>, tint: Color = NotchVaultTheme.blue, isLight: Bool, compact: Bool = false) {
        self._isOn = isOn
        self.tint = tint
        self.isLight = isLight
        self.compact = compact
    }

    private var trackWidth: CGFloat { compact ? 32 : 42 }
    private var trackHeight: CGFloat { compact ? 18 : 24 }
    private var padding: CGFloat { compact ? 2 : 2 }
    private var knobRest: CGFloat { trackHeight - padding * 2 }
    private var knobWidth: CGFloat { isStretching && !reduceMotion ? knobRest + (compact ? 5 : 6.5) : knobRest }
    private var knobOffsetX: CGFloat {
        isOn ? (trackWidth - padding - knobWidth) : padding
    }

    public var body: some View {
        Button {
            if reduceMotion {
                isOn.toggle()
                return
            }
            withAnimation(.easeOut(duration: 0.11)) {
                isStretching = true
            }
            withAnimation(.spring(response: 0.30, dampingFraction: 0.72)) {
                isOn.toggle()
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.76)) {
                    isStretching = false
                }
            }
        } label: {
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(
                        isOn
                            ? AnyShapeStyle(LinearGradient(colors: [tint.opacity(0.90), tint], startPoint: .top, endPoint: .bottom))
                            : AnyShapeStyle(isLight ? Color(hex: "#CBD5E1") : Color.white.opacity(0.18))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isOn ? tint.opacity(0.38) : Color.primary.opacity(isLight ? 0.08 : 0.14),
                                lineWidth: 0.65
                            )
                    )
                    .frame(width: trackWidth, height: trackHeight)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: isOn)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.white, Color(white: 0.96)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.85), lineWidth: 0.5)
                    )
                    .frame(width: knobWidth, height: knobRest)
                    .shadow(color: Color.black.opacity(isLight ? 0.18 : 0.38), radius: compact ? 2 : 3, y: 1)
                    .offset(x: knobOffsetX)
            }
            .frame(width: trackWidth, height: trackHeight)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}
