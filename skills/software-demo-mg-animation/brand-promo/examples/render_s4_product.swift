import Foundation
import CoreGraphics
import CoreImage
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AVFoundation

// ============================================================================
// FigureLabs Product Demo — Scene 4 v3 (0.00s -> 9.40s)
// 1920x1080 @ 60fps | Surface: Official #FDFDFD
// Pure figure reveal -> Click -> Tall Bespoke Right Panel (7 Icon+Title tools):
//   01. Text Edit (spacious flagship Text Inspector Card -> live label update)
//   02. Region Redraw (smooth freehand lasso -> dramatic generated redraw swap)
//   03. Split Layers (stays on LEFT, stationary camera, 34° pseudo-3D pitch-back,
//       4-tier camera-friendly floating stack -> smooth return to flat 2D)
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let TOTAL_DURATION: Double = 8.66

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mcp-promo"
let assetsDir = "\(baseDir)/assets"
let nanoDir = "\(assetsDir)/nano"
let previewDir = "\(baseDir)/preview"
let outputDir = "/Users/f/Desktop"

let PROMPT_TEXT = "Create a Nature-style mechanism figure of targeted nanoparticle cellular delivery."

let ciContext = CIContext(options: [
    .useSoftwareRenderer: false,
    .highQualityDownsample: true
])

// MARK: - Math & Easing

struct Vec2 {
    var x: Double
    var y: Double
    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec2, s: Double) -> Vec2 { Vec2(x: a.x * s, y: a.y * s) }
}

@inline(__always) func clamp01(_ v: Double) -> Double { min(1.0, max(0.0, v)) }
@inline(__always) func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, v)) }
@inline(__always) func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) func norm(_ t: Double, _ t0: Double, _ t1: Double) -> Double {
    if t1 <= t0 { return t >= t1 ? 1.0 : 0.0 }
    return clamp01((t - t0) / (t1 - t0))
}
func easeOutCubic(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 3.0) }
func easeOutQuart(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 4.0) }
func easeOutQuint(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 5.0) }
func easeInOutCubic(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
func easeInOutQuart(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 8 * x * x * x * x : 1 - pow(-2 * x + 2, 4) / 2
}
func easeOutBackSoft(_ t: Double, overshoot: Double = 0.65) -> Double {
    let x = clamp01(t)
    let c1 = overshoot
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
}
func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let u = norm(x, e0, e1)
    return u * u * (3.0 - 2.0 * u)
}
func cubicBezier2D(_ p0: Vec2, _ c1: Vec2, _ c2: Vec2, _ p3: Vec2, _ t: Double) -> Vec2 {
    let u = 1.0 - t
    return p0 * (u * u * u) + c1 * (3 * u * u * t) + c2 * (3 * u * t * t) + p3 * (t * t * t)
}

// MARK: - Colors & Drawing Helpers

let BG_R = 253.0 / 255.0
let BG_G = 253.0 / 255.0
let BG_B = 253.0 / 255.0

func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) -> CGColor {
    CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}
func hex(_ v: UInt32, alpha: Double = 1.0) -> CGColor {
    rgba(Double((v >> 16) & 0xFF), Double((v >> 8) & 0xFF), Double(v & 0xFF), alpha)
}
func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let r = min(radius, min(rect.width, rect.height) * 0.5)
    return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

func loadImage(_ path: String) -> CGImage {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load image: \(path)")
    }
    return img
}

/// Converts a pure-white-background PNG into a clean transparent-background CGImage
/// with smooth anti-aliased edge feathering + radial mask outside the organelle.
func keyOutWhiteBackground(_ img: CGImage) -> CGImage {
    let w = img.width
    let h = img.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    buf.withUnsafeMutableBytes { ptr in
        let ctx = CGContext(data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    for i in 0..<(w * h) {
        let idx = i * 4
        let r = Double(buf[idx])
        let g = Double(buf[idx + 1])
        let b = Double(buf[idx + 2])
        let a = Double(buf[idx + 3]) / 255.0
        // Distance from pure white (255,255,255)
        let dr = 255.0 - r
        let dg = 255.0 - g
        let db = 255.0 - b
        let dist = sqrt(dr * dr + dg * dg + db * db)
        let alphaFactor = smoothstep(14.0, 52.0, dist)
        let newA = a * alphaFactor
        // Premultiply cleanly
        buf[idx]     = UInt8(clamp(r * alphaFactor, 0, 255))
        buf[idx + 1] = UInt8(clamp(g * alphaFactor, 0, 255))
        buf[idx + 2] = UInt8(clamp(b * alphaFactor, 0, 255))
        buf[idx + 3] = UInt8(clamp(newA * 255.0, 0, 255))
    }
    let data = Data(buf)
    let provider = CGDataProvider(data: data as CFData)!
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                   space: cs, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                   provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
}

func drawImageTL(_ ctx: CGContext, _ img: CGImage, in rect: CGRect, alpha: Double = 1.0) {
    if alpha <= 0.001 { return }
    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(alpha)))
    ctx.interpolationQuality = .high
    ctx.translateBy(x: rect.minX, y: rect.minY + rect.height)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func makeFont(_ name: String, size: CGFloat) -> CTFont {
    CTFontCreateWithName(name as CFString, size, nil)
}

enum TextAlign { case left, center, right }

func measureText(_ text: String, font: CTFont, tracking: CGFloat = 0) -> (width: CGFloat, ascent: CGFloat, descent: CGFloat) {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking
    ]
    let astr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(astr)
    var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
    let w = CGFloat(CTLineGetTypographicBounds(line, &asc, &desc, &lead))
    return (w, asc, desc)
}

func drawText(_ ctx: CGContext, _ text: String, x: Double, y: Double, font: CTFont, color: CGColor,
              align: TextAlign = .left, tracking: CGFloat = 0, alpha: Double = 1.0) {
    if text.isEmpty || alpha <= 0.001 { return }
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking
    ]
    let astr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(astr)
    var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
    let width = CGFloat(CTLineGetTypographicBounds(line, &asc, &desc, &lead))
    var drawX = CGFloat(x)
    if align == .center { drawX -= width * 0.5 }
    else if align == .right { drawX -= width }
    let baselineY = CGFloat(y) + (asc - desc) * 0.5
    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(alpha)))
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = CGPoint(x: drawX, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

// MARK: - Load Assets

let logoImg = loadImage("\(assetsDir)/logo.png")
let nanoFullImg = loadImage("\(nanoDir)/nano_full.jpg")
let imgCell = loadImage("\(nanoDir)/layer_cell.png")
let imgEndosomeOrig = loadImage("\(nanoDir)/layer_endosome.png")
let imgEndosomeRedrawn = loadImage("\(nanoDir)/layer_endosome_redrawn.png")
let imgNucleus = loadImage("\(nanoDir)/layer_nucleus.png")
let imgNPApproach = loadImage("\(nanoDir)/layer_np_approach.png")
let imgNPBinding = loadImage("\(nanoDir)/layer_np_binding.png")
let imgNPLower = loadImage("\(nanoDir)/layer_np_lower.png")

let FIG_W = 1024
let FIG_H = 764

let rectCell       = CGRect(x: 140, y: 0,   width: 882, height: 763.1)
let rectNPApproach = CGRect(x: 4,   y: 144, width: 240, height: 217.7)
let rectNPBinding  = CGRect(x: 142, y: 276, width: 204, height: 204.0)
let rectNPLower    = CGRect(x: 106, y: 418, width: 220, height: 220.0)
let rectEndosome   = CGRect(x: 354, y: 254, width: 258, height: 255.5)
let rectNucleus    = CGRect(x: 598, y: 220, width: 380, height: 340.7)

// MARK: - Vector Drugs, Arrows & Labels (in 1024x764 space)

func drawDrugDiamond(_ ctx: CGContext, cx: Double, cy: Double, size: Double, angle: Double, golden: Double = 0.0) {
    ctx.saveGState()
    ctx.translateBy(x: CGFloat(cx), y: CGFloat(cy))
    ctx.rotate(by: CGFloat(angle))
    let w = CGFloat(size)
    let h = CGFloat(size * 0.68)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0, y: -h))
    p.addLine(to: CGPoint(x: w, y: 0))
    p.addLine(to: CGPoint(x: 0, y: h))
    p.addLine(to: CGPoint(x: -w, y: 0))
    p.closeSubpath()
    if golden > 0.05 {
        ctx.setShadow(offset: .zero, blur: CGFloat(8.0 * golden), color: hex(0x10B981, alpha: 0.55 * golden))
    }
    ctx.setFillColor(golden > 0.5 ? hex(0x34D399, alpha: 0.96) : hex(0x7CD4DA, alpha: 0.94))
    ctx.addPath(p); ctx.fillPath()
    ctx.setStrokeColor(golden > 0.5 ? hex(0x047857, alpha: 0.92) : hex(0x46798C, alpha: 0.92))
    ctx.setLineWidth(1.4)
    ctx.addPath(p); ctx.strokePath()
    ctx.restoreGState()
}

func drawDrugsAndArrowsInFigSpace(_ ctx: CGContext, golden: Double = 0.0) {
    ctx.saveGState()
    ctx.setStrokeColor(hex(0x6E86A3, alpha: 0.88))
    ctx.setFillColor(hex(0xC5D7EA, alpha: 0.92))
    ctx.setLineWidth(1.8)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    ctx.move(to: CGPoint(x: 344, y: 378))
    ctx.addLine(to: CGPoint(x: 380, y: 378))
    ctx.strokePath()
    let ah1 = CGMutablePath()
    ah1.move(to: CGPoint(x: 386, y: 378))
    ah1.addLine(to: CGPoint(x: 376, y: 372))
    ah1.addLine(to: CGPoint(x: 376, y: 384))
    ah1.closeSubpath()
    ctx.addPath(ah1); ctx.fillPath(); ctx.addPath(ah1); ctx.strokePath()

    let c2 = CGMutablePath()
    c2.move(to: CGPoint(x: 525, y: 428))
    c2.addQuadCurve(to: CGPoint(x: 620, y: 389), control: CGPoint(x: 582, y: 468))
    ctx.setLineWidth(2.2)
    ctx.addPath(c2); ctx.strokePath()
    let ah2 = CGMutablePath()
    ah2.move(to: CGPoint(x: 623, y: 384))
    ah2.addLine(to: CGPoint(x: 612, y: 393))
    ah2.addLine(to: CGPoint(x: 624, y: 398))
    ah2.closeSubpath()
    ctx.addPath(ah2); ctx.fillPath(); ctx.addPath(ah2); ctx.strokePath()

    let c3 = CGMutablePath()
    c3.move(to: CGPoint(x: 675, y: 308))
    c3.addQuadCurve(to: CGPoint(x: 734, y: 356), control: CGPoint(x: 716, y: 314))
    ctx.addPath(c3); ctx.strokePath()
    let ah3 = CGMutablePath()
    ah3.move(to: CGPoint(x: 738, y: 361))
    ah3.addLine(to: CGPoint(x: 726, y: 356))
    ah3.addLine(to: CGPoint(x: 736, y: 347))
    ah3.closeSubpath()
    ctx.addPath(ah3); ctx.fillPath(); ctx.addPath(ah3); ctx.strokePath()
    ctx.restoreGState()

    let drugs: [(Double, Double, Double, Double)] = [
        (505, 430, 12.5,  0.42),
        (534, 408, 12.5, -0.35),
        (578, 449, 13.0,  0.55),
        (613, 333, 13.5, -0.15),
        (630, 365, 13.5,  0.18),
        (657, 309, 13.5,  0.85),
    ]
    for d in drugs {
        drawDrugDiamond(ctx, cx: d.0, cy: d.1, size: d.2, angle: d.3, golden: golden)
    }
}

func drawLabelsInFigSpace(_ ctx: CGContext, editedText: Bool) {
    let font = makeFont("HelveticaNeue", size: 18.5)
    let labels: [([String], Double, Double)] = [
        (["Nanoparticle", "Approach"],        136, 368),
        (["Receptor", "Binding"],             334, 441),
        (["Acidic Endosomal", "Environment"], 484, 259),
        (["Endosomal", "Release"],            568, 492),
        (["Cytoplasmic", "Escape"],           650, 267),
        (["Intracellular", "Target"],         750, 463),
        (editedText ? ["Cell Cycle", "Arrest"] : ["Inhibition of", "Proliferation"], 856, 414),
    ]
    for (lines, x, y) in labels {
        let gap = 21.5
        let sy = y - Double(lines.count - 1) * gap * 0.5
        for (i, s) in lines.enumerated() {
            drawText(ctx, s, x: x, y: sy + Double(i) * gap, font: font, color: hex(0x1F2937), align: .center)
        }
    }
}

// MARK: - Pre-render Aligned 1024x764 Transparent Layer Canvases (for Crisp 34° Pseudo-3D)

func makeFigLayerImage(_ draw: (CGContext) -> Void) -> CIImage {
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: nil, width: FIG_W, height: FIG_H, bitsPerComponent: 8, bytesPerRow: FIG_W * 4,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(FIG_H))
    ctx.scaleBy(x: 1, y: -1)
    draw(ctx)
    return CIImage(cgImage: ctx.makeImage()!)
}

// 0. Base Cream Canvas Plate
let ciBasePlate: CIImage = makeFigLayerImage { ctx in
    let r = CGRect(x: 0, y: 0, width: FIG_W, height: FIG_H)
    ctx.setFillColor(hex(0xFDFBF5))
    ctx.addPath(roundedRectPath(r, radius: 22))
    ctx.fillPath()
    ctx.setStrokeColor(hex(0xE5E7EB))
    ctx.setLineWidth(2.0)
    ctx.addPath(roundedRectPath(r.insetBy(dx: 1, dy: 1), radius: 21))
    ctx.strokePath()
}

// Tier 1: Cell Membrane
let ciLayerCell: CIImage = makeFigLayerImage { ctx in
    drawImageTL(ctx, imgCell, in: rectCell)
}

// Tier 2: Nanoparticles (left group)
let ciLayerNanoparticles: CIImage = makeFigLayerImage { ctx in
    drawImageTL(ctx, imgNPApproach, in: rectNPApproach)
    drawImageTL(ctx, imgNPBinding, in: rectNPBinding)
    drawImageTL(ctx, imgNPLower, in: rectNPLower)
}

// Tier 3: Inner Organelles (Redrawn Golden-Emerald Endosome + Drug Release + Nucleus & DNA — side-by-side, zero overlap!)
let ciLayerOrganelles: CIImage = makeFigLayerImage { ctx in
    drawImageTL(ctx, imgEndosomeRedrawn, in: rectEndosome)
    drawImageTL(ctx, imgNucleus, in: rectNucleus)
    drawDrugsAndArrowsInFigSpace(ctx, golden: 1.0)
}

// Tier 4: Editable Vector Labels
let ciLayerLabels: CIImage = makeFigLayerImage { ctx in
    drawLabelsInFigSpace(ctx, editedText: true)
}

// MARK: - Camera-Friendly 34° Pseudo-3D Perspective Warp

func drawPerspectiveLayer(_ ctx: CGContext, _ ciImg: CIImage,
                          centerX: Double, centerY: Double,
                          baseW: Double, baseH: Double,
                          pitchDeg: Double, liftY: Double, shiftX: Double = 0.0,
                          shadowAlpha: Double = 0.0, alpha: Double = 1.0) {
    if alpha <= 0.001 { return }

    // Camera-stationary 34° backward pitch (top smaller, bottom larger, clean tabletop foreshortening)
    let pFrac = clamp01(pitchDeg / 34.0)
    let topScale = lerp(1.0, 0.75, pFrac)
    let botScale = lerp(1.0, 1.14, pFrac)
    let heightScale = lerp(1.0, 0.65, pFrac)

    let halfTopW = baseW * 0.5 * topScale
    let halfBotW = baseW * 0.5 * botScale
    let halfH    = baseH * 0.5 * heightScale

    let cx = centerX + shiftX
    let cy = centerY + 14.0 * pFrac - liftY

    let tl_s = CGPoint(x: cx - halfTopW, y: cy - halfH)
    let tr_s = CGPoint(x: cx + halfTopW, y: cy - halfH)
    let bl_s = CGPoint(x: cx - halfBotW, y: cy + halfH)
    let br_s = CGPoint(x: cx + halfBotW, y: cy + halfH)

    func toCI(_ p: CGPoint) -> CIVector {
        CIVector(x: p.x, y: CGFloat(H) - p.y)
    }

    guard let filter = CIFilter(name: "CIPerspectiveTransform") else { return }
    filter.setValue(ciImg, forKey: kCIInputImageKey)
    filter.setValue(toCI(tl_s), forKey: "inputTopLeft")
    filter.setValue(toCI(tr_s), forKey: "inputTopRight")
    filter.setValue(toCI(bl_s), forKey: "inputBottomLeft")
    filter.setValue(toCI(br_s), forKey: "inputBottomRight")

    guard let outCI = filter.outputImage else { return }
    let minX = floor(min(tl_s.x, bl_s.x)) - 4
    let maxX = ceil(max(tr_s.x, br_s.x)) + 4
    let minY_s = floor(tl_s.y) - 4
    let maxY_s = ceil(bl_s.y) + 4
    let cropCI = CGRect(x: minX, y: CGFloat(H) - maxY_s, width: maxX - minX, height: maxY_s - minY_s)
    guard cropCI.width > 2, cropCI.height > 2,
          let warpedCG = ciContext.createCGImage(outCI, from: cropCI) else { return }

    let drawRect = CGRect(x: minX, y: minY_s, width: maxX - minX, height: maxY_s - minY_s)
    ctx.saveGState()
    if shadowAlpha > 0.005 {
        ctx.setShadow(offset: CGSize(width: 0, height: CGFloat(14.0 + liftY * 0.14)),
                      blur: CGFloat(20.0 + liftY * 0.08),
                      color: hex(0x0F172A, alpha: shadowAlpha))
    }
    drawImageTL(ctx, warpedCG, in: drawRect, alpha: alpha)
    ctx.restoreGState()
}

// MARK: - 7 Crisp Minimalist Product Tool Icons (Matching Real FigureLabs Toolbar)

func drawIconTextEdit(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - 7.5, y: cy + 7.5))
    p.addLine(to: CGPoint(x: cx - 5.5, y: cy + 1.5))
    p.addLine(to: CGPoint(x: cx + 4.5, y: cy - 8.5))
    p.addLine(to: CGPoint(x: cx + 8.5, y: cy - 4.5))
    p.addLine(to: CGPoint(x: cx - 1.5, y: cy + 5.5))
    p.closeSubpath()
    ctx.addPath(p); ctx.strokePath()
    ctx.move(to: CGPoint(x: cx + 1.8, y: cy - 5.8))
    ctx.addLine(to: CGPoint(x: cx + 5.8, y: cy - 1.8))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawIconRegionRedraw(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.setLineDash(phase: 0, lengths: [3.4, 3.0])
    ctx.strokeEllipse(in: CGRect(x: cx - 9, y: cy - 6.8, width: 18, height: 13.6))
    ctx.setLineDash(phase: 0, lengths: [])
    // Sparkle star top-right
    let sx = cx + 7.5, sy = cy - 7.0
    ctx.move(to: CGPoint(x: sx - 3.0, y: sy)); ctx.addLine(to: CGPoint(x: sx + 3.0, y: sy))
    ctx.move(to: CGPoint(x: sx, y: sy - 3.0)); ctx.addLine(to: CGPoint(x: sx, y: sy + 3.0))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawIconSplitLayers(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let w: CGFloat = 9.5, h: CGFloat = 4.4
    let ty = CGFloat(cy - 3.8)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: CGFloat(cx), y: ty - h))
    p.addLine(to: CGPoint(x: CGFloat(cx) + w, y: ty))
    p.addLine(to: CGPoint(x: CGFloat(cx), y: ty + h))
    p.addLine(to: CGPoint(x: CGFloat(cx) - w, y: ty))
    p.closeSubpath()
    ctx.addPath(p); ctx.strokePath()
    let my = CGFloat(cy + 0.8)
    ctx.move(to: CGPoint(x: CGFloat(cx) - w, y: my)); ctx.addLine(to: CGPoint(x: CGFloat(cx), y: my + h)); ctx.addLine(to: CGPoint(x: CGFloat(cx) + w, y: my))
    ctx.strokePath()
    let by = CGFloat(cy + 5.2)
    ctx.move(to: CGPoint(x: CGFloat(cx) - w, y: by)); ctx.addLine(to: CGPoint(x: CGFloat(cx), y: by + h)); ctx.addLine(to: CGPoint(x: CGFloat(cx) + w, y: by))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawIconStyle(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    // 4-point sparkle + mini sparkle
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx, y: cy - 9))
    p.addQuadCurve(to: CGPoint(x: cx + 9, y: cy), control: CGPoint(x: cx + 1.5, y: cy - 1.5))
    p.addQuadCurve(to: CGPoint(x: cx, y: cy + 9), control: CGPoint(x: cx + 1.5, y: cy + 1.5))
    p.addQuadCurve(to: CGPoint(x: cx - 9, y: cy), control: CGPoint(x: cx - 1.5, y: cy + 1.5))
    p.addQuadCurve(to: CGPoint(x: cx, y: cy - 9), control: CGPoint(x: cx - 1.5, y: cy - 1.5))
    ctx.addPath(p); ctx.strokePath()
    ctx.restoreGState()
}

func drawIconUpscaleHD(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.8)
    let r = CGRect(x: cx - 10, y: cy - 7.5, width: 20, height: 15)
    ctx.addPath(roundedRectPath(r, radius: 3.5)); ctx.strokePath()
    let f = makeFont("HelveticaNeue-Bold", size: 8.8)
    drawText(ctx, "HD", x: cx, y: cy + 0.3, font: f, color: color, align: .center)
    ctx.restoreGState()
}

func drawIconResize(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.85); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let r = CGRect(x: cx - 9, y: cy - 7.5, width: 18, height: 15)
    ctx.addPath(roundedRectPath(r, radius: 3.0)); ctx.strokePath()
    // Diagonal expand arrows inside
    ctx.move(to: CGPoint(x: cx - 4.5, y: cy + 3.5)); ctx.addLine(to: CGPoint(x: cx + 4.5, y: cy - 3.5))
    ctx.move(to: CGPoint(x: cx + 1.0, y: cy - 3.5)); ctx.addLine(to: CGPoint(x: cx + 4.5, y: cy - 3.5)); ctx.addLine(to: CGPoint(x: cx + 4.5, y: cy))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawIconRemoveBG(_ ctx: CGContext, cx: Double, cy: Double, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.8); ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [3.0, 2.6])
    let r = CGRect(x: cx - 8.5, y: cy - 8.5, width: 17, height: 17)
    ctx.addPath(roundedRectPath(r, radius: 4.0)); ctx.strokePath()
    ctx.setLineDash(phase: 0, lengths: [])
    // Minimal silhouette dot + shoulders
    ctx.strokeEllipse(in: CGRect(x: cx - 2.6, y: cy - 4.6, width: 5.2, height: 5.2))
    ctx.move(to: CGPoint(x: cx - 4.8, y: cy + 5.2))
    ctx.addQuadCurve(to: CGPoint(x: cx + 4.8, y: cy + 5.2), control: CGPoint(x: cx, y: cy + 1.0))
    ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Tall, Clean Right Studio Panel (Icon + Title ONLY, Zero Clutter, Uniform 7 Rows)

func rowYForIndex(_ idx: Int, panelTop: Double) -> Double {
    let rowH = 72.0
    let gap = 8.0
    return panelTop + 22.0 + Double(idx) * (rowH + gap) + rowH * 0.5
}

func drawRightStudioPanel(_ ctx: CGContext, cx: Double, cy: Double,
                          panelAlpha: Double, activeIdxFloat: Double,
                          activeStrength: Double, pressRow: Int, pressAmt: Double) {
    if panelAlpha <= 0.001 { return }
    let pw = 348.0
    let ph = 596.0
    let rect = CGRect(x: cx - pw * 0.5, y: cy - ph * 0.5, width: pw, height: ph)

    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(panelAlpha)))

    // Crisp floating card shadow + pure white fill + subtle border
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 54, color: hex(0x0F172A, alpha: 0.085))
    ctx.setFillColor(hex(0xFFFFFF))
    ctx.addPath(roundedRectPath(rect, radius: 28))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.setStrokeColor(hex(0xE4E4E7))
    ctx.setLineWidth(1.4)
    ctx.addPath(roundedRectPath(rect, radius: 28))
    ctx.strokePath()

    let rowH = 72.0
    let rowX = Double(rect.minX) + 18.0
    let rowW = pw - 36.0
    let panelTop = Double(rect.minY)

    // Smooth sliding jet-black pill behind active tool (bottom 3 rows: 4..6)
    if activeStrength > 0.005 {
        let clampedIdx = clamp(activeIdxFloat, 4.0, 6.0)
        let activeCY = panelTop + 22.0 + clampedIdx * (rowH + 8.0) + rowH * 0.5
        let aRect = CGRect(x: rowX, y: activeCY - rowH * 0.5, width: rowW, height: rowH)
        ctx.saveGState()
        ctx.setAlpha(CGFloat(panelAlpha * activeStrength))
        ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 20, color: hex(0x0F172A, alpha: 0.16))
        ctx.setFillColor(hex(0x111827))
        ctx.addPath(roundedRectPath(aRect, radius: 18))
        ctx.fillPath()
        ctx.restoreGState()
    }

    let titles = [
        "Style",
        "Upscale HD",
        "Resize",
        "Remove BG",
        "Text Edit",
        "Region Redraw",
        "Split Layers"
    ]
    let titleFont = makeFont("HelveticaNeue-Medium", size: 19.5)

    for (i, title) in titles.enumerated() {
        let rCY = rowYForIndex(i, panelTop: panelTop)
        let rRect = CGRect(x: rowX, y: rCY - rowH * 0.5, width: rowW, height: rowH)
        let dist = abs(activeIdxFloat - Double(i))
        let isAct = (i >= 4) ? (activeStrength * clamp01(1.0 - dist * 1.35)) : 0.0

        ctx.saveGState()
        if i == pressRow && pressAmt > 0.001 {
            let s = 1.0 - 0.032 * pressAmt
            ctx.translateBy(x: rRect.midX, y: rRect.midY)
            ctx.scaleBy(x: CGFloat(s), y: CGFloat(s))
            ctx.translateBy(x: -rRect.midX, y: -rRect.midY)
        }

        let iconCX = Double(rRect.minX) + 34.0
        let fgColor = isAct > 0.5 ? hex(0xFFFFFF) : hex(0x18181B)

        switch i {
        case 0: drawIconStyle(ctx, cx: iconCX, cy: rCY, color: fgColor)
        case 1: drawIconUpscaleHD(ctx, cx: iconCX, cy: rCY, color: fgColor)
        case 2: drawIconResize(ctx, cx: iconCX, cy: rCY, color: fgColor)
        case 3: drawIconRemoveBG(ctx, cx: iconCX, cy: rCY, color: fgColor)
        case 4: drawIconTextEdit(ctx, cx: iconCX, cy: rCY, color: fgColor)
        case 5: drawIconRegionRedraw(ctx, cx: iconCX, cy: rCY, color: fgColor)
        default: drawIconSplitLayers(ctx, cx: iconCX, cy: rCY, color: fgColor)
        }

        drawText(ctx, title, x: iconCX + 30.0, y: rCY, font: titleFont, color: fgColor, align: .left)
        ctx.restoreGState()
    }

    ctx.restoreGState()
}

// MARK: - Poised Jet-Black MG Pointer

func drawMGPointer(_ ctx: CGContext, tip: Vec2, scale: Double = 1.92, rotRad: Double = 0.0,
                   pressAmt: Double = 0.0, alpha: Double = 1.0) {
    if alpha <= 0.001 { return }
    let s = scale * (1.0 - 0.11 * pressAmt)
    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(alpha)))
    ctx.translateBy(x: CGFloat(tip.x), y: CGFloat(tip.y))
    ctx.rotate(by: CGFloat(rotRad))
    ctx.scaleBy(x: CGFloat(s), y: CGFloat(s))

    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0.6, y: 1.0))
    path.addQuadCurve(to: CGPoint(x: 2.2, y: 0.5), control: CGPoint(x: 0.0, y: -0.2))
    path.addLine(to: CGPoint(x: 23.2, y: 11.2))
    path.addQuadCurve(to: CGPoint(x: 22.8, y: 14.0), control: CGPoint(x: 25.0, y: 12.2))
    path.addLine(to: CGPoint(x: 13.8, y: 16.0))
    path.addQuadCurve(to: CGPoint(x: 12.2, y: 17.6), control: CGPoint(x: 12.6, y: 16.3))
    path.addLine(to: CGPoint(x: 9.8, y: 26.2))
    path.addQuadCurve(to: CGPoint(x: 7.0, y: 26.4), control: CGPoint(x: 9.0, y: 28.0))
    path.addLine(to: CGPoint(x: 0.6, y: 1.0))
    path.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 4.5), blur: 10, color: hex(0x0F172A, alpha: 0.24))
    ctx.setFillColor(hex(0x111827))
    ctx.addPath(path); ctx.fillPath()
    ctx.restoreGState()

    ctx.setStrokeColor(hex(0xFFFFFF, alpha: 0.96))
    ctx.setLineWidth(1.35)
    ctx.setLineJoin(.round)
    ctx.addPath(path); ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Master Scene 4 v3 Frame Renderer (0.00s -> 9.40s)

func renderFrame(_ ctx: CGContext, t: Double) {
    // 1. Official #FDFDFD studio background
    ctx.setFillColor(CGColor(srgbRed: BG_R, green: BG_G, blue: BG_B, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // Timeline:
    // 0.00 - 0.72: Composer expands directly into PURE centered figure (no top/bottom UI)
    // 1.14:        Cursor clicks pure figure
    // 1.16 - 1.66: Figure smoothly glides LEFT (cx 960 -> 678) & stays LEFT for ALL 3 features!
    // 1.34 - 1.72: Tall clean Right Studio Panel (7 Icon+Title rows) springs in at cx=1538
    // 1.94:        Cursor clicks Row 0 ("Text Edit")
    // 2.38 - 3.55: Flagship Text Inspector Card pops up -> edits "Inhibition of Proliferation" -> "Cell Cycle Arrest" -> Apply @ 3.40
    // 4.04:        Cursor clicks Row 1 ("Region Redraw")
    // 4.26 - 4.86: Cursor draws smooth glowing blue freehand lasso around Acidic Endosome
    // 4.88 - 5.95: Inline prompt ("Transform into golden bursting vesicle") -> Redraw @ 5.34 -> dramatic generated endosome swap!
    // 6.32:        Cursor clicks Row 2 ("Split Layers")
    // 6.46 - 9.10: Figure STAYS ON LEFT, stationary camera 34° pitch-back + 4-tier non-overlapping upward layer float -> smooth return!
    // 9.10 - 9.40: Clean flat publication-ready settle

    let expandP = easeInOutQuart(norm(t, 0.00, 0.72))

    // Figure glides LEFT on click and STAYS on the left!
    let shiftLeft = easeInOutQuart(norm(t, 1.16, 1.64))
    let targetCX = lerp(960.0, 678.0, shiftLeft)
    let targetCY = 540.0
    let targetW  = lerp(1080.0, 996.0, shiftLeft)
    let targetH  = targetW * (Double(FIG_H) / Double(FIG_W))

    // Exact pixel-matched S3 (t = 5.76s, camZoom = 1.80) single-line ChatGPT pill screen rect:
    //   sCX = 213.0, sCY = 540.0, sW = 2052.0, sH = 165.6, sR = 82.8
    let figCX = lerp(213.0, targetCX, expandP)
    let figCY = lerp(540.0, targetCY, expandP)
    let figW  = lerp(2052.0, targetW, expandP)
    let figH  = lerp(165.6, targetH, expandP)
    let figR  = lerp(82.8, 20.0, expandP)
    let figScale = figW / Double(FIG_W)
    let figRect = CGRect(x: figCX - figW * 0.5, y: figCY - figH * 0.5, width: figW, height: figH)

    // 34° Pseudo-3D Split Layers state (6.46 -> 8.52, crisp accelerated return!)
    let pitchIn  = easeInOutQuart(norm(t, 6.46, 7.12))
    let pitchOut = easeInOutQuart(norm(t, 8.10, 8.52))
    let pitchDeg = 34.0 * pitchIn * (1.0 - pitchOut)

    let floatIn  = easeOutQuint(norm(t, 6.72, 7.42))
    let floatOut = easeInOutQuart(norm(t, 7.90, 8.26))
    let floatAmt = floatIn * (1.0 - floatOut)
    let breath   = (floatAmt > 0.5) ? sin((t - 7.42) * 2.5) * 3.0 * floatAmt : 0.0

    let inSplit3D = (pitchDeg > 0.05 || floatAmt > 0.005)

    let textApplied = (t >= 3.42)
    let redrawSwap  = smoothstep(5.40, 5.76, t)

    if !inSplit3D {
        // ============================================================
        // FLAT 2D FIGURE (Reveal -> Click -> Text Edit -> Region Redraw)
        // ============================================================
        let figClickPulse = (t >= 1.12 && t <= 1.32) ? sin(norm(t, 1.12, 1.32) * Double.pi) : 0.0
        let clickScale = 1.0 - 0.013 * figClickPulse

        ctx.saveGState()
        ctx.translateBy(x: CGFloat(figCX), y: CGFloat(figCY))
        ctx.scaleBy(x: CGFloat(clickScale), y: CGFloat(clickScale))
        ctx.translateBy(x: CGFloat(-figCX), y: CGFloat(-figCY))

        // Clean pure figure card shadow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: CGFloat(lerp(12.0, 22.0, expandP))),
                      blur: CGFloat(lerp(36.0, 58.0, expandP)),
                      color: hex(0x0F172A, alpha: lerp(0.055, 0.085, expandP)))
        ctx.setFillColor(hex(0xFFFFFF))
        ctx.addPath(roundedRectPath(figRect, radius: CGFloat(figR)))
        ctx.fillPath()
        ctx.restoreGState()

        // Outgoing S3 single-line ChatGPT 6.0 pill contents (0.00 -> 0.24), sub-pixel match with S3 t=5.76s (camZoom=1.80)!
        let promptFade = 1.0 - smoothstep(0.02, 0.24, t)
        if promptFade > 0.001 {
            let z0 = 1.80
            let cy = Double(figRect.midY)
            ctx.saveGState()
            ctx.setAlpha(CGFloat(promptFade))
            ctx.addPath(roundedRectPath(figRect, radius: CGFloat(figR)))
            ctx.clip()

            let promptX = Double(figRect.minX) + 84.0 * z0
            let pFont = makeFont("HelveticaNeue", size: CGFloat(22.5 * z0))
            drawText(ctx, PROMPT_TEXT, x: promptX, y: cy, font: pFont, color: hex(0x18181B), align: .left, tracking: CGFloat(-0.35 * z0))

            // Right controls: "6.0 ⌄" + Mic + Spinner circle (exact S3 t=5.76s match!)
            let micCX = Double(figRect.maxX) - 104.0 * z0
            ctx.setStrokeColor(hex(0x3F3F46)); ctx.setLineWidth(CGFloat(1.8 * z0)); ctx.setLineCap(.round)
            ctx.addPath(roundedRectPath(CGRect(x: micCX - 4.2 * z0, y: cy - 10.0 * z0, width: 8.4 * z0, height: 13.0 * z0), radius: CGFloat(4.2 * z0))); ctx.strokePath()
            ctx.addArc(center: CGPoint(x: micCX, y: cy - 1.5 * z0), radius: CGFloat(7.6 * z0), startAngle: 0.15, endAngle: .pi - 0.15, clockwise: false); ctx.strokePath()
            ctx.move(to: CGPoint(x: micCX, y: cy + 6.1 * z0)); ctx.addLine(to: CGPoint(x: micCX, y: cy + 10.0 * z0))
            ctx.move(to: CGPoint(x: micCX - 4.2 * z0, y: cy + 10.0 * z0)); ctx.addLine(to: CGPoint(x: micCX + 4.2 * z0, y: cy + 10.0 * z0))
            ctx.strokePath()

            let verX = micCX - 48.0 * z0
            drawText(ctx, "6.0", x: verX, y: cy, font: makeFont("HelveticaNeue-Medium", size: CGFloat(17.5 * z0)), color: hex(0x52525B), align: .right, tracking: CGFloat(-0.2 * z0))
            let chX = verX + 12.0 * z0
            ctx.setStrokeColor(hex(0x71717A)); ctx.setLineWidth(CGFloat(1.6 * z0)); ctx.setLineCap(.round); ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: chX - 3.8 * z0, y: cy - 2.0 * z0)); ctx.addLine(to: CGPoint(x: chX, y: cy + 2.2 * z0)); ctx.addLine(to: CGPoint(x: chX + 3.8 * z0, y: cy - 2.0 * z0))
            ctx.strokePath()

            let btnCX = Double(figRect.maxX) - 44.0 * z0
            let btnR  = 28.0 * z0
            ctx.setFillColor(hex(0x18181B))
            ctx.fillEllipse(in: CGRect(x: btnCX - btnR, y: cy - btnR, width: btnR * 2, height: btnR * 2))
            let ang = 3.84 + t * 9.5
            ctx.setStrokeColor(hex(0xFFFFFF, alpha: 0.95))
            ctx.setLineWidth(CGFloat(2.6 * z0)); ctx.setLineCap(.round)
            ctx.addArc(center: CGPoint(x: btnCX, y: cy), radius: CGFloat(10.0 * z0), startAngle: CGFloat(ang), endAngle: CGFloat(ang + Double.pi * 1.25), clockwise: false)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Pure Figure Content
        let figReveal = smoothstep(0.32, 0.96, t)
        if figReveal > 0.001 && figRect.height > 80 {
            ctx.saveGState()
            ctx.addPath(roundedRectPath(figRect, radius: CGFloat(figR)))
            ctx.clip()

            ctx.setFillColor(hex(0xFDFBF5, alpha: figReveal))
            ctx.fill(figRect)

            let wipeP = easeOutQuart(norm(t, 0.32, 0.98))
            if wipeP < 0.999 {
                ctx.saveGState()
                let rw = figRect.width * CGFloat(wipeP)
                ctx.clip(to: CGRect(x: figRect.minX, y: figRect.minY, width: rw, height: figRect.height))
                drawImageTL(ctx, nanoFullImg, in: figRect, alpha: figReveal)
                ctx.restoreGState()
                let edgeX = figRect.minX + rw
                let cs = CGColorSpaceCreateDeviceRGB()
                if let g = CGGradient(colorsSpace: cs, colors: [hex(0xFDFBF5, alpha: 0), hex(0xFDFBF5, alpha: 1)] as CFArray, locations: [0, 1]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: edgeX - 100, y: figRect.midY), end: CGPoint(x: edgeX + 4, y: figRect.midY), options: [])
                }
            } else {
                drawImageTL(ctx, nanoFullImg, in: figRect, alpha: figReveal)
            }

            // Live Text Edit replacement ("Inhibition of Proliferation" -> "Cell Cycle Arrest")
            if textApplied {
                let patchFade = smoothstep(3.40, 3.56, t)
                let lx = Double(figRect.minX) + 856.0 * figScale
                let ly = Double(figRect.minY) + 414.0 * figScale
                let pRect = CGRect(x: lx - 64 * figScale, y: ly - 24 * figScale, width: 128 * figScale, height: 48 * figScale)
                ctx.saveGState()
                ctx.setAlpha(CGFloat(patchFade))
                ctx.setFillColor(hex(0xE3EEF8))
                ctx.addPath(roundedRectPath(pRect, radius: 10))
                ctx.fillPath()
                let lf = makeFont("HelveticaNeue-Medium", size: CGFloat(18.5 * figScale))
                drawText(ctx, "Cell Cycle", x: lx, y: ly - 10.5 * figScale, font: lf, color: hex(0x1E293B), align: .center)
                drawText(ctx, "Arrest",     x: lx, y: ly + 11.0 * figScale, font: lf, color: hex(0x1E293B), align: .center)
                ctx.restoreGState()
            }

            // DRAMATIC Region Redraw Swap: replace original coral endosome with newly generated golden-emerald bursting vesicle!
            if redrawSwap > 0.001 {
                let ex = Double(figRect.minX) + rectEndosome.midX * figScale
                let ey = Double(figRect.minY) + rectEndosome.midY * figScale
                let er = CGRect(
                    x: Double(figRect.minX) + rectEndosome.minX * figScale,
                    y: Double(figRect.minY) + rectEndosome.minY * figScale,
                    width: rectEndosome.width * figScale,
                    height: rectEndosome.height * figScale
                )
                ctx.saveGState()
                ctx.setAlpha(CGFloat(redrawSwap))
                // Soft warm-cytoplasm base cover over old coral endosome so zero pink ghost remains
                let cs = CGColorSpaceCreateDeviceRGB()
                let maskColors = [hex(0xFCEFE3, alpha: 1.0), hex(0xFCEFE3, alpha: 0.96), hex(0xFCEFE3, alpha: 0.0)] as CFArray
                if let g = CGGradient(colorsSpace: cs, colors: maskColors, locations: [0.0, 0.78, 1.0]) {
                    ctx.drawRadialGradient(g, startCenter: CGPoint(x: ex, y: ey), startRadius: 0,
                                           endCenter: CGPoint(x: ex, y: ey), endRadius: CGFloat(116 * figScale), options: [])
                }
                // Draw newly generated golden-emerald bursting endosome with tiny elastic pop!
                let popS = lerp(0.92, 1.0, easeOutBackSoft(redrawSwap, overshoot: 0.55))
                let pRect = CGRect(x: ex - er.width * popS * 0.5, y: ey - er.height * popS * 0.5,
                                   width: er.width * popS, height: er.height * popS)
                drawImageTL(ctx, imgEndosomeRedrawn, in: pRect, alpha: redrawSwap)
                // Re-stamp crisp emerald drug diamonds escaping
                ctx.translateBy(x: figRect.minX, y: figRect.minY)
                ctx.scaleBy(x: CGFloat(figScale), y: CGFloat(figScale))
                for d in [(505.0, 430.0, 13.0, 0.42), (534.0, 408.0, 13.0, -0.35), (578.0, 449.0, 13.5, 0.55)] {
                    drawDrugDiamond(ctx, cx: d.0, cy: d.1, size: d.2, angle: d.3, golden: redrawSwap)
                }
                ctx.restoreGState()
            }

            // Luminous shimmer sweep inside lasso during Region Redraw (5.34 -> 5.82)
            if t >= 5.34 && t <= 5.84 {
                let sp = norm(t, 5.34, 5.84)
                let ex = Double(figRect.minX) + 484.0 * figScale
                let ey = Double(figRect.minY) + 384.0 * figScale
                let rx = 122.0 * figScale
                let ry = 112.0 * figScale
                ctx.saveGState()
                ctx.addEllipse(in: CGRect(x: ex - rx, y: ey - ry, width: rx * 2, height: ry * 2))
                ctx.clip()
                let sweepX = lerp(ex - rx - 80, ex + rx + 80, easeInOutCubic(sp))
                let cs = CGColorSpaceCreateDeviceRGB()
                let sColors = [hex(0xFFFFFF, alpha: 0), hex(0xFDE68A, alpha: 0.65), hex(0xFFFFFF, alpha: 0.85), hex(0xFFFFFF, alpha: 0)] as CFArray
                if let g = CGGradient(colorsSpace: cs, colors: sColors, locations: [0, 0.42, 0.55, 1]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: sweepX - 75, y: ey - 45), end: CGPoint(x: sweepX + 75, y: ey + 45), options: [])
                }
                ctx.restoreGState()
            }

            ctx.restoreGState()
        }

        // Crisp subtle border around figure
        let selBorder = smoothstep(1.14, 1.24, t) * (1.0 - smoothstep(1.85, 2.05, t))
        ctx.setStrokeColor(selBorder > 0.05 ? hex(0x2563EB, alpha: 0.65 * selBorder + 0.12) : hex(0xE5E7EB, alpha: 0.9))
        ctx.setLineWidth(selBorder > 0.05 ? 2.0 : 1.4)
        ctx.addPath(roundedRectPath(figRect, radius: CGFloat(figR)))
        ctx.strokePath()

        // ============================================================
        // FLAGSHIP TEXT INSPECTOR CARD (2.38 -> 3.56)
        // ============================================================
        let txtIn = easeOutBackSoft(norm(t, 2.38, 2.58), overshoot: 0.55)
        let txtOut = smoothstep(3.42, 3.58, t)
        let txtUI = smoothstep(2.38, 2.48, t) * (1.0 - txtOut)
        if txtUI > 0.001 {
            let lx = Double(figRect.minX) + 856.0 * figScale
            let ly = Double(figRect.minY) + 414.0 * figScale
            let boxR = CGRect(x: lx - 68 * figScale, y: ly - 27 * figScale, width: 136 * figScale, height: 54 * figScale)

            ctx.saveGState()
            ctx.setAlpha(CGFloat(txtUI))
            // Crisp blue selection frame + 4 corner handles around target text
            ctx.setFillColor(hex(0x2563EB, alpha: 0.09))
            ctx.addPath(roundedRectPath(boxR, radius: 6))
            ctx.fillPath()
            ctx.setStrokeColor(hex(0x2563EB))
            ctx.setLineWidth(1.7)
            ctx.addPath(roundedRectPath(boxR, radius: 6))
            ctx.strokePath()
            for pt in [CGPoint(x: boxR.minX, y: boxR.minY), CGPoint(x: boxR.maxX, y: boxR.minY),
                       CGPoint(x: boxR.minX, y: boxR.maxY), CGPoint(x: boxR.maxX, y: boxR.maxY)] {
                let hr = CGRect(x: pt.x - 3.5, y: pt.y - 3.5, width: 7, height: 7)
                ctx.setFillColor(hex(0xFFFFFF)); ctx.fill(hr)
                ctx.setStrokeColor(hex(0x2563EB)); ctx.setLineWidth(1.5); ctx.stroke(hr)
            }

            // Spacious Flagship Floating Text Editor Card (396 x 154)
            let popW = 396.0
            let popH = 154.0
            let popX = lx - popW * 0.5 - 56.0
            let popY = Double(boxR.minY) - popH - 18.0 + (1.0 - txtIn) * 14.0
            let popRect = CGRect(x: popX, y: popY, width: popW, height: popH)

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 44, color: hex(0x0F172A, alpha: 0.16))
            ctx.setFillColor(hex(0xFFFFFF))
            ctx.addPath(roundedRectPath(popRect, radius: 20))
            ctx.fillPath()
            ctx.restoreGState()
            ctx.setStrokeColor(hex(0xE4E4E7))
            ctx.setLineWidth(1.4)
            ctx.addPath(roundedRectPath(popRect, radius: 20))
            ctx.strokePath()

            // Card Top Bar: Icon + "Edit Text" + Typography spec pill + Swatch dot
            drawIconTextEdit(ctx, cx: popX + 26, cy: popY + 26, color: hex(0x18181B))
            drawText(ctx, "Edit Text", x: popX + 44, y: popY + 26, font: makeFont("HelveticaNeue-Medium", size: 15.0), color: hex(0x18181B), align: .left)

            let specR = CGRect(x: popRect.maxX - 164, y: popY + 14, width: 118, height: 24)
            ctx.setFillColor(hex(0xF4F4F5))
            ctx.addPath(roundedRectPath(specR, radius: 8))
            ctx.fillPath()
            drawText(ctx, "Inter · 14 pt", x: Double(specR.midX), y: Double(specR.midY), font: makeFont("HelveticaNeue-Medium", size: 12.0), color: hex(0x52525B), align: .center)
            // Color swatch circle
            ctx.setFillColor(hex(0x1E293B))
            ctx.fillEllipse(in: CGRect(x: popRect.maxX - 36, y: popY + 17, width: 18, height: 18))

            // Spacious Active Input Field
            let inRect = CGRect(x: popX + 18, y: popY + 48, width: popW - 36, height: 48)
            ctx.setFillColor(hex(0xF8FAFC))
            ctx.addPath(roundedRectPath(inRect, radius: 12))
            ctx.fillPath()
            ctx.setStrokeColor(hex(0x2563EB, alpha: 0.85))
            ctx.setLineWidth(1.8)
            ctx.addPath(roundedRectPath(inRect, radius: 12))
            ctx.strokePath()

            let targetStr = "Cell Cycle Arrest"
            let edFont = makeFont("HelveticaNeue-Medium", size: 17.5)
            if t < 2.56 {
                // Highlighted old text about to be replaced
                let oldStr = "Inhibition of Proliferation"
                let ow = Double(measureText(oldStr, font: edFont).width)
                ctx.setFillColor(hex(0x2563EB, alpha: 0.16))
                ctx.addPath(roundedRectPath(CGRect(x: Double(inRect.minX) + 12, y: Double(inRect.minY) + 10, width: ow + 8, height: 28), radius: 5))
                ctx.fillPath()
                drawText(ctx, oldStr, x: Double(inRect.minX) + 16, y: Double(inRect.midY), font: edFont, color: hex(0x18181B), align: .left)
            } else {
                let typeP = norm(t, 2.58, 3.18)
                let n = Int(round(Double(targetStr.count) * easeOutCubic(typeP)))
                let shownStr = String(targetStr.prefix(n))
                drawText(ctx, shownStr, x: Double(inRect.minX) + 16, y: Double(inRect.midY), font: edFont, color: hex(0x18181B), align: .left)
                let tw = Double(measureText(shownStr, font: edFont).width)
                ctx.setFillColor(hex(0x2563EB, alpha: sin(t * 11) > -0.1 ? 0.95 : 0.2))
                ctx.fill(CGRect(x: Double(inRect.minX) + 18 + tw, y: Double(inRect.minY) + 13, width: 2.2, height: 22))
            }

            // Bottom Action Row: subtle "Cancel" + crisp jet-black "Apply" button
            drawText(ctx, "Cancel", x: popRect.maxX - 134, y: popY + 124, font: makeFont("HelveticaNeue-Medium", size: 14.0), color: hex(0x71717A), align: .center)

            let appRect = CGRect(x: popRect.maxX - 96, y: popY + 107, width: 78, height: 34)
            let appPress = (t >= 3.34 && t <= 3.48) ? sin(norm(t, 3.34, 3.48) * Double.pi) : 0.0
            ctx.saveGState()
            let ascl = 1.0 - 0.06 * appPress
            ctx.translateBy(x: appRect.midX, y: appRect.midY)
            ctx.scaleBy(x: CGFloat(ascl), y: CGFloat(ascl))
            ctx.translateBy(x: -appRect.midX, y: -appRect.midY)
            ctx.setFillColor(hex(0x111827))
            ctx.addPath(roundedRectPath(appRect, radius: 11))
            ctx.fillPath()
            drawText(ctx, "Apply", x: Double(appRect.midX), y: Double(appRect.midY), font: makeFont("HelveticaNeue-Medium", size: 14.0), color: hex(0xFFFFFF), align: .center)
            ctx.restoreGState()

            ctx.restoreGState()
        }

        // ============================================================
        // REGION REDRAW LASSO & INLINE PROMPT (4.26 -> 5.90)
        // ============================================================
        let lassoVis = smoothstep(4.26, 4.32, t) * (1.0 - smoothstep(5.72, 5.92, t))
        if lassoVis > 0.001 {
            let ex = Double(figRect.minX) + 484.0 * figScale
            let ey = Double(figRect.minY) + 384.0 * figScale
            let rx = 122.0 * figScale
            let ry = 112.0 * figScale
            let drawFrac = easeInOutCubic(norm(t, 4.26, 4.86))

            ctx.saveGState()
            ctx.setAlpha(CGFloat(lassoVis))
            let fillP = smoothstep(4.78, 4.94, t)
            if fillP > 0.001 {
                ctx.setFillColor(hex(0x2563EB, alpha: 0.075 * fillP))
                ctx.fillEllipse(in: CGRect(x: ex - rx, y: ey - ry, width: rx * 2, height: ry * 2))
            }

            let steps = 72
            let maxSteps = max(2, Int(round(Double(steps) * drawFrac)))
            let lp = CGMutablePath()
            for i in 0...maxSteps {
                let a = -Double.pi * 0.5 + (Double(i) / Double(steps)) * 2.0 * Double.pi
                let px = ex + cos(a) * rx
                let py = ey + sin(a) * ry
                if i == 0 { lp.move(to: CGPoint(x: px, y: py)) }
                else { lp.addLine(to: CGPoint(x: px, y: py)) }
            }
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 10, color: hex(0x2563EB, alpha: 0.45))
            ctx.setStrokeColor(hex(0x2563EB))
            ctx.setLineWidth(3.0)
            ctx.setLineCap(.round)
            ctx.addPath(lp); ctx.strokePath()
            ctx.restoreGState()

            let rPop = smoothstep(4.86, 5.02, t) * (1.0 - smoothstep(5.56, 5.72, t))
            if rPop > 0.001 {
                let pw = 382.0
                let ph = 54.0
                let px = ex - pw * 0.5 + 24
                let py = ey + ry + 16
                let pr = CGRect(x: px, y: py, width: pw, height: ph)

                ctx.saveGState()
                ctx.setAlpha(CGFloat(rPop))
                ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 34, color: hex(0x0F172A, alpha: 0.14))
                ctx.setFillColor(hex(0xFFFFFF))
                ctx.addPath(roundedRectPath(pr, radius: 16))
                ctx.fillPath()
                ctx.restoreGState()
                ctx.saveGState()
                ctx.setAlpha(CGFloat(rPop))
                ctx.setStrokeColor(hex(0xE4E4E7))
                ctx.setLineWidth(1.3)
                ctx.addPath(roundedRectPath(pr, radius: 16))
                ctx.strokePath()

                drawText(ctx, "Golden-emerald bursting vesicle", x: px + 18, y: py + ph * 0.5, font: makeFont("HelveticaNeue-Medium", size: 14.5), color: hex(0x18181B), align: .left)

                let ar = CGRect(x: pr.maxX - 82, y: py + 10, width: 72, height: 34)
                let ap = (t >= 5.30 && t <= 5.44) ? sin(norm(t, 5.30, 5.44) * Double.pi) : 0.0
                let ascl = 1.0 - 0.06 * ap
                ctx.translateBy(x: ar.midX, y: ar.midY)
                ctx.scaleBy(x: CGFloat(ascl), y: CGFloat(ascl))
                ctx.translateBy(x: -ar.midX, y: -ar.midY)
                ctx.setFillColor(hex(0x111827))
                ctx.addPath(roundedRectPath(ar, radius: 11))
                ctx.fillPath()
                drawText(ctx, "Redraw", x: Double(ar.midX), y: Double(ar.midY), font: makeFont("HelveticaNeue-Medium", size: 13.5), color: hex(0xFFFFFF), align: .center)
                ctx.restoreGState()
            }

            ctx.restoreGState()
        }

        ctx.restoreGState()
    } else {
        // ============================================================
        // 34° PSEUDO-3D SPLIT LAYERS — STAYS ON LEFT, FLOATS CLOSER TO CAMERA!
        // ============================================================
        let pNorm = pitchDeg / 34.0
        let scale3D = lerp(1.0, 1.03, pNorm) // leans slightly closer instead of receding!
        let baseW = targetW * scale3D
        let baseH = targetH * scale3D
        let cx = 678.0
        let anchorCY = lerp(540.0, 654.0, pNorm)

        // 0. Base Cream Canvas Plate (grounded at lift = 0)
        drawPerspectiveLayer(ctx, ciBasePlate,
                             centerX: cx, centerY: anchorCY,
                             baseW: baseW, baseH: baseH,
                             pitchDeg: pitchDeg, liftY: 0.0, shiftX: 0.0,
                             shadowAlpha: 0.13, alpha: 1.0)

        // Smart 4-Tier Floating Hierarchy with progressive camera-proximity scale boost!
        let tiers: [(CIImage, Double, Double, Double)] = [
            (ciLayerCell,          40.0,   0.0, 0.032),
            (ciLayerNanoparticles, 118.0, -16.0, 0.068),
            (ciLayerOrganelles,    168.0,  +8.0, 0.104),
            (ciLayerLabels,        246.0,   0.0, 0.132),
        ]

        for (i, item) in tiers.enumerated() {
            let stIn  = easeOutQuint(norm(t, 6.70 + Double(i) * 0.055, 7.36 + Double(i) * 0.055))
            let stOut = easeInOutQuart(norm(t, 7.88 + Double(3 - i) * 0.03, 8.24 + Double(3 - i) * 0.03))
            let stAmt = stIn * (1.0 - stOut)
            let lift = item.1 * stAmt + breath * (Double(i + 1) * 0.25)
            let sx = item.2 * stAmt
            let camZoom = 1.0 + item.3 * stAmt

            drawPerspectiveLayer(ctx, item.0,
                                 centerX: cx, centerY: anchorCY,
                                 baseW: baseW * camZoom, baseH: baseH * camZoom,
                                 pitchDeg: pitchDeg, liftY: lift, shiftX: sx,
                                 shadowAlpha: 0.19 * stAmt, alpha: 1.0)
        }
    }

    // ============================================================
    // TALL BESPOKE RIGHT STUDIO PANEL (1.34 -> stays visible cleanly through Split Layers!)
    // ============================================================
    let panelIn = easeOutBackSoft(norm(t, 1.34, 1.72), overshoot: 0.52)
    let panelAlpha = smoothstep(1.34, 1.52, t)
    let panelCX = lerp(1730.0, 1542.0, panelIn)

    let activeStrength = smoothstep(1.92, 2.02, t)
    let row4to5 = easeInOutCubic(norm(t, 4.00, 4.24))
    let row5to6 = easeInOutCubic(norm(t, 6.28, 6.50))
    let activeIdxFloat = 4.0 + row4to5 + row5to6

    var pressRow = -1
    var pressAmt = 0.0
    if t >= 1.90 && t <= 2.06 { pressRow = 4; pressAmt = sin(norm(t, 1.90, 2.06) * Double.pi) }
    else if t >= 4.00 && t <= 4.16 { pressRow = 5; pressAmt = sin(norm(t, 4.00, 4.16) * Double.pi) }
    else if t >= 6.28 && t <= 6.44 { pressRow = 6; pressAmt = sin(norm(t, 6.28, 6.44) * Double.pi) }

    drawRightStudioPanel(ctx, cx: panelCX, cy: 540.0,
                         panelAlpha: panelAlpha, activeIdxFloat: activeIdxFloat,
                         activeStrength: activeStrength, pressRow: pressRow, pressAmt: pressAmt)

    // ============================================================
    // FLUID BLACK MG POINTER CHOREOGRAPHY
    // ============================================================
    let panelTop = 540.0 - 596.0 * 0.5
    let pStart     = Vec2(x: 1167.0, y: 547.2) // Exact S3 t=5.76s (camZoom=1.80) ↑ button tip position!
    let pClickFig  = Vec2(x: 1020, y: 550)
    let pRow0      = Vec2(x: 1542, y: rowYForIndex(4, panelTop: panelTop)) // Text Edit
    let pRow1      = Vec2(x: 1542, y: rowYForIndex(5, panelTop: panelTop)) // Region Redraw
    let pRow2      = Vec2(x: 1542, y: rowYForIndex(6, panelTop: panelTop)) // Split Layers

    // Coordinates on left-shifted figure (cx=678, cy=540, w=996, h=743)
    let sL = 996.0 / Double(FIG_W)
    let oLX = 678.0 - 996.0 * 0.5
    let oLY = 540.0 - (996.0 * Double(FIG_H) / Double(FIG_W)) * 0.5
    let pTextLbl    = Vec2(x: oLX + 856.0 * sL, y: oLY + 414.0 * sL)
    let pTextApply  = Vec2(x: pTextLbl.x + 86.0, y: pTextLbl.y - 72.0)
    let pEndoCenter = Vec2(x: oLX + 484.0 * sL, y: oLY + 384.0 * sL)
    let endoRX      = 122.0 * sL
    let endoRY      = 112.0 * sL
    let pLassoTop   = Vec2(x: pEndoCenter.x, y: pEndoCenter.y - endoRY)
    let pRedrawBtn  = Vec2(x: pEndoCenter.x + 170.0, y: pEndoCenter.y + endoRY + 42.0)
    let pStandby    = Vec2(x: 1590, y: 895)

    var curPos = pStart
    var curRot = 0.0
    var curPress = 0.0

    if t < 0.72 {
        let u = easeInOutCubic(norm(t, 0.10, 0.70))
        curPos = cubicBezier2D(pStart, Vec2(x: 1310, y: 610), Vec2(x: 1365, y: 675), Vec2(x: 1360, y: 715), u)
        curRot = sin(u * Double.pi) * 0.025
    } else if t < 1.14 {
        let u = easeInOutQuart(norm(t, 0.72, 1.12))
        curPos = cubicBezier2D(Vec2(x: 1360, y: 715), Vec2(x: 1220, y: 675), Vec2(x: 1110, y: 595), pClickFig, u)
        curRot = -sin(u * Double.pi) * 0.045
    } else if t < 1.38 {
        curPos = pClickFig
        curPress = sin(norm(t, 1.12, 1.29) * Double.pi)
    } else if t < 1.94 {
        let u = easeInOutQuart(norm(t, 1.40, 1.92))
        curPos = cubicBezier2D(pClickFig, Vec2(x: 1200, y: 580), Vec2(x: 1380, y: 615), pRow0, u)
        curRot = sin(u * Double.pi) * 0.04
    } else if t < 2.08 {
        curPos = pRow0
        curPress = sin(norm(t, 1.91, 2.06) * Double.pi)
    } else if t < 2.38 {
        let u = easeInOutQuart(norm(t, 2.08, 2.36))
        curPos = cubicBezier2D(pRow0, Vec2(x: 1340, y: 590), Vec2(x: 1170, y: 530), pTextLbl, u)
        curRot = -sin(u * Double.pi) * 0.045
    } else if t < 2.55 {
        curPos = pTextLbl
        curPress = sin(norm(t, 2.36, 2.50) * Double.pi)
    } else if t < 3.38 {
        let u = easeInOutCubic(norm(t, 2.90, 3.34))
        curPos = cubicBezier2D(pTextLbl, Vec2(x: pTextLbl.x + 60, y: pTextLbl.y - 16), Vec2(x: pTextApply.x + 12, y: pTextApply.y + 24), pTextApply, u)
        curRot = sin(u * Double.pi) * 0.025
    } else if t < 3.56 {
        curPos = pTextApply
        curPress = sin(norm(t, 3.35, 3.50) * Double.pi)
    } else if t < 4.04 {
        let u = easeInOutQuart(norm(t, 3.58, 4.02))
        curPos = cubicBezier2D(pTextApply, Vec2(x: 1260, y: 560), Vec2(x: 1410, y: 660), pRow1, u)
        curRot = sin(u * Double.pi) * 0.04
    } else if t < 4.26 {
        if t < 4.12 {
            curPos = pRow1
            curPress = sin(norm(t, 4.01, 4.14) * Double.pi)
        } else {
            let u = easeInOutCubic(norm(t, 4.10, 4.26))
            curPos = cubicBezier2D(pRow1, Vec2(x: 1240, y: 600), Vec2(x: 860, y: 450), pLassoTop, u)
            curRot = -sin(u * Double.pi) * 0.05
        }
    } else if t < 4.88 {
        let u = easeInOutCubic(norm(t, 4.26, 4.86))
        let a = -Double.pi * 0.5 + u * 2.0 * Double.pi
        curPos = Vec2(x: pEndoCenter.x + cos(a) * endoRX, y: pEndoCenter.y + sin(a) * endoRY)
        curPress = 0.65
        curRot = cos(a) * 0.04
    } else if t < 5.34 {
        let u = easeInOutCubic(norm(t, 4.92, 5.30))
        curPos = cubicBezier2D(pLassoTop, Vec2(x: pEndoCenter.x + 140, y: pEndoCenter.y - 20), Vec2(x: pRedrawBtn.x + 20, y: pRedrawBtn.y - 60), pRedrawBtn, u)
        curRot = sin(u * Double.pi) * 0.03
    } else if t < 5.54 {
        curPos = pRedrawBtn
        curPress = sin(norm(t, 5.31, 5.46) * Double.pi)
    } else if t < 6.32 {
        let u = easeInOutQuart(norm(t, 5.72, 6.28))
        curPos = cubicBezier2D(pRedrawBtn, Vec2(x: 1120, y: 740), Vec2(x: 1360, y: 775), pRow2, u)
        curRot = sin(u * Double.pi) * 0.04
    } else if t < 6.50 {
        curPos = pRow2
        curPress = sin(norm(t, 6.29, 6.44) * Double.pi)
    } else {
        let u = easeInOutCubic(norm(t, 6.52, 7.12))
        curPos = cubicBezier2D(pRow2, Vec2(x: 1600, y: 815), Vec2(x: 1620, y: 865), pStandby, u)
        curRot = sin(u * Double.pi) * 0.03
    }

    // Crisp blue click ripples
    for evt in [(1.14, pClickFig), (1.94, pRow0), (2.38, pTextLbl), (3.40, pTextApply), (4.04, pRow1), (5.34, pRedrawBtn), (6.32, pRow2)] {
        let dt = t - evt.0
        if dt >= 0 && dt < 0.30 {
            let rp = easeOutCubic(dt / 0.30)
            let rad = 5.0 + 30.0 * rp
            ctx.saveGState()
            ctx.setStrokeColor(hex(0x2563EB, alpha: 0.48 * (1.0 - rp)))
            ctx.setLineWidth(2.0 * (1.0 - rp) + 0.6)
            ctx.strokeEllipse(in: CGRect(x: evt.1.x - rad, y: evt.1.y - rad, width: rad * 2, height: rad * 2))
            ctx.restoreGState()
        }
    }

    let ptrScale = lerp(2.25, 1.92, easeInOutCubic(norm(t, 0.0, 0.55)))
    drawMGPointer(ctx, tip: curPos, scale: ptrScale, rotRad: curRot, pressAmt: curPress, alpha: 1.0)
}

// MARK: - Studio Product Foley Audio

func synthesizeAudio(duration: Double) -> [Int16] {
    let sr = 44100.0
    let total = Int(duration * sr)
    var bufL = [Double](repeating: 0, count: total)
    var bufR = [Double](repeating: 0, count: total)

    func addClick(at t0: Double, freq: Double = 1320.0, amp: Double = 0.22) {
        let s0 = Int(t0 * sr)
        let len = Int(0.045 * sr)
        for i in 0..<len {
            let idx = s0 + i
            if idx < 0 || idx >= total { continue }
            let dt = Double(i) / sr
            let sig = sin(2.0 * Double.pi * freq * dt) * exp(-dt * 115.0) * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }
    func addWhoosh(at t0: Double, dur: Double, f0: Double, f1: Double, amp: Double = 0.08) {
        let s0 = Int(t0 * sr)
        let len = Int(dur * sr)
        var ph = 0.0
        for i in 0..<len {
            let idx = s0 + i
            if idx < 0 || idx >= total { continue }
            let u = Double(i) / Double(len)
            let env = sin(u * Double.pi) * (1.0 - 0.3 * u)
            ph += 2.0 * Double.pi * lerp(f0, f1, easeOutCubic(u)) / sr
            let sig = sin(ph) * env * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }
    func addChime(at t0: Double, freqs: [Double], amp: Double = 0.075) {
        let s0 = Int(t0 * sr)
        let len = Int(0.50 * sr)
        for i in 0..<len {
            let idx = s0 + i
            if idx < 0 || idx >= total { continue }
            let dt = Double(i) / sr
            let env = (1.0 - exp(-dt * 90.0)) * exp(-dt * 6.8)
            var sum = 0.0
            for f in freqs { sum += sin(2.0 * Double.pi * f * dt) }
            let sig = (sum / Double(freqs.count)) * env * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }

    addWhoosh(at: 0.10, dur: 0.54, f0: 210, f1: 420, amp: 0.07)
    addClick(at: 1.14, freq: 1280, amp: 0.22)
    addWhoosh(at: 1.24, dur: 0.36, f0: 300, f1: 520, amp: 0.055)
    addClick(at: 1.94, freq: 1380, amp: 0.20)
    addClick(at: 2.38, freq: 1260, amp: 0.18)
    for k in 0..<8 { addClick(at: 2.60 + Double(k) * 0.072, freq: 1650 + Double(k % 3) * 90, amp: 0.065) }
    addClick(at: 3.40, freq: 1480, amp: 0.22)
    addClick(at: 4.04, freq: 1380, amp: 0.20)
    addWhoosh(at: 4.28, dur: 0.56, f0: 360, f1: 540, amp: 0.045)
    addClick(at: 5.34, freq: 1460, amp: 0.22)
    addChime(at: 5.42, freqs: [523.25, 659.25, 783.99], amp: 0.075)
    addClick(at: 6.32, freq: 1420, amp: 0.24)
    addWhoosh(at: 6.52, dur: 0.72, f0: 240, f1: 620, amp: 0.085)
    addChime(at: 6.95, freqs: [587.33, 880.0, 1174.66], amp: 0.08)
    addWhoosh(at: 7.90, dur: 0.48, f0: 540, f1: 220, amp: 0.07)

    var out = [Int16](repeating: 0, count: total * 2)
    for i in 0..<total {
        out[i * 2]     = Int16(clamp(bufL[i], -0.95, 0.95) * 32767.0)
        out[i * 2 + 1] = Int16(clamp(bufR[i], -0.95, 0.95) * 32767.0)
    }
    return out
}

// MARK: - Preview Contact Sheet & MP4 Encoder

func renderPreviewSheet() {
    try? FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)
    let times: [Double] = [
        0.02, 0.85, 1.38, 1.98,
        2.78, 3.38, 4.06, 4.62,
        5.14, 5.72, 6.34, 6.85,
        7.35, 7.82, 8.56, 9.25
    ]
    let cols = 4, rows = 4
    let tw = 480, th = 270
    let sw = cols * tw, sh = rows * th
    let cs = CGColorSpaceCreateDeviceRGB()

    let sheetCtx = CGContext(data: nil, width: sw, height: sh, bitsPerComponent: 8, bytesPerRow: sw * 4,
                             space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    sheetCtx.setFillColor(hex(0xFFFFFF))
    sheetCtx.fill(CGRect(x: 0, y: 0, width: sw, height: sh))

    let frameCtx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
                             space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    frameCtx.translateBy(x: 0, y: CGFloat(H))
    frameCtx.scaleBy(x: 1, y: -1)

    for (idx, t) in times.enumerated() {
        frameCtx.saveGState()
        renderFrame(frameCtx, t: t)
        frameCtx.restoreGState()
        let img = frameCtx.makeImage()!

        let col = idx % cols
        let row = idx / cols
        let dx = col * tw
        let dy = (rows - 1 - row) * th
        sheetCtx.interpolationQuality = .high
        sheetCtx.draw(img, in: CGRect(x: dx, y: dy, width: tw, height: th))

        sheetCtx.saveGState()
        sheetCtx.translateBy(x: 0, y: CGFloat(sh))
        sheetCtx.scaleBy(x: 1, y: -1)
        let lbl = String(format: "#%02d  t = %.2fs", idx + 1, t)
        let f = makeFont("Menlo-Bold", size: 14)
        drawText(sheetCtx, lbl, x: Double(dx + 12), y: Double(row * th + 16), font: f, color: hex(0x2563EB))
        sheetCtx.restoreGState()
    }

    sheetCtx.setStrokeColor(hex(0xCBD5E1))
    sheetCtx.setLineWidth(1.0)
    for c in 1..<cols {
        sheetCtx.move(to: CGPoint(x: c * tw, y: 0))
        sheetCtx.addLine(to: CGPoint(x: c * tw, y: sh))
    }
    for r in 1..<rows {
        sheetCtx.move(to: CGPoint(x: 0, y: r * th))
        sheetCtx.addLine(to: CGPoint(x: sw, y: r * th))
    }
    sheetCtx.strokePath()

    let outURL = URL(fileURLWithPath: "\(previewDir)/s4_v3_sheet.png")
    let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, sheetCtx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("PREVIEW OK: \(outURL.path)")
}

func renderMP4() {
    let outPath = "\(outputDir)/FigureLabs-S4-Product.mp4"
    let outURL = URL(fileURLWithPath: outPath)
    try? FileManager.default.removeItem(at: outURL)

    let writer = try! AVAssetWriter(outputURL: outURL, fileType: .mp4)
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: W,
        AVVideoHeightKey: H,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 12_000_000,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoMaxKeyFrameIntervalKey: 60
        ]
    ]
    let vIn = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    vIn.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: vIn,
        sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: W,
            kCVPixelBufferHeightKey as String: H
        ]
    )

    let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVNumberOfChannelsKey: 2,
        AVSampleRateKey: 44100.0,
        AVEncoderBitRateKey: 192_000
    ]
    let aIn = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
    aIn.expectsMediaDataInRealTime = false

    writer.add(vIn); writer.add(aIn)
    guard writer.startWriting() else { fatalError("startWriting failed: \(String(describing: writer.error))") }
    writer.startSession(atSourceTime: .zero)

    let totalFrames = Int(round(TOTAL_DURATION * Double(FPS)))
    let pcm = synthesizeAudio(duration: TOTAL_DURATION)
    let totalAudioFrames = pcm.count / 2

    let group = DispatchGroup()

    group.enter()
    let vQueue = DispatchQueue(label: "v.enc.s4v3")
    var frameIdx = 0
    vIn.requestMediaDataWhenReady(on: vQueue) {
        while vIn.isReadyForMoreMediaData && frameIdx < totalFrames {
            autoreleasepool {
                var pbOpt: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pbOpt)
                let pb = pbOpt!
                CVPixelBufferLockBaseAddress(pb, [])
                let ptr = CVPixelBufferGetBaseAddress(pb)!
                let bpr = CVPixelBufferGetBytesPerRow(pb)
                let cs = CGColorSpaceCreateDeviceRGB()
                let ctx = CGContext(data: ptr, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bpr,
                                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
                ctx.translateBy(x: 0, y: CGFloat(H))
                ctx.scaleBy(x: 1, y: -1)
                let t = Double(frameIdx) / Double(FPS)
                renderFrame(ctx, t: t)
                CVPixelBufferUnlockBaseAddress(pb, [])
                let pts = CMTime(value: CMTimeValue(frameIdx), timescale: CMTimeScale(FPS))
                adaptor.append(pb, withPresentationTime: pts)
                frameIdx += 1
            }
        }
        if frameIdx >= totalFrames {
            vIn.markAsFinished()
            group.leave()
        }
    }

    group.enter()
    let aQueue = DispatchQueue(label: "a.enc.s4v3")
    var audioOffset = 0
    let chunk = 4096
    var asbd = AudioStreamBasicDescription(
        mSampleRate: 44100.0, mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
        mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4,
        mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0
    )
    var fmtDesc: CMAudioFormatDescription?
    CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &fmtDesc)

    aIn.requestMediaDataWhenReady(on: aQueue) {
        while aIn.isReadyForMoreMediaData && audioOffset < totalAudioFrames {
            let count = min(chunk, totalAudioFrames - audioOffset)
            let byteLen = count * 4
            var blockOpt: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: byteLen, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: byteLen, flags: 0, blockBufferOut: &blockOpt)
            if let block = blockOpt {
                pcm.withUnsafeBytes { raw in
                    let src = raw.baseAddress!.advanced(by: audioOffset * 4)
                    CMBlockBufferReplaceDataBytes(with: src, blockBuffer: block, offsetIntoDestination: 0, dataLength: byteLen)
                }
                var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 44100),
                                                presentationTimeStamp: CMTime(value: CMTimeValue(audioOffset), timescale: 44100),
                                                decodeTimeStamp: .invalid)
                var sb: CMSampleBuffer?
                CMSampleBufferCreate(allocator: nil, dataBuffer: block, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: fmtDesc, sampleCount: count, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sb)
                if let sampleBuf = sb { aIn.append(sampleBuf) }
            }
            audioOffset += count
        }
        if audioOffset >= totalAudioFrames {
            aIn.markAsFinished()
            group.leave()
        }
    }

    group.wait()
    let finishSema = DispatchSemaphore(value: 0)
    writer.finishWriting { finishSema.signal() }
    finishSema.wait()
    print("MP4 OK: \(outPath) (\(totalFrames) frames @ \(FPS)fps)")
}

if CommandLine.arguments.contains("--preview") {
    renderPreviewSheet()
} else {
    renderMP4()
}
