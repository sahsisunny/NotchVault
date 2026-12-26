import AppKit
import SwiftUI
import NotchVaultCore

public struct NotchGeometry: Sendable, Equatable {
    public let hasPhysicalNotch: Bool
    public let notchWidth: CGFloat
    public let notchHeight: CGFloat
    public let screenFrame: CGRect

    public static func detect(for screen: NSScreen? = NSScreen.main) -> NotchGeometry {
        guard let screen else {
            return NotchGeometry(hasPhysicalNotch: false, notchWidth: 185, notchHeight: 32, screenFrame: .zero)
        }
        let safeTop = screen.safeAreaInsets.top
        if safeTop > 0,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea {
            let computedWidth = screen.frame.width - leftArea.width - rightArea.width
            return NotchGeometry(
                hasPhysicalNotch: true,
                notchWidth: max(160, computedWidth),
                notchHeight: safeTop,
                screenFrame: screen.frame
            )
        }
        let menuBarHeight = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        return NotchGeometry(
            hasPhysicalNotch: false,
            notchWidth: 185,
            notchHeight: menuBarHeight,
            screenFrame: screen.frame
        )
    }
}

/// Animatable MacBook hardware notch silhouette: flat seamless top bezel edge,
/// concave curved top shoulders flaring into the screen, and smooth rounded bottom corners.
public struct NotchShape: InsettableShape {
    public var topShoulderRadius: CGFloat
    public var bottomCornerRadius: CGFloat
    public var insetAmount: CGFloat = 0

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topShoulderRadius, bottomCornerRadius) }
        set {
            topShoulderRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    public init(topShoulderRadius: CGFloat = 10, bottomCornerRadius: CGFloat = 20) {
        self.topShoulderRadius = topShoulderRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public func inset(by amount: CGFloat) -> NotchShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    public func path(in rect: CGRect) -> Path {
        let rRect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let topR = min(topShoulderRadius, rRect.width * 0.15, rRect.height * 0.45)
        let botR = min(bottomCornerRadius, rRect.width * 0.45, max(0, rRect.height - topR))
        var path = Path()
        path.move(to: CGPoint(x: rRect.minX, y: rRect.minY))
        path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.minY))
        if topR > 0 {
            path.addQuadCurve(
                to: CGPoint(x: rRect.maxX - topR, y: rRect.minY + topR),
                control: CGPoint(x: rRect.maxX - topR, y: rRect.minY)
            )
        }
        path.addLine(to: CGPoint(x: rRect.maxX - topR, y: rRect.maxY - botR))
        path.addQuadCurve(
            to: CGPoint(x: rRect.maxX - topR - botR, y: rRect.maxY),
            control: CGPoint(x: rRect.maxX - topR, y: rRect.maxY)
        )
        path.addLine(to: CGPoint(x: rRect.minX + topR + botR, y: rRect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rRect.minX + topR, y: rRect.maxY - botR),
            control: CGPoint(x: rRect.minX + topR, y: rRect.maxY)
        )
        path.addLine(to: CGPoint(x: rRect.minX + topR, y: rRect.minY + topR))
        if topR > 0 {
            path.addQuadCurve(
                to: CGPoint(x: rRect.minX, y: rRect.minY),
                control: CGPoint(x: rRect.minX + topR, y: rRect.minY)
            )
        }
        path.closeSubpath()
        return path
    }
}

private enum NotchShelfTab: String, CaseIterable, Identifiable {
    case recent = "Recent"
    case pinned = "Pinned"
    case vault = "Vault"

    var id: String { rawValue }
}

@MainActor
public final class NotchHoverState: ObservableObject {
    @Published public var isPointerInside: Bool = false

    public init() {}
}

public struct NotchPanelView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var hoverState: NotchHoverState
    let geometry: NotchGeometry
    var onOpenWorkspace: () -> Void
    var onOpenQuickPopup: () -> Void
    var onActiveRectChanged: ((CGRect, Bool) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var systemColorScheme
    @Namespace private var tabNamespace
    @State private var activeTab: NotchShelfTab = .recent
    @State private var isHovered = false
    @State private var hoverCloseTask: Task<Void, Never>?
    @State private var hoverOpenTask: Task<Void, Never>?
    @State private var hoveredRowID: UUID?
    @State private var fixingTitleItemIDs: Set<UUID> = []
    @State private var shellWidthExpanded = false
    @State private var shellHeightExpanded = false
    @State private var shellUnfoldAngle: Double = 0
    @State private var shellScaleY: CGFloat = 1.0
    @State private var openSequenceTask: Task<Void, Never>?

    private var isOpenInstant: Bool {
        reduceMotion || store.settings.reduceMotionOverride || store.settings.notchOpenAnimationStyle == .none
    }

    private var isCaptureInstant: Bool {
        reduceMotion || store.settings.reduceMotionOverride || store.settings.notchCopyAnimationStyle == .none
    }

    private var openSpring: Animation? {
        if isOpenInstant {
            return nil
        }
        switch store.settings.notchOpenAnimationStyle {
        case .none:
            return nil
        case .fluidSpring:
            return .interpolatingSpring(mass: 0.85, stiffness: 280, damping: 24, initialVelocity: 1.5)
        case .elasticBounce:
            return .interpolatingSpring(mass: 0.72, stiffness: 290, damping: 13.5, initialVelocity: 2.2)
        case .origamiUnfold:
            return .spring(response: 0.46, dampingFraction: 0.78)
        case .curtainReveal:
            return .timingCurve(0.16, 1.0, 0.30, 1.0, duration: 0.44)
        case .snappyCrisp:
            return .easeOut(duration: 0.17)
        }
    }

    private var closeSpring: Animation? {
        if isOpenInstant {
            return nil
        }
        switch store.settings.notchOpenAnimationStyle {
        case .none:
            return nil
        case .fluidSpring:
            return .interpolatingSpring(mass: 0.8, stiffness: 320, damping: 28, initialVelocity: 0)
        case .elasticBounce:
            return .spring(response: 0.28, dampingFraction: 0.80)
        case .origamiUnfold:
            return .timingCurve(0.4, 0.0, 0.8, 0.2, duration: 0.26)
        case .curtainReveal:
            return .timingCurve(0.45, 0.0, 0.85, 0.15, duration: 0.28)
        case .snappyCrisp:
            return .easeIn(duration: 0.13)
        }
    }

    private var hoverSpring: Animation? {
        isOpenInstant
            ? nil
            : .spring(response: 0.28, dampingFraction: 0.72)
    }

    public init(
        store: ClipboardStore,
        hoverState: NotchHoverState = NotchHoverState(),
        geometry: NotchGeometry = .detect(),
        onOpenWorkspace: @escaping () -> Void,
        onOpenQuickPopup: @escaping () -> Void,
        onActiveRectChanged: ((CGRect, Bool) -> Void)? = nil
    ) {
        self.store = store
        self.hoverState = hoverState
        self.geometry = geometry
        self.onOpenWorkspace = onOpenWorkspace
        self.onOpenQuickPopup = onOpenQuickPopup
        self.onActiveRectChanged = onActiveRectChanged
    }

    public static func collapsedBaseWidth(for geometry: NotchGeometry) -> CGFloat {
        geometry.notchWidth + 100
    }

    private var isExpanded: Bool { store.isNotchExpanded }

    /// Independent Light/Dark resolution for the expanded notch shelf.
    private var expandedIsLight: Bool {
        switch store.settings.notchAppearanceMode {
        case .light: return true
        case .dark: return false
        case .matchApp:
            switch store.settings.appearanceMode {
            case .light: return true
            case .dark: return false
            case .system: return systemColorScheme == .light
            }
        }
    }

    // Palette tokens adapting cleanly to Light (Porcelain) & Dark (Obsidian)
    private var shelfBackground: Color {
        expandedIsLight ? Color(hex: "#F1F5FA") : Color(hex: "#0D111A")
    }

    private var shelfBorder: Color {
        expandedIsLight ? Color(hex: "#CBD5E1").opacity(0.85) : Color.white.opacity(0.12)
    }

    private var cardFill: Color {
        expandedIsLight ? Color.white : Color(hex: "#171D2B")
    }

    private var cardHoverFill: Color {
        expandedIsLight ? Color(hex: "#F8FAFF") : Color(hex: "#1E2638")
    }

    private var cardBorder: Color {
        expandedIsLight ? Color(hex: "#CBD5E1").opacity(0.75) : Color.white.opacity(0.09)
    }

    private var cardHoverBorder: Color {
        expandedIsLight ? NotchVaultTheme.blue.opacity(0.35) : Color.white.opacity(0.20)
    }

    private var tabTrackFill: Color {
        expandedIsLight ? Color(hex: "#E2E8F0").opacity(0.82) : Color.white.opacity(0.07)
    }

    private var activeTabFill: Color {
        expandedIsLight ? Color.white : Color(hex: "#232C40")
    }

    private var primaryText: Color {
        expandedIsLight ? Color(hex: "#0F172A") : Color.white.opacity(0.95)
    }

    private var secondaryText: Color {
        expandedIsLight ? Color(hex: "#64748B") : Color.white.opacity(0.55)
    }

    private var countPillFill: Color {
        expandedIsLight ? Color(hex: "#E2E8F0") : Color.white.opacity(0.11)
    }

    private var userExpandedWidth: CGFloat {
        CGFloat(max(400, min(680, store.settings.notchExpandedWidth)))
    }

    private var userExpandedContentHeight: CGFloat {
        CGFloat(max(240, min(520, store.settings.notchExpandedHeight)))
    }

    private var isCompactWidth: Bool {
        userExpandedWidth <= 448
    }

    private var isCompactHeight: Bool {
        userExpandedContentHeight <= 268
    }

    private var collapsedWidth: CGFloat {
        let base = Self.collapsedBaseWidth(for: geometry)
        let hoverExtra: CGFloat = (isHovered && !isExpanded) ? 16 : 0
        return base + hoverExtra
    }

    private var captureChinWidth: CGFloat {
        max(geometry.notchWidth + 116, 316)
    }

    private var captureChinHeight: CGFloat {
        geometry.notchHeight + 44
    }

    private var polishChinWidth: CGFloat {
        max(geometry.notchWidth + 240, 460)
    }

    private var polishChinHeight: CGFloat {
        guard let mode = store.polishBanner?.mode else { return geometry.notchHeight + 50 }
        switch mode {
        case .suggestion, .applied:
            return geometry.notchHeight + 66
        case .working:
            return geometry.notchHeight + 50
        case .noChanges, .unavailable:
            return geometry.notchHeight + 46
        }
    }

    private var isShowingPolishChin: Bool {
        !isExpanded && store.polishBanner != nil
    }

    private var isShowingCaptureChin: Bool {
        !isExpanded && !isShowingPolishChin && store.liveNotchEvent != nil
    }

    private var targetWidth: CGFloat {
        if shellWidthExpanded || (isExpanded && store.isPreviewingNotchSize) { return userExpandedWidth }
        if isShowingPolishChin { return polishChinWidth }
        if isShowingCaptureChin { return captureChinWidth }
        return collapsedWidth
    }

    private var targetHeight: CGFloat {
        if shellHeightExpanded || (isExpanded && store.isPreviewingNotchSize) {
            return geometry.notchHeight + userExpandedContentHeight
        }
        if shellWidthExpanded && store.settings.notchOpenAnimationStyle == .curtainReveal {
            // Stage 1 of Curtain Reveal: wide thin horizontal bar tucked along the bezel
            return geometry.notchHeight + 8
        }
        if isShowingPolishChin {
            return polishChinHeight
        }
        if isShowingCaptureChin {
            return captureChinHeight
        }
        return geometry.notchHeight + ((isHovered && !isExpanded) ? 4 : 0)
    }

    private var captureSpring: Animation? {
        isCaptureInstant
            ? nil
            : .interpolatingSpring(mass: 0.74, stiffness: 310, damping: 18, initialVelocity: 2.0)
    }

    private var currentShape: NotchShape {
        NotchShape(
            topShoulderRadius: isExpanded ? 14 : (isShowingPolishChin ? 12 : (isShowingCaptureChin ? 11 : (isHovered ? 10 : 9))),
            bottomCornerRadius: isExpanded ? (isCompactWidth ? 20 : 24) : (isShowingPolishChin ? 18 : (isShowingCaptureChin ? 16 : (isHovered ? 14 : 12)))
        )
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Single persistent morphing shell: always pure black when collapsed to blend with the physical notch,
            // smoothly expanding into the configured Light (Porcelain) or Dark (Obsidian) shelf.
            ZStack(alignment: .top) {
                // Compact ears layer (fades cleanly when expanding or showing the capture chin)
                compactEars
                    .frame(width: collapsedWidth, height: geometry.notchHeight)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        hoverCloseTask?.cancel()
                        hoverOpenTask?.cancel()
                        withAnimation(openSpring) {
                            store.isNotchExpanded = true
                        }
                    }
                    .opacity(isExpanded || isShowingCaptureChin || isShowingPolishChin ? 0 : 1)
                    .scaleEffect(isExpanded || isShowingCaptureChin || isShowingPolishChin ? 0.92 : 1.0, anchor: .top)
                    .blur(radius: isExpanded || isShowingCaptureChin || isShowingPolishChin ? 3 : 0)
                    .allowsHitTesting(!isExpanded && !isShowingCaptureChin && !isShowingPolishChin)
                    .animation(
                        isOpenInstant
                            ? nil
                            : (isExpanded || isShowingCaptureChin || isShowingPolishChin
                                ? .easeOut(duration: 0.14)
                                : .easeOut(duration: 0.22).delay(0.10)),
                        value: isExpanded || isShowingCaptureChin || isShowingPolishChin
                    )

                // Unobstructed capture chin strictly BELOW the physical camera notch
                if isShowingCaptureChin, let event = store.liveNotchEvent {
                    captureChinBanner(event: event)
                        .frame(width: captureChinWidth, height: captureChinHeight, alignment: .bottom)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            hoverCloseTask?.cancel()
                            hoverOpenTask?.cancel()
                            withAnimation(openSpring) {
                                store.isNotchExpanded = true
                            }
                        }
                        .transition(isCaptureInstant ? .identity : .opacity.combined(with: .offset(y: -8)))
                }

                // Actionable Indian English polish banner strictly BELOW the physical camera notch
                if isShowingPolishChin, let banner = store.polishBanner {
                    polishChinBanner(banner)
                        .frame(width: polishChinWidth, height: polishChinHeight, alignment: .bottom)
                        .transition(isCaptureInstant ? .identity : .opacity.combined(with: .offset(y: -8)))
                }

                // Expanded shelf layer (hidden during transparent blueprint size preview!)
                let openStyle = store.settings.notchOpenAnimationStyle
                let isReduced = isOpenInstant
                let closedOffsetY: CGFloat = {
                    if isReduced { return 0 }
                    switch openStyle {
                    case .curtainReveal: return -28
                    case .snappyCrisp: return -6
                    default: return -18
                    }
                }()
                let closedScaleX: CGFloat = (!isReduced && openStyle == .elasticBounce) ? 0.88 : ((!isReduced && openStyle == .snappyCrisp) ? 0.98 : ((!isReduced && openStyle == .curtainReveal) ? 1.0 : 0.95))
                let closedScaleY: CGFloat = {
                    if isReduced { return 1.0 }
                    switch openStyle {
                    case .curtainReveal: return 0.16
                    case .elasticBounce: return 0.84
                    case .snappyCrisp: return 0.96
                    default: return 0.95
                    }
                }()
                let closedBlur: CGFloat = (!isReduced && openStyle != .snappyCrisp) ? 6 : 0

                expandedShelfContent
                    .frame(width: userExpandedWidth, height: targetHeight, alignment: .top)
                    .opacity(isExpanded && !store.isPreviewingNotchSize ? 1 : 0)
                    .offset(y: isExpanded ? 0 : closedOffsetY)
                    .scaleEffect(x: isExpanded ? 1.0 : closedScaleX, y: isExpanded ? 1.0 : closedScaleY, anchor: .top)
                    .blur(radius: isExpanded ? 0 : closedBlur)
                    .allowsHitTesting(isExpanded && !store.isPreviewingNotchSize)
                    .animation(
                        isReduced
                            ? nil
                            : (isExpanded
                                ? (openStyle == .origamiUnfold ? .easeOut(duration: 0.25).delay(0.08)
                                   : openStyle == .curtainReveal ? .easeOut(duration: 0.26).delay(0.24)
                                   : openStyle == .snappyCrisp ? .easeOut(duration: 0.09)
                                   : .easeOut(duration: 0.24).delay(0.06))
                                : .easeIn(duration: openStyle == .snappyCrisp ? 0.08 : 0.14)),
                        value: isExpanded
                    )

                // Black hardware camera bezel cutout centered at the top when expanded in Light mode
                if isExpanded && !store.isPreviewingNotchSize && expandedIsLight {
                    UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 12,
                        bottomTrailingRadius: 12,
                        topTrailingRadius: 0
                    )
                    .fill(Color.black)
                    .frame(width: geometry.notchWidth, height: geometry.notchHeight)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                // Transparent blueprint outline shown while dragging Width / Height in Settings
                if store.isPreviewingNotchSize && isExpanded {
                    VStack {
                        Spacer()
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                            Text("\(Int(userExpandedWidth)) × \(Int(userExpandedContentHeight)) pt")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule(style: .continuous).fill(NotchVaultTheme.blue))
                        .shadow(color: NotchVaultTheme.blue.opacity(0.45), radius: 8, y: 2)
                        .padding(.bottom, 14)
                    }
                    .frame(width: userExpandedWidth, height: targetHeight)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .frame(width: targetWidth, height: targetHeight, alignment: .top)
            .background(
                ZStack {
                    if store.isPreviewingNotchSize && isExpanded {
                        currentShape.fill(NotchVaultTheme.blue.opacity(0.11))
                    } else if isExpanded || shellWidthExpanded || shellHeightExpanded {
                        currentShape.fill(shelfBackground)
                    } else {
                        currentShape.fill(Color.black)
                    }
                }
            )
            .clipShape(currentShape)
            .overlay(
                Group {
                    if store.isPreviewingNotchSize && isExpanded {
                        currentShape.strokeBorder(
                            NotchVaultTheme.blue.opacity(0.92),
                            style: StrokeStyle(lineWidth: 2, dash: [7, 5])
                        )
                    } else if isExpanded {
                        currentShape.strokeBorder(shelfBorder, lineWidth: 0.9)
                    } else {
                        currentShape.strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    Color.white.opacity(isHovered ? 0.08 : 0.0),
                                    Color.white.opacity(isHovered || store.liveNotchEvent != nil ? 0.16 : 0.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.8
                        )
                    }
                }
            )
            .shadow(
                color: store.isPreviewingNotchSize
                    ? NotchVaultTheme.blue.opacity(0.22)
                    : Color.black.opacity(isExpanded ? (expandedIsLight ? 0.24 : 0.62) : (isHovered || store.liveNotchEvent != nil ? 0.42 : 0.0)),
                radius: isExpanded ? (expandedIsLight ? 24 : 28) : (isHovered || store.liveNotchEvent != nil ? 14 : 0),
                x: 0,
                y: isExpanded ? (expandedIsLight ? 14 : 16) : (isHovered || store.liveNotchEvent != nil ? 5 : 0)
            )
            .notchCaptureEffect(
                event: store.liveNotchEvent,
                shape: currentShape,
                style: store.settings.notchCopyAnimationStyle,
                reduceMotion: reduceMotion || store.settings.reduceMotionOverride
            )
            // Shell-level 3D hinge & rubbery stretch so every opening style feels unmistakably different
            .scaleEffect(x: 1.0, y: shellScaleY, anchor: .top)
            .rotation3DEffect(
                .degrees(shellUnfoldAngle),
                axis: (x: 1, y: 0, z: 0),
                anchor: .top,
                perspective: 0.28
            )
            .contentShape(currentShape)
            .animation(hoverSpring, value: isHovered)
            .animation(captureSpring, value: store.liveNotchEvent)
            .animation(captureSpring, value: store.polishBanner)
            .animation(store.isPreviewingNotchSize ? .easeOut(duration: 0.08) : openSpring, value: store.settings.notchExpandedWidth)
            .animation(store.isPreviewingNotchSize ? .easeOut(duration: 0.08) : openSpring, value: store.settings.notchExpandedHeight)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: hoverState.isPointerInside) { _, inside in
            handleHoverChange(inside)
        }
        .onChange(of: store.isNotchExpanded) { _, expanded in
            if !expanded {
                hoverCloseTask?.cancel()
                hoverCloseTask = nil
            }
            runShellAnimation(expanding: expanded)
            reportActiveRect()
        }
        .onChange(of: isHovered) { _, _ in reportActiveRect() }
        .onChange(of: store.liveNotchEvent) { _, _ in reportActiveRect() }
        .onChange(of: store.polishBanner) { _, _ in reportActiveRect() }
        .onChange(of: store.settings.notchExpandedWidth) { _, _ in reportActiveRect() }
        .onChange(of: store.settings.notchExpandedHeight) { _, _ in reportActiveRect() }
        .onChange(of: shellWidthExpanded) { _, _ in reportActiveRect() }
        .onChange(of: shellHeightExpanded) { _, _ in reportActiveRect() }
        .onAppear { reportActiveRect() }
    }

    private func runShellAnimation(expanding: Bool) {
        openSequenceTask?.cancel()
        openSequenceTask = nil

        if isOpenInstant {
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                shellWidthExpanded = expanding
                shellHeightExpanded = expanding
                shellUnfoldAngle = 0
                shellScaleY = 1.0
            }
            return
        }

        let style = store.settings.notchOpenAnimationStyle
        if expanding {
            switch style {
            case .none:
                shellWidthExpanded = true
                shellHeightExpanded = true
                shellUnfoldAngle = 0
                shellScaleY = 1.0

            case .fluidSpring:
                shellUnfoldAngle = 0
                shellScaleY = 1.0
                withAnimation(.interpolatingSpring(mass: 0.85, stiffness: 250, damping: 23)) {
                    shellWidthExpanded = true
                    shellHeightExpanded = true
                }

            case .elasticBounce:
                shellUnfoldAngle = 0
                shellScaleY = 0.72
                withAnimation(.interpolatingSpring(mass: 0.95, stiffness: 270, damping: 9.2, initialVelocity: 3.5)) {
                    shellWidthExpanded = true
                    shellHeightExpanded = true
                    shellScaleY = 1.0
                }

            case .origamiUnfold:
                // Jump immediately to full panel dimensions, then swing down like a real 3D trapdoor!
                shellScaleY = 1.0
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    shellWidthExpanded = true
                    shellHeightExpanded = true
                    shellUnfoldAngle = -84
                }
                openSequenceTask = Task { @MainActor in
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    withAnimation(.spring(response: 0.64, dampingFraction: 0.68)) {
                        shellUnfoldAngle = 0
                    }
                }

            case .curtainReveal:
                // Two-stage theatrical drop: widen horizontally FIRST, then roll straight down!
                shellUnfoldAngle = 0
                shellScaleY = 1.0
                withAnimation(.timingCurve(0.20, 0.90, 0.30, 1.0, duration: 0.22)) {
                    shellWidthExpanded = true
                    shellHeightExpanded = false
                }
                openSequenceTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 210_000_000)
                    guard !Task.isCancelled, store.isNotchExpanded else { return }
                    withAnimation(.timingCurve(0.16, 1.0, 0.30, 1.0, duration: 0.44)) {
                        shellHeightExpanded = true
                    }
                }

            case .snappyCrisp:
                shellUnfoldAngle = 0
                shellScaleY = 1.0
                withAnimation(.easeOut(duration: 0.11)) {
                    shellWidthExpanded = true
                    shellHeightExpanded = true
                }
            }
        } else {
            switch style {
            case .curtainReveal:
                withAnimation(.timingCurve(0.45, 0.0, 0.85, 0.15, duration: 0.22)) {
                    shellHeightExpanded = false
                }
                openSequenceTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 190_000_000)
                    guard !Task.isCancelled, !store.isNotchExpanded else { return }
                    withAnimation(.easeIn(duration: 0.16)) {
                        shellWidthExpanded = false
                    }
                }

            case .origamiUnfold:
                withAnimation(.timingCurve(0.45, 0.0, 0.85, 0.2, duration: 0.26)) {
                    shellUnfoldAngle = -78
                }
                openSequenceTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 240_000_000)
                    guard !Task.isCancelled, !store.isNotchExpanded else { return }
                    var t = Transaction(animation: nil)
                    t.disablesAnimations = true
                    withTransaction(t) {
                        shellWidthExpanded = false
                        shellHeightExpanded = false
                        shellUnfoldAngle = 0
                    }
                }

            case .snappyCrisp:
                withAnimation(.easeIn(duration: 0.09)) {
                    shellWidthExpanded = false
                    shellHeightExpanded = false
                    shellUnfoldAngle = 0
                    shellScaleY = 1.0
                }

            default:
                withAnimation(.interpolatingSpring(mass: 0.8, stiffness: 310, damping: 27)) {
                    shellWidthExpanded = false
                    shellHeightExpanded = false
                    shellUnfoldAngle = 0
                    shellScaleY = 1.0
                }
            }
        }
    }

    private func handleHoverChange(_ hovering: Bool) {
        isHovered = hovering
        if isShowingPolishChin {
            store.setPolishBannerHovered(hovering)
        }
        if hovering {
            hoverCloseTask?.cancel()
            hoverCloseTask = nil
            if store.settings.expandNotchOnHover && !store.isNotchExpanded && !store.isPreviewingNotchSize && !isShowingPolishChin {
                hoverOpenTask?.cancel()
                hoverOpenTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 90_000_000)
                    guard !Task.isCancelled, isHovered, !store.isNotchExpanded, !store.isPreviewingNotchSize else { return }
                    withAnimation(openSpring) {
                        store.isNotchExpanded = true
                    }
                }
            }
        } else {
            hoverOpenTask?.cancel()
            hoverOpenTask = nil
            if store.isNotchExpanded && !store.isPreviewingNotchSize {
                hoverCloseTask?.cancel()
                hoverCloseTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 240_000_000)
                    guard !Task.isCancelled, !isHovered, !store.isPreviewingNotchSize, store.isNotchExpanded else { return }
                    withAnimation(closeSpring) {
                        store.isNotchExpanded = false
                    }
                }
            }
        }
    }

    private func reportActiveRect() {
        onActiveRectChanged?(
            CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight),
            shellWidthExpanded || shellHeightExpanded
        )
    }

    // MARK: - Unobstructed Dynamic-Island Capture Banner (Rendered Strictly Below Physical Camera Notch)
    private func captureChinBanner(event: NotchLiveEvent) -> some View {
        let palette = NotchCapturePalette.palette(for: event)
        let isVault = event.label.uppercased().contains("VAULT")
        let titleText: String = {
            if isVault { return "Encrypted to Vault" }
            let trimmed = event.label.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return "Captured \(event.kind.rawValue)" }
            return "Copied · \(trimmed)"
        }()

        return VStack(spacing: 0) {
            Spacer(minLength: geometry.notchHeight)

            HStack(spacing: 11) {
                NotchCaptureBadgeView(
                    symbol: palette.symbol,
                    primary: palette.primary,
                    highlight: palette.highlight,
                    isAnimated: !isCaptureInstant
                )
                .id(event.id)

                VStack(alignment: .leading, spacing: 0.5) {
                    Text(titleText)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(isVault ? "AES-256-GCM · Keychain" : "Saved locally")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(palette.highlight.opacity(0.75))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                NotchCaptureCheckView(
                    primary: palette.primary,
                    highlight: palette.highlight,
                    isAnimated: !isCaptureInstant
                )
                .id(event.id)
            }
            .padding(.horizontal, 24)
            .frame(height: 44)
        }
    }

    // MARK: - Actionable Indian English Polish Banner (Non-Destructive Suggestion / Undo)
    private func polishChinBanner(_ banner: PolishBannerState) -> some View {
        let isTall: Bool = {
            switch banner.mode {
            case .suggestion, .applied: return true
            default: return false
            }
        }()
        let preview = banner.polishedText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")

        return VStack(spacing: 0) {
            Spacer(minLength: geometry.notchHeight)

            HStack(spacing: 10) {
                Group {
                    switch banner.mode {
                    case .working:
                        ProgressView()
                            .controlSize(.small)
                            .tint(NotchVaultTheme.violet)
                    case .suggestion:
                        Image(systemName: "character.bubble.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.violet)
                    case .applied:
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.mint)
                    case .noChanges:
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.cyan)
                    case .unavailable:
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(NotchVaultTheme.amber)
                    }
                }
                .frame(width: 22, height: 22)

                VStack(alignment: .leading, spacing: 2) {
                    switch banner.mode {
                    case .working:
                        Text("Polishing (\(banner.languageCode))…")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("Rewriting politely with Apple Intelligence")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.62))
                            .lineLimit(1)
                    case .suggestion:
                        Text("Polish ready · \(banner.languageCode)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(NotchVaultTheme.violet.opacity(0.95))
                            .lineLimit(1)
                        Text(preview)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(2)
                    case .applied:
                        Text("Polished · \(banner.languageCode) (copied)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(NotchVaultTheme.mint)
                            .lineLimit(1)
                        Text(preview)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(2)
                    case .noChanges:
                        Text("Already looks clean · \(banner.languageCode)")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    case .unavailable(let reason):
                        Text(reason)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(NotchVaultTheme.amber)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 6)

                switch banner.mode {
                case .suggestion:
                    Button {
                        store.applyPolishSuggestion(from: banner)
                    } label: {
                        Text("Use & Copy")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .background(Capsule(style: .continuous).fill(NotchVaultTheme.violet))
                    }
                    .buttonStyle(.plain)
                    .help("Replace your clipboard with the polished text (original is kept for Undo)")
                case .applied:
                    Button {
                        store.undoPolish(for: banner.itemID, originalText: banner.originalText)
                    } label: {
                        Text("Undo")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(Capsule(style: .continuous).fill(Color.white.opacity(0.16)))
                    }
                    .buttonStyle(.plain)
                    .help("Restore original copied text")
                case .working, .noChanges, .unavailable:
                    EmptyView()
                }

                Button {
                    store.dismissPolishBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.65))
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .help("Dismiss")
                .accessibilityLabel("Dismiss polish banner")
            }
            .padding(.horizontal, 26)
            .frame(height: isTall ? 66 : (banner.mode == .working ? 50 : 46))
        }
    }

    // MARK: - Compact Ears Layer (Always Hardware-Black Matched)
    private var compactEars: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                NotchVaultPrismBadge(
                    size: isHovered ? 18 : 16,
                    tint: nil
                )
            }
            .frame(width: 40, height: geometry.notchHeight)

            Color.clear
                .frame(width: geometry.notchWidth, height: geometry.notchHeight)

            HStack(spacing: 5) {
                if store.settings.isMonitoringPaused {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Color.white.opacity(isHovered ? 0.85 : 0.52))
                } else {
                    let clipCount = store.items.filter { !$0.isVaultSecret }.count
                    if clipCount > 0 {
                        Text("\(clipCount)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(isHovered ? 0.95 : 0.72))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.white.opacity(isHovered ? 0.16 : 0.10))
                            )
                            .fixedSize()
                    } else {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(isHovered ? 0.85 : 0.50))
                    }
                }
            }
            .frame(minWidth: 40, minHeight: geometry.notchHeight, maxHeight: geometry.notchHeight)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Expanded Shelf Content (Matches Porcelain Light & Obsidian Dark Design)
    private var expandedShelfContent: some View {
        let regularCount = store.items.filter { !$0.isVaultSecret }.count
        let pinnedCount = store.items.filter { $0.isPinned && !$0.isVaultSecret }.count
        let vaultCount = store.items.filter(\.isVaultSecret).count
        let shelfItems = currentShelfItems
        let compactW = isCompactWidth
        let compactH = isCompactHeight

        return VStack(alignment: .leading, spacing: compactH ? 8 : 12) {
            // Exact hardware notch safe zone + adaptive top breathing room
            Color.clear
                .frame(height: geometry.notchHeight + (compactH ? 6 : 12))

            // Header bar: Recent | Pinned | Vault segmented pill on LEFT, 3 icons on RIGHT
            HStack(spacing: compactW ? 6 : 10) {
                HStack(spacing: compactW ? 1.5 : 2) {
                    ForEach(NotchShelfTab.allCases) { tab in
                        let isActive = activeTab == tab
                        Button {
                            withAnimation(reduceMotion ? nil : NotchVaultMotion.pillSlide) {
                                activeTab = tab
                            }
                        } label: {
                            HStack(spacing: compactW ? 3.5 : 5) {
                                if isActive {
                                    Circle()
                                        .fill(tab == .vault ? NotchVaultTheme.mint : NotchVaultTheme.blue)
                                        .frame(width: compactW ? 5.5 : 6, height: compactW ? 5.5 : 6)
                                } else if !compactW {
                                    Image(systemName: tab == .recent ? "clock" : (tab == .pinned ? "pin" : "lock.shield"))
                                        .font(.system(size: 9.5, weight: .medium))
                                        .foregroundStyle(secondaryText)
                                }

                                Text(tab.rawValue)
                                    .font(.system(size: compactW ? 11 : 11.5, weight: isActive ? .semibold : .medium))
                                    .foregroundStyle(isActive ? primaryText : secondaryText)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)

                                let badgeCount = tab == .recent ? regularCount : (tab == .pinned ? pinnedCount : vaultCount)
                                if tab != .vault {
                                    Text("\(badgeCount)")
                                        .font(.system(size: compactW ? 9 : 9.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(secondaryText)
                                        .padding(.horizontal, compactW ? 4.5 : 5.5)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(isActive ? countPillFill : Color.clear))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                } else {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: compactW ? 8 : 8.5, weight: .semibold))
                                        .foregroundStyle(isActive ? NotchVaultTheme.mint : secondaryText.opacity(0.85))
                                }
                            }
                            .padding(.horizontal, compactW ? 7.5 : 10)
                            .frame(height: compactW ? 24 : 26)
                            .fixedSize(horizontal: true, vertical: false)
                            .background {
                                if isActive {
                                    Capsule(style: .continuous)
                                        .fill(activeTabFill)
                                        .shadow(
                                            color: Color.black.opacity(expandedIsLight ? 0.08 : 0.25),
                                            radius: 3,
                                            y: 1
                                        )
                                        .matchedGeometryEffect(id: "notchSelectedTab", in: tabNamespace)
                                }
                            }
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(compactW ? 2.5 : 3)
                .background(
                    Capsule(style: .continuous)
                        .fill(tabTrackFill)
                )
                .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 4)

                HStack(spacing: compactW ? 2 : 4) {
                    notchHeaderIconButton(
                        systemName: "magnifyingglass",
                        tint: primaryText.opacity(0.80),
                        isLight: expandedIsLight,
                        compact: compactW,
                        help: "Quick Search (⌘⇧V)"
                    ) {
                        withAnimation(closeSpring) { store.isNotchExpanded = false }
                        onOpenQuickPopup()
                    }

                    notchHeaderIconButton(
                        systemName: store.settings.isMonitoringPaused ? "play.fill" : "pause.fill",
                        tint: store.settings.isMonitoringPaused ? NotchVaultTheme.amber : primaryText.opacity(0.80),
                        isLight: expandedIsLight,
                        compact: compactW,
                        help: store.settings.isMonitoringPaused ? "Resume Monitoring" : "Pause Monitoring"
                    ) {
                        store.toggleMonitoring()
                    }

                    notchHeaderIconButton(
                        systemName: "macwindow",
                        tint: primaryText.opacity(0.80),
                        isLight: expandedIsLight,
                        compact: compactW,
                        help: "Open Workspace (⌘⇧Space)"
                    ) {
                        withAnimation(closeSpring) { store.isNotchExpanded = false }
                        onOpenWorkspace()
                    }
                }
            }

            // Card List
            if shelfItems.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: activeTab == .pinned ? "pin.slash" : (activeTab == .vault ? "lock.shield" : "doc.on.clipboard"))
                        .font(.system(size: compactH ? 18 : 20))
                        .foregroundStyle(secondaryText.opacity(0.6))
                    Text(emptyShelfMessage)
                        .font(.system(size: 11.5))
                        .foregroundStyle(secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: compactH ? 6 : 8) {
                        ForEach(Array(shelfItems.prefix(16).enumerated()), id: \.element.id) { index, item in
                            shelfRow(item)
                                .transition(.opacity)
                                .offset(y: isExpanded ? 0 : CGFloat(8 + min(index, 4) * 4))
                                .opacity(isExpanded ? 1 : 0)
                                .animation(
                                    reduceMotion
                                        ? nil
                                        : .spring(response: 0.34, dampingFraction: 0.80)
                                            .delay(isExpanded ? Double(min(index, 4)) * 0.025 + 0.04 : 0),
                                    value: isExpanded
                                )
                        }
                    }
                    .padding(.vertical, 1)
                }
                .frame(maxHeight: .infinity)
            }
        }
        // Account for the 14pt topShoulderRadius inset on both sides -> ~11pt on Mini, ~16pt on Standard+
        .padding(.horizontal, compactW ? 25 : 30)
        .padding(.bottom, compactH ? 12 : 16)
        .environment(\.colorScheme, expandedIsLight ? .light : .dark)
    }

    private func notchHeaderIconButton(
        systemName: String,
        tint: Color,
        isLight: Bool,
        compact: Bool = false,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        NotchHeaderIconButtonView(systemName: systemName, tint: tint, isLight: isLight, compact: compact, help: help, action: action)
    }

    private var currentShelfItems: [ClipboardItem] {
        switch activeTab {
        case .recent: return store.items.filter { !$0.isVaultSecret }
        case .pinned: return store.items.filter { $0.isPinned && !$0.isVaultSecret }
        case .vault: return store.items.filter(\.isVaultSecret)
        }
    }

    private var emptyShelfMessage: String {
        switch activeTab {
        case .recent: return "Copy text, code, images, or files to capture them here."
        case .pinned: return "Pin your favorite clips for instant notch access."
        case .vault: return "Detected API keys, tokens, and passwords are encrypted here."
        }
    }

    private func shelfRow(_ item: ClipboardItem) -> some View {
        let isCopied = store.recentlyCopiedItemID == item.id
        let isRowHovered = hoveredRowID == item.id
        let compactW = isCompactWidth
        let compactH = isCompactHeight

        return HStack(spacing: compactW ? 8.5 : 11) {
            rowThumbnail(item, size: compactW || compactH ? 32 : 36)

            VStack(alignment: .leading, spacing: compactH ? 1.5 : 2) {
                Text(item.isVaultSecret ? (item.snippetTitle ?? item.allTags.first ?? "Secret") : item.displayTitle)
                    .font(.system(
                        size: compactW ? 11.5 : 12,
                        weight: .medium,
                        design: (!item.isVaultSecret && (item.kind == .plainText || item.kind == .fileReference || item.kind == .image)) ? .default : .monospaced
                    ))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)

                HStack(spacing: 3.5) {
                    let isFixingTitle = fixingTitleItemIDs.contains(item.id)
                    let isPolishing = store.polishingItemIDs.contains(item.id)
                    let isAutoTagging = store.categorizingItemIDs.contains(item.id)
                    if isFixingTitle {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(NotchVaultTheme.violet)
                        Text("Fixing title…")
                            .font(.system(size: compactW ? 10 : 10.5, weight: .medium))
                            .foregroundStyle(NotchVaultTheme.violet)
                            .lineLimit(1)
                    } else if isPolishing {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(NotchVaultTheme.violet)
                        Text("Polishing…")
                            .font(.system(size: compactW ? 10 : 10.5, weight: .medium))
                            .foregroundStyle(NotchVaultTheme.violet)
                            .lineLimit(1)
                    } else if item.isVaultSecret {
                        Text(item.maskedPreview ?? "••••••••••••")
                            .font(.system(size: compactW ? 9.5 : 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(NotchVaultTheme.mint)
                            .lineLimit(1)
                    } else if let app = item.sourceApp, !app.isEmpty {
                        if let sourceSymbol = ClipboardSourceResolver.symbolName(for: item) {
                            Image(systemName: sourceSymbol)
                                .font(.system(size: compactW ? 9 : 9.5, weight: .medium))
                                .foregroundStyle(NotchVaultTheme.cyan)
                        }
                        Text(app)
                            .font(.system(size: compactW ? 10 : 10.5))
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                    } else {
                        Text(item.kind.rawValue)
                            .font(.system(size: compactW ? 10 : 10.5))
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                    }
                    Text("· \(item.relativeTimeLabel())")
                        .font(.system(size: compactW ? 10 : 10.5))
                        .foregroundStyle(secondaryText.opacity(0.85))
                        .lineLimit(1)
                        .fixedSize()
                    if isAutoTagging && !isFixingTitle && !isPolishing {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(NotchVaultTheme.violet)
                            .padding(.leading, 2)
                            .help("Tagging with Apple Intelligence…")
                    }
                }
            }

            Spacer(minLength: compactW ? 4 : 6)

            if isCopied {
                Label("Copied", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.mint)
                    .transition(.scale.combined(with: .opacity))
            } else {
                HStack(spacing: 4) {
                    if item.hasPolishSuggestion {
                        Button {
                            store.applyPolishSuggestion(for: item)
                        } label: {
                            Text("Polish")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(NotchVaultTheme.violet)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(NotchVaultTheme.violet.opacity(expandedIsLight ? 0.12 : 0.22))
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Apply suggested Indian English polish")
                    } else if item.canRevertPolish && isRowHovered {
                        Button {
                            store.revertPolish(for: item)
                        } label: {
                            Text("Undo")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(secondaryText)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(expandedIsLight ? Color.black.opacity(0.06) : Color.white.opacity(0.11))
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Restore original text before polish")
                    }
                    notchRowActions(for: item)
                }
            }
        }
        .padding(.horizontal, compactW ? 8 : 10)
        .padding(.vertical, compactH ? 6.5 : 8)
        .background(
            RoundedRectangle(cornerRadius: compactW ? 10 : 12, style: .continuous)
                .fill(isRowHovered ? cardHoverFill : cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: compactW ? 10 : 12, style: .continuous)
                .strokeBorder(isRowHovered ? cardHoverBorder : cardBorder, lineWidth: 0.75)
        )
        .shadow(
            color: Color.black.opacity(expandedIsLight ? 0.03 : 0.16),
            radius: 2,
            y: 1
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                hoveredRowID = hovering ? item.id : (hoveredRowID == item.id ? nil : hoveredRowID)
            }
        }
        .onTapGesture {
            if item.isVaultSecret {
                store.copySecretWithAutoClear(item, seconds: 30)
            } else {
                store.copyItem(item)
            }
            Task {
                try? await Task.sleep(nanoseconds: 340_000_000)
                withAnimation(closeSpring) {
                    store.isNotchExpanded = false
                }
            }
        }
        .onDrag {
            if item.isVaultSecret {
                return NSItemProvider(object: (item.maskedPreview ?? "••••••••") as NSString)
            }
            if item.kind == .fileReference, let firstPath = item.filePaths?.first {
                return NSItemProvider(object: URL(fileURLWithPath: firstPath) as NSURL)
            }
            return NSItemProvider(object: item.content as NSString)
        }
        .vanishOnDelete(
            isDeleting: store.deletingItemIDs.contains(item.id),
            style: store.settings.deleteAnimationStyle,
            reduceMotion: reduceMotion || store.settings.reduceMotionOverride,
            accentColor: item.isVaultSecret ? NotchVaultTheme.mint : item.kind.badgeColor,
            seed: item.id.hashValue
        )
    }

    @ViewBuilder
    private func notchRowActions(for item: ClipboardItem) -> some View {
        let configured = store.settings.notchQuickActions
        let compactW = isCompactWidth
        HStack(spacing: compactW ? 1 : 2) {
            ForEach(configured) { action in
                if isActionAvailable(action, for: item) {
                    notchQuickActionButton(action, for: item, compact: compactW)
                }
            }
            if item.isVaultSecret {
                Image(systemName: "lock.fill")
                    .font(.system(size: compactW ? 10 : 10.5))
                    .foregroundStyle(NotchVaultTheme.mint.opacity(0.85))
                    .frame(width: compactW ? 19 : 22, height: compactW ? 22 : 24)
            }
        }
    }

    private func isActionAvailable(_ action: NotchQuickAction, for item: ClipboardItem) -> Bool {
        if item.isVaultSecret {
            return action == .copy || action == .delete
        }
        if action == .moveToVault {
            return item.kind != .image && item.kind != .fileReference
        }
        if action == .polish {
            return item.kind == .plainText
        }
        return true
    }

    @ViewBuilder
    private func notchQuickActionButton(_ action: NotchQuickAction, for item: ClipboardItem, compact: Bool = false) -> some View {
        let btnW: CGFloat = compact ? 21 : 24
        let btnH: CGFloat = compact ? 22 : 24
        let iconSize: CGFloat = compact ? 11 : 11.5

        switch action {
        case .copy:
            Button {
                if item.isVaultSecret {
                    store.copySecretWithAutoClear(item, seconds: 30)
                } else {
                    store.copyItem(item)
                }
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .frame(width: btnW, height: btnH)
            }
            .buttonStyle(.plain)
            .help(item.isVaultSecret ? "Copy secret (30s auto-clear)" : "Copy")

        case .pin:
            Button {
                store.togglePin(item)
            } label: {
                Image(systemName: item.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(item.isPinned ? NotchVaultTheme.blue : secondaryText)
                    .frame(width: btnW, height: btnH)
            }
            .buttonStyle(.plain)
            .help(item.isPinned ? "Unpin" : "Pin")

        case .smartTitle:
            let isFixing = fixingTitleItemIDs.contains(item.id)
            Button {
                runSmartTitle(for: item)
            } label: {
                if isFixing {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(NotchVaultTheme.violet)
                        .frame(width: btnW, height: btnH)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(NotchVaultTheme.violet)
                        .frame(width: btnW, height: btnH)
                }
            }
            .buttonStyle(.plain)
            .disabled(isFixing)
            .help(isFixing ? "Generating title with Apple Intelligence…" : "Fix title with Apple Intelligence")

        case .polish:
            let isPolishing = store.polishingItemIDs.contains(item.id)
            Button {
                store.polishItem(item)
            } label: {
                if isPolishing {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(NotchVaultTheme.violet)
                        .frame(width: btnW, height: btnH)
                } else {
                    Image(systemName: "character.bubble")
                        .font(.system(size: iconSize, weight: .medium))
                        .foregroundStyle(NotchVaultTheme.violet)
                        .frame(width: btnW, height: btnH)
                }
            }
            .buttonStyle(.plain)
            .disabled(isPolishing)
            .help(isPolishing ? "Polishing (\(store.settings.textPolishLanguage.resolved().shortCode))…" : "Polish politely in \(store.settings.textPolishLanguage.resolved().rawValue)")

        case .delete:
            Button {
                store.deleteItem(item)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(NotchVaultTheme.coral.opacity(0.85))
                    .frame(width: btnW, height: btnH)
            }
            .buttonStyle(.plain)
            .disabled(store.deletingItemIDs.contains(item.id))
            .help("Delete")

        case .moveToVault:
            Button {
                store.moveItemToVault(item)
            } label: {
                Image(systemName: "lock.shield")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(NotchVaultTheme.mint)
                    .frame(width: btnW, height: btnH)
            }
            .buttonStyle(.plain)
            .help("Move to encrypted Vault")

        case .open:
            Button {
                openItemAction(item)
            } label: {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .frame(width: btnW, height: btnH)
            }
            .buttonStyle(.plain)
            .help(item.kind == .url ? "Open in browser" : (item.kind == .fileReference ? "Reveal in Finder" : "Open in Workspace"))
        }
    }

    private func runSmartTitle(for item: ClipboardItem) {
        guard !item.isVaultSecret, !fixingTitleItemIDs.contains(item.id) else { return }
        fixingTitleItemIDs.insert(item.id)
        Task {
            var context: String? = nil
            if item.kind == .image, let img = store.loadImage(for: item) {
                context = await ClipMediaHelpers.extractText(from: img)
            } else if item.kind == .fileReference, let p = item.filePaths?.first, ClipboardIntelligence.isPDFPath(p) {
                context = ClipMediaHelpers.extractPDFText(path: p)
            }
            let insight = await AppleIntelligenceService.shared.run(
                .smartTitle,
                for: item,
                collections: store.visibleCollections,
                enabled: store.settings.enableAppleIntelligence,
                extractedContext: context
            )
            await MainActor.run {
                fixingTitleItemIDs.remove(item.id)
                let cleaned = insight.text
                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'")))
                if !cleaned.isEmpty {
                    store.updateItemTitle(item, title: cleaned)
                }
            }
        }
    }

    private func openItemAction(_ item: ClipboardItem) {
        if item.kind == .url, let url = URL(string: item.content.trimmingCharacters(in: .whitespacesAndNewlines)) {
            NSWorkspace.shared.open(url)
            return
        }
        if item.kind == .fileReference, let paths = item.filePaths, !paths.isEmpty {
            NSWorkspace.shared.activateFileViewerSelecting(paths.map { URL(fileURLWithPath: $0) })
            return
        }
        store.selectedItemID = item.id
        withAnimation(closeSpring) { store.isNotchExpanded = false }
        onOpenWorkspace()
    }

    @ViewBuilder
    private func rowThumbnail(_ item: ClipboardItem, size: CGFloat = 36) -> some View {
        let radius: CGFloat = size <= 32 ? 8 : 9
        let iconSize: CGFloat = size <= 32 ? 13 : 14

        if item.isVaultSecret {
            VaultProviderIconView(
                title: item.snippetTitle ?? "",
                maskedPreview: item.maskedPreview,
                kindLabel: item.allTags.first,
                size: size
            )
        } else if item.kind == .image, let img = store.loadImage(for: item) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.5))
        } else if item.kind == .hexColor, let c = ClipboardIntelligence.parseColor(item.content) {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color(hex: c.hex))
                .frame(width: size, height: size)
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.6))
        } else if item.kind == .code || item.kind == .json || item.kind == .shell || item.kind == .sql {
            Image(systemName: item.kind.systemImage)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: size, height: size)
                .background(Color(hex: "#1E293B"), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            Image(systemName: item.kind.systemImage)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(secondaryText)
                .frame(width: size, height: size)
                .background(tabTrackFill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
}

private struct NotchHeaderIconButtonView: View {
    let systemName: String
    var tint: Color
    var isLight: Bool
    var compact: Bool = false
    var help: String = ""
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: compact ? 11 : 12, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: compact ? 23 : 26, height: compact ? 23 : 26)
                .background(
                    RoundedRectangle(cornerRadius: compact ? 6.5 : 7, style: .continuous)
                        .fill(isHovered ? (isLight ? Color.black.opacity(0.07) : Color.white.opacity(0.14)) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) { isHovered = hovering }
        }
    }
}
