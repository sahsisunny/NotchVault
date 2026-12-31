import SwiftUI
import NotchVaultCore

public struct NotchCapturePalette {
    public let primary: Color
    public let secondary: Color
    public let tertiary: Color
    public let highlight: Color
    public let symbol: String

    public static func palette(for event: NotchLiveEvent) -> NotchCapturePalette {
        let upper = event.label.uppercased()
        if upper.contains("VAULT") || upper.contains("SECRET") || upper.contains("KEY") {
            return NotchCapturePalette(
                primary: Color(hex: "#10B981"),
                secondary: Color(hex: "#06B6D4"),
                tertiary: Color(hex: "#34D399"),
                highlight: Color(hex: "#CCFBF1"),
                symbol: "lock.shield.fill"
            )
        }
        switch event.kind {
        case .code, .sql, .html, .css, .xml:
            return NotchCapturePalette(
                primary: Color(hex: "#2563EB"),
                secondary: Color(hex: "#7C3AED"),
                tertiary: Color(hex: "#0EA5E9"),
                highlight: Color(hex: "#DBEAFE"),
                symbol: "chevron.left.forwardslash.chevron.right"
            )
        case .json, .jwt:
            return NotchCapturePalette(
                primary: Color(hex: "#F59E0B"),
                secondary: Color(hex: "#EA580C"),
                tertiary: Color(hex: "#FCD34D"),
                highlight: Color(hex: "#FEF3C7"),
                symbol: "curlybraces"
            )
        case .image:
            return NotchCapturePalette(
                primary: Color(hex: "#F43F5E"),
                secondary: Color(hex: "#9333EA"),
                tertiary: Color(hex: "#FB7185"),
                highlight: Color(hex: "#FCE7F3"),
                symbol: "photo.fill"
            )
        case .hexColor:
            return NotchCapturePalette(
                primary: Color(hex: "#7C3AED"),
                secondary: Color(hex: "#EC4899"),
                tertiary: Color(hex: "#06B6D4"),
                highlight: Color(hex: "#EDE9FE"),
                symbol: "paintpalette.fill"
            )
        case .url:
            return NotchCapturePalette(
                primary: Color(hex: "#0EA5E9"),
                secondary: Color(hex: "#4F46E5"),
                tertiary: Color(hex: "#22D3EE"),
                highlight: Color(hex: "#E0F2FE"),
                symbol: "link"
            )
        case .fileReference:
            return NotchCapturePalette(
                primary: Color(hex: "#3B82F6"),
                secondary: Color(hex: "#06B6D4"),
                tertiary: Color(hex: "#60A5FA"),
                highlight: Color(hex: "#E0F2FE"),
                symbol: "doc.fill"
            )
        case .shell:
            return NotchCapturePalette(
                primary: Color(hex: "#10B981"),
                secondary: Color(hex: "#2563EB"),
                tertiary: Color(hex: "#2DD4BF"),
                highlight: Color(hex: "#D1FAE5"),
                symbol: "terminal.fill"
            )
        default:
            return NotchCapturePalette(
                primary: Color(hex: "#2563EB"),
                secondary: Color(hex: "#6366F1"),
                tertiary: Color(hex: "#38BDF8"),
                highlight: Color.white,
                symbol: "doc.on.clipboard.fill"
            )
        }
    }
}

/// GPU-rendered notch capture FX supporting 4 selectable styles:
/// 1. `auroraIngest` — Magnetic comet streams + additive liquid aurora + diagonal glass sheen
/// 2. `contourPulse` — Racing angular-gradient neon border + sonar rings + outward sparkles
/// 3. `shockwaveRipple` — Smooth concentric expanding light ripples + bottom halo bloom
/// 4. `minimalSlide` — Calm hairline shimmer bar + faint top-to-bottom tint wash
public struct NotchCaptureEffectModifier: ViewModifier {
    let event: NotchLiveEvent?
    let shape: NotchShape
    let style: NotchCopyAnimationStyle
    let reduceMotion: Bool

    @State private var activeEventID: UUID?
    @State private var startTime: Date?
    @State private var activePalette: NotchCapturePalette = NotchCapturePalette(
        primary: NotchVaultTheme.blue,
        secondary: NotchVaultTheme.indigo,
        tertiary: NotchVaultTheme.cyan,
        highlight: .white,
        symbol: "doc.on.clipboard.fill"
    )

    private static let duration: TimeInterval = 1.65

    public func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion, style != .none, let startTime, activeEventID != nil {
                    TimelineView(.animation) { timeline in
                        let elapsed = max(0, timeline.date.timeIntervalSince(startTime))
                        if elapsed <= Self.duration {
                            let progress = min(1.0, elapsed / Self.duration)
                            switch style {
                            case .none:
                                EmptyView()
                            case .auroraIngest:
                                auroraIngestOverlay(progress: progress)
                            case .contourPulse:
                                contourPulseOverlay(progress: progress)
                            case .shockwaveRipple:
                                shockwaveRippleOverlay(progress: progress)
                            case .minimalSlide:
                                minimalSlideOverlay(progress: progress)
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: event?.id, initial: true) { _, newID in
                guard !reduceMotion, style != .none, let newID, let event else {
                    activeEventID = nil
                    startTime = nil
                    return
                }
                activeEventID = newID
                activePalette = NotchCapturePalette.palette(for: event)
                startTime = Date()
            }
    }

    // MARK: - Style 1: Aurora Ingest
    @ViewBuilder
    private func auroraIngestOverlay(progress: Double) -> some View {
        ZStack {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let auroraFadeIn = min(1.0, progress / 0.14)
                let auroraFadeOut = progress < 0.56 ? 1.0 : max(0.0, 1.0 - (progress - 0.56) / 0.42)
                let auroraAlpha = auroraFadeIn * auroraFadeOut

                Canvas(rendersAsynchronously: true) { context, _ in
                    context.blendMode = .plusLighter
                    let colors = [activePalette.primary, activePalette.secondary, activePalette.tertiary, activePalette.highlight]
                    for i in 0..<4 {
                        let phase = Double(i) * 1.55 + progress * Double.pi * 1.6
                        let ox = w * CGFloat(0.22 + 0.56 * (0.5 + 0.5 * sin(phase)))
                        let oy = h - CGFloat(14 + 18 * (0.5 + 0.5 * cos(phase * 0.9)))
                        let radius = CGFloat(38 + 16 * sin(phase * 1.3))
                        let rect = CGRect(x: ox - radius, y: oy - radius, width: radius * 2, height: radius * 2)
                        let orbAlpha = auroraAlpha * (i == 3 ? 0.18 : 0.30)
                        let grad = Gradient(colors: [
                            colors[i].opacity(orbAlpha),
                            colors[i].opacity(orbAlpha * 0.32),
                            .clear
                        ])
                        context.fill(
                            Path(ellipseIn: rect),
                            with: .radialGradient(grad, center: CGPoint(x: ox, y: oy), startRadius: 0, endRadius: radius)
                        )
                    }
                }
                .allowsHitTesting(false)

                let sheenT = (progress - 0.22) / 0.44
                if sheenT > 0 && sheenT < 1 {
                    let sheenX = -w * 0.45 + w * 1.9 * CGFloat(sheenT)
                    let sheenFade = sin(sheenT * .pi)
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.22 * sheenFade), activePalette.highlight.opacity(0.14 * sheenFade), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: w * 0.36, height: h * 1.8)
                    .rotationEffect(.degrees(22))
                    .position(x: sheenX, y: h * 0.6)
                }
            }
            .clipShape(shape)

            let rimImpact = max(0.0, sin(min(1.0, progress / 0.55) * .pi))
            let rimFade = progress < 0.42 ? rimImpact : max(0.0, 1.0 - (progress - 0.42) / 0.45)
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.clear, activePalette.primary.opacity(0.45), activePalette.highlight.opacity(0.95), activePalette.secondary.opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.4
                )
                .opacity(rimFade * 0.92)
        }
        .clipShape(shape)
    }

    // MARK: - Style 2: Contour Pulse
    @ViewBuilder
    private func contourPulseOverlay(progress: Double) -> some View {
        let fadeIn = min(1.0, progress / 0.08)
        let strokeFadeOut = progress < 0.45 ? 1.0 : max(0.0, 1.0 - (progress - 0.45) / 0.48)
        let strokeOpacity = fadeIn * strokeFadeOut
        let sweepAngle = Angle(degrees: progress * 460.0 - 90.0)
        let aurora = AngularGradient(
            gradient: Gradient(colors: [
                activePalette.primary.opacity(0.05),
                activePalette.primary,
                activePalette.highlight,
                activePalette.secondary,
                activePalette.primary.opacity(0.05)
            ]),
            center: .center,
            angle: sweepAngle
        )

        ZStack {
            shape.stroke(aurora, lineWidth: 5.5).blur(radius: 5.5).opacity(strokeOpacity * 0.80)
            shape.stroke(aurora, lineWidth: 1.8).opacity(strokeOpacity * 0.96)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let barProgress = min(1.0, progress / 0.34)
                let barFade = progress < 0.45 ? 1.0 : max(0.0, 1.0 - (progress - 0.45) / 0.40)
                let barWidth = w * 0.72 * CGFloat(1.0 - pow(1.0 - barProgress, 2.6))
                Capsule()
                    .fill(LinearGradient(colors: [activePalette.primary.opacity(0.1), activePalette.highlight, activePalette.secondary, activePalette.primary.opacity(0.1)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, barWidth), height: 2.2)
                    .opacity(barFade * fadeIn)
                    .position(x: w / 2, y: h - 1.5)

                Canvas(rendersAsynchronously: true) { context, _ in
                    let ringOrigin = CGPoint(x: 36, y: h - 22)
                    for waveIndex in 0..<2 {
                        let local = (progress - Double(waveIndex) * 0.14) / 0.60
                        guard local > 0, local < 1 else { continue }
                        let radius = CGFloat(8 + local * 24)
                        let alpha = (1.0 - local) * (1.0 - local) * (waveIndex == 0 ? 0.55 : 0.36)
                        context.stroke(
                            Path(ellipseIn: CGRect(x: ringOrigin.x - radius, y: ringOrigin.y - radius, width: radius * 2, height: radius * 2)),
                            with: .color((waveIndex == 0 ? activePalette.highlight : activePalette.primary).opacity(alpha)),
                            lineWidth: 1.4
                        )
                    }
                }
            }
        }
        .clipShape(shape)
    }

    // MARK: - Style 3: Shockwave Ripple
    @ViewBuilder
    private func shockwaveRippleOverlay(progress: Double) -> some View {
        ZStack {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                Canvas(rendersAsynchronously: true) { context, _ in
                    let center = CGPoint(x: w * 0.5, y: h - 2)
                    for wave in 0..<3 {
                        let local = (progress - Double(wave) * 0.14) / 0.74
                        guard local > 0, local < 1 else { continue }
                        let ease = 1.0 - pow(1.0 - local, 2.6)
                        let rx = w * CGFloat(0.18 + ease * 0.58)
                        let ry = CGFloat(10 + ease * 38)
                        let alpha = (1.0 - local) * (1.0 - local) * (wave == 0 ? 0.72 : (wave == 1 ? 0.48 : 0.30))
                        let ringColor = wave == 0 ? activePalette.highlight : (wave == 1 ? activePalette.primary : activePalette.secondary)
                        let rect = CGRect(x: center.x - rx, y: center.y - ry * 0.5, width: rx * 2, height: ry)
                        context.stroke(
                            Path(ellipseIn: rect),
                            with: .color(ringColor.opacity(alpha)),
                            lineWidth: CGFloat(2.2 - Double(wave) * 0.4)
                        )
                    }

                    let bloomFade = sin(min(1.0, progress / 0.65) * .pi)
                    if bloomFade > 0 {
                        let radius = w * 0.45
                        context.fill(
                            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - 24, width: radius * 2, height: 48)),
                            with: .radialGradient(
                                Gradient(colors: [activePalette.primary.opacity(0.32 * bloomFade), activePalette.secondary.opacity(0.14 * bloomFade), .clear]),
                                center: center,
                                startRadius: 0,
                                endRadius: radius
                            )
                        )
                    }
                }
            }

            let borderAlpha = sin(min(1.0, progress / 0.70) * .pi) * 0.65
            shape
                .strokeBorder(activePalette.primary.opacity(borderAlpha), lineWidth: 1.2)
        }
        .clipShape(shape)
    }

    // MARK: - Style 4: Minimal Slide
    @ViewBuilder
    private func minimalSlideOverlay(progress: Double) -> some View {
        let fade = sin(min(1.0, progress / 0.85) * .pi)
        ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: [.clear, activePalette.primary.opacity(0.14 * fade)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            shape
                .strokeBorder(activePalette.highlight.opacity(0.28 * fade), lineWidth: 0.9)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let barT = min(1.0, progress / 0.36)
                let barW = w * 0.62 * CGFloat(1.0 - pow(1.0 - barT, 3.0))
                Capsule()
                    .fill(activePalette.highlight.opacity(0.85 * fade))
                    .frame(width: max(8, barW), height: 2)
                    .position(x: w / 2, y: h - 2)
            }
        }
    }
}

/// Animated circular progress ring + icon badge contained inside the capture chin.
public struct NotchCaptureBadgeView: View {
    let symbol: String
    let primary: Color
    let highlight: Color
    let isAnimated: Bool

    @State private var appeared = false

    public init(symbol: String, primary: Color, highlight: Color, isAnimated: Bool = true) {
        self.symbol = symbol
        self.primary = primary
        self.highlight = highlight
        self.isAnimated = isAnimated
    }

    public var body: some View {
        let shown = !isAnimated || appeared
        ZStack {
            Circle()
                .fill(primary.opacity(0.22))
                .frame(width: 26, height: 26)

            Circle()
                .trim(from: 0, to: shown ? 1.0 : 0.0)
                .stroke(
                    LinearGradient(colors: [primary, highlight], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 26, height: 26)

            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(highlight)
                .opacity(shown ? 1.0 : 0.0)
                .scaleEffect(shown ? 1.0 : 0.90)
        }
        .onAppear {
            guard isAnimated else {
                appeared = true
                return
            }
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.22).delay(0.04)) {
                appeared = true
            }
        }
    }
}

/// Stroke-drawn animated checkmark badge.
public struct NotchCaptureCheckView: View {
    let primary: Color
    let highlight: Color
    let isAnimated: Bool

    @State private var drawProgress: CGFloat = 0

    public init(primary: Color, highlight: Color, isAnimated: Bool = true) {
        self.primary = primary
        self.highlight = highlight
        self.isAnimated = isAnimated
    }

    public var body: some View {
        let shownProgress: CGFloat = isAnimated ? drawProgress : 1.0
        ZStack {
            Circle()
                .fill(primary.opacity(0.25))
                .frame(width: 20, height: 20)
                .overlay(Circle().strokeBorder(highlight.opacity(0.45), lineWidth: 0.7))

            Path { path in
                path.move(to: CGPoint(x: 6, y: 10.5))
                path.addLine(to: CGPoint(x: 9, y: 13.5))
                path.addLine(to: CGPoint(x: 14.5, y: 7))
            }
            .trim(from: 0, to: shownProgress)
            .stroke(highlight, style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
            .frame(width: 20, height: 20)
        }
        .onAppear {
            guard isAnimated else {
                drawProgress = 1.0
                return
            }
            withAnimation(.easeOut(duration: 0.34).delay(0.22)) {
                drawProgress = 1.0
            }
        }
    }
}

public extension View {
    func notchCaptureEffect(
        event: NotchLiveEvent?,
        shape: NotchShape,
        style: NotchCopyAnimationStyle = .none,
        reduceMotion: Bool = false
    ) -> some View {
        modifier(NotchCaptureEffectModifier(event: event, shape: shape, style: style, reduceMotion: reduceMotion))
    }
}
