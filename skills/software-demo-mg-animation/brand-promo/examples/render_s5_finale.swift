import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AVFoundation

// ============================================================================
// FigureLabs Product Demo — Scene 5 Finale v3 (0.00s -> 2.90s)
// Single Continuous Trampoline-Line Relay (Exact S1 Hairline String):
//   1. Left figure -> S1 hairline string (x=555, y=stringY); Right UI -> black ball
//   2. Ball leaps LEFT & plucks string -> catapults FigureLabs (left) & launches ball RIGHT!
//   3. String glides horizontally along the EXACT same y=stringY to the RIGHT to CATCH the ball!
//   4. Right bounce catapults bold 2-line "Scientific figures,\nmade simple." AND
//      bounces the ball straight back LEFT onto the 'i' of FigureLabs!
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let TOTAL_DURATION: Double = 2.90

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mcp-promo"
let assetsDir = "\(baseDir)/assets"
let nanoDir = "\(assetsDir)/nano"
let previewDir = "\(baseDir)/preview"
let outputDir = "/Users/f/Desktop"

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
func easeInOutCubic(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}
func easeInOutQuart(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 8 * x * x * x * x : 1 - pow(-2 * x + 2, 4) / 2
}
func easeOutBackSoft(_ t: Double, overshoot: Double = 0.72) -> Double {
    let x = clamp01(t)
    let c1 = overshoot
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
}
func springOut(_ t: Double, freq: Double = 0.95, decay: Double = 6.2) -> Double {
    let x = clamp01(t)
    if x <= 0 { return 0 }
    if x >= 1 { return 1 }
    return 1.0 - exp(-decay * x) * cos(2.0 * Double.pi * freq * x)
}
func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let u = norm(x, e0, e1)
    return u * u * (3.0 - 2.0 * u)
}
func quadBezier(_ p0: Vec2, _ c: Vec2, _ p1: Vec2, _ t: Double) -> Vec2 {
    let u = 1.0 - t
    return p0 * (u * u) + c * (2 * u * t) + p1 * (t * t)
}

// MARK: - Colors & Helpers (Matching S1 Exact Palette)

let BG_R = 253.0 / 255.0
let BG_G = 253.0 / 255.0
let BG_B = 253.0 / 255.0
let blueRGB: (Double, Double, Double) = (37.0, 99.0, 235.0)

func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) -> CGColor {
    CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}
func blendRGB(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double, alpha: Double = 1.0) -> CGColor {
    let u = clamp01(t)
    return rgba(lerp(a.0, b.0, u), lerp(a.1, b.1, u), lerp(a.2, b.2, u), alpha)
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

// MARK: - Connected-Component Logo Glyph Extractor

struct GlyphSprite {
    let img: CGImage
    let bbox: CGRect
    let isDot: Bool
    let isIStem: Bool
    let isG: Bool
}

func extractLogoGlyphs(_ img: CGImage) -> (sprites: [GlyphSprite], wordBounds: CGRect, baselineY: Double) {
    let w = img.width, h = img.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    buf.withUnsafeMutableBytes { ptr in
        let ctx = CGContext(data: ptr.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    }

    var visited = [Bool](repeating: false, count: w * h)
    var comps: [(minX: Int, minY: Int, maxX: Int, maxY: Int, pixels: [Int])] = []

    for y in 0..<h {
        for x in 0..<w {
            let i = y * w + x
            if visited[i] || buf[i * 4 + 3] < 24 { continue }
            var queue = [i]; visited[i] = true; var head = 0
            var minX = x, maxX = x, minY = y, maxY = y
            var pixels: [Int] = []
            while head < queue.count {
                let cur = queue[head]; head += 1
                pixels.append(cur)
                let cx = cur % w, cy = cur / w
                if cx < minX { minX = cx }; if cx > maxX { maxX = cx }
                if cy < minY { minY = cy }; if cy > maxY { maxY = cy }
                for (dx, dy) in [(-1,0),(1,0),(0,-1),(0,1),(-1,-1),(1,-1),(-1,1),(1,1)] {
                    let nx = cx + dx, ny = cy + dy
                    if nx >= 0 && nx < w && ny >= 0 && ny < h {
                        let ni = ny * w + nx
                        if !visited[ni] && buf[ni * 4 + 3] >= 24 { visited[ni] = true; queue.append(ni) }
                    }
                }
            }
            if pixels.count >= 40 { comps.append((minX, minY, maxX, maxY, pixels)) }
        }
    }

    comps.sort { abs($0.minX - $1.minX) < 10 ? ($0.minY < $1.minY) : ($0.minX < $1.minX) }
    var uMinX = w, uMinY = h, uMaxX = 0, uMaxY = 0
    var sprites: [GlyphSprite] = []
    for (idx, c) in comps.enumerated() {
        uMinX = min(uMinX, c.minX); uMinY = min(uMinY, c.minY)
        uMaxX = max(uMaxX, c.maxX); uMaxY = max(uMaxY, c.maxY)
        let gw = c.maxX - c.minX + 1, gh = c.maxY - c.minY + 1
        var gbuf = [UInt8](repeating: 0, count: gw * gh * 4)
        for p in c.pixels {
            let px = p % w, py = p / w
            let gx = px - c.minX, gy = py - c.minY
            let srcI = p * 4, dstI = (gy * gw + gx) * 4
            gbuf[dstI] = buf[srcI]; gbuf[dstI+1] = buf[srcI+1]; gbuf[dstI+2] = buf[srcI+2]; gbuf[dstI+3] = buf[srcI+3]
        }
        let provider = CGDataProvider(data: Data(gbuf) as CFData)!
        let gimg = CGImage(width: gw, height: gh, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: gw * 4,
                           space: cs, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                           provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
        sprites.append(GlyphSprite(img: gimg, bbox: CGRect(x: c.minX, y: c.minY, width: gw, height: gh),
                                   isDot: idx == 1, isIStem: idx == 2, isG: idx == 3))
    }
    return (sprites, CGRect(x: uMinX, y: uMinY, width: uMaxX - uMinX + 1, height: uMaxY - uMinY + 1), 179.0)
}

// MARK: - Assets

let logoImg = loadImage("\(assetsDir)/logo.png")
let logoEx = extractLogoGlyphs(logoImg)
let logoGlyphs = logoEx.sprites
let nanoFullImg = loadImage("\(nanoDir)/nano_full.jpg")
let imgEndosomeRedrawn = loadImage("\(nanoDir)/layer_endosome_redrawn.png")

let FIG_W = 1024
let FIG_H = 764
let rectEndosome = CGRect(x: 354, y: 254, width: 258, height: 255.5)

let s4FinalFigImg: CGImage = {
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: nil, width: FIG_W, height: FIG_H, bitsPerComponent: 8, bytesPerRow: FIG_W * 4,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(FIG_H))
    ctx.scaleBy(x: 1, y: -1)
    drawImageTL(ctx, nanoFullImg, in: CGRect(x: 0, y: 0, width: FIG_W, height: FIG_H))
    let pRect = CGRect(x: 856 - 64, y: 414 - 24, width: 128, height: 48)
    ctx.setFillColor(hex(0xE3EEF8))
    ctx.addPath(roundedRectPath(pRect, radius: 10)); ctx.fillPath()
    let lf = makeFont("HelveticaNeue-Medium", size: 18.5)
    drawText(ctx, "Cell Cycle", x: 856, y: 414 - 10.5, font: lf, color: hex(0x1E293B), align: .center)
    drawText(ctx, "Arrest",     x: 856, y: 414 + 11.0, font: lf, color: hex(0x1E293B), align: .center)
    let maskColors = [hex(0xFCEFE3, alpha: 1.0), hex(0xFCEFE3, alpha: 0.96), hex(0xFCEFE3, alpha: 0.0)] as CFArray
    if let g = CGGradient(colorsSpace: cs, colors: maskColors, locations: [0.0, 0.78, 1.0]) {
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: rectEndosome.midX, y: rectEndosome.midY), startRadius: 0,
                               endCenter: CGPoint(x: rectEndosome.midX, y: rectEndosome.midY), endRadius: 116, options: [])
    }
    drawImageTL(ctx, imgEndosomeRedrawn, in: rectEndosome)
    return ctx.makeImage()!
}()

func drawS4RightPanelStatic(_ ctx: CGContext, cx: Double, cy: Double, w: Double, h: Double,
                            r: Double, contentAlpha: Double, fillToBlack: Double) {
    let rect = CGRect(x: cx - w * 0.5, y: cy - h * 0.5, width: w, height: h)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: CGFloat(lerp(22.0, 4.0, fillToBlack))),
                  blur: CGFloat(lerp(54.0, 12.0, fillToBlack)),
                  color: hex(0x0F172A, alpha: lerp(0.085, 0.16, fillToBlack)))
    ctx.setFillColor(rgba(lerp(255, 17, fillToBlack), lerp(255, 24, fillToBlack), lerp(255, 39, fillToBlack), 1.0))
    ctx.addPath(roundedRectPath(rect, radius: CGFloat(r)))
    ctx.fillPath()
    ctx.restoreGState()

    if fillToBlack < 0.95 {
        ctx.setStrokeColor(hex(0xE4E4E7, alpha: 1.0 - fillToBlack))
        ctx.setLineWidth(1.4)
        ctx.addPath(roundedRectPath(rect, radius: CGFloat(r)))
        ctx.strokePath()
    }

    if contentAlpha > 0.005 {
        let titles = ["Style", "Upscale HD", "Resize", "Remove BG", "Text Edit", "Region Redraw", "Split Layers"]
        let rowH = 72.0
        let panelTop = cy - h * 0.5
        let titleFont = makeFont("HelveticaNeue-Medium", size: 19.5)
        ctx.saveGState()
        ctx.setAlpha(CGFloat(contentAlpha))
        let r6CY = panelTop + 22.0 + 6.0 * (rowH + 8.0) + rowH * 0.5
        let aRect = CGRect(x: rect.minX + 18, y: CGFloat(r6CY - rowH * 0.5), width: rect.width - 36, height: CGFloat(rowH))
        ctx.setFillColor(hex(0x111827))
        ctx.addPath(roundedRectPath(aRect, radius: 18))
        ctx.fillPath()
        for (i, title) in titles.enumerated() {
            let rCY = panelTop + 22.0 + Double(i) * (rowH + 8.0) + rowH * 0.5
            let fg = (i == 6) ? hex(0xFFFFFF) : hex(0x18181B)
            drawText(ctx, title, x: Double(rect.minX) + 82, y: rCY, font: titleFont, color: fg, align: .left)
        }
        ctx.restoreGState()
    }
}

// MARK: - Scene 5 v3 Master Frame Renderer (0.00s -> 2.90s)

func renderFrame(_ ctx: CGContext, t: Double) {
    ctx.setFillColor(CGColor(srgbRed: BG_R, green: BG_G, blue: BG_B, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // EXACT S1 vertical center & hairline system
    let logoTargetW = 500.0
    let logoScale = logoTargetW / Double(logoEx.wordBounds.width)
    let leftCenterX = 555.0
    let rightCenterX = 1285.0
    let logoOriginX = leftCenterX - Double(logoEx.wordBounds.midX) * logoScale
    let logoOriginY = 540.0 - 114.0 * logoScale // EXACT S1 vertical formula!
    let s1BaselineY = logoOriginY + logoEx.baselineY * logoScale
    let stringY = s1BaselineY + 2.0
    let leftHalfSpan  = (logoTargetW + 46.0) * 0.5
    let rightHalfSpan = 330.0

    // Exact 'i' dot geometry
    let dotGlyph = logoGlyphs[1]
    let dotTargetX = logoOriginX + Double(dotGlyph.bbox.midX) * logoScale
    let dotTargetY = logoOriginY + Double(dotGlyph.bbox.midY) * logoScale
    let dotTargetR = Double(dotGlyph.bbox.height) * logoScale * 0.5
    let launchBallR = dotTargetR * 1.32

    // RIGHT bold 2-line slogan (slightly larger than left logo!)
    let sloganFont = makeFont("Arial-Black", size: 74.0)
    let line1 = "Scientific figures,"
    let line2 = "made simple."
    let line1Y = 540.0 - 44.0
    let line2Y = 540.0 + 44.0

    // Keyframe Timestamps (Ultra-fluid Trampoline Relay!)
    let tCollapseEnd = 0.48
    let tTouch1      = 0.84 // Ball strikes LEFT string
    let tPeak1       = 0.94
    let tSnap1       = 0.98 // Left string snaps -> launches FigureLabs AND catapults ball RIGHT!
    let tSlide0      = 1.00 // String glides horizontally along y=stringY to RIGHT to catch the ball!
    let tSlide1      = 1.40
    let tTouch2      = 1.42 // Ball lands on waiting RIGHT string!
    let tPeak2       = 1.52
    let tSnap2       = 1.56 // Right string snaps -> launches "Scientific figures, made simple." AND bounces ball LEFT onto 'i'!
    let tDotLand     = 1.98 // Ball lands home on 'i' dot of FigureLabs!
    let tLineFade0   = 1.74
    let tLineFade1   = 1.96

    // Combined deflection for BOTH bounces on the single traveling string
    func bounce1Defl(at time: Double) -> Double {
        if time <= tTouch1 { return 0.0 }
        if time < tPeak1 { return 26.0 * sin(norm(time, tTouch1, tPeak1) * .pi * 0.5) }
        let dt = time - tPeak1
        if dt > 0.42 { return 0.0 }
        return 26.0 * cos(2.0 * .pi * 5.2 * dt) * exp(-8.5 * dt) * (1.0 - smoothstep(0.26, 0.42, dt))
    }
    func bounce2Defl(at time: Double) -> Double {
        if time <= tTouch2 { return 0.0 }
        if time < tPeak2 { return 26.0 * sin(norm(time, tTouch2, tPeak2) * .pi * 0.5) }
        let dt = time - tPeak2
        if dt > 0.46 { return 0.0 }
        return 26.0 * cos(2.0 * .pi * 5.2 * dt) * exp(-7.2 * dt) * (1.0 - smoothstep(0.32, 0.46, dt))
    }

    let slideP = easeInOutQuart(norm(t, tSlide0, tSlide1))
    let curStringCX = lerp(leftCenterX, rightCenterX, slideP)
    let curHalfSpan = lerp(leftHalfSpan, rightHalfSpan, slideP)
    let curDefl = (t < tTouch2) ? bounce1Defl(at: t) : bounce2Defl(at: t)

    func stringYAt(x: Double, centerX: Double, halfSpan: Double, centerDefl: Double) -> Double {
        let u = clamp((x - centerX) / halfSpan, -1.0, 1.0)
        return stringY + centerDefl * pow(cos(u * .pi * 0.5), 1.65)
    }

    // ============================================================
    // 1. LEFT FIGURE COLLAPSES INTO S1 STRING -> GLIDES RIGHT ON SAME y=stringY!
    // ============================================================
    if t < tLineFade1 + 0.04 {
        let colP = easeInOutQuart(norm(t, 0.04, tCollapseEnd))
        let imgFade = 1.0 - smoothstep(0.04, 0.28, t)

        if colP < 0.999 {
            let cx = lerp(678.0, leftCenterX, colP)
            let cy = lerp(540.0, stringY, colP)
            let cw = lerp(996.0, leftHalfSpan * 2.0, colP)
            let ch = lerp(743.0, 1.6, easeOutCubic(colP))
            let cr = lerp(20.0, 0.8, colP)
            let rect = CGRect(x: cx - cw * 0.5, y: cy - ch * 0.5, width: cw, height: ch)

            if imgFade > 0.005 {
                ctx.saveGState()
                ctx.setShadow(offset: CGSize(width: 0, height: CGFloat(22.0 * imgFade)),
                              blur: CGFloat(54.0 * imgFade), color: hex(0x0F172A, alpha: 0.085 * imgFade))
                ctx.setFillColor(hex(0xFDFBF5))
                ctx.addPath(roundedRectPath(rect, radius: CGFloat(cr)))
                ctx.fillPath()
                ctx.restoreGState()
                ctx.saveGState()
                ctx.addPath(roundedRectPath(rect, radius: CGFloat(cr)))
                ctx.clip()
                drawImageTL(ctx, s4FinalFigImg, in: rect, alpha: imgFade)
                ctx.restoreGState()
            }

            let lineAlpha = smoothstep(0.24, tCollapseEnd, t)
            if lineAlpha > 0.001 {
                ctx.saveGState()
                ctx.setStrokeColor(blendRGB((15, 23, 42), blueRGB, 0.0, alpha: 0.30 * lineAlpha))
                ctx.setLineWidth(1.4); ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: cx - cw * 0.5, y: cy))
                ctx.addLine(to: CGPoint(x: cx + cw * 0.5, y: cy))
                ctx.strokePath()
                ctx.restoreGState()
            }
        } else {
            // Single continuous S1 hairline string: bends left -> glides right on SAME y=stringY -> catches ball & bends right!
            let lineFadeOut = 1.0 - easeInOutCubic(norm(t, tLineFade0, tLineFade1))
            if lineFadeOut > 0.002 {
                let tension = clamp01(abs(curDefl) / 26.0)
                let path = CGMutablePath()
                for s in 0...48 {
                    let x = lerp(curStringCX - curHalfSpan, curStringCX + curHalfSpan, Double(s) / 48.0)
                    let y = stringYAt(x: x, centerX: curStringCX, halfSpan: curHalfSpan, centerDefl: curDefl)
                    if s == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.saveGState()
                ctx.setStrokeColor(blendRGB((15, 23, 42), blueRGB, tension * 0.88, alpha: lerp(0.30, 0.72, tension) * lineFadeOut))
                ctx.setLineWidth(CGFloat(lerp(1.4, 2.2, tension)))
                ctx.setLineCap(.round)
                ctx.addPath(path); ctx.strokePath()
                ctx.restoreGState()
            }
        }
    }

    // ============================================================
    // 2. RIGHT STUDIO PANEL CONDENSES INTO SMALL BLACK BALL
    // ============================================================
    let panelColP = easeInOutQuart(norm(t, 0.06, tCollapseEnd))
    let ballD = launchBallR * 2.0
    if t < tCollapseEnd {
        let cw = lerp(348.0, ballD, panelColP)
        let ch = lerp(596.0, ballD, panelColP)
        let cr = lerp(28.0, ballD * 0.5, panelColP)
        drawS4RightPanelStatic(ctx, cx: 1542.0, cy: 540.0, w: cw, h: ch, r: cr,
                               contentAlpha: 1.0 - smoothstep(0.04, 0.24, t),
                               fillToBlack: smoothstep(0.20, tCollapseEnd - 0.02, t))
    }

    // ============================================================
    // 3. LEFT: FIGURELABS CATAPULTS UPWARD FROM BOUNCE 1 (@ tSnap1 = 0.98s)
    // ============================================================
    if t >= tSnap1 - 0.02 {
        // Gentle squash-rebound on 'i' stem when ball finally returns home @ tDotLand = 1.98s!
        let dtLand = t - tDotLand
        var stemSX = 1.0, stemSY = 1.0
        if dtLand > 0 && dtLand < 0.30 {
            let u = dtLand / 0.30
            let c = sin(u * 2.0 * .pi) * exp(-4.8 * u) * (1.0 - smoothstep(0.75, 1.0, u))
            stemSX = 1.0 + c * 0.075
            stemSY = 1.0 - c * 0.10
        }

        for g in logoGlyphs {
            if g.isDot { continue }
            let baseR = CGRect(
                x: logoOriginX + Double(g.bbox.minX) * logoScale,
                y: logoOriginY + Double(g.bbox.minY) * logoScale,
                width: Double(g.bbox.width) * logoScale,
                height: Double(g.bbox.height) * logoScale
            )
            let gStart = tSnap1 - 0.01 + (abs(Double(baseR.midX) - leftCenterX) / 280.0) * 0.10
            if t < gStart { continue }
            let p = norm(t, gStart, gStart + 0.36)
            let sp = springOut(p, freq: 0.95, decay: 6.2)
            let alpha = easeOutCubic(norm(t, gStart, gStart + 0.10))
            let dy = CGFloat(lerp(66.0, 0.0, sp))
            let r = baseR.offsetBy(dx: 0, dy: dy)

            ctx.saveGState()
            if t < 1.48 {
                let localClipY = stringYAt(x: Double(baseR.midX), centerX: leftCenterX, halfSpan: leftHalfSpan, centerDefl: bounce1Defl(at: t))
                let clipBottom = g.isG ? lerp(localClipY, Double(baseR.maxY + 6.0), easeOutQuart(norm(t, gStart + 0.16, gStart + 0.40))) : (localClipY + 1.0)
                ctx.clip(to: CGRect(x: 0, y: 0, width: CGFloat(W), height: CGFloat(clipBottom)))
            }
            if g.isIStem {
                ctx.translateBy(x: r.midX, y: r.maxY)
                ctx.scaleBy(x: CGFloat(stemSX), y: CGFloat(stemSY))
                drawImageTL(ctx, g.img, in: CGRect(x: -r.width * 0.5, y: -r.height, width: r.width, height: r.height), alpha: alpha)
            } else {
                drawImageTL(ctx, g.img, in: r, alpha: alpha)
            }
            ctx.restoreGState()
        }
    }

    // ============================================================
    // 4. RIGHT: BOLD 2-LINE "Scientific figures,\nmade simple." CATAPULTS UP FROM BOUNCE 2 (@ tSnap2 = 1.56s)
    // ============================================================
    if t >= tSnap2 - 0.02 {
        let p1 = springOut(norm(t, tSnap2, tSnap2 + 0.38), freq: 0.95, decay: 6.2)
        let p2 = springOut(norm(t, tSnap2 + 0.05, tSnap2 + 0.43), freq: 0.95, decay: 6.2)
        let a1 = easeOutCubic(norm(t, tSnap2, tSnap2 + 0.12))
        let a2 = easeOutCubic(norm(t, tSnap2 + 0.05, tSnap2 + 0.17))

        let dy1 = lerp(52.0, 0.0, p1)
        let dy2 = lerp(52.0, 0.0, p2)

        drawText(ctx, line1, x: rightCenterX, y: line1Y + dy1,
                 font: sloganFont, color: hex(0x222222), align: .center, tracking: -1.8, alpha: a1)
        drawText(ctx, line2, x: rightCenterX, y: line2Y + dy2,
                 font: sloganFont, color: hex(0x222222), align: .center, tracking: -1.8, alpha: a2)
    }

    // ============================================================
    // 5. HERO BOUNCING BLACK BALL (Continuous Relay: Right -> Left String -> Right String -> Home on 'i'!)
    // ============================================================
    if t >= tCollapseEnd {
        var bPos = Vec2(x: 1542.0, y: 540.0)
        var sx = 1.0, sy = 1.0
        var r = launchBallR
        var blueMix = 0.0

        if t < tTouch1 {
            // Hop 1: From right panel (1542, 540) -> strikes LEFT string (555, stringY)
            let u = norm(t, tCollapseEnd, tTouch1)
            let x = lerp(1542.0, leftCenterX, u)
            let yBase = lerp(540.0, stringY - r, u)
            let arcH = 260.0 * 4.0 * u * (1.0 - u)
            bPos = Vec2(x: x, y: yBase - arcH)
            let st = sin(u * .pi) * 0.14
            sx = 1.0 - st * 0.5; sy = 1.0 + st
        } else if t < tSnap1 {
            // Bounce 1 squash on LEFT string
            bPos = Vec2(x: leftCenterX, y: stringY + curDefl - r * 0.85)
            let sq = clamp01(curDefl / 26.0)
            sx = 1.0 + sq * 0.24; sy = 1.0 - sq * 0.20
            blueMix = sq * 0.70
        } else if t < tTouch2 {
            // Hop 2: Catapulted straight RIGHTWARD (NOT to logo!) -> caught by the gliding string at (1285, stringY)!
            let u = norm(t, tSnap1, tTouch2)
            let p0 = Vec2(x: leftCenterX, y: stringY - r * 0.85)
            let p1 = Vec2(x: rightCenterX, y: stringY - r)
            let ctrl = Vec2(x: lerp(p0.x, p1.x, 0.50), y: stringY - 340.0)
            bPos = quadBezier(p0, ctrl, p1, u)
            let st = sin(u * .pi) * 0.15
            sx = 1.0 + st * 0.35; sy = 1.0 - st * 0.25
        } else if t < tSnap2 {
            // Bounce 2 squash on RIGHT string (which slid horizontally to catch it!)
            bPos = Vec2(x: rightCenterX, y: stringY + curDefl - r * 0.85)
            let sq = clamp01(curDefl / 26.0)
            sx = 1.0 + sq * 0.24; sy = 1.0 - sq * 0.20
            blueMix = sq * 0.70
        } else if t < tDotLand {
            // Hop 3: Bounces right back LEFT onto the 'i' dot of FigureLabs while right slogan pops up!
            let u = norm(t, tSnap2, tDotLand)
            r = lerp(launchBallR, dotTargetR, easeOutQuart(u))
            let p0 = Vec2(x: rightCenterX, y: stringY - launchBallR * 0.85)
            let p1 = Vec2(x: dotTargetX, y: dotTargetY)
            let ctrl = Vec2(x: lerp(p0.x, p1.x, 0.50), y: 210.0)
            bPos = quadBezier(p0, ctrl, p1, easeOutCubic(u))
            let st = sin(u * .pi) * 0.16
            sx = 1.0 + st * 0.35; sy = 1.0 - st * 0.28
        } else {
            // Home on 'i' dot — crisp joyful settle!
            r = dotTargetR
            bPos = Vec2(x: dotTargetX, y: dotTargetY)
            let dt = t - tDotLand
            let sq = exp(-dt * 13.0) * sin(dt * 28.0) * 0.20
            sx = 1.0 + sq; sy = 1.0 - sq
        }

        if t >= tDotLand + 0.22 {
            let gx = logoOriginX + Double(dotGlyph.bbox.minX) * logoScale
            let gy = logoOriginY + Double(dotGlyph.bbox.minY) * logoScale
            drawImageTL(ctx, dotGlyph.img, in: CGRect(x: gx, y: gy, width: Double(dotGlyph.bbox.width) * logoScale, height: Double(dotGlyph.bbox.height) * logoScale))
        } else {
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(bPos.x), y: CGFloat(bPos.y))
            ctx.scaleBy(x: CGFloat(sx), y: CGFloat(sy))
            ctx.setFillColor(blendRGB((10, 10, 12), blueRGB, blueMix))
            ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
            ctx.restoreGState()
        }
    }
}

// MARK: - Preview Contact Sheet

func renderPreviewSheet() {
    try? FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)
    let times: [Double] = [
        0.02, 0.24, 0.46, 0.68,
        0.90, 1.08, 1.22, 1.36,
        1.48, 1.62, 1.76, 1.90,
        2.02, 2.25, 2.55, 2.82
    ]
    let cols = 4, rows = 4, tw = 480, th = 270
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
        let col = idx % cols, row = idx / cols
        let dx = col * tw, dy = (rows - 1 - row) * th
        sheetCtx.interpolationQuality = .high
        sheetCtx.draw(img, in: CGRect(x: dx, y: dy, width: tw, height: th))
        sheetCtx.saveGState()
        sheetCtx.translateBy(x: 0, y: CGFloat(sh))
        sheetCtx.scaleBy(x: 1, y: -1)
        let lbl = String(format: "#%02d  t = %.2fs", idx + 1, t)
        drawText(sheetCtx, lbl, x: Double(dx + 12), y: Double(row * th + 16), font: makeFont("Menlo-Bold", size: 14), color: hex(0x2563EB))
        sheetCtx.restoreGState()
    }

    sheetCtx.setStrokeColor(hex(0xCBD5E1)); sheetCtx.setLineWidth(1.0)
    for c in 1..<cols { sheetCtx.move(to: CGPoint(x: c * tw, y: 0)); sheetCtx.addLine(to: CGPoint(x: c * tw, y: sh)) }
    for r in 1..<rows { sheetCtx.move(to: CGPoint(x: 0, y: r * th)); sheetCtx.addLine(to: CGPoint(x: sw, y: r * th)) }
    sheetCtx.strokePath()

    let outURL = URL(fileURLWithPath: "\(previewDir)/s5_v3_sheet.png")
    let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, sheetCtx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("PREVIEW OK: \(outURL.path)")
}

// MARK: - Studio Foley Audio & MP4 Encoder

func synthesizeAudio(duration: Double) -> [Int16] {
    let sr = 44100.0
    let total = Int(duration * sr)
    var bufL = [Double](repeating: 0, count: total)
    var bufR = [Double](repeating: 0, count: total)

    func addWhoosh(at t0: Double, dur: Double, f0: Double, f1: Double, amp: Double = 0.08) {
        let s0 = Int(t0 * sr), len = Int(dur * sr)
        var ph = 0.0
        for i in 0..<len {
            let idx = s0 + i; if idx < 0 || idx >= total { continue }
            let u = Double(i) / Double(len)
            let env = sin(u * .pi) * (1.0 - 0.3 * u)
            ph += 2.0 * .pi * lerp(f0, f1, easeOutCubic(u)) / sr
            let sig = sin(ph) * env * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }
    func addPluck(at t0: Double, freq: Double, amp: Double = 0.22, decay: Double = 7.5) {
        let s0 = Int(t0 * sr), len = Int(0.55 * sr)
        for i in 0..<len {
            let idx = s0 + i; if idx < 0 || idx >= total { continue }
            let dt = Double(i) / sr
            let env = (1.0 - exp(-dt * 180.0)) * exp(-dt * decay)
            let sig = (sin(2 * .pi * freq * dt) * 0.72 + sin(4 * .pi * freq * dt) * 0.28) * env * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }
    func addChord(at t0: Double, freqs: [Double], dur: Double = 0.90, amp: Double = 0.11) {
        let s0 = Int(t0 * sr), len = Int(dur * sr)
        for i in 0..<len {
            let idx = s0 + i; if idx < 0 || idx >= total { continue }
            let dt = Double(i) / sr
            let env = (1.0 - exp(-dt * 60.0)) * exp(-dt * 3.4)
            var s = 0.0
            for f in freqs { s += sin(2.0 * .pi * f * dt) }
            let sig = (s / Double(freqs.count)) * env * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }

    // Collapse into string & ball
    addWhoosh(at: 0.06, dur: 0.40, f0: 420, f1: 200, amp: 0.07)
    // Bounce 1 (left) -> FigureLabs launch + string glide right
    addWhoosh(at: 0.48, dur: 0.32, f0: 260, f1: 520, amp: 0.055)
    addPluck(at: 0.84, freq: 196.0, amp: 0.18, decay: 12.0)
    addPluck(at: 0.98, freq: 392.0, amp: 0.24, decay: 6.5)
    addWhoosh(at: 1.02, dur: 0.36, f0: 320, f1: 620, amp: 0.06)
    // Bounce 2 (right) -> Slogan launch + ball bounces home to 'i'
    addPluck(at: 1.42, freq: 246.94, amp: 0.18, decay: 12.0)
    addPluck(at: 1.56, freq: 493.88, amp: 0.24, decay: 6.5)
    addWhoosh(at: 1.58, dur: 0.36, f0: 600, f1: 380, amp: 0.055)
    // Final landing on 'i' dot + warm resolution chord!
    addPluck(at: 1.98, freq: 1046.5, amp: 0.20, decay: 9.0)
    addChord(at: 1.98, freqs: [261.63, 329.63, 392.0, 493.88, 587.33], dur: 0.90, amp: 0.11)

    var out = [Int16](repeating: 0, count: total * 2)
    for i in 0..<total {
        out[i * 2]     = Int16(clamp(bufL[i], -0.95, 0.95) * 32767.0)
        out[i * 2 + 1] = Int16(clamp(bufR[i], -0.95, 0.95) * 32767.0)
    }
    return out
}

func renderMP4() {
    let outPath = "\(outputDir)/FigureLabs-S5-Finale.mp4"
    let outURL = URL(fileURLWithPath: outPath)
    try? FileManager.default.removeItem(at: outURL)

    let writer = try! AVAssetWriter(outputURL: outURL, fileType: .mp4)
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: W, AVVideoHeightKey: H,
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
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 2,
        AVSampleRateKey: 44100.0, AVEncoderBitRateKey: 192_000
    ]
    let aIn = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
    aIn.expectsMediaDataInRealTime = false

    writer.add(vIn); writer.add(aIn)
    guard writer.startWriting() else { fatalError("startWriting failed") }
    writer.startSession(atSourceTime: .zero)

    let totalFrames = Int(round(TOTAL_DURATION * Double(FPS)))
    let pcm = synthesizeAudio(duration: TOTAL_DURATION)
    let totalAudioFrames = pcm.count / 2
    let group = DispatchGroup()

    group.enter()
    let vQueue = DispatchQueue(label: "v.enc.s5v3")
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
                let ctx = CGContext(data: ptr, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bpr,
                                    space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
                ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: 1, y: -1)
                renderFrame(ctx, t: Double(frameIdx) / Double(FPS))
                CVPixelBufferUnlockBaseAddress(pb, [])
                adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(frameIdx), timescale: CMTimeScale(FPS)))
                frameIdx += 1
            }
        }
        if frameIdx >= totalFrames { vIn.markAsFinished(); group.leave() }
    }

    group.enter()
    let aQueue = DispatchQueue(label: "a.enc.s5v3")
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
                _ = pcm.withUnsafeBytes { raw in
                    CMBlockBufferReplaceDataBytes(with: raw.baseAddress!.advanced(by: audioOffset * 4), blockBuffer: block, offsetIntoDestination: 0, dataLength: byteLen)
                }
                var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 44100), presentationTimeStamp: CMTime(value: CMTimeValue(audioOffset), timescale: 44100), decodeTimeStamp: .invalid)
                var sb: CMSampleBuffer?
                CMSampleBufferCreate(allocator: nil, dataBuffer: block, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: fmtDesc, sampleCount: count, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sb)
                if let sampleBuf = sb { aIn.append(sampleBuf) }
            }
            audioOffset += count
        }
        if audioOffset >= totalAudioFrames { aIn.markAsFinished(); group.leave() }
    }

    group.wait()
    let sema = DispatchSemaphore(value: 0)
    writer.finishWriting { sema.signal() }
    sema.wait()
    print("MP4 OK: \(outPath) (\(totalFrames) frames @ \(FPS)fps)")
}

if CommandLine.arguments.contains("--preview") {
    renderPreviewSheet()
} else {
    renderMP4()
}
