import AppKit
import CoreText

// MARK: - Glyph Drawing (shared)

/// Fill a row of symmetric rounded capsule bars (menu bar template icon).
func fillBars(_ ctx: CGContext, x0: CGFloat, centerY: CGFloat, barWidth: CGFloat, gap: CGFloat, heights: [CGFloat], color: CGColor) {
    ctx.setFillColor(color)
    for (i, h) in heights.enumerated() {
        let x = x0 + CGFloat(i) * (barWidth + gap)
        let rect = CGRect(x: x, y: centerY - h / 2, width: barWidth, height: h)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil))
    }
    ctx.fillPath()
}

/// Menu glyph on a 16 pt canvas: 5 crisp symmetric bars, solid black (template-friendly).
func drawMenuGlyph(in ctx: CGContext, size: CGFloat) {
    let unit = size / 16.0
    let heights: [CGFloat] = [4.2, 8.4, 13.0, 8.4, 4.2].map { $0 * unit }
    let barWidth = 2.1 * unit
    let gap = 1.15 * unit
    let total = CGFloat(heights.count) * barWidth + CGFloat(heights.count - 1) * gap
    let x0 = (size - total) / 2
    fillBars(ctx, x0: x0, centerY: size / 2, barWidth: barWidth, gap: gap, heights: heights, color: CGColor(gray: 0, alpha: 1))
}

/// App / Dock icon: Machined Space-Black MacBook Keycap + crisp porcelain Thai `ก` + tiny coral micro-LED.
func drawAppIcon(in ctx: CGContext, size: CGFloat) {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    let unit = size / 1024.0
    let inset = 100.0 * unit
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = rect.width * 0.2237
    let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // 1. Soft icon drop shadow on Dock
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14 * unit),
        blur: 28 * unit,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.42)
    )
    ctx.addPath(squircle)
    ctx.setFillColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1.0)
    ctx.fillPath()
    ctx.restoreGState()

    // 2. Outer Space-Black chassis
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let chassisColors = [
        CGColor(red: 37 / 255, green: 39 / 255, blue: 46 / 255, alpha: 1.0),
        CGColor(red: 22 / 255, green: 23 / 255, blue: 28 / 255, alpha: 1.0),
        CGColor(red: 13 / 255, green: 14 / 255, blue: 18 / 255, alpha: 1.0)
    ] as CFArray
    if let chassisGrad = CGGradient(colorsSpace: colorSpace, colors: chassisColors, locations: [0.0, 0.45, 1.0]) {
        ctx.drawLinearGradient(
            chassisGrad,
            start: CGPoint(x: size * 0.5, y: rect.maxY),
            end: CGPoint(x: size * 0.5, y: rect.minY),
            options: []
        )
    }

    // Subtle specular outer top rim
    let outerRimRect = rect.insetBy(dx: 2.5 * unit, dy: 2.5 * unit)
    let outerRimPath = CGPath(roundedRect: outerRimRect, cornerWidth: radius - 2.5 * unit, cornerHeight: radius - 2.5 * unit, transform: nil)
    if let rimGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.16),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.02)
        ] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.saveGState()
        ctx.addPath(outerRimPath)
        ctx.setLineWidth(4 * unit)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(rimGrad, start: CGPoint(x: size * 0.5, y: outerRimRect.maxY), end: CGPoint(x: size * 0.5, y: outerRimRect.minY), options: [])
        ctx.restoreGState()
    }

    // 3. Sculpted inner keycap face (shifted +14pt upward in CG bottom-up coordinates for authentic physical bevel)
    let keyInsetX = 76.0 * unit
    let keyInsetBottom = 92.0 * unit
    let keyInsetTop = 64.0 * unit
    let keyRect = CGRect(
        x: rect.minX + keyInsetX,
        y: rect.minY + keyInsetBottom,
        width: rect.width - keyInsetX * 2,
        height: rect.height - keyInsetBottom - keyInsetTop
    )
    let keyRadius = 136.0 * unit
    let keyPath = CGPath(roundedRect: keyRect, cornerWidth: keyRadius, cornerHeight: keyRadius, transform: nil)

    // Keycap recess shadow onto chassis
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14 * unit),
        blur: 22 * unit,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.65)
    )
    ctx.addPath(keyPath)
    ctx.setFillColor(red: 28 / 255, green: 30 / 255, blue: 36 / 255, alpha: 1.0)
    ctx.fillPath()
    ctx.restoreGState()

    // Keycap matte graphite surface
    ctx.saveGState()
    ctx.addPath(keyPath)
    ctx.clip()

    let keyColors = [
        CGColor(red: 46 / 255, green: 49 / 255, blue: 58 / 255, alpha: 1.0),
        CGColor(red: 33 / 255, green: 35 / 255, blue: 42 / 255, alpha: 1.0),
        CGColor(red: 24 / 255, green: 26 / 255, blue: 32 / 255, alpha: 1.0)
    ] as CFArray
    if let keyGrad = CGGradient(colorsSpace: colorSpace, colors: keyColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            keyGrad,
            start: CGPoint(x: size * 0.5, y: keyRect.maxY),
            end: CGPoint(x: size * 0.5, y: keyRect.minY),
            options: []
        )
    }

    // Subtle concave dish highlight on upper half of keycap
    if let dishBloom = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.055),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.drawRadialGradient(
            dishBloom,
            startCenter: CGPoint(x: keyRect.midX, y: keyRect.maxY - keyRect.height * 0.16),
            startRadius: 0,
            endCenter: CGPoint(x: keyRect.midX, y: keyRect.maxY - keyRect.height * 0.16),
            endRadius: keyRect.width * 0.58,
            options: [.drawsBeforeStartLocation]
        )
    }

    // Fine top-bevel highlight on keycap edge
    let keyRimRect = keyRect.insetBy(dx: 2 * unit, dy: 2 * unit)
    let keyRimPath = CGPath(roundedRect: keyRimRect, cornerWidth: keyRadius - 2 * unit, cornerHeight: keyRadius - 2 * unit, transform: nil)
    if let keyRimGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.13),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.015)
        ] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.saveGState()
        ctx.addPath(keyRimPath)
        ctx.setLineWidth(3.2 * unit)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(keyRimGrad, start: CGPoint(x: size * 0.5, y: keyRimRect.maxY), end: CGPoint(x: size * 0.5, y: keyRimRect.minY), options: [])
        ctx.restoreGState()
    }
    ctx.restoreGState()

    // 4. Tiny hardware micro-LED indicator in top-right corner of keycap face (subtle, non-glowing)
    let ledDiameter = 34.0 * unit
    let ledCenter = CGPoint(x: keyRect.maxX - 96.0 * unit, y: keyRect.maxY - 94.0 * unit)
    let ledRect = CGRect(x: ledCenter.x - ledDiameter / 2, y: ledCenter.y - ledDiameter / 2, width: ledDiameter, height: ledDiameter)
    ctx.setFillColor(red: 235 / 255, green: 82 / 255, blue: 70 / 255, alpha: 0.92)
    ctx.fillEllipse(in: ledRect)

    // 5. Crisp sculpted porcelain-white Thai consonant `ก` dead-center on keycap face
    let fontSize = 372.0 * unit
    let font: CTFont = {
        let sukhumvit = CTFontCreateWithName("SukhumvitSet-SemiBold" as CFString, fontSize, nil)
        let family = CTFontCopyFamilyName(sukhumvit) as String
        if family.contains("Sukhumvit") {
            return sukhumvit
        }
        return CTFontCreateWithName("Thonburi-Bold" as CFString, fontSize, nil)
    }()

    let glyphColor = CGColor(red: 246 / 255, green: 247 / 255, blue: 250 / 255, alpha: 0.98)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): glyphColor
    ]
    let attrString = NSAttributedString(string: "ก", attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrString)
    let inkBounds = CTLineGetImageBounds(line, ctx)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -8 * unit),
        blur: 14 * unit,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45)
    )
    let drawX = keyRect.midX - inkBounds.midX
    let drawY = keyRect.midY - inkBounds.midY
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: drawX, y: drawY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()

    ctx.restoreGState()
}

// MARK: - Raster Rendering

/// Render into an exact pixel buffer. CTM is scaled only once (points -> pixels).
func renderRep(pixel: Int, canvas: CGFloat, draw: (CGContext, CGFloat) -> Void) -> NSBitmapImageRep? {
    guard let ctx = CGContext(
        data: nil,
        width: pixel,
        height: pixel,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    ctx.scaleBy(x: CGFloat(pixel) / canvas, y: CGFloat(pixel) / canvas)
    ctx.interpolationQuality = .high
    draw(ctx, canvas)
    guard let image = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: image)
    rep.size = NSSize(width: canvas, height: canvas)
    return rep
}

func writePNG(_ rep: NSBitmapImageRep, to url: URL) throws {
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "PNG", code: 1)
    }
    try data.write(to: url)
}

// MARK: - Output

let resourcesURL = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources")
let menuSize: CGFloat = 16

// 1. InputMenu.pdf (vector, referenced by Info.plist menu icon keys)
do {
    let pdfData = NSMutableData()
    var mediaBox = CGRect(x: 0, y: 0, width: menuSize, height: menuSize)
    guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
          let pdfCtx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
        fatalError("Failed to create PDF context")
    }
    pdfCtx.beginPage(mediaBox: &mediaBox)
    drawMenuGlyph(in: pdfCtx, size: menuSize)
    pdfCtx.endPage()
    pdfCtx.closePDF()
    try (pdfData as Data).write(to: resourcesURL.appendingPathComponent("InputMenu.pdf"))
    print("Saved InputMenu.pdf")
}

// 2. InputMenu.tiff (1x / 2x / 3x, template)
do {
    var reps: [NSBitmapImageRep] = []
    for scale in [3.0, 2.0, 1.0] {
        guard let rep = renderRep(pixel: Int(menuSize * scale), canvas: menuSize, draw: drawMenuGlyph) else {
            fatalError("Failed to render TIFF rep @\(scale)x")
        }
        reps.append(rep)
    }
    let img = NSImage(size: NSSize(width: menuSize, height: menuSize))
    img.addRepresentations(reps)
    img.isTemplate = true
    guard let tiff = img.tiffRepresentation else { fatalError("TIFF encoding failed") }
    try tiff.write(to: resourcesURL.appendingPathComponent("InputMenu.tiff"))
    print("Saved InputMenu.tiff (1x/2x/3x)")
}

// 3. AppIcon.icns (Space-Black MacBook Keycap + Thai `ก`)
do {
    let canvas: CGFloat = 1024
    let iconsetURL = resourcesURL.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: iconsetURL)
    try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

    let entries: [(String, Int)] = [
        ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
    ]
    for (name, px) in entries {
        guard let rep = renderRep(pixel: px, canvas: canvas, draw: drawAppIcon) else {
            fatalError("Failed to render app icon \(name)")
        }
        try writePNG(rep, to: iconsetURL.appendingPathComponent(name))
    }

    if CommandLine.arguments.count > 2 {
        let previewURL = URL(fileURLWithPath: CommandLine.arguments[2])
        try? FileManager.default.createDirectory(at: previewURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let previewRep = renderRep(pixel: 512, canvas: canvas, draw: drawAppIcon) {
            try writePNG(previewRep, to: previewURL)
            print("Saved preview PNG: \(previewURL.path)")
        }
    }

    let icnsURL = resourcesURL.appendingPathComponent("AppIcon.icns")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    process.arguments = ["-c", "icns", iconsetURL.path, "-o", icnsURL.path]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw NSError(domain: "iconutil", code: Int(process.terminationStatus))
    }
    try? FileManager.default.removeItem(at: iconsetURL)
    print("Saved AppIcon.icns")
}
