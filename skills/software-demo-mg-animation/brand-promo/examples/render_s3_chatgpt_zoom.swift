import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AVFoundation

// ============================================================================
// FigureLabs Promo — Standalone Scene 3: FigureLabs × AI -> Macro ChatGPT Pill (0.00s -> 4.40s)
// 1920x1080 @ 60fps | Surface: Official #FDFDFD
// Exact User Choreography:
//   1. Click "Use it in your Agent":
//        - Top headline collapses into a black ball -> expands into FigureLabs
//        - Lower pill condenses into a black ball
//   2. Rightward Tracking Shot:
//        - Top: FigureLabs × [OpenAI / Claude / Gemini] glides right alongside
//        - Bottom: Black ball sweeps right drawing organic black curve -> morphs into
//          the exact single-line ChatGPT pill (+ Ask ChatGPT ... 5.2 v  🎙  ●↑)
//   3. Macro Zoom-In (1.72x) onto "+ Ask ChatGPT":
//        - Click & briskly type prompt while zoomed camera pans RIGHTWARD tracking the text
//        - Arrives at right end (5.2 v  🎙  ●↑) -> poised black pointer clicks ↑ -> spinner!
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let TOTAL_DURATION: Double = 5.76

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mcp-promo"
let assetsDir = "\(baseDir)/assets"
let agentsDir = "\(assetsDir)/agents"
let previewDir = "\(baseDir)/preview"
let outputDir = "/Users/f/Desktop"

let PROMPT_TEXT = "Create a Nature-style mechanism figure of targeted nanoparticle cellular delivery."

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
func easeOutBackSoft(_ t: Double, overshoot: Double = 0.68) -> Double {
    let x = clamp01(t)
    let c1 = overshoot
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
}
func springOut(_ t: Double, freq: Double = 0.92, decay: Double = 6.0) -> Double {
    let x = clamp01(t)
    if x <= 0 { return 0 }
    if x >= 1 { return 1 }
    return 1.0 - exp(-decay * x) * cos(2.0 * Double.pi * freq * x)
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

func drawRightArrow(_ ctx: CGContext, center: CGPoint, length: CGFloat, color: CGColor, lineWidth: CGFloat = 2.3) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(lineWidth); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let x0 = center.x - length * 0.5, x1 = center.x + length * 0.5, head = length * 0.38
    ctx.move(to: CGPoint(x: x0, y: center.y)); ctx.addLine(to: CGPoint(x: x1, y: center.y))
    ctx.move(to: CGPoint(x: x1 - head, y: center.y - head)); ctx.addLine(to: CGPoint(x: x1, y: center.y)); ctx.addLine(to: CGPoint(x: x1 - head, y: center.y + head))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawUpArrow(_ ctx: CGContext, center: CGPoint, length: CGFloat, color: CGColor, lineWidth: CGFloat = 2.8) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(lineWidth); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let y0 = center.y + length * 0.5, y1 = center.y - length * 0.5, head = length * 0.42
    ctx.move(to: CGPoint(x: center.x, y: y0)); ctx.addLine(to: CGPoint(x: center.x, y: y1))
    ctx.move(to: CGPoint(x: center.x - head, y: y1 + head)); ctx.addLine(to: CGPoint(x: center.x, y: y1)); ctx.addLine(to: CGPoint(x: center.x + head, y: y1 + head))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawMultiplyCross(_ ctx: CGContext, cx: Double, cy: Double, size: Double, rotRad: Double = 0.0, color: CGColor, alpha: Double = 1.0) {
    if alpha <= 0.001 { return }
    ctx.saveGState()
    ctx.setAlpha(CGFloat(clamp01(alpha)))
    ctx.translateBy(x: CGFloat(cx), y: CGFloat(cy))
    ctx.rotate(by: CGFloat(rotRad))
    // Sculptural precision optical "×" (clean tapered geometric bars matching FigureLabs stroke weight)
    let len = CGFloat(size)
    let thick = CGFloat(max(2.6, size * 0.125))
    let barRect = CGRect(x: -len * 0.5, y: -thick * 0.5, width: len, height: thick)
    ctx.setFillColor(color)
    ctx.saveGState()
    ctx.rotate(by: CGFloat.pi * 0.25)
    ctx.addPath(roundedRectPath(barRect, radius: thick * 0.5)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.rotate(by: -CGFloat.pi * 0.25)
    ctx.addPath(roundedRectPath(barRect, radius: thick * 0.5)); ctx.fillPath()
    ctx.restoreGState()
    ctx.restoreGState()
}

// MARK: - Official Brand Assets

let imgLogo   = loadImage("\(assetsDir)/logo.png")
let imgOpenAI = loadImage("\(agentsDir)/openai.svg.png")
let imgClaude = loadImage("\(agentsDir)/claude.svg.png")
let imgGemini = loadImage("\(agentsDir)/gemini.svg.png")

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
    ctx.setLineWidth(1.35); ctx.setLineJoin(.round)
    ctx.addPath(path); ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - World-Space Organic Curve Path for Lower Black Ball

/// World coordinates:
/// - Start: (1196, 630) where "Use it in your Agent" pill condensed into black ball
/// - End:   (2806, 600) which is the exact right-hand ↑ send circle of the ChatGPT pill
///          centered at worldX = 2280 (width 1140: 1710..2850, height 92, r=46)
func organicBallPath(u: Double) -> Vec2 {
    let t = clamp01(u)
    if t < 0.50 {
        let s = t / 0.50
        return cubicBezier2D(
            Vec2(x: 1202, y: 627),
            Vec2(x: 1440, y: 705),
            Vec2(x: 1700, y: 525),
            Vec2(x: 2000, y: 582),
            s
        )
    } else {
        let s = (t - 0.50) / 0.50
        return cubicBezier2D(
            Vec2(x: 2000, y: 582),
            Vec2(x: 2290, y: 635),
            Vec2(x: 2560, y: 650),
            Vec2(x: 2806, y: 600),
            s
        )
    }
}

// MARK: - Master Frame Renderer (0.00s -> 4.40s)

func renderFrame(_ ctx: CGContext, t: Double) {
    // 1. Official #FDFDFD studio background
    ctx.setFillColor(CGColor(srgbRed: BG_R, green: BG_G, blue: BG_B, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // ============================================================
    // CAMERA RIG (Unhurried, poise-first pacing — 5.76s, ZERO stop at S3->S4 seam!):
    //   Stage 1 (0.38 -> 2.90s): Calm rightward pan (2.52s) following ball + Claude -> Gemini -> ChatGPT
    //   Stage 2 (3.12 -> 3.44s): Snappy 0.32s macro zoom-in (1.0 -> 1.80x) onto "+ Ask ChatGPT" (holds clear until 3.90s!)
    //   Stage 3 (4.02 -> 5.22s): Smooth rightward macro pan to 2695 so "6.0 v  🎙  ●↑" sits hero-centered (~x=1167)
    //   End at 5.76s directly at 1.80x so S4 performs ONE single fluid zoom-out + figure bloom with zero double-stop!
    // ============================================================
    let pan1 = easeInOutCubic(norm(t, 0.38, 2.90))
    let zoomIn = easeOutQuart(norm(t, 3.12, 3.44))
    let macroPan = easeInOutCubic(norm(t, 4.02, 5.22))

    var camFocusX = lerp(960.0, 2280.0, pan1)
    camFocusX = lerp(camFocusX, 2020.0, zoomIn)
    camFocusX = lerp(camFocusX, 2695.0, macroPan) // Brings ↑ button (2806) right near center-frame (screenX ~1167)!

    let camFocusY = lerp(540.0, 600.0, zoomIn)
    let camZoom = lerp(1.0, 1.80, zoomIn)

    // Helper: convert world coords -> screen coords (for cursor & ripples)
    func worldToScreen(_ wp: Vec2) -> Vec2 {
        Vec2(x: (wp.x - camFocusX) * camZoom + Double(W) * 0.5,
             y: (wp.y - camFocusY) * camZoom + Double(H) * 0.5)
    }

    // Subtle parallax studio dots during rightward pan (0.34 -> 3.04s)
    let gridVis = smoothstep(0.34, 0.64, t) * (1.0 - smoothstep(2.88, 3.16, t))
    if gridVis > 0.005 {
        ctx.saveGState()
        ctx.setFillColor(hex(0x94A3B8, alpha: 0.18 * gridVis))
        let sp = 96.0
        let off = ((camFocusX - 960.0) * 0.45).truncatingRemainder(dividingBy: sp)
        var gx = -off
        while gx < Double(W) + sp {
            var gy = 180.0
            while gy < 920.0 {
                ctx.fillEllipse(in: CGRect(x: gx - 1.4, y: gy - 1.4, width: 2.8, height: 2.8))
                gy += sp
            }
            gx += sp
        }
        ctx.restoreGState()
    }

    // ============================================================
    // WORLD-SPACE CAMERA TRANSFORM
    // ============================================================
    ctx.saveGState()
    ctx.translateBy(x: CGFloat(W) * 0.5, y: CGFloat(H) * 0.5)
    ctx.scaleBy(x: CGFloat(camZoom), y: CGFloat(camZoom))
    ctx.translateBy(x: CGFloat(-camFocusX), y: CGFloat(-camFocusY))

    // ------------------------------------------------------------
    // A. OUTGOING S2 LEFT DARK PILL
    // ------------------------------------------------------------
    let leftPillOut = 1.0 - smoothstep(0.10, 0.50, t)
    if leftPillOut > 0.001 {
        let lRect = CGRect(x: 686.0 - 224.0, y: 630.0 - 44.0, width: 448.0, height: 88.0)
        ctx.saveGState()
        ctx.setAlpha(CGFloat(leftPillOut))
        ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: hex(0x0F172A, alpha: 0.14))
        ctx.setFillColor(hex(0x18181B))
        ctx.addPath(roundedRectPath(lRect, radius: 44)); ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        drawText(ctx, "Enter FigureLabs Canvas", x: Double(lRect.midX) - 18, y: Double(lRect.midY), font: makeFont("HelveticaNeue-Medium", size: 26.5), color: hex(0xFFFFFF), align: .center, tracking: -0.3)
        drawRightArrow(ctx, center: CGPoint(x: lRect.maxX - 54, y: lRect.midY), length: 20, color: hex(0xFFFFFF), lineWidth: 2.4)
        ctx.restoreGState()
    }

    // ------------------------------------------------------------
    // B. TOP CO-BRANDED LOCKUP: "FigureLabs  ×  [Claude -> Gemini -> ChatGPT]"
    //    Matched optical weight (324px FigureLabs + sculptural × + 68px icon & 46pt medium title!)
    // ------------------------------------------------------------
    let headCollapseP = easeInOutQuart(norm(t, 0.06, 0.34))
    let topBallToLogo = easeOutBackSoft(norm(t, 0.36, 0.72), overshoot: 0.55)
    let topGlideRight = easeInOutCubic(norm(t, 0.44, 2.90))
    let topFadeOnZoom = 1.0 - smoothstep(3.12, 3.40, t)

    if t < 0.34 {
        let hFade = 1.0 - smoothstep(0.18, 0.33, t)
        let sx = lerp(1.0, 0.06, headCollapseP)
        let sy = lerp(1.0, 0.45, headCollapseP)
        ctx.saveGState()
        ctx.translateBy(x: 960.0, y: 438.0)
        ctx.scaleBy(x: CGFloat(sx), y: CGFloat(sy))
        drawText(ctx, "Your AI Scientific Illustrator", x: 0, y: 0, font: makeFont("HelveticaNeue-Medium", size: 84), color: hex(0x18181B), align: .center, tracking: -2.0, alpha: hFade)
        ctx.restoreGState()
    }

    if t >= 0.22 && t < 0.48 {
        let bIn  = smoothstep(0.22, 0.33, t)
        let bOut = 1.0 - smoothstep(0.36, 0.47, t)
        let r = 18.0 * lerp(0.5, 1.0, bIn) * lerp(1.0, 1.35, 1.0 - bOut)
        ctx.saveGState()
        ctx.setAlpha(CGFloat(bIn * bOut))
        ctx.setFillColor(hex(0x18181B))
        ctx.fillEllipse(in: CGRect(x: 960.0 - r, y: 438.0 - r, width: r * 2, height: r * 2))
        ctx.restoreGState()
    }

    if t >= 0.36 && topFadeOnZoom > 0.002 {
        let lockupCenterX = lerp(960.0, 2280.0, topGlideRight)
        let lockupY = 428.0

        let collabOpen = easeOutQuart(norm(t, 0.68, 1.06))
        let logoW = 324.0 * clamp(topBallToLogo, 0.01, 1.15)
        let logoH = logoW * (Double(imgLogo.height) / Double(imgLogo.width))
        let logoCX = lockupCenterX - 154.0 * collabOpen
        let logoA = smoothstep(0.36, 0.48, t) * topFadeOnZoom

        drawImageTL(ctx, imgLogo, in: CGRect(x: logoCX - logoW * 0.5, y: lockupY - logoH * 0.5, width: logoW, height: logoH), alpha: logoA)

        // Sculptural precision optical "×" with subtle elastic rotate-in (-45 deg -> 0)
        let crossRaw = norm(t, 0.72, 1.04)
        let crossIn = easeOutBackSoft(crossRaw, overshoot: 0.60)
        let crossA  = smoothstep(0.72, 0.88, t) * topFadeOnZoom
        let crossX  = logoCX + logoW * 0.5 + 48.0
        if crossA > 0.005 {
            let rot = lerp(-Double.pi * 0.25, 0.0, easeOutCubic(crossRaw))
            drawMultiplyCross(ctx, cx: crossX, cy: lockupY - 1.0, size: 34.0 * crossIn, rotRad: rot, color: hex(0x18181B), alpha: crossA)
        }

        // Right of "×": Matched-weight co-branded AI logos in EXACT requested order (unhurried ~0.76s each):
        //   1. Claude  (0.86 -> 1.62s)
        //   2. Gemini  (1.54 -> 2.30s)
        //   3. ChatGPT (2.22 -> 3.40s, settles cleanly right above the ChatGPT pill!)
        let aiX = crossX + 76.0
        let aiSlots: [(CGImage, String, Double, Double)] = [
            (imgClaude, "Claude",  0.86, 1.62),
            (imgGemini, "Gemini",  1.54, 2.30),
            (imgOpenAI, "ChatGPT", 2.22, 3.50),
        ]
        let aiFont = makeFont("HelveticaNeue-Medium", size: 46.0)

        for (idx, slot) in aiSlots.enumerated() {
            let sIn = norm(t, slot.2, slot.2 + 0.28)
            let isLast = (idx == aiSlots.count - 1)
            let sOut = isLast ? 0.0 : norm(t, slot.3 - 0.16, slot.3 + 0.08)
            let a = smoothstep(0.0, 0.45, sIn) * (1.0 - smoothstep(0.0, 1.0, sOut)) * topFadeOnZoom
            if a <= 0.005 { continue }

            let dyIn  = lerp(32.0, 0.0, easeOutCubic(sIn))
            let dyOut = lerp(0.0, -30.0, easeInOutCubic(sOut))
            let yPos  = lockupY + dyIn + dyOut
            let icSz  = 68.0 * lerp(0.86, 1.0, easeOutCubic(sIn))

            drawImageTL(ctx, slot.0, in: CGRect(x: aiX - icSz * 0.5, y: yPos - icSz * 0.5, width: icSz, height: icSz), alpha: a)
            drawText(ctx, slot.1, x: aiX + 52.0, y: yPos + 1.0, font: aiFont, color: hex(0x18181B), align: .left, tracking: -1.1, alpha: a)
        }
    }

    // ------------------------------------------------------------
    // C. LOWER CLICKED PILL CONDENSES INTO BLACK BALL (0.00 -> 0.38s)
    // ------------------------------------------------------------
    let ballR0 = 16.0
    if t < 0.38 {
        let condP = easeInOutQuart(norm(t, 0.06, 0.38))
        let clickPress = (t < 0.18) ? sin(norm(t, 0.0, 0.18) * .pi) : 0.0
        let cx = 1202.0, cy = 627.0
        let cw = lerp(512.0, ballR0 * 2.0, condP) * (1.0 - 0.03 * clickPress)
        let ch = lerp(88.0, ballR0 * 2.0, condP) * (1.0 - 0.03 * clickPress)
        let rRect = CGRect(x: cx - cw * 0.5, y: cy - ch * 0.5, width: cw, height: ch)
        let fillDark = smoothstep(0.14, 0.36, t)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: CGFloat(lerp(8.0, 4.0, fillDark))),
                      blur: CGFloat(lerp(22.0, 12.0, fillDark)),
                      color: hex(0x0F172A, alpha: lerp(0.09, 0.18, fillDark)))
        ctx.setFillColor(rgba(lerp(255, 24, fillDark), lerp(255, 24, fillDark), lerp(255, 27, fillDark), 1.0))
        ctx.addPath(roundedRectPath(rRect, radius: CGFloat(ch * 0.5))); ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        if fillDark < 0.95 {
            ctx.setStrokeColor(hex(0x27272A, alpha: (1.0 - fillDark) * 0.85))
            ctx.setLineWidth(1.9)
            ctx.addPath(roundedRectPath(rRect, radius: CGFloat(ch * 0.5))); ctx.strokePath()
        }
        let txtA = 1.0 - smoothstep(0.05, 0.20, t)
        if txtA > 0.005 {
            drawText(ctx, "Use it in your Agent", x: cx - 196, y: cy, font: makeFont("HelveticaNeue", size: 27.5), color: hex(0x18181B), align: .left, tracking: -0.3, alpha: txtA)
            drawImageTL(ctx, imgOpenAI, in: CGRect(x: cx + 96, y: cy - 17, width: 34, height: 34), alpha: txtA)
            drawImageTL(ctx, imgClaude, in: CGRect(x: cx + 144, y: cy - 17, width: 34, height: 34), alpha: txtA)
        }
        ctx.restoreGState()
    }

    // ------------------------------------------------------------
    // D. ORGANIC BLACK CALLIGRAPHIC TRAIL -> MORPHS INTO SINGLE-LINE CHATGPT PILL!
    // ------------------------------------------------------------
    let travelU = easeInOutCubic(norm(t, 0.38, 2.68)) // Unhurried 2.30s graceful ball glide!
    let lineToPill = easeInOutQuart(norm(t, 2.46, 3.04))
    let trailFadeOut = 1.0 - smoothstep(2.90, 3.10, t)

    if t >= 0.38 && trailFadeOut > 0.002 {
        let uTail = lerp(max(0.0, travelU - 0.65), 0.34, lineToPill)
        let uHead = travelU
        let segs = 64
        if uHead > uTail + 0.005 {
            let splitHalfH = lerp(0.0, 46.0, easeInOutQuart(norm(t, 2.48, 3.02)))
            for dir in (splitHalfH > 0.5 ? [-1.0, 1.0] : [0.0]) {
                for i in 0..<segs {
                    let f0 = Double(i) / Double(segs)
                    let f1 = Double(i + 1) / Double(segs)
                    let raw0 = organicBallPath(u: lerp(uTail, uHead, f0))
                    let raw1 = organicBallPath(u: lerp(uTail, uHead, f1))
                    let boxX0 = lerp(1710.0, 2850.0, f0)
                    let boxX1 = lerp(1710.0, 2850.0, f1)
                    let endR0 = pow(sin(f0 * .pi), 0.26)
                    let endR1 = pow(sin(f1 * .pi), 0.26)

                    let wx0 = lerp(raw0.x, boxX0, lineToPill)
                    let wy0 = lerp(raw0.y, 600.0 + dir * splitHalfH * endR0, lineToPill)
                    let wx1 = lerp(raw1.x, boxX1, lineToPill)
                    let wy1 = lerp(raw1.y, 600.0 + dir * splitHalfH * endR1, lineToPill)

                    let taper = lerp(0.28, 1.0, f1)
                    let segAlpha = lerp(taper * 0.78, 0.92, lineToPill) * trailFadeOut
                    let segW = lerp(1.1 + 2.3 * taper, 1.7, lineToPill)

                    ctx.saveGState()
                    ctx.setStrokeColor(rgba(lerp(24, 203, lineToPill), lerp(24, 213, lineToPill), lerp(27, 225, lineToPill), segAlpha))
                    ctx.setLineWidth(CGFloat(segW)); ctx.setLineCap(.round)
                    ctx.move(to: CGPoint(x: wx0, y: wy0)); ctx.addLine(to: CGPoint(x: wx1, y: wy1))
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }
    }

    // ------------------------------------------------------------
    // E. EXACT SINGLE-LINE CHATGPT PILL COMPOSER (World X: 1710..2850, Y: 554..646, h=92, r=46)
    // ------------------------------------------------------------
    let pillIn = easeOutQuart(norm(t, 2.66, 3.06))
    let pillRect = CGRect(x: 1710.0, y: 600.0 - 46.0, width: 1140.0, height: 92.0)
    if pillIn > 0.002 {
        let cardPath = roundedRectPath(pillRect, radius: 46)
        ctx.saveGState()
        ctx.setAlpha(CGFloat(pillIn))
        ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 36, color: hex(0x0F172A, alpha: 0.075))
        ctx.setFillColor(hex(0xFFFFFF))
        ctx.addPath(cardPath); ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(hex(0xE2E8F0, alpha: 0.96))
        ctx.setLineWidth(1.5)
        ctx.addPath(cardPath); ctx.strokePath()

        let cy = Double(pillRect.midY)

        // Left: Crisp bare "+" icon (x = 1756)
        let plusCX = Double(pillRect.minX) + 46.0
        ctx.setStrokeColor(hex(0x18181B)); ctx.setLineWidth(2.1); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: plusCX - 8.5, y: cy)); ctx.addLine(to: CGPoint(x: plusCX + 8.5, y: cy))
        ctx.move(to: CGPoint(x: plusCX, y: cy - 8.5)); ctx.addLine(to: CGPoint(x: plusCX, y: cy + 8.5))
        ctx.strokePath()

        // Clear "Ask ChatGPT" hold during 3.44 -> 3.90s, then smooth prompt typing (3.90 -> 5.14s)!
        let promptX = Double(pillRect.minX) + 84.0
        let pFont = makeFont("HelveticaNeue", size: 22.5)
        let typeP = clamp01(norm(t, 3.90, 5.14))
        let charCount = min(PROMPT_TEXT.count, Int(floor(typeP * Double(PROMPT_TEXT.count) + 0.001)))

        if charCount == 0 {
            drawText(ctx, "Ask ChatGPT", x: promptX, y: cy, font: pFont, color: hex(0x8E8E93), align: .left, tracking: -0.2)
            if t >= 3.66 {
                ctx.setFillColor(hex(0x18181B, alpha: 0.90))
                ctx.fill(CGRect(x: promptX - 2, y: cy - 14, width: 2.2, height: 28))
            }
        } else {
            ctx.saveGState()
            ctx.clip(to: CGRect(x: promptX - 4, y: Double(pillRect.minY), width: 820.0, height: 92.0))
            let shown = String(PROMPT_TEXT.prefix(charCount))
            drawText(ctx, shown, x: promptX, y: cy, font: pFont, color: hex(0x18181B), align: .left, tracking: -0.35)
            let caretVis = 1.0 - smoothstep(5.42, 5.54, t)
            if caretVis > 0.02 {
                let tw = Double(measureText(shown, font: pFont, tracking: -0.35).width)
                let blink = (t < 5.14) ? 1.0 : (0.5 + 0.5 * sin((t - 5.14) * 8.0))
                ctx.setFillColor(hex(0x18181B, alpha: blink * caretVis))
                ctx.fill(CGRect(x: promptX + tw + 3, y: cy - 14, width: 2.2, height: 28))
            }
            ctx.restoreGState()
        }

        // Right controls: "6.0 ⌄" + Microphone icon (before black ↑ circle at x = 2806)
        let micCX = Double(pillRect.maxX) - 104.0
        ctx.setStrokeColor(hex(0x3F3F46)); ctx.setLineWidth(1.8); ctx.setLineCap(.round)
        ctx.addPath(roundedRectPath(CGRect(x: micCX - 4.2, y: cy - 10.0, width: 8.4, height: 13.0), radius: 4.2)); ctx.strokePath()
        ctx.addArc(center: CGPoint(x: micCX, y: cy - 1.5), radius: 7.6, startAngle: 0.15, endAngle: .pi - 0.15, clockwise: false); ctx.strokePath()
        ctx.move(to: CGPoint(x: micCX, y: cy + 6.1)); ctx.addLine(to: CGPoint(x: micCX, y: cy + 10.0))
        ctx.move(to: CGPoint(x: micCX - 4.2, y: cy + 10.0)); ctx.addLine(to: CGPoint(x: micCX + 4.2, y: cy + 10.0))
        ctx.strokePath()

        let verX = micCX - 48.0
        drawText(ctx, "6.0", x: verX, y: cy, font: makeFont("HelveticaNeue-Medium", size: 17.5), color: hex(0x52525B), align: .right, tracking: -0.2)
        let chX = verX + 12.0
        ctx.setStrokeColor(hex(0x71717A)); ctx.setLineWidth(1.6); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: chX - 3.8, y: cy - 2.0)); ctx.addLine(to: CGPoint(x: chX, y: cy + 2.2)); ctx.addLine(to: CGPoint(x: chX + 3.8, y: cy - 2.0))
        ctx.strokePath()

        ctx.restoreGState()
    }

    // ------------------------------------------------------------
    // F. CONTINUOUS LOWER BLACK BALL -> SWELLS INTO 56x56 ↑ SEND BUTTON AT (2806, 600)!
    // ------------------------------------------------------------
    if t >= 0.38 {
        let ballWPos = organicBallPath(u: travelU)
        let swellP = easeOutBackSoft(norm(t, 2.52, 3.02), overshoot: 0.55)
        let clickPress = (t >= 5.38 && t <= 5.58) ? sin(norm(t, 5.38, 5.58) * .pi) : 0.0
        let r = lerp(ballR0, 28.0, swellP) * (1.0 - 0.08 * clickPress)

        let speedBell = sin(travelU * .pi) * (1.0 - smoothstep(2.46, 2.68, t))
        let sx = 1.0 + 0.14 * speedBell
        let sy = 1.0 - 0.10 * speedBell

        ctx.saveGState()
        ctx.translateBy(x: CGFloat(ballWPos.x), y: CGFloat(ballWPos.y))
        ctx.scaleBy(x: CGFloat(sx), y: CGFloat(sy))
        ctx.setShadow(offset: CGSize(width: 0, height: 5), blur: 14, color: hex(0x0F172A, alpha: 0.18))
        ctx.setFillColor(hex(0x18181B))
        ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        ctx.restoreGState()

        let arrowIn = smoothstep(2.68, 3.06, t)
        if arrowIn > 0.005 {
            let spinMix = smoothstep(5.44, 5.58, t)
            if spinMix < 0.99 {
                let arrowDy = -20.0 * easeOutCubic(spinMix)
                drawUpArrow(ctx, center: CGPoint(x: ballWPos.x, y: ballWPos.y + arrowDy), length: 18.0,
                            color: hex(0xFFFFFF, alpha: arrowIn * (1.0 - spinMix)), lineWidth: 2.8)
            }
            if spinMix > 0.01 {
                let ang = 0.8 + (t - 5.44) * 9.5
                ctx.saveGState()
                ctx.setStrokeColor(hex(0xFFFFFF, alpha: 0.95 * spinMix))
                ctx.setLineWidth(2.6); ctx.setLineCap(.round)
                ctx.addArc(center: CGPoint(x: ballWPos.x, y: ballWPos.y), radius: 10.0,
                           startAngle: CGFloat(ang), endAngle: CGFloat(ang + Double.pi * 1.25), clockwise: false)
                ctx.strokePath()
                ctx.restoreGState()
            }
        }
    }

    ctx.restoreGState() // End World-Space Camera Transform!

    // ============================================================
    // G. POISED JET-BLACK MG POINTER (Screen-Space Continuity!)
    // ============================================================
    let pClick1    = Vec2(x: 1392, y: 646) // Exact S2 t=4.74s pHeroClick!
    let pStandby1  = Vec2(x: 1410, y: 775)
    let pAskInput  = worldToScreen(Vec2(x: 1835, y: 608))
    let pStandby2  = Vec2(x: 920,  y: 745)
    let pSendBtn   = worldToScreen(Vec2(x: 2810, y: 604))

    var curPos = pClick1
    var curRot = 0.0
    var curPress = 0.0

    if t < 0.20 {
        curPos = pClick1
        curPress = sin(norm(t, 0.0, 0.20) * .pi)
    } else if t < 0.88 {
        let u = easeInOutCubic(norm(t, 0.20, 0.86))
        curPos = cubicBezier2D(pClick1, Vec2(x: 1390, y: 705), Vec2(x: 1405, y: 745), pStandby1, u)
        curRot = sin(u * .pi) * 0.025
    } else if t < 3.14 {
        curPos = pStandby1
    } else if t < 3.64 {
        let u = easeInOutQuart(norm(t, 3.14, 3.62))
        curPos = cubicBezier2D(pStandby1, Vec2(x: 1120, y: 760), Vec2(x: 820, y: 690), pAskInput, u)
        curRot = -sin(u * .pi) * 0.045
    } else if t < 3.80 {
        curPos = pAskInput
        curPress = sin(norm(t, 3.62, 3.78) * .pi)
    } else if t < 4.82 {
        let u = easeInOutCubic(norm(t, 3.80, 4.30))
        curPos = cubicBezier2D(pAskInput, Vec2(x: pAskInput.x + 120, y: pAskInput.y + 110), Vec2(x: 860, y: 750), pStandby2, u)
        curRot = sin(u * .pi) * 0.025
    } else if t < 5.42 {
        let u = easeInOutQuart(norm(t, 4.82, 5.38))
        curPos = cubicBezier2D(pStandby2, Vec2(x: 1020, y: 760), Vec2(x: pSendBtn.x - 40, y: pSendBtn.y + 95), pSendBtn, u)
        curRot = sin(u * .pi) * 0.04
    } else {
        curPos = pSendBtn
        curPress = (t <= 5.60) ? sin(norm(t, 5.38, 5.58) * .pi) : 0.0
    }

    for evt in [(0.00, pClick1), (3.64, pAskInput), (5.42, pSendBtn)] {
        let dt = t - evt.0
        if dt >= 0 && dt < 0.30 {
            let rp = easeOutCubic(dt / 0.30)
            let rad = 8.0 + 36.0 * rp
            ctx.saveGState()
            ctx.setStrokeColor(hex(0x18181B, alpha: 0.30 * (1.0 - rp)))
            ctx.setLineWidth(2.2 * (1.0 - rp) + 0.5)
            ctx.strokeEllipse(in: CGRect(x: evt.1.x - rad, y: evt.1.y - rad, width: rad * 2, height: rad * 2))
            ctx.restoreGState()
        }
    }

    let ptrScale = lerp(1.92, 2.25, zoomIn)
    drawMGPointer(ctx, tip: curPos, scale: ptrScale, rotRad: curRot, pressAmt: curPress, alpha: 1.0)
}

// MARK: - Studio Foley Audio

func synthesizeAudio(duration: Double) -> [Int16] {
    let sr = 44100.0
    let total = Int(duration * sr)
    var bufL = [Double](repeating: 0, count: total)
    var bufR = [Double](repeating: 0, count: total)

    func addClick(at t0: Double, freq: Double = 1320.0, amp: Double = 0.22) {
        let s0 = Int(t0 * sr), len = Int(0.045 * sr)
        for i in 0..<len {
            let idx = s0 + i; if idx < 0 || idx >= total { continue }
            let dt = Double(i) / sr
            let sig = sin(2 * .pi * freq * dt) * exp(-dt * 115.0) * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }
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
    func addPop(at t0: Double, freq: Double, amp: Double = 0.14) {
        let s0 = Int(t0 * sr), len = Int(0.18 * sr)
        for i in 0..<len {
            let idx = s0 + i; if idx < 0 || idx >= total { continue }
            let dt = Double(i) / sr
            let env = (1.0 - exp(-dt * 140.0)) * exp(-dt * 16.0)
            let sig = sin(2 * .pi * freq * dt) * env * amp
            bufL[idx] += sig; bufR[idx] += sig
        }
    }

    addClick(at: 0.02, freq: 1280, amp: 0.20)
    addPop(at: 0.38, freq: 523.25, amp: 0.12) // FigureLabs expand
    addWhoosh(at: 0.42, dur: 2.25, f0: 230, f1: 560, amp: 0.065)
    addPop(at: 0.88, freq: 659.25, amp: 0.12) // Claude
    addPop(at: 1.56, freq: 783.99, amp: 0.12) // Gemini
    addPop(at: 2.24, freq: 880.00, amp: 0.12) // ChatGPT
    // Snappy macro zoom-in whoosh
    addWhoosh(at: 3.12, dur: 0.32, f0: 300, f1: 560, amp: 0.07)
    addClick(at: 3.64, freq: 1320, amp: 0.18)
    // Smooth typing keystrokes (3.90 -> 5.14)
    for k in 0..<26 {
        let kt = lerp(3.90, 5.12, Double(k) / 25.0)
        addClick(at: kt, freq: 1450 + Double((k * 107) % 240), amp: 0.055)
    }
    // Click ↑ generate @ 5.42
    addClick(at: 5.42, freq: 1420, amp: 0.24)
    addPop(at: 5.44, freq: 587.33, amp: 0.11)
    addPop(at: 5.46, freq: 880.00, amp: 0.11)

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
        0.02, 0.30, 0.62, 1.24,
        1.92, 2.56, 2.98, 3.38,
        3.62, 3.84, 4.34, 4.86,
        5.22, 5.42, 5.62, 6.06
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

    let outURL = URL(fileURLWithPath: "\(previewDir)/s3_chatgpt_zoom_sheet.png")
    let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, sheetCtx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("PREVIEW OK: \(outURL.path)")
}

func renderMP4() {
    let outPath = "\(outputDir)/FigureLabs-S3-ChatGPTZoom.mp4"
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
    let vQueue = DispatchQueue(label: "v.enc.s3zoom")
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
    let aQueue = DispatchQueue(label: "a.enc.s3zoom")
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
