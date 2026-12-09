import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AVFoundation

// ============================================================================
// FigureLabs MCP Promo — Unified S1 + S2 + S3 One-Take Renderer (0.00s -> 8.40s)
// Resolution: 1920x1080 @ 60fps | Surface: Official #FDFDFD Studio Light
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let TOTAL_DURATION: Double = 7.12

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mcp-promo"
let assetsDir = "\(baseDir)/assets"
let previewDir = "\(baseDir)/preview"
let outputDir = "/Users/f/Desktop"

let PROMPT_TEXT = "Create a Nature-style mechanism figure of targeted nanoparticle cellular delivery."

// MARK: - Math & Easing Utilities

struct Vec2 {
    var x: Double
    var y: Double
    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec2, s: Double) -> Vec2 { Vec2(x: a.x * s, y: a.y * s) }
    var length: Double { hypot(x, y) }
}

@inline(__always) func clamp01(_ v: Double) -> Double { min(1.0, max(0.0, v)) }
@inline(__always) func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, v)) }
@inline(__always) func clampInt(_ v: Int, _ lo: Int, _ hi: Int) -> Int { v < lo ? lo : (v > hi ? hi : v) }
@inline(__always) func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) func norm(_ t: Double, _ t0: Double, _ t1: Double) -> Double {
    if t1 <= t0 { return t >= t1 ? 1.0 : 0.0 }
    return clamp01((t - t0) / (t1 - t0))
}

func easeOutCubic(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 3.0) }
func easeOutQuart(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 4.0) }
func easeOutQuint(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 5.0) }
func easeInQuad(_ t: Double) -> Double { let x = clamp01(t); return x * x }
func easeInCubic(_ t: Double) -> Double { let x = clamp01(t); return x * x * x }
func easeInOutCubic(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
func easeInOutQuart(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 8 * x * x * x * x : 1 - pow(-2 * x + 2, 4) / 2
}
func easeOutBackSoft(_ t: Double, overshoot: Double = 0.75) -> Double {
    let x = clamp01(t)
    let c1 = overshoot
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
}
func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let t = norm(x, e0, e1)
    return t * t * (3.0 - 2.0 * t)
}
func springOut(_ t: Double, freq: Double = 0.95, decay: Double = 6.2) -> Double {
    let x = clamp01(t)
    if x <= 0 { return 0 }
    if x >= 1 { return 1 }
    let raw = 1.0 - exp(-decay * x) * cos(x * freq * 2.0 * .pi)
    return lerp(raw, 1.0, smoothstep(0.82, 1.0, x))
}
func quadBezier(_ p0: Vec2, _ c: Vec2, _ p1: Vec2, _ t: Double) -> Vec2 {
    let u = 1.0 - t
    return p0 * (u * u) + c * (2.0 * u * t) + p1 * (t * t)
}
func arcPoint(_ p0: Vec2, _ p1: Vec2, bend: Double, t: Double) -> Vec2 {
    let mid = (p0 + p1) * 0.5
    let d = p1 - p0
    let perp = Vec2(x: -d.y, y: d.x)
    return quadBezier(p0, mid + perp * bend, p1, t)
}
func crispPressScale(t: Double, clickTime: Double, duration: Double = 0.20, depth: Double = 0.11) -> Double {
    let dt = t - clickTime
    if dt < 0 || dt > duration { return 1.0 }
    let p = dt / duration
    if p < 0.32 { return 1.0 - depth * easeOutCubic(p / 0.32) }
    return (1.0 - depth) + depth * easeOutBackSoft((p - 0.32) / 0.68, overshoot: 0.70)
}

// MARK: - Color & Drawing Primitives

func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) -> CGColor {
    CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}
func hex(_ value: UInt32, alpha: Double = 1.0) -> CGColor {
    rgba(Double((value >> 16) & 0xFF), Double((value >> 8) & 0xFF), Double(value & 0xFF), alpha)
}
func blendRGB(_ c1: (Double, Double, Double), _ c2: (Double, Double, Double), _ t: Double, alpha: Double = 1.0) -> CGColor {
    let p = clamp01(t)
    return rgba(lerp(c1.0, c2.0, p), lerp(c1.1, c2.1, p), lerp(c1.2, c2.2, p), alpha)
}
func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let r = min(radius, min(rect.width, rect.height) * 0.5)
    return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

enum TextAlign { case left, center, right }

func makeFont(_ name: String, size: CGFloat) -> CTFont {
    CTFontCreateWithName(name as CFString, size, nil)
}

func makeAttributed(_ text: String, font: CTFont, color: CGColor, tracking: CGFloat = 0) -> NSAttributedString {
    var attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
    ]
    if tracking != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = tracking }
    return NSAttributedString(string: text, attributes: attrs)
}

func measureText(_ text: String, font: CTFont, tracking: CGFloat = 0) -> CGFloat {
    let line = CTLineCreateWithAttributedString(makeAttributed(text, font: font, color: hex(0x000000), tracking: tracking))
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

func drawText(
    _ ctx: CGContext, _ text: String,
    x: CGFloat, centerY: CGFloat,
    font: CTFont, color: CGColor,
    align: TextAlign = .left,
    tracking: CGFloat = 0
) {
    let line = CTLineCreateWithAttributedString(makeAttributed(text, font: font, color: color, tracking: tracking))
    let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let capH = CTFontGetCapHeight(font)
    var drawX = x
    if align == .center { drawX = x - w * 0.5 }
    else if align == .right { drawX = x - w }
    let baselineY = centerY + capH * 0.5

    ctx.saveGState()
    ctx.translateBy(x: drawX, y: baselineY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textMatrix = .identity
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawImageFlipped(_ ctx: CGContext, _ img: CGImage, in rect: CGRect, alpha: CGFloat = 1.0) {
    if alpha <= 0.002 { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

// Fast 1D Horizontal-Only Directional Motion Blur (preserves 100% razor-sharp cap-line & baseline!)
func horizontalMotionBlurRGBA(_ srcImg: CGImage, radiusX: Double) -> CGImage {
    let w = srcImg.width, h = srcImg.height
    if radiusX < 0.5 { return srcImg }
    let cs = CGColorSpaceCreateDeviceRGB()
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(srcImg, in: CGRect(x: 0, y: 0, width: w, height: h))

    let idealW = sqrt((12.0 * radiusX * radiusX / 3.0) + 1.0)
    var wl = Int(floor(idealW))
    if wl % 2 == 0 { wl -= 1 }
    wl = max(1, wl)
    let r = max(1, (wl - 1) / 2)
    let inv = 1.0 / Double(2 * r + 1)

    var cur = px
    var nxt = [UInt8](repeating: 0, count: w * h * 4)

    for _ in 0..<3 {
        for y in 0..<h {
            let rowOff = y * w * 4
            var sr = 0.0, sg = 0.0, sb = 0.0, sa = 0.0
            for x in -r...r {
                let cx = clampInt(x, 0, w - 1)
                let idx = rowOff + cx * 4
                sr += Double(cur[idx + 0]); sg += Double(cur[idx + 1])
                sb += Double(cur[idx + 2]); sa += Double(cur[idx + 3])
            }
            for x in 0..<w {
                let dst = rowOff + x * 4
                nxt[dst + 0] = UInt8(clamp(sr * inv, 0, 255))
                nxt[dst + 1] = UInt8(clamp(sg * inv, 0, 255))
                nxt[dst + 2] = UInt8(clamp(sb * inv, 0, 255))
                nxt[dst + 3] = UInt8(clamp(sa * inv, 0, 255))
                let remI = rowOff + clampInt(x - r, 0, w - 1) * 4
                let addI = rowOff + clampInt(x + r + 1, 0, w - 1) * 4
                sr += Double(cur[addI + 0]) - Double(cur[remI + 0])
                sg += Double(cur[addI + 1]) - Double(cur[remI + 1])
                sb += Double(cur[addI + 2]) - Double(cur[remI + 2])
                sa += Double(cur[addI + 3]) - Double(cur[remI + 3])
            }
        }
        swap(&cur, &nxt)
    }

    let outCtx = CGContext(data: &cur, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return outCtx.makeImage()!
}

// MARK: - Precision Official Icons & Poised Black MG Pointer

let officialOpenAIImg: CGImage = {
    let url = URL(fileURLWithPath: "\(assetsDir)/agents/openai.svg.png")
    return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
}()
let officialClaudeImg: CGImage = {
    let url = URL(fileURLWithPath: "\(assetsDir)/agents/claude.svg.png")
    return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
}()

func drawOpenAIIconRefined(_ ctx: CGContext, center: CGPoint, radius: CGFloat, color: CGColor = hex(0x18181B)) {
    drawImageFlipped(ctx, officialOpenAIImg, in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), alpha: 1.0)
}

func drawClaudeIconRefined(_ ctx: CGContext, center: CGPoint, radius: CGFloat) {
    drawImageFlipped(ctx, officialClaudeImg, in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), alpha: 1.0)
}

func drawRightArrow(_ ctx: CGContext, center: CGPoint, length: CGFloat, color: CGColor, lineWidth: CGFloat = 2.3) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(lineWidth); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let x0 = center.x - length * 0.5, x1 = center.x + length * 0.5, head = length * 0.38
    ctx.beginPath()
    ctx.move(to: CGPoint(x: x0, y: center.y)); ctx.addLine(to: CGPoint(x: x1, y: center.y))
    ctx.move(to: CGPoint(x: x1 - head, y: center.y - head)); ctx.addLine(to: CGPoint(x: x1, y: center.y)); ctx.addLine(to: CGPoint(x: x1 - head, y: center.y + head))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawUpArrow(_ ctx: CGContext, center: CGPoint, length: CGFloat, color: CGColor, lineWidth: CGFloat = 3.0) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(lineWidth); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let y0 = center.y + length * 0.5, y1 = center.y - length * 0.5, head = length * 0.42
    ctx.beginPath()
    ctx.move(to: CGPoint(x: center.x, y: y0)); ctx.addLine(to: CGPoint(x: center.x, y: y1))
    ctx.move(to: CGPoint(x: center.x - head, y: y1 + head)); ctx.addLine(to: CGPoint(x: center.x, y: y1)); ctx.addLine(to: CGPoint(x: center.x + head, y: y1 + head))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawPoisedBlackMGPointer(
    _ ctx: CGContext,
    pos: Vec2,
    alpha: Double = 1.0,
    scale: Double = 1.0,
    gentleTiltRad: Double = 0.0,
    rippleProgress: Double = 0.0,
    rippleCenter: Vec2? = nil
) {
    if alpha <= 0.005 { return }
    if rippleProgress > 0.002 && rippleProgress < 1.0 {
        let rc = rippleCenter ?? pos
        let rr = CGFloat(lerp(10.0, 58.0, easeOutQuart(rippleProgress)))
        let ra = (1.0 - easeOutCubic(rippleProgress)) * 0.30 * alpha
        ctx.saveGState()
        ctx.setStrokeColor(hex(0x18181B, alpha: ra))
        ctx.setLineWidth(CGFloat(lerp(2.6, 0.6, rippleProgress)))
        ctx.strokeEllipse(in: CGRect(x: CGFloat(rc.x) - rr, y: CGFloat(rc.y) - rr, width: rr * 2, height: rr * 2))
        ctx.restoreGState()
    }

    let baseScale: Double = 1.92 * scale
    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(alpha)))
    ctx.translateBy(x: CGFloat(pos.x), y: CGFloat(pos.y))
    if gentleTiltRad != 0.0 { ctx.rotate(by: CGFloat(gentleTiltRad)) }
    ctx.scaleBy(x: CGFloat(baseScale), y: CGFloat(baseScale))

    let p = CGMutablePath()
    let tip = CGPoint(x: 0.0, y: 0.0)
    let leftWing = CGPoint(x: 7.2, y: 27.6)
    let notch = CGPoint(x: 14.0, y: 18.8)
    let rightWing = CGPoint(x: 26.2, y: 15.6)

    p.move(to: CGPoint(x: 2.0, y: 1.0))
    p.addQuadCurve(to: CGPoint(x: 0.6, y: 2.4), control: tip)
    p.addLine(to: CGPoint(x: 6.2, y: 24.8))
    p.addQuadCurve(to: CGPoint(x: 9.8, y: 26.0), control: leftWing)
    p.addLine(to: CGPoint(x: 13.0, y: 20.3))
    p.addQuadCurve(to: CGPoint(x: 16.0, y: 18.2), control: notch)
    p.addLine(to: CGPoint(x: 23.6, y: 16.2))
    p.addQuadCurve(to: CGPoint(x: 24.4, y: 13.4), control: rightWing)
    p.closeSubpath()

    ctx.setShadow(offset: CGSize(width: 0, height: -7), blur: 16, color: rgba(15, 23, 42, 0.22))
    ctx.addPath(p)
    ctx.setFillColor(hex(0x111827))
    ctx.fillPath()

    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(p)
    ctx.setStrokeColor(rgba(255, 255, 255, 0.98))
    ctx.setLineWidth(1.4)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Glyph Extraction from Official High-Res Logo

struct GlyphSprite {
    let name: String
    let image: CGImage
    let origRect: CGRect
}

func extractLogoGlyphs(from path: String) -> (glyphs: [GlyphSprite], wordBounds: CGRect, baselineY: CGFloat, fullLogo: CGImage) {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load logo at \(path)")
    }
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: &px, width: w, height: h,
        bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))

    var vis = [Bool](repeating: false, count: w * h)
    struct RawComp { var minX: Int; var minY: Int; var maxX: Int; var maxY: Int; var pixels: [Int] }
    var comps: [RawComp] = []
    let dxs = [1, -1, 0, 0, 1, 1, -1, -1]
    let dys = [0, 0, 1, -1, 1, -1, 1, -1]

    for y in 0..<h {
        for x in 0..<w {
            let idx = y * w + x
            if !vis[idx] && px[idx * 4 + 3] > 6 {
                var q = [idx]; vis[idx] = true; var head = 0
                var minX = x, maxX = x, minY = y, maxY = y
                while head < q.count {
                    let cur = q[head]; head += 1
                    let cx = cur % w, cy = cur / w
                    if cx < minX { minX = cx }; if cx > maxX { maxX = cx }
                    if cy < minY { minY = cy }; if cy > maxY { maxY = cy }
                    for d in 0..<8 {
                        let nx = cx + dxs[d], ny = cy + dys[d]
                        if nx >= 0 && nx < w && ny >= 0 && ny < h {
                            let ni = ny * w + nx
                            if !vis[ni] && px[ni * 4 + 3] > 6 { vis[ni] = true; q.append(ni) }
                        }
                    }
                }
                if q.count > 20 { comps.append(RawComp(minX: minX, minY: minY, maxX: maxX, maxY: maxY, pixels: q)) }
            }
        }
    }

    comps.sort {
        if abs($0.minX - $1.minX) < 10 { return $0.minY < $1.minY }
        return $0.minX < $1.minX
    }

    let names = ["F", "i_dot", "i_stem", "g", "u", "r", "e", "L", "a", "b", "s"]
    var sprites: [GlyphSprite] = []
    var uMinX = w, uMinY = h, uMaxX = 0, uMaxY = 0

    for (i, c) in comps.enumerated() {
        uMinX = min(uMinX, c.minX); uMinY = min(uMinY, c.minY)
        uMaxX = max(uMaxX, c.maxX); uMaxY = max(uMaxY, c.maxY)
        let pad = 2
        let x0 = max(0, c.minX - pad), y0 = max(0, c.minY - pad)
        let x1 = min(w - 1, c.maxX + pad), y1 = min(h - 1, c.maxY + pad)
        let sw = x1 - x0 + 1, sh = y1 - y0 + 1

        var sbuf = [UInt8](repeating: 0, count: sw * sh * 4)
        for pIdx in c.pixels {
            let sx = (pIdx % w) - x0, sy = (pIdx / w) - y0
            let dst = (sy * sw + sx) * 4
            let a = px[pIdx * 4 + 3]
            sbuf[dst + 0] = a; sbuf[dst + 1] = a; sbuf[dst + 2] = a; sbuf[dst + 3] = a
        }
        let sCtx = CGContext(data: &sbuf, width: sw, height: sh, bitsPerComponent: 8, bytesPerRow: sw * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let rect = CGRect(x: CGFloat(x0), y: CGFloat(y0), width: CGFloat(sw), height: CGFloat(sh))
        sprites.append(GlyphSprite(name: i < names.count ? names[i] : "g\(i)", image: sCtx.makeImage()!, origRect: rect))
    }

    let bounds = CGRect(x: CGFloat(uMinX), y: CGFloat(uMinY), width: CGFloat(uMaxX - uMinX + 1), height: CGFloat(uMaxY - uMinY + 1))
    return (sprites, bounds, 179.0, img)
}

func drawGlyph(
    _ ctx: CGContext,
    _ sprite: GlyphSprite,
    rect: CGRect,
    color: CGColor,
    alpha: Double = 1.0,
    anchorY: Double = 0.5,
    scaleX: Double = 1.0,
    scaleY: Double = 1.0,
    rotation: Double = 0.0
) {
    if alpha <= 0.002 { return }
    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(alpha)))
    let ax = rect.midX
    let ay = rect.minY + rect.height * CGFloat(anchorY)
    ctx.translateBy(x: ax, y: ay)
    if rotation != 0.0 { ctx.rotate(by: CGFloat(rotation)) }
    if scaleX != 1.0 || scaleY != 1.0 { ctx.scaleBy(x: CGFloat(scaleX), y: CGFloat(scaleY)) }
    ctx.scaleBy(x: 1, y: -1)
    let localRect = CGRect(x: -rect.width * 0.5, y: -(rect.maxY - ay), width: rect.width, height: rect.height)
    ctx.clip(to: localRect, mask: sprite.image)
    ctx.setFillColor(color)
    ctx.fill(localRect)
    ctx.restoreGState()
}

// MARK: - Master Unified S1 + S2 + S3 Renderer (0.00s -> 8.40s)

class UnifiedS1ToS3Renderer {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let glyphs: [GlyphSprite]
    let wordBounds: CGRect
    let baselineOrigY: CGFloat
    let logoImg: CGImage

    // S1 Centered Hero Wordmark Geometry
    let s1Scale: CGFloat
    let s1OriginX: CGFloat
    let s1OriginY: CGFloat
    let s1BaselineY: CGFloat
    let s1LogoLeftX: CGFloat
    let s1LogoRightX: CGFloat

    let bgHex: UInt32 = 0xFDFDFD
    let inkRGB: (Double, Double, Double) = (10, 10, 12)
    let blueRGB: (Double, Double, Double) = (37, 99, 235)

    // ========================================================================
    // Unified Master Timeline (All timestamps in one place for easy tuning!)
    // ========================================================================

    // --- SCENE 1: Elastic Baseline String + Dot Bounce Entrance (0.00 -> 1.28s) ---
    let tLineIn          = 0.02
    let tDropStart       = 0.06
    let tTouch           = 0.23
    let tPeakBend        = 0.30
    let tSnapZero        = 0.345
    let tDotLand         = 0.72
    let tLineFade0       = 0.54   // Earlier baseline fade-out
    let tLineFade1       = 0.74

    // --- SCENE 2A: Left Glide + "Use it in your Agent" Pill Unfold (1.28 -> 2.74s) ---
    let tSlideStart      = 1.28
    let tSlideEnd        = 1.88
    let tPillStart       = 1.62
    let tPillEnd         = 2.18
    let tIcon1Pop        = 1.90
    let tIcon2Pop        = 2.02

    // --- SCENE 2B: Pure-MG Morph into Official Hero Layout (2.74 -> 4.74s) ---
    let tMorphToHero0    = 2.74
    let tMorphToHero1    = 3.30
    let tDarkSeedBirth   = 2.86   // Solid #18181B circle blooms where FigureLabs compressed
    let tDarkPillExpand0 = 3.02   // Circle springs open 88px -> 448px into "Enter FigureLabs Canvas →"
    let tDarkPillExpand1 = 3.48
    let tHeroHeadStart   = 2.96   // 4-word elastic pop: Your / AI / Scientific / Illustrator
    let tHeroSubStart    = 3.42
    let tHeroSubEnd      = 3.78

    // --- CONTINUOUS POINTER ENTRY & CLICK 1 ("Use it in your Agent") ---
    let tPtrEnter        = 4.08
    let tHeroHover       = 4.44
    let tPtrLand1        = 4.60
    let tHeroClick       = 4.74   // Exact seamless bridge between S2 and S3!

    // --- SCENE 3: Header Convergence Morph + Steady Circle Glide + Prompt Typing + Click ↑ (4.74 -> 8.40s) ---
    let tPrefixFade0     = 4.78   // "Your AI " fades softly -> leaving ONLY "Scientific Illustrator"
    let tPrefixFade1     = 5.06
    let tCenterSlide0    = 4.84   // "Scientific Illustrator" centers itself at x = 960
    let tCenterSlide1    = 5.22
    let tKineticMorph0   = 5.20   // "Scientific" + "Illustrator" streak horizontally into "FigureLabs"!
    let tKineticMorph1   = 5.64

    let tBoxExpand0      = 4.80   // Clicked white pill expands smoothly into 1140x162 minimalist composer
    let tBoxExpand1      = 5.38
    let tCircleCollapse0 = 4.80   // Left dark pill rounds into 62x62 circle & glides steadily right!
    let tCircleCollapse1 = 5.08
    let tCircleGlide0    = 5.02
    let tCircleGlide1    = 5.62

    let tTypeStart       = 5.64   // Snappy high-speed prompt typing
    let tTypeEnd         = 6.38
    let tPtrSweep0       = 6.32   // Poised black MG pointer glides up as typing finishes
    let tGenHover        = 6.58
    let tPtrSweep1       = 6.66
    let tGenClick        = 6.76   // Crisp click on ↑ -> quick spinner -> immediate burst into figure!

    // Composer settled geometry
    let compCx: Double = 960.0
    let compCy: Double = 600.0
    let compW: Double  = 1140.0
    let compH: Double  = 162.0
    let btnSize: Double = 62.0

    var upBtnCenterScreen: Vec2 {
        Vec2(x: compCx + compW * 0.5 - 30.0 - btnSize * 0.5, y: compCy)
    }

    init() {
        let ex = extractLogoGlyphs(from: "\(assetsDir)/logo.png")
        self.glyphs = ex.glyphs
        self.wordBounds = ex.wordBounds
        self.baselineOrigY = ex.baselineY
        self.logoImg = ex.fullLogo

        let targetWordW: CGFloat = 760.0
        self.s1Scale = targetWordW / wordBounds.width
        self.s1OriginX = CGFloat(W) * 0.5 - wordBounds.midX * s1Scale
        self.s1OriginY = CGFloat(H) * 0.5 - 114.0 * s1Scale
        self.s1BaselineY = s1OriginY + baselineOrigY * s1Scale
        self.s1LogoLeftX = s1OriginX + wordBounds.minX * s1Scale
        self.s1LogoRightX = s1OriginX + wordBounds.maxX * s1Scale
    }

    func s1Rect(for g: GlyphSprite) -> CGRect {
        CGRect(
            x: s1OriginX + g.origRect.minX * s1Scale,
            y: s1OriginY + g.origRect.minY * s1Scale,
            width: g.origRect.width * s1Scale,
            height: g.origRect.height * s1Scale
        )
    }

    func iStemLandingReaction(t: Double) -> (scaleX: Double, scaleY: Double, topDeltaY: Double) {
        let dt = t - tDotLand
        if dt <= 0 || dt >= 0.28 { return (1.0, 1.0, 0.0) }
        let u = dt / 0.28
        let compress = sin(u * 2.0 * .pi) * exp(-4.8 * u) * (1.0 - smoothstep(0.75, 1.0, u))
        let sy = 1.0 - compress * 0.075
        let sx = 1.0 + compress * 0.055
        let stemH = Double(s1Rect(for: glyphs[2]).height)
        return (sx, sy, (1.0 - sy) * stemH)
    }

    // ------------------------------------------------------------------------
    // PART 1: S1 Elastic Baseline Logo -> S2 Left Glide -> Zip into Dark Pill Seed (0.00 .. 2.91s)
    // ------------------------------------------------------------------------
    func drawS1AndS2Logo(_ ctx: CGContext, t: Double, sharedHeroRowY: Double) {
        let logoAlpha = 1.0 - smoothstep(tDarkSeedBirth - 0.03, tDarkSeedBirth + 0.04, t)
        if logoAlpha <= 0.002 { return }

        let slideP = easeInOutQuart(norm(t, tSlideStart, tSlideEnd))
        let zipP = easeInOutCubic(norm(t, tMorphToHero0, tDarkSeedBirth + 0.07))

        let baseCx = lerp(960.0, 628.0, slideP)
        let curCenterX = lerp(baseCx, 686.0, zipP)
        let curCenterY = sharedHeroRowY
        let curScaleX = lerp(1.0, 0.645, slideP) * lerp(1.0, 0.18, zipP)
        let curScaleY = lerp(1.0, 0.645, slideP) * lerp(1.0, 0.55, zipP)

        ctx.saveGState()
        ctx.setAlpha(CGFloat(logoAlpha))
        ctx.translateBy(x: CGFloat(curCenterX), y: CGFloat(curCenterY))
        ctx.scaleBy(x: CGFloat(curScaleX), y: CGFloat(curScaleY))
        ctx.translateBy(x: -960.0, y: -540.0)

        let dotSprite = glyphs[1]
        let dotFinal = s1Rect(for: dotSprite)
        let impactX = 960.0
        let stringY = Double(s1BaselineY) + 2.0
        let halfSpan = (Double(s1LogoRightX - s1LogoLeftX) + 52.0) * 0.5

        func stringDeflection(at time: Double) -> Double {
            if time <= tTouch { return 0.0 }
            if time < tPeakBend { return 26.0 * sin(norm(time, tTouch, tPeakBend) * .pi * 0.5) }
            let dt = time - tPeakBend
            if dt > 0.52 { return 0.0 }
            return 26.0 * cos(2.0 * .pi * 5.2 * dt) * exp(-7.2 * dt) * (1.0 - smoothstep(0.36, 0.52, dt))
        }
        func stringYAt(x: Double, centerDefl: Double) -> Double {
            let u = clamp((x - impactX) / halfSpan, -1.0, 1.0)
            return stringY + centerDefl * pow(cos(u * .pi * 0.5), 1.65)
        }
        let curDefl = stringDeflection(at: t)

        func dotCenter(at time: Double) -> Vec2 {
            let startY = stringY - 210.0
            let dotR = Double(dotFinal.height) * 0.5 * 1.28
            if time <= tDropStart { return Vec2(x: impactX, y: startY) }
            if time < tTouch { return Vec2(x: impactX, y: lerp(startY, stringY - dotR, easeInQuad(norm(time, tDropStart, tTouch)))) }
            if time < tSnapZero { return Vec2(x: impactX, y: stringY + stringDeflection(at: time) - dotR * 0.88) }
            if time < tDotLand {
                let ap = norm(time, tSnapZero, tDotLand)
                return Vec2(
                    x: lerp(impactX, Double(dotFinal.midX), easeInOutCubic(ap)),
                    y: lerp(stringY - dotR * 0.88, Double(dotFinal.midY), easeOutCubic(ap)) - 175.0 * sin(ap * .pi)
                )
            }
            let react = iStemLandingReaction(t: time)
            return Vec2(x: Double(dotFinal.midX), y: Double(dotFinal.midY) + react.topDeltaY * 1.05)
        }

        // Elastic baseline string (fades out cleanly at 0.54..0.74s)
        let lineDrawP = easeOutQuart(norm(t, tLineIn, 0.22))
        let lineFadeOut = 1.0 - easeInOutCubic(norm(t, tLineFade0, tLineFade1))
        if lineDrawP > 0.005 && lineFadeOut > 0.002 {
            let tension = clamp01(abs(curDefl) / 26.0)
            let curHalf = halfSpan * lineDrawP
            let path = CGMutablePath()
            for s in 0...48 {
                let x = lerp(impactX - curHalf, impactX + curHalf, Double(s) / 48.0)
                let y = stringYAt(x: x, centerDefl: curDefl)
                if s == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.saveGState()
            ctx.setStrokeColor(blendRGB((15, 23, 42), blueRGB, tension * 0.88, alpha: lerp(0.30, 0.72, tension) * lineFadeOut))
            ctx.setLineWidth(CGFloat(lerp(1.4, 2.2, tension))); ctx.setLineCap(.round)
            ctx.addPath(path); ctx.strokePath()
            ctx.restoreGState()
        }

        // Letters catapulted upward from baseline
        for idx in 0..<glyphs.count where idx != 1 {
            let baseR = s1Rect(for: glyphs[idx])
            let gStart = tSnapZero - 0.01 + (abs(Double(baseR.midX) - impactX) / 420.0) * 0.13
            if t < gStart { continue }
            let p = norm(t, gStart, gStart + 0.38)
            let sp = springOut(p, freq: 0.95, decay: 6.2)
            let alpha = easeOutCubic(norm(t, gStart, gStart + 0.10))
            let dy = CGFloat(lerp(76.0, 0.0, sp))
            var sx = 1.0, sy = 1.0
            if idx == 2 && t >= tDotLand { let r = iStemLandingReaction(t: t); sx = r.scaleX; sy = r.scaleY }
            let anchorY = (idx == 3) ? Double((s1BaselineY - baseR.minY) / baseR.height) : 1.0
            let r = baseR.offsetBy(dx: 0, dy: dy)

            if t < 0.96 {
                ctx.saveGState()
                let localClipY = stringYAt(x: Double(baseR.midX), centerDefl: curDefl)
                let clipBottom = (idx == 3) ? lerp(localClipY, Double(baseR.maxY + 6.0), easeOutQuart(norm(t, gStart + 0.18, gStart + 0.44))) : (localClipY + 1.0)
                ctx.clip(to: CGRect(x: 0, y: 0, width: CGFloat(W), height: CGFloat(clipBottom)))
                drawGlyph(ctx, glyphs[idx], rect: r, color: blendRGB(inkRGB, inkRGB, 0), alpha: alpha, anchorY: anchorY, scaleX: sx, scaleY: sy)
                ctx.restoreGState()
            } else {
                drawGlyph(ctx, glyphs[idx], rect: r, color: blendRGB(inkRGB, inkRGB, 0), alpha: 1.0, anchorY: anchorY, scaleX: sx, scaleY: sy)
            }
        }

        // Hero "i" dot
        if t >= tDropStart {
            let pos = dotCenter(at: t)
            let dotAlpha = easeOutCubic(norm(t, tDropStart, tDropStart + 0.06))
            var sx = 1.0, sy = 1.0, rot = 0.0
            if t >= tTouch && t < tSnapZero {
                let sq = clamp01(curDefl / 26.0); sx = 1.0 + sq * 0.24; sy = 1.0 - sq * 0.20
            } else if t < tDotLand {
                let dt = 0.002
                let vel = (dotCenter(at: min(tDotLand, t + dt)) - dotCenter(at: max(tDropStart, t - dt))) * (1.0 / (2.0 * dt))
                let stretch = 1.0 + clamp(vel.length / 3400.0, 0.0, 0.14)
                sx = stretch; sy = 1.0 / stretch; rot = atan2(vel.y, vel.x)
            } else {
                let r = iStemLandingReaction(t: t)
                sx = 1.0 + (r.scaleX - 1.0) * 1.4; sy = 1.0 + (r.scaleY - 1.0) * 1.4
            }
            let soloScale = t < tSnapZero ? 1.28 : (t < tDotLand ? lerp(1.28, 1.0, easeOutQuart(norm(t, tSnapZero, tDotLand - 0.04))) : 1.0)
            let blueMix = (t >= tTouch && t < tSnapZero + 0.14) ? clamp01(curDefl / 26.0) * 0.70 : 0.0
            let dw = dotFinal.width * CGFloat(soloScale), dh = dotFinal.height * CGFloat(soloScale)
            drawGlyph(ctx, dotSprite, rect: CGRect(x: CGFloat(pos.x) - dw * 0.5, y: CGFloat(pos.y) - dh * 0.5, width: dw, height: dh), color: blendRGB(inkRGB, blueRGB, blueMix), alpha: dotAlpha, anchorY: 0.5, scaleX: sx, scaleY: sy, rotation: rot)
        }

        ctx.restoreGState()
    }

    // ------------------------------------------------------------------------
    // PART 2: S2 Hero Headline (4-Word Elastic Pop -> S3 "Scientific Illustrator" Convergence into "FigureLabs"!)
    // ------------------------------------------------------------------------
    func drawUnifiedHeader(_ ctx: CGContext, t: Double) {
        if t < tHeroHeadStart { return }

        let headFont = makeFont("HelveticaNeue-Medium", size: 84)
        let tracking: CGFloat = -2.0

        // Phase A (2.96s -> 4.78s): 4-Word Elastic Pop ("Your" · "AI" · "Scientific" · "Illustrator") + Subtitle
        if t < tPrefixFade0 {
            let words = ["Your", "AI", "Scientific", "Illustrator"]
            let spaceW = measureText(" ", font: headFont, tracking: tracking)
            let wordWs = words.map { measureText($0, font: headFont, tracking: tracking) }
            let totalW = wordWs.reduce(0, +) + spaceW * CGFloat(words.count - 1)
            var cursorX = CGFloat(W) * 0.5 - totalW * 0.5
            let headY: CGFloat = 438.0

            for (wi, word) in words.enumerated() {
                let wWidth = wordWs[wi]
                let wStart = tHeroHeadStart + Double(wi) * 0.082
                if t >= wStart {
                    let wp = norm(t, wStart, wStart + 0.36)
                    let sp = springOut(wp, freq: 1.0, decay: 6.4)
                    let wa = easeOutCubic(norm(t, wStart, wStart + 0.08))
                    let dy = CGFloat(lerp(28.0, 0.0, sp))
                    let sc = CGFloat(lerp(0.80, 1.0, sp))
                    ctx.saveGState()
                    ctx.setAlpha(CGFloat(wa))
                    ctx.translateBy(x: cursorX + wWidth * 0.5, y: headY + dy)
                    ctx.scaleBy(x: sc, y: sc)
                    drawText(ctx, word, x: 0, centerY: 0, font: headFont, color: hex(0x18181B), align: .center, tracking: tracking)
                    ctx.restoreGState()
                }
                cursorX += wWidth + spaceW
            }

            return
        }

        // Phase B (t >= 4.78s): "Your AI " fades out -> "Scientific Illustrator" slides to center -> 1D Kinetic Streak Morphs into "FigureLabs"!
        let prefixStr = "Your AI "
        let word1Str  = "Scientific"
        let word2Str  = "Illustrator"
        let coreStr   = word1Str + " " + word2Str
        let fullStr   = prefixStr + coreStr

        let fullW   = measureText(fullStr, font: headFont, tracking: tracking)
        let prefixW = measureText(prefixStr, font: headFont, tracking: tracking)
        let word1W  = measureText(word1Str, font: headFont, tracking: tracking)
        let spaceW  = measureText(" ", font: headFont, tracking: tracking)
        let word2W  = measureText(word2Str, font: headFont, tracking: tracking)
        let coreW   = word1W + spaceW + word2W

        let fullLeftX = CGFloat(W) * 0.5 - fullW * 0.5
        let initCoreCenterX = fullLeftX + prefixW + coreW * 0.5

        let prefixA = 1.0 - easeInOutCubic(norm(t, tPrefixFade0, tPrefixFade1))
        if prefixA > 0.003 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(prefixA))
            drawText(ctx, prefixStr, x: fullLeftX - CGFloat(18.0 * (1.0 - prefixA)), centerY: 438.0, font: headFont, color: hex(0x18181B), align: .left, tracking: tracking)
            ctx.restoreGState()
        }

        let centerP = easeInOutQuart(norm(t, tCenterSlide0, tCenterSlide1))
        let curCenterX = lerp(Double(initCoreCenterX), 960.0, centerP)
        let curCenterY = lerp(438.0, 420.0, easeInOutQuart(norm(t, tCenterSlide0, tKineticMorph1)))

        let logoTargetW: CGFloat = 452.0
        let logoTargetH: CGFloat = logoTargetW * CGFloat(logoImg.height) / CGFloat(logoImg.width)

        if t <= tKineticMorph0 {
            drawText(ctx, coreStr, x: CGFloat(curCenterX), centerY: CGFloat(curCenterY), font: headFont, color: hex(0x18181B), align: .center, tracking: tracking)
        } else if t >= tKineticMorph1 {
            let settle = easeOutBackSoft(norm(t, tKineticMorph1, tKineticMorph1 + 0.16), overshoot: 0.55)
            let microSc = CGFloat(lerp(0.985, 1.0, settle))
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(W) * 0.5, y: CGFloat(curCenterY))
            ctx.scaleBy(x: microSc, y: microSc)
            drawImageFlipped(ctx, logoImg, in: CGRect(x: -logoTargetW * 0.5, y: -logoTargetH * 0.5, width: logoTargetW, height: logoTargetH), alpha: 1.0)
            ctx.restoreGState()
        } else {
            let rawM = norm(t, tKineticMorph0, tKineticMorph1)
            let m = easeInOutQuart(rawM)
            let velBell = sin(rawM * .pi)

            let splitFrac: CGFloat = 567.0 / 1024.0
            let figTargetW = logoTargetW * splitFrac
            let labsTargetW = logoTargetW * (1.0 - splitFrac)

            let bufW = 1040, bufH = 190
            let midX = CGFloat(bufW) * 0.5, midY = CGFloat(bufH) * 0.5

            let w1StartCx = -coreW * 0.5 + word1W * 0.5
            let w1EndCx   = -logoTargetW * 0.5 + figTargetW * 0.5
            let w2StartCx = -coreW * 0.5 + word1W + spaceW + word2W * 0.5
            let w2EndCx   = -logoTargetW * 0.5 + figTargetW + labsTargetW * 0.5

            let curLeftCx  = CGFloat(lerp(Double(w1StartCx), Double(w1EndCx), m))
            let curRightCx = CGFloat(lerp(Double(w2StartCx), Double(w2EndCx), m))
            let curLeftW   = CGFloat(lerp(Double(word1W), Double(figTargetW * 0.92), m))
            let curRightW  = CGFloat(lerp(Double(word2W), Double(labsTargetW * 0.92), m))

            let outAlpha = 1.0 - smoothstep(0.32, 0.68, m)
            let inAlpha  = smoothstep(0.28, 0.66, m)

            let offCtx = CGContext(data: nil, width: bufW, height: bufH, bitsPerComponent: 8, bytesPerRow: bufW * 4, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            offCtx.translateBy(x: 0, y: CGFloat(bufH))
            offCtx.scaleBy(x: 1, y: -1)

            if outAlpha > 0.005 {
                offCtx.saveGState()
                offCtx.setAlpha(CGFloat(outAlpha))
                offCtx.saveGState()
                offCtx.translateBy(x: midX + curLeftCx, y: midY)
                offCtx.scaleBy(x: curLeftW / word1W, y: CGFloat(lerp(1.0, 0.94, m)))
                drawText(offCtx, word1Str, x: 0, centerY: 0, font: headFont, color: hex(0x141417), align: .center, tracking: tracking)
                offCtx.restoreGState()

                offCtx.saveGState()
                offCtx.translateBy(x: midX + curRightCx, y: midY)
                offCtx.scaleBy(x: curRightW / word2W, y: CGFloat(lerp(1.0, 0.94, m)))
                drawText(offCtx, word2Str, x: 0, centerY: 0, font: headFont, color: hex(0x141417), align: .center, tracking: tracking)
                offCtx.restoreGState()
                offCtx.restoreGState()
            }

            if inAlpha > 0.005 {
                let logoSpreadScaleX = CGFloat(lerp(1.36, 1.0, m))
                let logoHalfGap = CGFloat(lerp(18.0, 0.0, m))
                let leftLogoW = logoTargetW * logoSpreadScaleX

                offCtx.saveGState()
                offCtx.clip(to: CGRect(x: 0, y: 0, width: midX - logoHalfGap * 0.2 + (figTargetW - logoTargetW * 0.5) * logoSpreadScaleX + 2.0, height: CGFloat(bufH)))
                drawImageFlipped(offCtx, logoImg, in: CGRect(x: midX - logoHalfGap - leftLogoW * 0.5, y: midY - logoTargetH * 0.5, width: leftLogoW, height: logoTargetH), alpha: CGFloat(inAlpha))
                offCtx.restoreGState()

                offCtx.saveGState()
                let splitX = midX + logoHalfGap - leftLogoW * 0.5 + leftLogoW * splitFrac
                offCtx.clip(to: CGRect(x: splitX - 1.0, y: 0, width: CGFloat(bufW) - splitX + 1.0, height: CGFloat(bufH)))
                drawImageFlipped(offCtx, logoImg, in: CGRect(x: midX + logoHalfGap - leftLogoW * 0.5, y: midY - logoTargetH * 0.5, width: leftLogoW, height: logoTargetH), alpha: CGFloat(inAlpha))
                offCtx.restoreGState()
            }

            let streakImg = horizontalMotionBlurRGBA(offCtx.makeImage()!, radiusX: 11.5 * pow(velBell, 1.25))
            drawImageFlipped(ctx, streakImg, in: CGRect(x: CGFloat(curCenterX) - CGFloat(bufW) * 0.5, y: CGFloat(curCenterY) - CGFloat(bufH) * 0.5, width: CGFloat(bufW), height: CGFloat(bufH)), alpha: 1.0)
        }
    }

    // ------------------------------------------------------------------------
    // PART 3: Continuous White Surface ("Use it in your Agent" Pill -> Minimalist Composer Box!)
    // ------------------------------------------------------------------------
    func drawUnifiedWhitePillAndComposer(_ ctx: CGContext, t: Double, sharedHeroRowY: Double) {
        if t < tPillStart { return }

        let pillInP = easeOutQuart(norm(t, tPillStart, tPillEnd))
        let pillAlpha = easeOutCubic(norm(t, tPillStart, tPillStart + 0.20))
        let toHeroP = easeInOutQuart(norm(t, tMorphToHero0, tMorphToHero1))
        let toCompP = easeInOutQuart(norm(t, tBoxExpand0, tBoxExpand1))

        // Geometry smoothly evolves through all 3 stages: Beat 2 right -> Hero right CTA -> S3 Center Composer!
        let b2Cx = 1236.0 + lerp(-24.0, 0.0, pillInP)
        let heroCx = lerp(b2Cx, 1202.0, toHeroP)
        let curCx = CGFloat(lerp(heroCx, compCx, toCompP))

        let hoverIn = easeOutCubic(norm(t, tHeroHover, tHeroHover + 0.16)) * (1.0 - toCompP)
        let heroCy = sharedHeroRowY - 3.0 * hoverIn
        let curCy = CGFloat(lerp(heroCy, compCy, toCompP))

        let heroW = lerp(536.0, 512.0, toHeroP)
        let heroH = lerp(92.0,  88.0,  toHeroP)
        let curW  = CGFloat(lerp(heroW, compW, toCompP))
        let curH  = CGFloat(lerp(heroH, compH, toCompP))
        let curR  = CGFloat(lerp(Double(curH) * 0.5, 38.0, toCompP))

        let pressSc = crispPressScale(t: t, clickTime: tHeroClick, duration: 0.20, depth: 0.04)

        ctx.saveGState()
        ctx.setAlpha(CGFloat(pillAlpha))
        if t < tMorphToHero0 {
            ctx.clip(to: CGRect(x: 924.0, y: 0, width: CGFloat(W) - 924.0, height: CGFloat(H)))
        }
        if pressSc != 1.0 {
            ctx.translateBy(x: curCx, y: curCy)
            ctx.scaleBy(x: CGFloat(pressSc), y: CGFloat(pressSc))
            ctx.translateBy(x: -curCx, y: -curCy)
        }

        let boxRect = CGRect(x: curCx - curW * 0.5, y: curCy - curH * 0.5, width: curW, height: curH)
        let cardPath = roundedRectPath(boxRect, radius: curR)

        // Smooth continuous elevation shadow
        ctx.saveGState()
        let shAlpha = lerp(lerp(0.055, 0.12, hoverIn), 0.10, toCompP)
        let shBlur  = CGFloat(lerp(lerp(18.0, 26.0, hoverIn), 46.0, toCompP))
        let shDy    = CGFloat(lerp(lerp(-6.0, -10.0, hoverIn), -20.0, toCompP))
        ctx.setShadow(offset: CGSize(width: 0, height: shDy), blur: shBlur, color: rgba(15, 23, 42, shAlpha))
        ctx.addPath(cardPath)
        ctx.setFillColor(hex(0xFFFFFF))
        ctx.fillPath()
        ctx.restoreGState()

        // Subtle Beat 2 glass sheen sweep (2.16..2.66s)
        if t >= 2.16 && t <= 2.66 {
            let sheenP = norm(t, 2.16, 2.66)
            ctx.saveGState()
            ctx.addPath(cardPath); ctx.clip()
            let sx = lerp(Double(boxRect.minX) - 140.0, Double(boxRect.maxX) + 140.0, easeInOutCubic(sheenP))
            let bandW: CGFloat = 110
            let band = CGMutablePath()
            band.move(to: CGPoint(x: CGFloat(sx) - bandW * 0.5, y: boxRect.minY - 10))
            band.addLine(to: CGPoint(x: CGFloat(sx) + bandW * 0.5, y: boxRect.minY - 10))
            band.addLine(to: CGPoint(x: CGFloat(sx) + bandW * 0.15, y: boxRect.maxY + 10))
            band.addLine(to: CGPoint(x: CGFloat(sx) - bandW * 0.85, y: boxRect.maxY + 10))
            band.closeSubpath()
            ctx.addPath(band)
            ctx.setFillColor(rgba(226, 236, 255, sin(sheenP * .pi) * 0.50))
            ctx.fillPath()
            ctx.restoreGState()
        }

        // Crisp hairline border (darkens subtly on Hero hover, relaxes smoothly into #E2E8F0 composer border)
        let hoverBorderMix = hoverIn * (1.0 - easeOutCubic(norm(t, tBoxExpand0, tBoxExpand0 + 0.36)))
        ctx.addPath(cardPath)
        ctx.setStrokeColor(blendRGB((203, 213, 225), (39, 39, 42), hoverBorderMix))
        ctx.setLineWidth(CGFloat(lerp(1.75, 2.05, hoverBorderMix)))
        ctx.strokePath()

        // Interior clipped contents
        ctx.saveGState()
        ctx.addPath(cardPath)
        ctx.clip()

        // A. "Use it in your Agent [OpenAI] [Claude]" (visible until tBoxExpand0 + 0.16s)
        let pillLabelA = 1.0 - easeOutCubic(norm(t, tBoxExpand0, tBoxExpand0 + 0.16))
        if pillLabelA > 0.004 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(pillLabelA))
            ctx.translateBy(x: curCx, y: curCy)

            let scaleF = CGFloat(lerp(92.0, 88.0, toHeroP) / 88.0)
            let font = makeFont("HelveticaNeue", size: 27.5 * scaleF)
            let labelText = "Use it in your Agent"
            let labelW = measureText(labelText, font: font, tracking: -0.3)
            let iconR = 17.5 * scaleF
            let gap1 = 22.0 * scaleF, gap2 = 14.0 * scaleF
            let startX = -(labelW + gap1 + iconR * 2 + gap2 + iconR * 2) * 0.5

            drawText(ctx, labelText, x: startX, centerY: 0.5 * scaleF, font: font, color: hex(0x18181B), align: .left, tracking: -0.3)

            let ic1Scale = springOut(norm(t, tIcon1Pop, tIcon1Pop + 0.34), freq: 1.0, decay: 6.2)
            let ic2Scale = springOut(norm(t, tIcon2Pop, tIcon2Pop + 0.34), freq: 1.0, decay: 6.2)
            let hoverPerk = 1.0 + 0.06 * hoverIn

            let ic1X = startX + labelW + gap1 + iconR
            if ic1Scale > 0.01 {
                ctx.saveGState()
                ctx.translateBy(x: ic1X, y: 0)
                let s1 = CGFloat(ic1Scale * hoverPerk)
                ctx.scaleBy(x: s1, y: s1)
                ctx.rotate(by: CGFloat(lerp(-0.35, 0.0, clamp01(ic1Scale))))
                drawOpenAIIconRefined(ctx, center: .zero, radius: iconR, color: hex(0x18181B))
                ctx.restoreGState()
            }

            let ic2X = ic1X + iconR * 2 + gap2
            if ic2Scale > 0.01 {
                ctx.saveGState()
                ctx.translateBy(x: ic2X, y: 0)
                let s2 = CGFloat(ic2Scale * hoverPerk)
                ctx.scaleBy(x: s2, y: s2)
                ctx.rotate(by: CGFloat(lerp(-0.42, 0.0, clamp01(ic2Scale))))
                drawClaudeIconRefined(ctx, center: .zero, radius: iconR * 1.02)
                ctx.restoreGState()
            }
            ctx.restoreGState()
        }

        // B. Minimalist Prompt Text Area (appears once the steady black circle reaches its right slot!)
        let textA = easeOutCubic(norm(t, tCircleGlide1 - 0.06, tTypeStart + 0.04))
        if textA > 0.004 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(textA))
            let promptX = boxRect.minX + 42.0
            let promptY = boxRect.midY
            let pFont = makeFont("HelveticaNeue", size: 24.5)

            if t < tTypeStart {
                ctx.setFillColor(hex(0x18181B, alpha: 0.85))
                ctx.fill(CGRect(x: promptX, y: promptY - 17, width: 2.6, height: 34))
            } else {
                let typeP = clamp01(norm(t, tTypeStart, tTypeEnd))
                let charCount = min(PROMPT_TEXT.count, Int(floor(typeP * Double(PROMPT_TEXT.count) + 0.001)))
                let shown = String(PROMPT_TEXT.prefix(charCount))
                drawText(ctx, shown, x: promptX, centerY: promptY, font: pFont, color: hex(0x18181B), align: .left, tracking: -0.45)
                let tw = measureText(shown, font: pFont, tracking: -0.45)

                let caretVis = 1.0 - easeOutCubic(norm(t, tGenClick, tGenClick + 0.10))
                if caretVis > 0.02 {
                    let blink = (t < tTypeEnd) ? 1.0 : (0.5 + 0.5 * sin((t - tTypeEnd) * 8.0))
                    ctx.setFillColor(hex(0x18181B, alpha: blink * caretVis))
                    ctx.fill(CGRect(x: promptX + tw + 4, y: promptY - 17, width: 2.8, height: 34))
                }
            }
            ctx.restoreGState()
        }

        ctx.restoreGState()
        ctx.restoreGState()
    }

    // ------------------------------------------------------------------------
    // PART 4: Continuous Solid Black Shape:
    //   Births at 2.86s as 88x88 seed -> Expands to 448x88 "Enter FigureLabs Canvas →" ->
    //   Rounds into 62x62 circle at 4.80s & glides steadily right into ↑ Generate Button!
    // ------------------------------------------------------------------------
    func drawUnifiedDarkPillAndUpButton(_ ctx: CGContext, t: Double, sharedHeroRowY: Double) {
        if t < tDarkSeedBirth { return }

        let birthP    = springOut(norm(t, tDarkSeedBirth, tDarkSeedBirth + 0.22), freq: 0.9, decay: 6.5)
        let expandP   = springOut(norm(t, tDarkPillExpand0, tDarkPillExpand1), freq: 0.85, decay: 6.6)
        let collapseP = easeInOutQuart(norm(t, tCircleCollapse0, tCircleCollapse1))
        let glideP    = easeInOutQuart(norm(t, tCircleGlide0, tCircleGlide1))
        let syncBoxY  = easeInOutQuart(norm(t, tBoxExpand0, tBoxExpand1))

        let heroW = lerp(88.0, 448.0, expandP)
        let curW  = CGFloat(lerp(heroW, btnSize, collapseP))
        let curH  = CGFloat(lerp(88.0,  btnSize, collapseP))
        let curCx = CGFloat(lerp(686.0, upBtnCenterScreen.x, glideP))
        let curCy = CGFloat(lerp(sharedHeroRowY, compCy, syncBoxY))

        let hoverP  = easeOutCubic(norm(t, tGenHover, tGenHover + 0.14))
        let clickSc = crispPressScale(t: t, clickTime: tGenClick, duration: 0.22, depth: 0.10)
        let totalSc = birthP * (1.0 + 0.05 * hoverP) * clickSc
        if totalSc <= 0.01 { return }

        ctx.saveGState()
        ctx.translateBy(x: curCx, y: curCy)
        ctx.scaleBy(x: CGFloat(totalSc), y: CGFloat(totalSc))

        let w = max(curH, curW)
        let locRect = CGRect(x: -w * 0.5, y: -curH * 0.5, width: w, height: curH)
        let path = roundedRectPath(locRect, radius: curH * 0.5)

        if hoverP > 0.02 {
            let ringR = curH * 0.5 + 5.5
            ctx.setStrokeColor(rgba(24, 24, 27, 0.16 * hoverP))
            ctx.setLineWidth(2.5)
            ctx.strokeEllipse(in: CGRect(x: -ringR, y: -ringR, width: ringR * 2, height: ringR * 2))
        }

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: rgba(15, 23, 42, 0.15))
        ctx.addPath(path)
        ctx.setFillColor(hex(0x18181B))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        // A. "Enter FigureLabs Canvas →" (visible during Hero stage)
        let canvasTextIn  = easeOutCubic(norm(t, tDarkPillExpand0 + 0.10, tDarkPillExpand0 + 0.30))
        let canvasTextOut = 1.0 - easeOutCubic(norm(t, tCircleCollapse0, tCircleCollapse0 + 0.16))
        let canvasAlpha   = canvasTextIn * canvasTextOut
        if canvasAlpha > 0.005 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(canvasAlpha))
            let font = makeFont("HelveticaNeue", size: 26.5)
            let label = "Enter FigureLabs Canvas"
            let tw = measureText(label, font: font, tracking: -0.2)
            let arrowLen: CGFloat = 20.0, gap: CGFloat = 18.0
            let sx = -(tw + gap + arrowLen) * 0.5
            let textSlide = CGFloat(lerp(-14.0, 0.0, easeOutQuart(canvasTextIn)))
            let arrowNudge = CGFloat(lerp(-10.0, 0.0, springOut(norm(t, tDarkPillExpand0 + 0.18, tDarkPillExpand1 + 0.08), freq: 1.0, decay: 6.5)))

            drawText(ctx, label, x: sx + textSlide, centerY: 0.5, font: font, color: rgba(255, 255, 255, 0.96), align: .left, tracking: -0.2)
            drawRightArrow(ctx, center: CGPoint(x: sx + tw + gap + arrowLen * 0.5 + arrowNudge, y: 0.5), length: arrowLen, color: rgba(255, 255, 255, 0.96), lineWidth: 2.3)
            ctx.restoreGState()
        }

        // B. Crisp White ↑ Arrow -> Launches upward on click -> Sleek rotating spinner!
        if t >= tCircleGlide1 - 0.16 {
            let arrowIn = easeOutBackSoft(norm(t, tCircleGlide1 - 0.16, tCircleGlide1 + 0.12), overshoot: 0.65)
            let arrowInA = easeOutCubic(norm(t, tCircleGlide1 - 0.16, tCircleGlide1))
            let arrowLaunch = easeInCubic(norm(t, tGenClick, tGenClick + 0.20))

            if arrowLaunch < 0.99 {
                let dy = CGFloat(lerp(18.0, 0.0, arrowIn) - 42.0 * arrowLaunch)
                drawUpArrow(ctx, center: CGPoint(x: 0, y: dy), length: 22.0, color: rgba(255, 255, 255, 0.98 * arrowInA * (1.0 - arrowLaunch)), lineWidth: 3.0)
            }

            let spinFade = easeOutCubic(norm(t, tGenClick + 0.12, tGenClick + 0.28))
            if spinFade > 0.01 {
                let spinAngle = CGFloat((t - tGenClick) * 8.4)
                let spR: CGFloat = 11.5
                ctx.setStrokeColor(rgba(255, 255, 255, 0.28 * spinFade)); ctx.setLineWidth(2.8)
                ctx.strokeEllipse(in: CGRect(x: -spR, y: -spR, width: spR * 2, height: spR * 2))
                ctx.setStrokeColor(rgba(255, 255, 255, 0.98 * spinFade)); ctx.setLineCap(.round)
                let arc = CGMutablePath()
                arc.addArc(center: .zero, radius: spR, startAngle: spinAngle, endAngle: spinAngle + .pi * 1.15, clockwise: false)
                ctx.addPath(arc); ctx.strokePath()
            }
        }

        ctx.restoreGState()
        ctx.restoreGState()
    }

    // ------------------------------------------------------------------------
    // PART 5: Continuous Poised Large Black MG Pointer (4.08s -> 8.40s)
    // ------------------------------------------------------------------------
    func pointerPosition(at time: Double) -> Vec2 {
        let pEnter     = Vec2(x: 1620, y: 880)
        let pHeroClick = Vec2(x: 1392, y: 646)
        let pPoised    = Vec2(x: 1390, y: 758)
        let pUpTarget  = Vec2(x: upBtnCenterScreen.x + 8.0, y: upBtnCenterScreen.y + 8.0)

        if time < tPtrLand1 {
            return arcPoint(pEnter, pHeroClick, bend: 0.12, t: easeOutQuint(norm(time, tPtrEnter, tPtrLand1)))
        } else if time < tHeroClick + 0.12 {
            return pHeroClick
        } else if time < tHeroClick + 0.74 {
            return arcPoint(pHeroClick, pPoised, bend: -0.08, t: easeInOutQuart(norm(time, tHeroClick + 0.12, tHeroClick + 0.74)))
        } else if time < tPtrSweep0 {
            return pPoised
        } else if time < tPtrSweep1 {
            return arcPoint(pPoised, pUpTarget, bend: 0.14, t: easeInOutQuart(norm(time, tPtrSweep0, tPtrSweep1)))
        } else {
            return pUpTarget
        }
    }

    // ------------------------------------------------------------------------
    // MASTER FRAME COMPOSITOR
    // ------------------------------------------------------------------------
    func drawFrame(into ctx: CGContext, time t: Double) {
        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(H))
        ctx.scaleBy(x: 1, y: -1)

        // Official FigureLabs #FDFDFD canvas throughout
        ctx.setFillColor(hex(bgHex))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

        let sharedHeroRowY = lerp(540.0, 630.0, easeInOutQuart(norm(t, tMorphToHero0, tMorphToHero1)))

        // 1. S1 & S2 FigureLabs Wordmark
        drawS1AndS2Logo(ctx, t: t, sharedHeroRowY: sharedHeroRowY)

        // 2. Beat 2 Hairline Vertical Divider (1.50s -> 2.92s)
        let divH = easeOutQuart(norm(t, 1.50, 1.88)) * (1.0 - easeInOutCubic(norm(t, tMorphToHero0, tMorphToHero0 + 0.18)))
        if divH > 0.01 {
            let halfH: CGFloat = 29.0 * CGFloat(divH)
            ctx.saveGState()
            ctx.setStrokeColor(hex(0xCBD5E1, alpha: 0.70)); ctx.setLineWidth(1.5); ctx.setLineCap(.round)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 922.0, y: 540.0 - halfH))
            ctx.addLine(to: CGPoint(x: 922.0, y: 540.0 + halfH))
            ctx.strokePath()
            ctx.restoreGState()
        }

        // 3. Unified Header (Hero 4-Word Elastic Pop -> "Scientific Illustrator" Convergence into "FigureLabs"!)
        drawUnifiedHeader(ctx, t: t)

        // 4. Unified White Pill -> Minimalist Composer Box
        drawUnifiedWhitePillAndComposer(ctx, t: t, sharedHeroRowY: sharedHeroRowY)

        // 5. Unified Solid Black Pill -> Steady 62x62 Circle Glide -> Circular ↑ Generate Button
        drawUnifiedDarkPillAndUpButton(ctx, t: t, sharedHeroRowY: sharedHeroRowY)

        // 6. Continuous Poised Large Jet-Black MG Pointer
        if t >= tPtrEnter {
            let pAlpha = easeOutCubic(norm(t, tPtrEnter, tPtrEnter + 0.14))
            let pos = pointerPosition(at: t)
            let dt = 0.006
            let vel = (pointerPosition(at: min(TOTAL_DURATION, t + dt)) - pointerPosition(at: max(tPtrEnter, t - dt))) * (1.0 / (2.0 * dt))
            let subtleTilt = clamp(vel.x / 4200.0, -0.06, 0.06)

            let sc1 = crispPressScale(t: t, clickTime: tHeroClick, duration: 0.20, depth: 0.12)
            let sc2 = crispPressScale(t: t, clickTime: tGenClick,  duration: 0.20, depth: 0.12)

            var ripP = 0.0
            var ripC: Vec2? = nil
            if t >= tHeroClick && t < tHeroClick + 0.42 {
                ripP = norm(t, tHeroClick, tHeroClick + 0.42)
                ripC = Vec2(x: 1392, y: 646)
            } else if t >= tGenClick && t < tGenClick + 0.44 {
                ripP = norm(t, tGenClick, tGenClick + 0.44)
                ripC = Vec2(x: upBtnCenterScreen.x + 8.0, y: upBtnCenterScreen.y + 8.0)
            }

            drawPoisedBlackMGPointer(ctx, pos: pos, alpha: pAlpha, scale: sc1 * sc2, gentleTiltRad: subtleTilt, rippleProgress: ripP, rippleCenter: ripC)
        }

        ctx.restoreGState()
    }
}

// MARK: - Unified Stereo Acoustic Micro-SFX (44.1 kHz)

func synthesizeUnifiedAudio() -> [Int16] {
    let sr = 44100.0
    let totalFrames = Int(ceil(TOTAL_DURATION * sr))
    var left  = [Double](repeating: 0.0, count: totalFrames)
    var right = [Double](repeating: 0.0, count: totalFrames)

    func addTone(at startSec: Double, dur: Double, f0: Double, f1: Double, gain: Double, pan: Double = 0.0, h2: Double = 0.16, h3: Double = 0.03, decay: Double = 7.5) {
        let s0 = Int(startSec * sr), n = Int(dur * sr)
        var phase = 0.0
        for i in 0..<n {
            let idx = s0 + i
            if idx < 0 || idx >= totalFrames { continue }
            let u = Double(i) / Double(n)
            phase += 2.0 * .pi * lerp(f0, f1, easeOutCubic(u)) / sr
            let env = sin(min(1.0, u * 26.0) * .pi * 0.5) * exp(-u * decay)
            let sig = (sin(phase) + h2 * sin(phase * 2.0) + h3 * sin(phase * 3.0)) * env * gain
            left[idx]  += sig * (1.0 - max(0.0, pan))
            right[idx] += sig * (1.0 + min(0.0, pan))
        }
    }

    func addAir(at startSec: Double, dur: Double, gain: Double, pan: Double = 0.0) {
        let s0 = Int(startSec * sr), n = Int(dur * sr)
        var sL = 0.0, sR = 0.0
        var seed: UInt64 = UInt64(max(1, Int(startSec * 10000))) &* 0x9E3779B97F4A7C15
        func noise() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return (Double(seed >> 33) / Double(UInt32.max)) * 2.0 - 1.0
        }
        for i in 0..<n {
            let idx = s0 + i
            if idx < 0 || idx >= totalFrames { continue }
            let u = Double(i) / Double(n)
            let env = sin(u * .pi) * sin(u * .pi) * gain
            let c = lerp(0.045, 0.16, sin(u * .pi))
            sL += c * (noise() - sL); sR += c * (noise() - sR)
            left[idx]  += sL * env * (1.0 - max(0.0, pan))
            right[idx] += sR * env * (1.0 + min(0.0, pan))
        }
    }

    // S1: Elastic baseline guitar-string pluck + i-dot landing
    addAir(at: 0.03, dur: 0.20, gain: 0.07)
    addTone(at: 0.23, dur: 0.11, f0: 260, f1: 185, gain: 0.14, pan: 0.0, h2: 0.24, decay: 7.0)
    addTone(at: 0.30, dur: 0.52, f0: 146.83, f1: 146.83, gain: 0.16, pan: 0.0,   h2: 0.32, h3: 0.14, decay: 4.8)
    addTone(at: 0.30, dur: 0.44, f0: 293.66, f1: 298.00, gain: 0.14, pan: -0.10, h2: 0.24, h3: 0.10, decay: 5.5)
    addTone(at: 0.31, dur: 0.38, f0: 440.00, f1: 440.00, gain: 0.08, pan: 0.12,  h2: 0.16, decay: 6.0)
    addAir(at: 0.32, dur: 0.36, gain: 0.10)
    addTone(at: 0.72, dur: 0.09, f0: 220, f1: 125, gain: 0.13, pan: -0.30, h2: 0.08, decay: 11.0)
    addTone(at: 0.72, dur: 0.44, f0: 1174.66, f1: 1174.66, gain: 0.13, pan: -0.25, h2: 0.14, decay: 5.5)

    // S2A: Smooth left glide + pill unfold + icon pops
    addAir(at: 1.30, dur: 0.54, gain: 0.09, pan: 0.12)
    addTone(at: 1.62, dur: 0.42, f0: 329.63, f1: 329.63, gain: 0.07, pan: 0.18, h2: 0.10, decay: 5.5)
    addTone(at: 1.90, dur: 0.24, f0: 880.00, f1: 910.00, gain: 0.10, pan: 0.26, h2: 0.12, decay: 8.5)
    addTone(at: 2.02, dur: 0.28, f0: 1174.66, f1: 1210.0, gain: 0.10, pan: 0.34, h2: 0.12, decay: 8.0)

    // S2B: Pure-MG Hero morph + 4-word elastic rhythm
    addAir(at: 2.76, dur: 0.42, gain: 0.09)
    addTone(at: 2.86, dur: 0.14, f0: 360, f1: 520, gain: 0.11, pan: -0.22, h2: 0.14, decay: 10.0)
    addTone(at: 3.02, dur: 0.34, f0: 293.66, f1: 329.63, gain: 0.10, pan: -0.18, h2: 0.16, decay: 6.5)
    addTone(at: 2.96, dur: 0.20, f0: 587.33, f1: 587.33, gain: 0.055, pan: -0.22, h2: 0.10, decay: 9.0)
    addTone(at: 3.04, dur: 0.20, f0: 659.25, f1: 659.25, gain: 0.055, pan: -0.08, h2: 0.10, decay: 9.0)
    addTone(at: 3.12, dur: 0.22, f0: 783.99, f1: 783.99, gain: 0.060, pan:  0.08, h2: 0.10, decay: 8.5)
    addTone(at: 3.20, dur: 0.36, f0: 880.00, f1: 880.00, gain: 0.068, pan:  0.22, h2: 0.12, decay: 6.5)

    // Bridge Click 1 (4.74s) + S3 Convergence Morph + Steady Circle Glide
    addTone(at: 4.44, dur: 0.08, f0: 760, f1: 920, gain: 0.04, pan: 0.22, h2: 0.06, decay: 12.0)
    addTone(at: 4.74, dur: 0.07, f0: 960, f1: 310, gain: 0.19, pan: 0.20, h2: 0.12, decay: 15.0)
    addTone(at: 4.74, dur: 0.36, f0: 880, f1: 880, gain: 0.08, pan: 0.18, h2: 0.10, decay: 6.5)
    addAir(at: 4.86, dur: 0.72, gain: 0.10)
    addTone(at: 5.20, dur: 0.48, f0: 329.63, f1: 440.00, gain: 0.085, pan: 0.0, h2: 0.12, decay: 5.5)
    addTone(at: 5.56, dur: 0.24, f0: 880.00, f1: 880.00, gain: 0.075, pan: 0.22, h2: 0.10, decay: 8.5)

    // S3 Prompt Keystrokes (5.64s -> 6.38s)
    for k in 0..<18 {
        let kt = lerp(5.64, 6.36, Double(k) / 17.0)
        let pitch = 680.0 + Double((k * 107) % 190)
        addTone(at: kt, dur: 0.026, f0: pitch, f1: pitch * 0.55, gain: 0.040, pan: lerp(-0.22, 0.20, Double(k)/17.0), h2: 0.08, decay: 22.0)
    }

    // S3 Click 2 on ↑ (6.76s)
    addTone(at: 6.58, dur: 0.07, f0: 780, f1: 940, gain: 0.04, pan: 0.24, h2: 0.06, decay: 12.0)
    addTone(at: 6.76, dur: 0.08, f0: 1020, f1: 310, gain: 0.20, pan: 0.24, h2: 0.12, decay: 15.0)
    addTone(at: 6.76, dur: 0.36, f0: 587.33,  f1: 587.33,  gain: 0.09, pan: -0.10, h2: 0.12, decay: 5.2)
    addTone(at: 6.78, dur: 0.36, f0: 880.00,  f1: 880.00,  gain: 0.09, pan:  0.14, h2: 0.10, decay: 5.2)
    addTone(at: 6.80, dur: 0.36, f0: 1174.66, f1: 1174.66, gain: 0.08, pan:  0.22, h2: 0.10, decay: 5.0)

    var interleaved = [Int16](repeating: 0, count: totalFrames * 2)
    for i in 0..<totalFrames {
        let l = tanh(left[i] * 1.15)
        let r = tanh(right[i] * 1.15)
        interleaved[i * 2 + 0] = Int16(max(-32767.0, min(32767.0, l * 32767.0)))
        interleaved[i * 2 + 1] = Int16(max(-32767.0, min(32767.0, r * 32767.0)))
    }
    return interleaved
}

// MARK: - Preview Contact Sheet & MP4 Export

func savePreview(renderer: UnifiedS1ToS3Renderer) {
    let times: [Double] = [
        0.30, 0.86, 2.08, 2.94,
        3.18, 3.85, 4.62, 4.76,
        4.96, 5.16, 5.42, 5.66,
        6.35, 7.20, 7.82, 8.20
    ]
    let cols = 4, rows = 4
    let cw = 480, ch = 270
    let sw = cols * cw, sh = rows * ch
    let cs = CGColorSpaceCreateDeviceRGB()
    let sheetCtx = CGContext(data: nil, width: sw, height: sh, bitsPerComponent: 8, bytesPerRow: sw * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let labelFont = CTFontCreateWithName("Menlo-Bold" as CFString, 16, nil)

    for (idx, t) in times.enumerated() {
        let fCtx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        renderer.drawFrame(into: fCtx, time: t)
        let img = fCtx.makeImage()!
        let col = idx % cols, row = idx / cols
        let x = col * cw, y = sh - (row + 1) * ch
        sheetCtx.draw(img, in: CGRect(x: x, y: y, width: cw, height: ch))
        sheetCtx.setStrokeColor(rgba(203, 213, 225, 0.9)); sheetCtx.setLineWidth(1.5)
        sheetCtx.stroke(CGRect(x: x, y: y, width: cw, height: ch))

        let tag = String(format: "#%02d  t = %.2fs", idx + 1, t)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): labelFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): rgba(37, 99, 235, 0.92)
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: tag, attributes: attrs))
        sheetCtx.textPosition = CGPoint(x: x + 12, y: y + ch - 24)
        CTLineDraw(line, sheetCtx)
    }

    let outPath = "\(previewDir)/s1_to_s3_unified_sheet.png"
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, sheetCtx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("PREVIEW OK: \(outPath)")
}

func encodeMP4(renderer: UnifiedS1ToS3Renderer, outPath: String) {
    try? FileManager.default.removeItem(atPath: outPath)
    let url = URL(fileURLWithPath: outPath)
    let writer = try! AVAssetWriter(outputURL: url, fileType: .mp4)

    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: W, AVVideoHeightKey: H,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 22_000_000,
            AVVideoMaxKeyFrameIntervalKey: 60,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoExpectedSourceFrameRateKey: FPS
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
        AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2,
        AVEncoderBitRateKey: 192_000
    ]
    let aIn = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
    aIn.expectsMediaDataInRealTime = false

    writer.add(vIn); writer.add(aIn)
    guard writer.startWriting() else { fatalError("startWriting failed: \(String(describing: writer.error))") }
    writer.startSession(atSourceTime: .zero)

    let totalFrames = Int(round(TOTAL_DURATION * Double(FPS)))
    let pcm = synthesizeUnifiedAudio()
    let totalAudioFrames = pcm.count / 2
    let group = DispatchGroup()

    group.enter()
    let vQueue = DispatchQueue(label: "v.enc.unified")
    var frameIdx = 0
    vIn.requestMediaDataWhenReady(on: vQueue) {
        while vIn.isReadyForMoreMediaData && frameIdx < totalFrames {
            autoreleasepool {
                var pbOpt: CVPixelBuffer?
                if let pool = adaptor.pixelBufferPool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOpt) }
                guard let pb = pbOpt else { return }
                CVPixelBufferLockBaseAddress(pb, [])
                if let base = CVPixelBufferGetBaseAddress(pb) {
                    let bpr = CVPixelBufferGetBytesPerRow(pb)
                    if let ctx = CGContext(data: base, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bpr, space: renderer.colorSpace, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue) {
                        renderer.drawFrame(into: ctx, time: Double(frameIdx) / Double(FPS))
                    }
                }
                CVPixelBufferUnlockBaseAddress(pb, [])
                adaptor.append(pb, withPresentationTime: CMTime(value: Int64(frameIdx), timescale: Int32(FPS)))
                frameIdx += 1
            }
        }
        if frameIdx >= totalFrames { vIn.markAsFinished(); group.leave() }
    }

    group.enter()
    let aQueue = DispatchQueue(label: "a.enc.unified")
    var asbd = AudioStreamBasicDescription(
        mSampleRate: 44100, mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
        mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4,
        mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0
    )
    var fmtDesc: CMAudioFormatDescription?
    CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &fmtDesc)
    var audioOffset = 0
    let chunk = 4096
    aIn.requestMediaDataWhenReady(on: aQueue) {
        while aIn.isReadyForMoreMediaData && audioOffset < totalAudioFrames {
            let count = min(chunk, totalAudioFrames - audioOffset)
            let byteLen = count * 4
            var bb: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: byteLen, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: byteLen, flags: 0, blockBufferOut: &bb)
            if let block = bb {
                _ = pcm.withUnsafeBytes { raw in
                    CMBlockBufferReplaceDataBytes(with: raw.baseAddress!.advanced(by: audioOffset * 4), blockBuffer: block, offsetIntoDestination: 0, dataLength: byteLen)
                }
                var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 44100), presentationTimeStamp: CMTime(value: Int64(audioOffset), timescale: 44100), decodeTimeStamp: .invalid)
                var sb: CMSampleBuffer?
                CMSampleBufferCreate(allocator: nil, dataBuffer: block, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: fmtDesc, sampleCount: count, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sb)
                if let sampleBuf = sb { aIn.append(sampleBuf) }
            }
            audioOffset += count
        }
        if audioOffset >= totalAudioFrames { aIn.markAsFinished(); group.leave() }
    }

    group.wait()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    if writer.status == .completed {
        print("MP4 OK: \(outPath) (\(totalFrames) frames @ \(FPS)fps)")
    } else {
        fatalError("Writer failed: \(String(describing: writer.error))")
    }
}

let args = CommandLine.arguments
let renderer = UnifiedS1ToS3Renderer()
if args.contains("--preview") {
    savePreview(renderer: renderer)
} else {
    encodeMP4(renderer: renderer, outPath: "\(outputDir)/FigureLabs-S1-to-S3.mp4")
}
