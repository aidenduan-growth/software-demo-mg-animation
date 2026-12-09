import Foundation
import CoreGraphics
import CoreText
import ImageIO
import AVFoundation
import AppKit

// ============================================================================
// FigureLabs Documentation — Pure Style Library Showcase (Seamless Infinite Loop)
// Clean, zero-chrome, zero-cursor Apple/Linear-grade visual gallery:
//   - Row 1 (Visual Styles, 6 cards): Flat · 2.5D · 3D · Sketch · Line-Art · Hand-Drawn
//     gliding effortlessly right-to-left
//   - Row 2 (Journal Styles, 6 cards): Nature · Cell · Science · NEJM · IEEE · MAYO
//     gliding effortlessly left-to-right with architectural brick stagger
//   - Supersampled crisp cards (510x440, artwork 478x352 — downsampled from all 12 assets!)
//   - Soft ambient docs backdrop + feather edge vignette
//   - Mathematically exact loop: frame 0 == frame TOTAL_FRAMES (9.60s @ 60fps, 24 Mbps H.264)
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let DURATION: Double = 16.00
let TOTAL_FRAMES = Int(round(DURATION * Double(FPS))) // 960 frames

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mg-animation"
let stylesDir = "\(baseDir)/assets/styles"
let previewDir = "\(baseDir)/preview"
let outputDir = "\(baseDir)/output"
let outputMP4 = "\(outputDir)/FigureLabs-Style-Library.mp4"

// ============================================================================
// Style Data (6 Visual + 6 Journal = 12 Styles)
// ============================================================================

struct StyleCard {
    let name: String
    let category: String
    let isJournal: Bool
    let filename: String
}

let visualCards: [StyleCard] = [
    StyleCard(name: "Flat",        category: "Visual", isJournal: false, filename: "01_flat.jpg"),
    StyleCard(name: "2.5D",        category: "Visual", isJournal: false, filename: "02_25d.jpg"),
    StyleCard(name: "3D",          category: "Visual", isJournal: false, filename: "03_3d.jpg"),
    StyleCard(name: "Sketch",      category: "Visual", isJournal: false, filename: "04_sketch.jpg"),
    StyleCard(name: "Line-Art",    category: "Visual", isJournal: false, filename: "05_lineart.png"),
    StyleCard(name: "Hand-Drawn",  category: "Visual", isJournal: false, filename: "06_handdrawn.jpg"),
]

let journalCards: [StyleCard] = [
    StyleCard(name: "Nature-Style",  category: "Journal", isJournal: true, filename: "07_nature.jpg"),
    StyleCard(name: "Cell-Style",    category: "Journal", isJournal: true, filename: "08_cell.jpg"),
    StyleCard(name: "Science-Style", category: "Journal", isJournal: true, filename: "09_science.jpg"),
    StyleCard(name: "NEJM-Style",    category: "Journal", isJournal: true, filename: "10_nejm.jpg"),
    StyleCard(name: "IEEE-Style",    category: "Journal", isJournal: true, filename: "11_ieee.jpg"),
    StyleCard(name: "MAYO-Style",    category: "Journal", isJournal: true, filename: "12_mayo.jpg"),
]

// ============================================================================
// Color, Font & Drawing Primitives
// ============================================================================

let colorSpace = CGColorSpaceCreateDeviceRGB()

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r/255.0, g/255.0, b/255.0, a])!
}

func makeFont(_ size: CGFloat, weight: NSFont.Weight = .regular) -> CTFont {
    NSFont.systemFont(ofSize: size, weight: weight) as CTFont
}

func loadImage(_ path: String) -> CGImage {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let src = CGImageSourceCreateWithURL(url, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load image: \(path)")
    }
    return img
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let r = min(radius, min(rect.width, rect.height) / 2.0)
    return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

func fillRoundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.addPath(roundedRectPath(rect, radius: radius))
    ctx.setFillColor(color)
    ctx.fillPath()
    ctx.restoreGState()
}

func strokeRoundedRect(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: CGColor, lineWidth: CGFloat = 1.0) {
    ctx.saveGState()
    ctx.addPath(roundedRectPath(rect, radius: radius))
    ctx.setStrokeColor(color)
    ctx.setLineWidth(lineWidth)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawText(_ ctx: CGContext, _ text: String, x: CGFloat, centerY: CGFloat, font: CTFont, color: CGColor, align: NSTextAlignment = .left) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let capH = CTFontGetCapHeight(font)
    var drawX = x
    if align == .center { drawX = x - width / 2.0 }
    else if align == .right { drawX = x - width }
    let baselineY = centerY + capH * 0.5

    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1.0, y: -1.0)
    ctx.textPosition = CGPoint(x: drawX, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func measureTextWidth(_ text: String, font: CTFont) -> CGFloat {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

func drawImageTopDown(_ ctx: CGContext, _ image: CGImage, in rect: CGRect, alpha: CGFloat = 1.0, cornerRadius: CGFloat = 0) {
    ctx.saveGState()
    if alpha < 1.0 { ctx.setAlpha(alpha) }
    if cornerRadius > 0 {
        ctx.addPath(roundedRectPath(rect, radius: cornerRadius))
        ctx.clip()
    }
    ctx.interpolationQuality = .high
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1.0, y: -1.0)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func aspectFitRect(imageSize: CGSize, in bounds: CGRect) -> CGRect {
    let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
    let w = imageSize.width * scale
    let h = imageSize.height * scale
    return CGRect(
        x: bounds.midX - w / 2.0,
        y: bounds.midY - h / 2.0,
        width: w,
        height: h
    )
}

// ============================================================================
// Geometry & Pre-Baked High-Craft Cards (With Integrated Multi-Layer Shadow)
// ============================================================================

let cardW: CGFloat = 510
let cardH: CGFloat = 442
let cardGap: CGFloat = 28
let strideX: CGFloat = cardW + cardGap   // 538.0
let cycleW: CGFloat = strideX * 6.0      // 3228.0 exact seamless loop period

let rowGapY: CGFloat = 34
let totalRowsH = cardH * 2 + rowGapY     // 918
let row1Y: CGFloat = (CGFloat(H) - totalRowsH) * 0.5  // 81
let row2Y: CGFloat = row1Y + cardH + rowGapY          // 557

// Shadow bleed padding around each pre-baked card sprite so shadow never clips
let padL: CGFloat = 36
let padR: CGFloat = 36
let padT: CGFloat = 26
let padB: CGFloat = 46

let fCardTitle = makeFont(19.5, weight: .semibold)
let fCardBadge = makeFont(13.0, weight: .semibold)

func bakeCardSprite(_ card: StyleCard) -> CGImage {
    let sw = Int(cardW + padL + padR)
    let sh = Int(cardH + padT + padB)
    let ctx = CGContext(
        data: nil, width: sw, height: sh, bitsPerComponent: 8, bytesPerRow: sw * 4,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.translateBy(x: 0, y: CGFloat(sh))
    ctx.scaleBy(x: 1.0, y: -1.0)
    ctx.clear(CGRect(x: 0, y: 0, width: sw, height: sh))

    let rect = CGRect(x: padL, y: padT, width: cardW, height: cardH)

    // Layered Apple-style card elevation shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 32, color: rgba(15, 23, 42, 0.068))
    fillRoundedRect(ctx, rect, radius: 22, color: rgba(255, 255, 255))
    ctx.restoreGState()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 3), blur: 9, color: rgba(15, 23, 42, 0.036))
    fillRoundedRect(ctx, rect, radius: 22, color: rgba(255, 255, 255))
    ctx.restoreGState()

    // Crisp inner artwork viewport (pure white, clean generous breathing margin)
    let artBox = CGRect(x: rect.minX + 16, y: rect.minY + 16, width: cardW - 32, height: 352)
    fillRoundedRect(ctx, artBox, radius: 14, color: rgba(255, 255, 255))

    let img = loadImage("\(stylesDir)/\(card.filename)")
    let fit = aspectFitRect(imageSize: CGSize(width: img.width, height: img.height), in: artBox.insetBy(dx: 4, dy: 4))
    drawImageTopDown(ctx, img, in: fit, cornerRadius: 10)

    // Ultra-subtle inner divider separating artwork area and footer
    ctx.setFillColor(rgba(241, 245, 249))
    ctx.fill(CGRect(x: rect.minX + 20, y: artBox.maxY + 11, width: cardW - 40, height: 1.0))

    // Card footer: Clean centered Style Name only (zero extra tags)
    let footerCenterY = artBox.maxY + 12 + (rect.maxY - (artBox.maxY + 12)) * 0.5
    drawText(ctx, card.name, x: rect.midX, centerY: footerCenterY, font: fCardTitle, color: rgba(15, 23, 42), align: .center)

    // Delicate crisp card outer hairline stroke
    strokeRoundedRect(ctx, rect, radius: 22, color: rgba(220, 228, 238, 0.92), lineWidth: 1.2)

    return ctx.makeImage()!
}

let bakedVisualSprites: [CGImage] = visualCards.map { bakeCardSprite($0) }
let bakedJournalSprites: [CGImage] = journalCards.map { bakeCardSprite($0) }

// Pre-bake clean FigureLabs docs background
func bakeBackground() -> CGImage {
    let ctx = CGContext(
        data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.translateBy(x: 0, y: CGFloat(H))
    ctx.scaleBy(x: 1.0, y: -1.0)

    ctx.setFillColor(rgba(244, 246, 250))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // Very subtle cool atmospheric light bloom
    let g1Colors = [rgba(226, 238, 255, 0.45), rgba(244, 246, 250, 0.0)] as CFArray
    if let g1 = CGGradient(colorsSpace: colorSpace, colors: g1Colors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(g1, startCenter: CGPoint(x: 420, y: 180), startRadius: 30, endCenter: CGPoint(x: 420, y: 180), endRadius: 960, options: [])
    }
    let g2Colors = [rgba(236, 233, 255, 0.36), rgba(244, 246, 250, 0.0)] as CFArray
    if let g2 = CGGradient(colorsSpace: colorSpace, colors: g2Colors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(g2, startCenter: CGPoint(x: 1520, y: 900), startRadius: 30, endCenter: CGPoint(x: 1520, y: 900), endRadius: 900, options: [])
    }

    return ctx.makeImage()!
}

// Pre-bake delicate left & right edge feather masks (blends seamlessly into #F4F6FA backdrop)
func bakeEdgeFadeOverlay() -> CGImage {
    let ctx = CGContext(
        data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.translateBy(x: 0, y: CGFloat(H))
    ctx.scaleBy(x: 1.0, y: -1.0)
    ctx.clear(CGRect(x: 0, y: 0, width: W, height: H))

    let fadeW: CGFloat = 110
    let bgOpaque = rgba(244, 246, 250, 0.96)
    let bgMid    = rgba(244, 246, 250, 0.42)
    let bgClear  = rgba(244, 246, 250, 0.0)

    if let gLeft = CGGradient(colorsSpace: colorSpace, colors: [bgOpaque, bgMid, bgClear] as CFArray, locations: [0.0, 0.42, 1.0]) {
        ctx.drawLinearGradient(gLeft, start: CGPoint(x: 0, y: 0), end: CGPoint(x: fadeW, y: 0), options: [])
    }
    if let gRight = CGGradient(colorsSpace: colorSpace, colors: [bgClear, bgMid, bgOpaque] as CFArray, locations: [0.0, 0.58, 1.0]) {
        ctx.drawLinearGradient(gRight, start: CGPoint(x: CGFloat(W) - fadeW, y: 0), end: CGPoint(x: CGFloat(W), y: 0), options: [])
    }

    return ctx.makeImage()!
}

let staticBG = bakeBackground()
let edgeFadeOverlay = bakeEdgeFadeOverlay()

// ============================================================================
// Frame Renderer (Exact Seamless Periodic Wrapping)
// ============================================================================

@inline(__always) func wrapPeriodic(_ x: CGFloat, period: CGFloat) -> CGFloat {
    var v = x.truncatingRemainder(dividingBy: period)
    if v < 0 { v += period }
    return v
}

func drawMarqueeRow(_ ctx: CGContext, sprites: [CGImage], y: CGFloat, baseOffset: CGFloat, travel: CGFloat) {
    let spriteW = cardW + padL + padR
    let spriteH = cardH + padT + padB

    for (idx, sprite) in sprites.enumerated() {
        let rawX = baseOffset + CGFloat(idx) * strideX + travel
        // Wrap cleanly into [-strideX, cycleW - strideX)
        var cardX = wrapPeriodic(rawX + strideX, period: cycleW) - strideX
        // Draw if visible (and wrap secondary copy if near boundary)
        while cardX < CGFloat(W) + 60 {
            if cardX + cardW > -60 {
                let drawRect = CGRect(x: cardX - padL, y: y - padT, width: spriteW, height: spriteH)
                drawImageTopDown(ctx, sprite, in: drawRect)
            }
            cardX += cycleW
        }
    }
}

func renderFrame(_ ctx: CGContext, frame: Int) {
    let u = Double(frame) / Double(TOTAL_FRAMES) // exact 0.0 ..< 1.0 for perfect seamless loop
    let travel = CGFloat(u) * cycleW

    // 1. Soft clean docs backdrop
    drawImageTopDown(ctx, staticBG, in: CGRect(x: 0, y: 0, width: W, height: H))

    // 2. Row 1 — Visual Styles (glides right -> left)
    // At frame 0: Flat (180), 2.5D (718), 3D (1256) sit front & center!
    drawMarqueeRow(ctx, sprites: bakedVisualSprites, y: row1Y, baseOffset: 180, travel: -travel)

    // 3. Row 2 — Journal Styles (glides left -> right, brick-staggered by half stride)
    // At frame 0: MAYO-Style (-90), Nature-Style (448), Cell-Style (986), Science-Style (1524)
    drawMarqueeRow(ctx, sprites: bakedJournalSprites, y: row2Y, baseOffset: 448, travel: travel)

    // 4. Soft edge feather vignette so cards float cleanly out of frame
    drawImageTopDown(ctx, edgeFadeOverlay, in: CGRect(x: 0, y: 0, width: W, height: H))
}

// ============================================================================
// Preview & 24 Mbps H.264 MP4 Encoder
// ============================================================================

func savePNG(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else {
        fatalError("Failed to create PNG destination: \(path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

func renderSingleFrame(_ frame: Int) -> CGImage {
    let ctx = CGContext(
        data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.translateBy(x: 0, y: CGFloat(H))
    ctx.scaleBy(x: 1.0, y: -1.0)
    renderFrame(ctx, frame: frame)
    return ctx.makeImage()!
}

func renderPreviewKeyframes() {
    try? FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)
    let sampleFractions: [Double] = [0.0, 0.17, 0.33, 0.50, 0.67, 0.83]
    var images: [CGImage] = []

    for f in sampleFractions {
        let frameIdx = Int(round(f * Double(TOTAL_FRAMES))) % TOTAL_FRAMES
        let img = renderSingleFrame(frameIdx)
        images.append(img)
        let sec = Double(frameIdx) / Double(FPS)
        savePNG(img, to: String(format: "%@/style_wall_%.2fs.png", previewDir, sec))
    }

    // 3x2 contact sheet
    let tw = 960, th = 540
    let cols = 3, rows = 2
    let sheetW = tw * cols, sheetH = th * rows
    let sheetCtx = CGContext(
        data: nil, width: sheetW, height: sheetH, bitsPerComponent: 8, bytesPerRow: sheetW * 4,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    sheetCtx.translateBy(x: 0, y: CGFloat(sheetH))
    sheetCtx.scaleBy(x: 1.0, y: -1.0)
    for (idx, img) in images.enumerated() {
        let r = idx / cols
        let c = idx % cols
        drawImageTopDown(sheetCtx, img, in: CGRect(x: c * tw, y: r * th, width: tw, height: th))
    }
    savePNG(sheetCtx.makeImage()!, to: "\(previewDir)/contact_sheet_styles.png")
    print("Preview keyframes & contact sheet saved to \(previewDir)")
}

func encodeVideo() {
    try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)
    let outURL = URL(fileURLWithPath: outputMP4)
    try? FileManager.default.removeItem(at: outURL)

    let writer = try! AVAssetWriter(outputURL: outURL, fileType: .mp4)
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: W,
        AVVideoHeightKey: H,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 24_000_000,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoMaxKeyFrameIntervalKey: 120
        ]
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    input.expectsMediaDataInRealTime = false

    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: input,
        sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: W,
            kCVPixelBufferHeightKey as String: H
        ]
    )

    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let tStart = CFAbsoluteTimeGetCurrent()
    for frame in 0..<TOTAL_FRAMES {
        while !input.isReadyForMoreMediaData {
            Thread.sleep(forTimeInterval: 0.002)
        }
        autoreleasepool {
            var pbOpt: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, adaptor.pixelBufferPool!, &pbOpt)
            let pb = pbOpt!
            CVPixelBufferLockBaseAddress(pb, [])
            let ctx = CGContext(
                data: CVPixelBufferGetBaseAddress(pb),
                width: W,
                height: H,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
                space: colorSpace,
                bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
            )!
            ctx.translateBy(x: 0, y: CGFloat(H))
            ctx.scaleBy(x: 1.0, y: -1.0)
            renderFrame(ctx, frame: frame)
            CVPixelBufferUnlockBaseAddress(pb, [])

            let pts = CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(FPS))
            adaptor.append(pb, withPresentationTime: pts)
        }
        if frame % 60 == 0 {
            print(String(format: "Encoded frame %d / %d (%.1f%%)", frame, TOTAL_FRAMES, Double(frame) / Double(TOTAL_FRAMES) * 100.0))
        }
    }

    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()

    let elapsed = CFAbsoluteTimeGetCurrent() - tStart
    print(String(format: "Done! Encoded %d frames (%.2fs @ %dfps) in %.2fs -> %@", TOTAL_FRAMES, DURATION, FPS, elapsed, outputMP4))
}

// ============================================================================
// Entrypoint
// ============================================================================

let args = CommandLine.arguments
if args.contains("--preview") {
    renderPreviewKeyframes()
} else {
    encodeVideo()
}
