#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Renders a minimal, crisp Concept D (Porcelain & Royal Blue) DMG installer background.
// Outputs both 1x (640x400 @ 72 DPI) and 2x (1280x800 @ 144 DPI) PNGs so `tiffutil -cathidpicheck`
// produces a Retina-ready multi-representation background.tiff.

struct Config {
    var outDir: String = "."
    var appName: String = "NotchVault"
    var version: String = ""
    var subtitle: String = "Drag to Applications to install"
    var footer: String = "macOS 14+  ·  First launch: Right-click → Open if prompted"
    var width: CGFloat = 640
    var height: CGFloat = 400
    var leftX: CGFloat = 174
    var rightX: CGFloat = 466
    var cardCenterY: CGFloat = 214
    var iconY: CGFloat = 201
}

func parseArgs() -> Config {
    var cfg = Config()
    let args = Array(CommandLine.arguments.dropFirst())
    var i = 0
    while i < args.count {
        let key = args[i]
        let next: String? = (i + 1 < args.count) ? args[i + 1] : nil
        switch key {
        case "--out-dir":
            if let v = next { cfg.outDir = v; i += 1 }
        case "--app-name":
            if let v = next { cfg.appName = v; i += 1 }
        case "--version":
            if let v = next { cfg.version = v; i += 1 }
        case "--subtitle":
            if let v = next { cfg.subtitle = v; i += 1 }
        case "--footer":
            if let v = next { cfg.footer = v; i += 1 }
        case "--width":
            if let v = next, let n = Double(v) { cfg.width = CGFloat(n); i += 1 }
        case "--height":
            if let v = next, let n = Double(v) { cfg.height = CGFloat(n); i += 1 }
        case "--left-x":
            if let v = next, let n = Double(v) { cfg.leftX = CGFloat(n); i += 1 }
        case "--right-x":
            if let v = next, let n = Double(v) { cfg.rightX = CGFloat(n); i += 1 }
        case "--card-y":
            if let v = next, let n = Double(v) { cfg.cardCenterY = CGFloat(n); i += 1 }
        case "--icon-y":
            if let v = next, let n = Double(v) { cfg.iconY = CGFloat(n); i += 1 }
        default:
            fputs("warning: ignoring unknown arg '\(key)'\n", stderr)
        }
        i += 1
    }
    return cfg
}

func hex(_ value: UInt32, alpha: CGFloat = 1.0) -> NSColor {
    let r = CGFloat((value >> 16) & 0xFF) / 255.0
    let g = CGFloat((value >> 8) & 0xFF) / 255.0
    let b = CGFloat(value & 0xFF) / 255.0
    return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

func systemFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
    NSFont.systemFont(ofSize: size, weight: weight)
}

func drawCenteredText(
    _ text: String,
    font: NSFont,
    color: NSColor,
    centerX: CGFloat,
    centerY: CGFloat,
    kern: CGFloat = 0,
    canvasHeight: CGFloat
) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .kern: kern
    ]
    let str = NSAttributedString(string: text, attributes: attrs)
    let size = str.size()
    let rect = NSRect(
        x: centerX - size.width / 2.0,
        y: (canvasHeight - centerY) - size.height / 2.0,
        width: size.width,
        height: size.height
    )
    str.draw(in: rect)
}

func drawHeader(cfg: Config) {
    let h = cfg.height
    let centerX = cfg.width / 2.0

    let titleFont = systemFont(size: 23, weight: .bold)
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: titleFont,
        .foregroundColor: hex(0x0F172A),
        .kern: -0.45
    ]
    let titleStr = NSAttributedString(string: cfg.appName, attributes: titleAttrs)
    let titleSize = titleStr.size()

    let trimmedVersion = cfg.version.trimmingCharacters(in: .whitespacesAndNewlines)
    let titleCenterY: CGFloat = 58

    if trimmedVersion.isEmpty {
        titleStr.draw(at: NSPoint(
            x: centerX - titleSize.width / 2.0,
            y: (h - titleCenterY) - titleSize.height / 2.0
        ))
    } else {
        let verLabel = trimmedVersion.hasPrefix("v") ? trimmedVersion : "v\(trimmedVersion)"
        let verFont = systemFont(size: 10.5, weight: .semibold)
        let verAttrs: [NSAttributedString.Key: Any] = [
            .font: verFont,
            .foregroundColor: hex(0x475569),
            .kern: 0.1
        ]
        let verStr = NSAttributedString(string: verLabel, attributes: verAttrs)
        let verTextSize = verStr.size()
        let pillPadX: CGFloat = 8
        let pillW = verTextSize.width + pillPadX * 2
        let pillH: CGFloat = 20
        let gap: CGFloat = 9
        let totalW = titleSize.width + gap + pillW
        let startX = centerX - totalW / 2.0

        titleStr.draw(at: NSPoint(
            x: startX,
            y: (h - titleCenterY) - titleSize.height / 2.0
        ))

        let pillRect = NSRect(
            x: startX + titleSize.width + gap,
            y: (h - titleCenterY) - pillH / 2.0,
            width: pillW,
            height: pillH
        )
        let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: pillH / 2.0, yRadius: pillH / 2.0)
        hex(0x0F172A, alpha: 0.055).setFill()
        pillPath.fill()
        hex(0x0F172A, alpha: 0.09).setStroke()
        pillPath.lineWidth = 0.75
        pillPath.stroke()

        verStr.draw(at: NSPoint(
            x: pillRect.midX - verTextSize.width / 2.0,
            y: pillRect.midY - verTextSize.height / 2.0 - 0.5
        ))
    }

    drawCenteredText(
        cfg.subtitle,
        font: systemFont(size: 12.5, weight: .regular),
        color: hex(0x64748B),
        centerX: centerX,
        centerY: 84,
        kern: -0.05,
        canvasHeight: h
    )
}

func drawBackdrop(cg: CGContext, width w: CGFloat, height h: CGFloat) {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    // Clean Concept D porcelain canvas gradient (#FFFFFF -> #F1F5FC)
    let bgColors = [
        hex(0xFCFDFF).cgColor,
        hex(0xF3F7FD).cgColor,
        hex(0xECF2FB).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        cg.drawLinearGradient(
            grad,
            start: CGPoint(x: w * 0.5, y: h),
            end: CGPoint(x: w * 0.5, y: 0),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    // Whisper-subtle royal blue ambient glow behind top-left / center
    let blueGlowColors = [
        hex(0x2563EB, alpha: 0.065).cgColor,
        hex(0x2563EB, alpha: 0.0).cgColor
    ] as CFArray
    if let g1 = CGGradient(colorsSpace: colorSpace, colors: blueGlowColors, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            g1,
            startCenter: CGPoint(x: w * 0.30, y: h * 0.80),
            startRadius: 0,
            endCenter: CGPoint(x: w * 0.30, y: h * 0.80),
            endRadius: 310,
            options: []
        )
    }

    // Whisper-subtle indigo glow on right drop target
    let indigoGlowColors = [
        hex(0x4F46E5, alpha: 0.060).cgColor,
        hex(0x4F46E5, alpha: 0.0).cgColor
    ] as CFArray
    if let g2 = CGGradient(colorsSpace: colorSpace, colors: indigoGlowColors, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            g2,
            startCenter: CGPoint(x: w * 0.72, y: h * 0.42),
            startRadius: 0,
            endCenter: CGPoint(x: w * 0.72, y: h * 0.42),
            endRadius: 270,
            options: []
        )
    }

    // Hairline top edge highlight for crisp finish below titlebar
    cg.saveGState()
    cg.setStrokeColor(hex(0xCBD5E1, alpha: 0.45).cgColor)
    cg.setLineWidth(1.0)
    cg.move(to: CGPoint(x: 0, y: h - 0.5))
    cg.addLine(to: CGPoint(x: w, y: h - 0.5))
    cg.strokePath()
    cg.restoreGState()
}

func drawSourceCard(cg: CGContext, rect: NSRect) {
    let radius: CGFloat = 24
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    // Soft elevated porcelain card shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -8),
        blur: 22,
        color: hex(0x0F172A, alpha: 0.065).cgColor
    )
    hex(0xFFFFFF, alpha: 0.90).setFill()
    path.fill()
    cg.restoreGState()

    // Subtle hairline border inside the card edge so it reads crisply on all displays
    let insetPath = NSBezierPath(
        roundedRect: rect.insetBy(dx: 0.5, dy: 0.5),
        xRadius: radius - 0.5,
        yRadius: radius - 0.5
    )
    hex(0xCBD5E1, alpha: 0.78).setStroke()
    insetPath.lineWidth = 1.0
    insetPath.stroke()
}

func drawDropTargetCard(cg: CGContext, rect: NSRect) {
    let radius: CGFloat = 24
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    // Very soft translucent blue-tinted drop surface
    hex(0xFFFFFF, alpha: 0.50).setFill()
    path.fill()

    hex(0x2563EB, alpha: 0.032).setFill()
    path.fill()

    // Subtle dashed royal-blue border inviting drop
    let insetPath = NSBezierPath(
        roundedRect: rect.insetBy(dx: 0.75, dy: 0.75),
        xRadius: radius - 0.75,
        yRadius: radius - 0.75
    )
    insetPath.setLineDash([5.5, 5.0], count: 2, phase: 0)
    insetPath.lineCapStyle = .round
    insetPath.lineWidth = 1.35
    hex(0x2563EB, alpha: 0.30).setStroke()
    insetPath.stroke()
}

func drawArrow(cg: CGContext, fromX: CGFloat, toX: CGFloat, centerY: CGFloat, canvasHeight: CGFloat) {
    let y = canvasHeight - centerY
    let midX = (fromX + toX) / 2.0
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    // Subtle soft capsule track connecting the two cards
    let pillW: CGFloat = 56
    let pillH: CGFloat = 34
    let pillRect = NSRect(x: midX - pillW / 2.0, y: y - pillH / 2.0, width: pillW, height: pillH)
    let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: pillH / 2.0, yRadius: pillH / 2.0)

    // Connector hairlines on left & right of the pill
    cg.saveGState()
    let lineY = y
    let fadeLeftColors = [hex(0x2563EB, alpha: 0.0).cgColor, hex(0x2563EB, alpha: 0.20).cgColor] as CFArray
    if let gl = CGGradient(colorsSpace: colorSpace, colors: fadeLeftColors, locations: [0, 1]) {
        cg.saveGState()
        cg.clip(to: CGRect(x: fromX, y: lineY - 0.65, width: pillRect.minX - fromX - 4, height: 1.3))
        cg.drawLinearGradient(gl, start: CGPoint(x: fromX, y: lineY), end: CGPoint(x: pillRect.minX - 4, y: lineY), options: [])
        cg.restoreGState()
    }
    let fadeRightColors = [hex(0x4F46E5, alpha: 0.20).cgColor, hex(0x4F46E5, alpha: 0.0).cgColor] as CFArray
    if let gr = CGGradient(colorsSpace: colorSpace, colors: fadeRightColors, locations: [0, 1]) {
        cg.saveGState()
        cg.clip(to: CGRect(x: pillRect.maxX + 4, y: lineY - 0.65, width: toX - pillRect.maxX - 4, height: 1.3))
        cg.drawLinearGradient(gr, start: CGPoint(x: pillRect.maxX + 4, y: lineY), end: CGPoint(x: toX, y: lineY), options: [])
        cg.restoreGState()
    }
    cg.restoreGState()

    // Pill shadow + brand gradient fill (Royal Blue -> Indigo)
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -5),
        blur: 14,
        color: hex(0x2563EB, alpha: 0.28).cgColor
    )
    pillPath.fill()
    cg.restoreGState()

    cg.saveGState()
    pillPath.addClip()
    let gradColors = [hex(0x2563EB).cgColor, hex(0x4F46E5).cgColor] as CFArray
    if let arrowGrad = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            arrowGrad,
            start: CGPoint(x: pillRect.minX, y: pillRect.maxY),
            end: CGPoint(x: pillRect.maxX, y: pillRect.minY),
            options: []
        )
    }
    cg.restoreGState()

    // Subtle specular stroke inside pill
    hex(0xFFFFFF, alpha: 0.28).setStroke()
    pillPath.lineWidth = 0.75
    pillPath.stroke()

    // Crisp white right arrow glyph
    let shaftLeft = midX - 9.5
    let shaftRight = midX + 8.5
    let headSize: CGFloat = 6.2

    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: shaftLeft, y: y))
    arrow.line(to: NSPoint(x: shaftRight, y: y))
    arrow.move(to: NSPoint(x: shaftRight - headSize, y: y + headSize))
    arrow.line(to: NSPoint(x: shaftRight, y: y))
    arrow.line(to: NSPoint(x: shaftRight - headSize, y: y - headSize))
    arrow.lineWidth = 2.35
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    NSColor.white.setStroke()
    arrow.stroke()
}

func render(cfg: Config, scale: CGFloat) throws -> Data {
    let pixelW = Int(round(cfg.width * scale))
    let pixelH = Int(round(cfg.height * scale))

    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelW,
        pixelsHigh: pixelH,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "RenderDMG", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate bitmap"])
    }
    rep.size = NSSize(width: pixelW, height: pixelH)

    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
        throw NSError(domain: "RenderDMG", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create graphics context"])
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.setShouldAntialias(true)
    cg.setAllowsAntialiasing(true)
    cg.interpolationQuality = .high
    cg.scaleBy(x: scale, y: scale)

    // 1. Background canvas & subtle ambient lighting
    drawBackdrop(cg: cg, width: cfg.width, height: cfg.height)

    // 2. Clean header (Title + version pill + single-line instruction)
    drawHeader(cfg: cfg)

    // 3. Balanced source & drop-target cards sized to comfortably hold 112px icon + bottom label
    let cardW: CGFloat = 162
    let cardH: CGFloat = 184
    let cardBottomFromTop = cfg.cardCenterY + cardH / 2.0
    let leftRect = NSRect(
        x: cfg.leftX - cardW / 2.0,
        y: cfg.height - cardBottomFromTop,
        width: cardW,
        height: cardH
    )
    let rightRect = NSRect(
        x: cfg.rightX - cardW / 2.0,
        y: cfg.height - cardBottomFromTop,
        width: cardW,
        height: cardH
    )
    drawSourceCard(cg: cg, rect: leftRect)
    drawDropTargetCard(cg: cg, rect: rightRect)

    // 4. Center drag arrow aligned with icon visual midpoint
    drawArrow(
        cg: cg,
        fromX: leftRect.maxX + 6,
        toX: rightRect.minX - 6,
        centerY: cfg.iconY,
        canvasHeight: cfg.height
    )

    // 5. Quiet footer hint
    if !cfg.footer.isEmpty {
        drawCenteredText(
            cfg.footer,
            font: systemFont(size: 10.5, weight: .medium),
            color: hex(0x64748B, alpha: 0.85),
            centerX: cfg.width / 2.0,
            centerY: cfg.height - 34,
            kern: 0.0,
            canvasHeight: cfg.height
        )
    }

    NSGraphicsContext.restoreGraphicsState()

    // Set logical point size so PNG records exact DPI (72 DPI for 1x, 144 DPI for 2x)
    rep.size = NSSize(width: cfg.width, height: cfg.height)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "RenderDMG", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    return png
}

do {
    let cfg = parseArgs()
    let outURL = URL(fileURLWithPath: cfg.outDir, isDirectory: true)
    try FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

    let png1x = try render(cfg: cfg, scale: 1.0)
    let png2x = try render(cfg: cfg, scale: 2.0)

    try png1x.write(to: outURL.appendingPathComponent("background.png"))
    try png2x.write(to: outURL.appendingPathComponent("background@2x.png"))
    print("Rendered DMG background PNGs to \(outURL.path)")
} catch {
    fputs("error: \(error)\n", stderr)
    exit(1)
}
