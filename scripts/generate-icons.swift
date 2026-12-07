import AppKit

// MARK: - Glyph Drawing (shared)

/// Fill a row of symmetric rounded capsule bars (audio waveform / spectrum look).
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

/// App icon: Snippy-aligned Sapphire squircle with subtle depth, top bloom, inner rim, and crisp 7-bar acoustic waveform.
func drawAppIcon(in ctx: CGContext, size: CGFloat) {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    let inset = size * (100.0 / 1024.0)
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = rect.width * 0.2237
    let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.013),
        blur: size * 0.027,
        color: CGColor(red: 14 / 255, green: 36 / 255, blue: 102 / 255, alpha: 0.28)
    )
    ctx.addPath(squircle)
    ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        CGColor(red: 76 / 255, green: 148 / 255, blue: 255 / 255, alpha: 1.0),
        CGColor(red: 37 / 255, green: 104 / 255, blue: 242 / 255, alpha: 1.0),
        CGColor(red: 22 / 255, green: 74 / 255, blue: 208 / 255, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(bgGrad, start: CGPoint(x: size * 0.5, y: rect.maxY), end: CGPoint(x: size * 0.5, y: rect.minY), options: [])
    }

    if let bloom = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.24),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    ) {
        ctx.drawRadialGradient(
            bloom,
            startCenter: CGPoint(x: size * 0.5, y: rect.maxY + size * 0.02),
            startRadius: 0,
            endCenter: CGPoint(x: size * 0.5, y: rect.maxY + size * 0.02),
            endRadius: size * 0.50,
            options: [.drawsBeforeStartLocation]
        )
    }

    let rimRect = rect.insetBy(dx: size * 0.0024, dy: size * 0.0024)
    let rimPath = CGPath(roundedRect: rimRect, cornerWidth: radius - size * 0.002, cornerHeight: radius - size * 0.002, transform: nil)
    ctx.addPath(rimPath)
    ctx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.28)
    ctx.setLineWidth(max(1.0, size * 0.004))
    ctx.strokePath()

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.012),
        blur: size * 0.024,
        color: CGColor(red: 10 / 255, green: 30 / 255, blue: 92 / 255, alpha: 0.28)
    )
    let barWidth = size * 0.044
    let gap = size * 0.036
    let heights: [CGFloat] = [0.34, 0.58, 0.84, 1.0, 0.84, 0.58, 0.34].map { $0 * size * 0.42 }
    let total = CGFloat(heights.count) * barWidth + CGFloat(heights.count - 1) * gap
    let x0 = (size - total) / 2
    fillBars(ctx, x0: x0, centerY: size / 2, barWidth: barWidth, gap: gap, heights: heights, color: CGColor(gray: 1, alpha: 0.98))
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

// 3. AppIcon.icns (Sapphire acoustic squircle)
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
