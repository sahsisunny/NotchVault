import SwiftUI
import NotchVaultCore

/// GPU-rendered directional particle disintegration effect ("crumble into dust and vanish").
/// Zero overhead at rest: the `TimelineView` and `Canvas` only mount while `isDeleting` is true.
public struct ParticleVanishModifier: ViewModifier {
    let isDeleting: Bool
    let style: DeleteAnimationStyle
    let reduceMotion: Bool
    let subtle: Bool
    let accentColor: Color
    let seed: Int

    @Environment(\.colorScheme) private var colorScheme
    @State private var startTime: Date?
    @State private var particles: [VanishParticle] = []
    @State private var maskHoles: [MaskHole] = []

    /// Total time for the sweep front + trailing particles to fully evaporate.
    public static let duration: TimeInterval = 0.76

    private var bleed: CGFloat { subtle ? 52 : 34 }
    private var particleCount: Int { subtle ? 260 : 170 }
    private var maskHoleCount: Int { subtle ? 64 : 42 }

    public func body(content: Content) -> some View {
        if style == .none {
            content
        } else if style == .fadeOut || reduceMotion {
            content
                .opacity(isDeleting ? 0 : 1)
                .allowsHitTesting(!isDeleting)
                .animation(.easeOut(duration: 0.16), value: isDeleting)
        } else {
            ZStack {
                if isDeleting, let startTime {
                    TimelineView(.animation) { timeline in
                        let elapsed = max(0, timeline.date.timeIntervalSince(startTime))
                        let progress = min(1.0, elapsed / Self.duration)
                        // Sweep front travels slightly past 1.0 so the trailing edge clears smoothly.
                        let front = min(1.18, (progress / 0.62) * 1.18 - 0.04)
                        let residualFade = progress < 0.62 ? 1.0 : max(0.0, 1.0 - (progress - 0.62) / 0.14)

                        content
                            .opacity(residualFade)
                            .blur(radius: progress < 0.62 ? progress * 0.45 : 0.8)
                            .mask {
                                disintegrationMask(front: front)
                            }
                            .overlay {
                                GeometryReader { geo in
                                    particleCanvas(progress: progress, cardSize: geo.size)
                                        .frame(width: geo.size.width + bleed * 2, height: geo.size.height + bleed * 2)
                                        .offset(x: -bleed, y: -bleed)
                                }
                                .allowsHitTesting(false)
                            }
                    }
                    .allowsHitTesting(false)
                } else {
                    content
                }
            }
            .onChange(of: isDeleting, initial: true) { _, deleting in
                if deleting {
                    if startTime == nil {
                        prepareParticles()
                        startTime = Date()
                    }
                } else {
                    startTime = nil
                    particles = []
                    maskHoles = []
                }
            }
        }
    }

    private func disintegrationMask(front: Double) -> some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let frontX = size.width * CGFloat(front)
            let feather = max(18, size.width * (subtle ? 0.11 : 0.16))

            // Keep everything strictly right of the disintegration front opaque,
            // with a soft horizontal dissolve gradient across the active edge.
            let fullRect = CGRect(origin: .zero, size: size)
            let startPoint = CGPoint(x: frontX - feather * 0.35, y: size.height * 0.5)
            let endPoint = CGPoint(x: frontX + feather * 0.65, y: size.height * 0.5)
            let gradient = Gradient(stops: [
                .init(color: .clear, location: 0.0),
                .init(color: .white.opacity(0.45), location: 0.42),
                .init(color: .white, location: 1.0)
            ])
            context.fill(
                Path(fullRect),
                with: .linearGradient(gradient, startPoint: startPoint, endPoint: endPoint)
            )

            // Stamp organic cutout "bites" just ahead of the sweep edge so the card
            // breaks apart into ragged pixel clusters instead of a straight wipe.
            context.blendMode = .destinationOut
            for hole in maskHoles {
                let delta = hole.x - front
                // Holes open up as the front approaches within 0.20 of their position.
                guard delta < 0.20, delta > -0.18 else { continue }
                let openness = min(1.0, max(0.0, (0.20 - delta) / 0.16))
                let w = hole.width * CGFloat(0.45 + openness * 0.85)
                let h = hole.height * CGFloat(0.45 + openness * 0.85)
                let rect = CGRect(
                    x: hole.x * size.width - w / 2,
                    y: hole.y * size.height - h / 2,
                    width: w,
                    height: h
                )
                context.fill(
                    Path(roundedRect: rect, cornerRadius: min(w, h) * 0.25),
                    with: .color(.white.opacity(openness))
                )
            }
        }
    }

    private func particleCanvas(progress: Double, cardSize: CGSize) -> some View {
        let isLight = colorScheme == .light
        return Canvas(rendersAsynchronously: true) { context, _ in
            guard cardSize.width > 0, cardSize.height > 0 else { return }

            // Dark mode: rich golden stardust; Light mode: crisp obsidian black ink with Concept D royal-blue & graphite.
            let primaryColor = isLight ? Color(hex: "#0F172A") : Color(hex: "#FCD34D")    // Obsidian Black / Champagne Gold
            let secondaryColor = isLight ? Color(hex: "#1E293B") : Color(hex: "#F59E0B")  // Charcoal / Burnished Gold
            let accentTone = isLight ? NotchVaultTheme.blue : Color(hex: "#D97706")         // Royal Blue / Antique Amber
            let subtleTone = isLight ? Color(hex: "#475569") : Color(hex: "#FEF08A")      // Graphite / Pale Honey Gold
            let sparkColor = isLight ? NotchVaultTheme.indigo : Color(hex: "#FFFBEB")       // Indigo / White-Gold Spark

            for p in particles {
                let local = (progress - p.birthProgress) / p.lifeSpan
                guard local > 0, local < 1 else { continue }

                // Smooth ballistic ease-out with subtle upward thermal lift & sinusoidal breeze.
                let travel = 1.0 - pow(1.0 - local, 2.25)
                let swirl = sin(local * p.swirlFreq * .pi * 2.0 + p.phase) * p.swirlAmp * CGFloat(local)
                let px = bleed + p.originX * cardSize.width + p.driftX * CGFloat(travel) + swirl
                let py = bleed + p.originY * cardSize.height + p.driftY * CGFloat(travel) - CGFloat(local * local * (subtle ? 18 : 11))

                // Subtle pop right at birth, then shrink smoothly to a pinpoint.
                let birthPop = local < 0.08 ? (0.75 + (local / 0.08) * 0.35) : 1.10
                let shrink = max(0.16, 1.0 - pow(local, 1.15) * 0.84)
                let dim = p.size * CGFloat(birthPop * shrink)

                let fadeIn = min(1.0, local / 0.06)
                let fadeOut = pow(1.0 - local, 1.55)
                let alpha = p.maxOpacity * fadeIn * fadeOut
                guard alpha > 0.015 else { continue }

                let baseColor: Color = {
                    switch p.colorRole {
                    case 0: return primaryColor
                    case 1: return secondaryColor
                    case 2: return accentTone
                    case 3: return subtleTone
                    default: return sparkColor
                    }
                }()

                // Soft glowing halo on golden motes in dark mode and blue/indigo sparkles in light mode.
                let shouldGlow = isLight ? (p.colorRole == 2 || p.colorRole == 4) : (p.colorRole != 2)
                if local < 0.40 && shouldGlow && p.size >= 2.0 {
                    let haloSize = dim * (isLight ? 2.1 : 2.6)
                    let haloRect = CGRect(x: px - haloSize / 2, y: py - haloSize / 2, width: haloSize, height: haloSize)
                    let haloAlpha = alpha * (1.0 - local / 0.40) * (isLight ? 0.20 : 0.34)
                    context.fill(Path(ellipseIn: haloRect), with: .color(baseColor.opacity(haloAlpha)))
                }

                if p.isSquare {
                    let angle = Angle(radians: p.rotationBase + p.rotationSpeed * local)
                    let half = dim / 2
                    let rect = CGRect(x: -half, y: -half, width: dim, height: dim)
                    context.drawLayer { layer in
                        layer.translateBy(x: px, y: py)
                        layer.rotate(by: angle)
                        layer.fill(
                            Path(roundedRect: rect, cornerRadius: dim * 0.22),
                            with: .color(baseColor.opacity(alpha))
                        )
                    }
                } else {
                    let rect = CGRect(x: px - dim / 2, y: py - dim / 2, width: dim, height: dim)
                    context.fill(Path(ellipseIn: rect), with: .color(baseColor.opacity(alpha)))
                }
            }
        }
    }

    private func prepareParticles() {
        var rng = SeededRNG(state: UInt64(bitPattern: Int64(seed == 0 ? 0x5A17C9 : seed)))
        var built: [VanishParticle] = []
        built.reserveCapacity(particleCount)

        for _ in 0..<particleCount {
            let ox = rng.nextCGFloat(in: 0.0...1.0)
            let oy = rng.nextCGFloat(in: 0.05...0.95)

            // Match particle birth directly to when the sweep front passes `originX`.
            let birthBase = Double(ox) * 0.56
            let birthJitter = rng.nextDouble(in: -0.025...0.045)
            let birth = max(0.0, min(0.64, birthBase + birthJitter))
            let life = rng.nextDouble(in: 0.32...0.48)

            // Mix tiny crisp dust specks with a handful of slightly larger luminous motes.
            let isLarge = rng.nextDouble(in: 0...1) > 0.78
            let size: CGFloat = subtle
                ? (isLarge ? rng.nextCGFloat(in: 2.8...4.6) : rng.nextCGFloat(in: 1.4...2.8))
                : (isLarge ? rng.nextCGFloat(in: 2.4...3.8) : rng.nextCGFloat(in: 1.2...2.4))

            // Gentle breeze rightward + upward thermal drift, spreading vertically from card center.
            let verticalBias = (oy - 0.5) * (subtle ? 36 : 22)
            let driftX = rng.nextCGFloat(in: (subtle ? 14 : 10)...(subtle ? 68 : 44))
            let driftY = rng.nextCGFloat(in: (subtle ? -44 : -30)...(subtle ? -6 : -4)) + verticalBias

            let rolePick = rng.nextDouble(in: 0...1)
            let colorRole: Int
            if rolePick < 0.34 { colorRole = 0 }        // surface-adapted ink
            else if rolePick < 0.62 { colorRole = 1 }   // item accent color
            else if rolePick < 0.80 { colorRole = 2 }   // royal blue brand
            else if rolePick < 0.91 { colorRole = 3 }   // indigo / violet
            else { colorRole = 4 }                      // crisp spark (white / coral)

            built.append(
                VanishParticle(
                    originX: ox,
                    originY: oy,
                    birthProgress: birth,
                    lifeSpan: min(life, max(0.24, 0.98 - birth)),
                    size: size,
                    driftX: driftX,
                    driftY: driftY,
                    swirlAmp: rng.nextCGFloat(in: 2.5...(subtle ? 11.0 : 7.5)),
                    swirlFreq: rng.nextDouble(in: 0.9...2.2),
                    phase: rng.nextDouble(in: 0...(Double.pi * 2)),
                    rotationBase: rng.nextDouble(in: 0...(Double.pi * 2)),
                    rotationSpeed: rng.nextDouble(in: -3.6...3.6),
                    isSquare: rng.nextDouble(in: 0...1) > 0.52,
                    colorRole: colorRole,
                    maxOpacity: rng.nextDouble(in: 0.68...1.0)
                )
            )
        }

        var holes: [MaskHole] = []
        holes.reserveCapacity(maskHoleCount)
        for _ in 0..<maskHoleCount {
            holes.append(
                MaskHole(
                    x: rng.nextCGFloat(in: 0.0...1.0),
                    y: rng.nextCGFloat(in: 0.04...0.96),
                    width: rng.nextCGFloat(in: (subtle ? 14 : 9)...(subtle ? 32 : 20)),
                    height: rng.nextCGFloat(in: (subtle ? 12 : 7)...(subtle ? 26 : 16))
                )
            )
        }

        particles = built
        maskHoles = holes
    }
}

private struct VanishParticle {
    let originX: CGFloat
    let originY: CGFloat
    let birthProgress: Double
    let lifeSpan: Double
    let size: CGFloat
    let driftX: CGFloat
    let driftY: CGFloat
    let swirlAmp: CGFloat
    let swirlFreq: Double
    let phase: Double
    let rotationBase: Double
    let rotationSpeed: Double
    let isSquare: Bool
    let colorRole: Int
    let maxOpacity: Double
}

private struct MaskHole {
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
}

/// Fast deterministic SplitMix64 generator so each deleted card produces a unique, stable dust pattern.
private struct SeededRNG {
    var state: UInt64

    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func nextDouble(in range: ClosedRange<Double>) -> Double {
        let unit = Double(nextUInt64() >> 11) / Double(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    mutating func nextCGFloat(in range: ClosedRange<CGFloat>) -> CGFloat {
        CGFloat(nextDouble(in: Double(range.lowerBound)...Double(range.upperBound)))
    }
}

public extension View {
    /// Applies the configured delete animation (none, fade out, or drifting dust) before removal.
    func vanishOnDelete(
        isDeleting: Bool,
        style: DeleteAnimationStyle = .none,
        reduceMotion: Bool = false,
        subtle: Bool = false,
        accentColor: Color = NotchVaultTheme.blue,
        seed: Int = 0
    ) -> some View {
        modifier(
            ParticleVanishModifier(
                isDeleting: isDeleting,
                style: style,
                reduceMotion: reduceMotion,
                subtle: subtle,
                accentColor: accentColor,
                seed: seed
            )
        )
    }
}
