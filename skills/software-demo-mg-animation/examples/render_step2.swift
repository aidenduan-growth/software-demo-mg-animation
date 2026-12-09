import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AVFoundation
import VideoToolbox

// MARK: - Math & Easing Utilities

struct Vec2 {
    var x: Double
    var y: Double
    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec2, s: Double) -> Vec2 { Vec2(x: a.x * s, y: a.y * s) }
}

@inline(__always) func clamp01(_ v: Double) -> Double { min(1.0, max(0.0, v)) }
@inline(__always) func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) func norm(_ t: Double, _ t0: Double, _ t1: Double) -> Double {
    if t1 <= t0 { return t >= t1 ? 1.0 : 0.0 }
    return clamp01((t - t0) / (t1 - t0))
}

func easeOutCubic(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 3.0) }
func easeOutQuart(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 4.0) }
func easeOutQuint(_ t: Double) -> Double { let x = clamp01(t); return 1.0 - pow(1.0 - x, 5.0) }
func easeInCubic(_ t: Double) -> Double { let x = clamp01(t); return x * x * x }
func easeInOutCubic(_ t: Double) -> Double {
    let x = clamp01(t)
    return x < 0.5 ? 4.0 * x * x * x : 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0
}

func easeCursor(_ t: Double) -> Double {
    let x = clamp01(t)
    let p1x = 0.36, p2x = 0.14
    var u = x
    for _ in 0..<6 {
        let bx = 3.0 * (1.0 - u) * (1.0 - u) * u * p1x + 3.0 * (1.0 - u) * u * u * p2x + u * u * u
        let dbx = 3.0 * (1.0 - u) * (1.0 - u) * p1x + 6.0 * (1.0 - u) * u * (p2x - p1x) + 3.0 * u * u * (1.0 - p2x)
        if abs(dbx) < 1e-6 { break }
        u = clamp01(u - (bx - x) / dbx)
    }
    return 3.0 * (1.0 - u) * u * u + u * u * u
}

func easeOutBackSoft(_ t: Double, overshoot: Double = 0.85) -> Double {
    let x = clamp01(t)
    let c1 = overshoot
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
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

func clickPressScale(t: Double, clickTime: Double, duration: Double = 0.18, depth: Double = 0.06) -> Double {
    let dt = t - clickTime
    if dt < 0 || dt > duration { return 1.0 }
    let p = dt / duration
    if p < 0.35 {
        return 1.0 - depth * easeOutCubic(p / 0.35)
    } else {
        return (1.0 - depth) + depth * easeOutBackSoft((p - 0.35) / 0.65, overshoot: 0.6)
    }
}

// MARK: - Color & Drawing Primitives

func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) -> CGColor {
    CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}

func hex(_ value: UInt32, alpha: Double = 1.0) -> CGColor {
    rgba(Double((value >> 16) & 0xFF), Double((value >> 8) & 0xFF), Double(value & 0xFF), alpha)
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let r = min(radius, min(rect.width, rect.height) * 0.5)
    return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

func drawRoundedCard(
    _ ctx: CGContext,
    rect: CGRect,
    radius: CGFloat,
    fill: CGColor,
    stroke: CGColor? = nil,
    strokeWidth: CGFloat = 1.0,
    shadowBlur: CGFloat = 0,
    shadowY: CGFloat = 0,
    shadowAlpha: Double = 0,
    dashed: Bool = false
) {
    let path = roundedRectPath(rect, radius: radius)
    if shadowBlur > 0 && shadowAlpha > 0 {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -shadowY * 0.35), blur: shadowBlur * 0.45, color: rgba(15, 23, 42, shadowAlpha * 0.45))
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -shadowY), blur: shadowBlur, color: rgba(15, 23, 42, shadowAlpha))
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.restoreGState()
    } else {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.restoreGState()
    }
    if let stroke = stroke {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(strokeWidth)
        if dashed { ctx.setLineDash(phase: 0, lengths: [5, 4]) }
        ctx.strokePath()
        ctx.restoreGState()
    }
}

final class FontCache {
    static var cache: [String: CTFont] = [:]
    static func font(size: CGFloat, weight: String = "Regular") -> CTFont {
        let key = "\(weight)-\(size)"
        if let f = cache[key] { return f }
        let names: [String]
        switch weight {
        case "Medium":
            names = ["SFProText-Medium", "SFProDisplay-Medium", "HelveticaNeue-Medium", "Helvetica-Bold"]
        case "Semibold":
            names = ["SFProText-Semibold", "SFProDisplay-Semibold", "HelveticaNeue-Medium", "Helvetica-Bold"]
        case "Bold":
            names = ["SFProDisplay-Bold", "HelveticaNeue-Bold", "Helvetica-Bold"]
        default:
            names = ["SFProDisplay-Regular", "SFProText-Regular", "HelveticaNeue", "Helvetica"]
        }
        for name in names {
            let f = CTFontCreateWithName(name as CFString, size, nil)
            if (CTFontCopyPostScriptName(f) as String) == name || name == names.last {
                cache[key] = f
                return f
            }
        }
        let f = CTFontCreateWithName("HelveticaNeue" as CFString, size, nil)
        cache[key] = f
        return f
    }
}

func measureTextWidth(_ text: String, font: CTFont, tracking: CGFloat = 0) -> CGFloat {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

func drawText(
    _ ctx: CGContext,
    _ text: String,
    x: CGFloat,
    centerY: CGFloat,
    font: CTFont,
    color: CGColor,
    tracking: CGFloat = 0,
    align: String = "left"
) {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let capH = CTFontGetCapHeight(font)
    var drawX = x
    if align == "center" { drawX -= width * 0.5 }
    else if align == "right" { drawX -= width }
    let baselineY = centerY + capH * 0.5

    ctx.saveGState()
    ctx.translateBy(x: drawX, y: baselineY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textMatrix = .identity
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawImageTopLeft(_ ctx: CGContext, _ image: CGImage, in rect: CGRect, alpha: CGFloat = 1.0) {
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.interpolationQuality = .high
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

// MARK: - Crisp Vector Icons (Matching Latest FigureLabs Canvas UI)

func drawSparklesIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.8)
    ctx.setLineJoin(.round)

    let p = CGMutablePath()
    p.move(to: CGPoint(x: -1.5, y: -8.5))
    p.addQuadCurve(to: CGPoint(x: 5.5, y: -1.5), control: CGPoint(x: -0.5, y: -2.5))
    p.addQuadCurve(to: CGPoint(x: -1.5, y: 5.5), control: CGPoint(x: -0.5, y: -0.5))
    p.addQuadCurve(to: CGPoint(x: -8.5, y: -1.5), control: CGPoint(x: -2.5, y: -0.5))
    p.addQuadCurve(to: CGPoint(x: -1.5, y: -8.5), control: CGPoint(x: -2.5, y: -2.5))
    p.closeSubpath()
    ctx.addPath(p)
    ctx.strokePath()

    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: 5.0, y: -8.5, width: 3.2, height: 3.2))
    ctx.fillEllipse(in: CGRect(x: 5.5, y: 4.5, width: 2.6, height: 2.6))
    ctx.restoreGState()
}

func drawLassoPenIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.75)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Dashed loop
    ctx.saveGState()
    ctx.setLineDash(phase: 0, lengths: [3.2, 2.8])
    ctx.strokeEllipse(in: CGRect(x: -8.5, y: -5.0, width: 13.5, height: 12.0))
    ctx.restoreGState()

    // Small pen nib top-right
    ctx.move(to: CGPoint(x: 1.0, y: 1.5))
    ctx.addLine(to: CGPoint(x: 7.8, y: -5.5))
    ctx.addLine(to: CGPoint(x: 5.2, y: -8.0))
    ctx.addLine(to: CGPoint(x: -1.6, y: -1.0))
    ctx.closePath()
    ctx.strokePath()
    ctx.restoreGState()
}

func drawTextEditIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.8)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Diagonal pencil + baseline
    let p = CGMutablePath()
    p.move(to: CGPoint(x: -7.5, y: 7.5))
    p.addLine(to: CGPoint(x: -6.2, y: 2.5))
    p.addLine(to: CGPoint(x: 4.0, y: -7.8))
    p.addLine(to: CGPoint(x: 7.8, y: -4.0))
    p.addLine(to: CGPoint(x: -2.5, y: 6.2))
    p.closeSubpath()
    ctx.addPath(p)
    ctx.strokePath()

    ctx.move(to: CGPoint(x: -7.5, y: 8.2))
    ctx.addLine(to: CGPoint(x: 8.0, y: 8.2))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawLayersIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.75)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let top = CGMutablePath()
    top.move(to: CGPoint(x: 0, y: -8.2))
    top.addLine(to: CGPoint(x: 8.5, y: -3.5))
    top.addLine(to: CGPoint(x: 0, y: 1.2))
    top.addLine(to: CGPoint(x: -8.5, y: -3.5))
    top.closeSubpath()
    ctx.addPath(top)
    ctx.strokePath()

    ctx.move(to: CGPoint(x: -8.5, y: 1.5))
    ctx.addLine(to: CGPoint(x: 0, y: 6.0))
    ctx.addLine(to: CGPoint(x: 8.5, y: 1.5))
    ctx.strokePath()

    ctx.move(to: CGPoint(x: -8.5, y: 5.5))
    ctx.addLine(to: CGPoint(x: 0, y: 10.0))
    ctx.addLine(to: CGPoint(x: 8.5, y: 5.5))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawChevronDown(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let r = size * 0.35
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.6)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: -r, y: -r * 0.4))
    ctx.addLine(to: CGPoint(x: 0, y: r * 0.55))
    ctx.addLine(to: CGPoint(x: r, y: -r * 0.4))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawDownloadIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.9)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    ctx.move(to: CGPoint(x: 0, y: -8.0))
    ctx.addLine(to: CGPoint(x: 0, y: 3.5))
    ctx.move(to: CGPoint(x: -4.8, y: -1.0))
    ctx.addLine(to: CGPoint(x: 0, y: 3.8))
    ctx.addLine(to: CGPoint(x: 4.8, y: -1.0))
    ctx.move(to: CGPoint(x: -8.0, y: 5.5))
    ctx.addLine(to: CGPoint(x: -8.0, y: 8.2))
    ctx.addLine(to: CGPoint(x: 8.0, y: 8.2))
    ctx.addLine(to: CGPoint(x: 8.0, y: 5.5))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawBrushPenIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.9)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: -7.0, y: 7.0))
    p.addLine(to: CGPoint(x: -5.5, y: 2.0))
    p.addLine(to: CGPoint(x: 4.2, y: -7.5))
    p.addLine(to: CGPoint(x: 7.5, y: -4.2))
    p.addLine(to: CGPoint(x: -2.0, y: 5.5))
    p.closeSubpath()
    ctx.addPath(p)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawPaperPlaneIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.85)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 8.5, y: -8.5))
    p.addLine(to: CGPoint(x: -8.5, y: -1.2))
    p.addLine(to: CGPoint(x: -1.5, y: 1.8))
    p.addLine(to: CGPoint(x: 1.5, y: 8.5))
    p.closeSubpath()
    ctx.addPath(p)
    ctx.strokePath()
    ctx.move(to: CGPoint(x: 8.5, y: -8.5))
    ctx.addLine(to: CGPoint(x: -1.5, y: 1.8))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawMiniSparkleWhite(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 18.0
    ctx.scaleBy(x: s, y: s)
    ctx.setFillColor(color)
    let star = CGMutablePath()
    star.move(to: CGPoint(x: 0, y: -7.5))
    star.addQuadCurve(to: CGPoint(x: 7.5, y: 0), control: CGPoint(x: 1.2, y: -1.2))
    star.addQuadCurve(to: CGPoint(x: 0, y: 7.5), control: CGPoint(x: 1.2, y: 1.2))
    star.addQuadCurve(to: CGPoint(x: -7.5, y: 0), control: CGPoint(x: -1.2, y: 1.2))
    star.addQuadCurve(to: CGPoint(x: 0, y: -7.5), control: CGPoint(x: -1.2, y: -1.2))
    star.closeSubpath()
    ctx.addPath(star)
    ctx.fillPath()
    ctx.restoreGState()
}

func drawUndoArrowIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor, flip: Bool = false) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: flip ? -s : s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.9)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    ctx.move(to: CGPoint(x: -4.5, y: -7.0))
    ctx.addLine(to: CGPoint(x: -8.2, y: -3.2))
    ctx.addLine(to: CGPoint(x: -4.5, y: 0.5))
    ctx.move(to: CGPoint(x: -7.8, y: -3.2))
    ctx.addLine(to: CGPoint(x: 2.2, y: -3.2))
    ctx.addCurve(to: CGPoint(x: 2.2, y: 7.0), control1: CGPoint(x: 8.8, y: -3.2), control2: CGPoint(x: 8.8, y: 7.0))
    ctx.addLine(to: CGPoint(x: -3.5, y: 7.0))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawCursor(_ ctx: CGContext, pos: Vec2, scale: Double, alpha: Double) {
    if alpha <= 0.001 { return }
    ctx.saveGState()
    ctx.setAlpha(CGFloat(alpha))
    ctx.translateBy(x: CGFloat(pos.x), y: CGFloat(pos.y))
    ctx.scaleBy(x: CGFloat(scale * 1.18), y: CGFloat(scale * 1.18))

    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: 0))
    path.addLine(to: CGPoint(x: 0, y: 24.5))
    path.addLine(to: CGPoint(x: 6.2, y: 18.8))
    path.addLine(to: CGPoint(x: 10.6, y: 27.6))
    path.addLine(to: CGPoint(x: 14.2, y: 25.8))
    path.addLine(to: CGPoint(x: 9.8, y: 17.0))
    path.addLine(to: CGPoint(x: 17.6, y: 17.0))
    path.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 1.5, height: -3.5), blur: 6.0, color: rgba(0, 0, 0, 0.22))
    ctx.addPath(path)
    ctx.setFillColor(hex(0x111111))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.addPath(path)
    ctx.setStrokeColor(hex(0xFFFFFF))
    ctx.setLineWidth(2.4)
    ctx.setLineJoin(.round)
    ctx.strokePath()

    ctx.addPath(path)
    ctx.setFillColor(hex(0x111111))
    ctx.fillPath()
    ctx.restoreGState()
}

func drawClickRipple(_ ctx: CGContext, pos: Vec2, t: Double, clickTime: Double, color: CGColor = rgba(37, 99, 235, 1.0)) {
    let dt = t - clickTime
    let dur = 0.38
    if dt < 0 || dt > dur { return }
    let p = easeOutQuart(dt / dur)
    let radius = CGFloat(6.0 + p * 26.0)
    let alpha = CGFloat((1.0 - p) * 0.24)
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(2.0)
    ctx.strokeEllipse(in: CGRect(x: CGFloat(pos.x) - radius, y: CGFloat(pos.y) - radius, width: radius * 2, height: radius * 2))
    ctx.restoreGState()
}

// MARK: - Scene Geometry & Timeline (7.40s @ 60fps = 444 frames)

let W = 1920
let H = 1080
let FPS = 60
let TOTAL_DURATION = 7.40

// Illustration frame (exact 1024x764 ratio, centered with generous studio margins)
let imgW: CGFloat = 944
let imgH: CGFloat = 704
let imgX: CGFloat = CGFloat(W - Int(imgW)) * 0.5 // 488
let imgY: CGFloat = 172

// Top toolbar center Y
let topBarY: CGFloat = 74
let topBarH: CGFloat = 64
let topBarCenterY: CGFloat = topBarY + topBarH * 0.5

// Bottom dock center Y
let botBarY: CGFloat = 944
let botBarH: CGFloat = 68
let botBarCenterY: CGFloat = botBarY + botBarH * 0.5

// Exact button centers on Main Top Bar (width 944, centered at W/2 = 960 -> x: 488..1432)
let pRegionRedrawBtn = Vec2(x: 750, y: Double(topBarCenterY))
let pTextEditBtn     = Vec2(x: 928, y: Double(topBarCenterY))

// Exact button centers on Region Redraw Bottom Prompt Bar (width 780, centered -> x: 570..1350)
let pRedrawInput = Vec2(x: 820, y: Double(botBarCenterY))
let pRedrawSend  = Vec2(x: 1262, y: Double(botBarCenterY))

// Exact button center on Text Edit Top Bar (width 430, centered -> x: 745..1175)
let pTextApplyBtn = Vec2(x: 1002, y: Double(topBarCenterY))

// Macrophage text box on the 944x704 rendered illustration (mapped from 1024x764 scan: x=156..284, y=422..452)
func imgRect(_ nx0: CGFloat, _ ny0: CGFloat, _ nx1: CGFloat, _ ny1: CGFloat) -> CGRect {
    CGRect(
        x: imgX + nx0 * imgW,
        y: imgY + ny0 * imgH,
        width: (nx1 - nx0) * imgW,
        height: (ny1 - ny0) * imgH
    )
}
let macrophageBox = imgRect(154.0 / 1024.0, 422.0 / 764.0, 286.0 / 1024.0, 454.0 / 764.0)
let pMacrophageText = Vec2(x: Double(macrophageBox.midX + 4), y: Double(macrophageBox.midY + 2))

// Edit Text Modal geometry (positioned cleanly to the right of Macrophage label)
let modalRect = CGRect(x: 760, y: 420, width: 452, height: 220)
let pModalSaveBtn = Vec2(x: Double(modalRect.maxX - 66), y: Double(modalRect.maxY - 38))

// Timeline events
let tClickRegionRedraw: Double = 0.52
let tBrushStart: Double        = 1.06
let tBrushEnd: Double          = 1.76
let tClickInput: Double        = 2.16
let tTypeStart: Double         = 2.20
let tTypeEnd: Double           = 2.74
let tClickSend: Double         = 3.04
let tSwapStart: Double         = 3.12
let tSwapEnd: Double           = 3.74
let tExitRedraw: Double        = 3.84

let tClickTextEdit: Double     = 4.42
let tClickMacrophage: Double   = 5.14
let tModalOpen: Double         = 5.16
let tModalTypeStart: Double    = 5.44
let tModalTypeEnd: Double      = 5.84
let tClickModalSave: Double    = 6.14
let tModalClose: Double        = 6.18
let tClickApply: Double        = 6.66
let tExitTextEdit: Double      = 6.72

// Organic closed blue brush loop around the 3 signaling arrows inside the central Macrophage
func brushPoint(progress p: Double) -> Vec2 {
    let angle = -Double.pi * 0.65 + p * Double.pi * 2.05
    let cx = Double(imgX + imgW * 0.495)
    let cy = Double(imgY + imgH * 0.490)
    let rx = Double(imgW * 0.175)
    let ry = Double(imgH * 0.145)
    // Gentle organic hand-drawn wobble
    let wobble = 1.0 + 0.045 * sin(angle * 3.0 + 0.6) - 0.03 * cos(angle * 2.0)
    return Vec2(x: cx + cos(angle) * rx * wobble, y: cy + sin(angle) * ry * wobble)
}

// MARK: - Smooth Curved Cursor Trajectory

func computeCursor(t: Double) -> (pos: Vec2, scale: Double, alpha: Double) {
    let pStart = Vec2(x: 640, y: 210)
    let pBrush0 = brushPoint(progress: 0.0)
    let pBrush1 = brushPoint(progress: 1.0)

    var pos = pStart
    if t < 0.46 {
        pos = arcPoint(pStart, pRegionRedrawBtn, bend: -0.15, t: easeCursor(norm(t, 0.0, 0.46)))
    } else if t < 0.72 {
        pos = pRegionRedrawBtn
    } else if t < tBrushStart {
        pos = arcPoint(pRegionRedrawBtn, pBrush0, bend: 0.14, t: easeCursor(norm(t, 0.72, tBrushStart)))
    } else if t < tBrushEnd {
        pos = brushPoint(progress: easeInOutCubic(norm(t, tBrushStart, tBrushEnd)))
    } else if t < 2.12 {
        pos = arcPoint(pBrush1, pRedrawInput, bend: 0.14, t: easeCursor(norm(t, tBrushEnd, 2.12)))
    } else if t < 2.68 {
        pos = pRedrawInput
    } else if t < 2.98 {
        pos = arcPoint(pRedrawInput, pRedrawSend, bend: -0.08, t: easeCursor(norm(t, 2.68, 2.98)))
    } else if t < 3.92 {
        pos = pRedrawSend
    } else if t < 4.36 {
        pos = arcPoint(pRedrawSend, pTextEditBtn, bend: 0.12, t: easeCursor(norm(t, 3.92, 4.36)))
    } else if t < 4.62 {
        pos = pTextEditBtn
    } else if t < 5.08 {
        pos = arcPoint(pTextEditBtn, pMacrophageText, bend: -0.12, t: easeCursor(norm(t, 4.62, 5.08)))
    } else if t < 5.76 {
        pos = pMacrophageText
    } else if t < 6.08 {
        pos = arcPoint(pMacrophageText, pModalSaveBtn, bend: 0.12, t: easeCursor(norm(t, 5.76, 6.08)))
    } else if t < 6.26 {
        pos = pModalSaveBtn
    } else if t < 6.60 {
        pos = arcPoint(pModalSaveBtn, pTextApplyBtn, bend: -0.14, t: easeCursor(norm(t, 6.26, 6.60)))
    } else {
        pos = pTextApplyBtn
    }

    let clicks = [tClickRegionRedraw, tClickInput, tClickSend, tClickTextEdit, tClickMacrophage, tClickModalSave, tClickApply]
    var scale = 1.0
    for c in clicks {
        scale *= clickPressScale(t: t, clickTime: c, duration: 0.17, depth: 0.13)
    }

    let alphaIn = easeOutCubic(norm(t, 0.0, 0.18))
    let alphaOut = 1.0 - easeInCubic(norm(t, 6.95, 7.25))
    return (pos, scale, alphaIn * alphaOut)
}

// MARK: - Main Step 2 Renderer

final class Step2Renderer {
    let beforeImg: CGImage
    let afterImg: CGImage
    let colorSpace = CGColorSpaceCreateDeviceRGB()

    init(assetsDir: String) {
        func load(_ name: String) -> CGImage {
            let url = URL(fileURLWithPath: "\(assetsDir)/\(name)")
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                fatalError("Missing asset: \(name)")
            }
            return img
        }
        self.beforeImg = load("step2_before.jpg")
        self.afterImg = load("step2_after.jpg")
    }

    func drawFrame(into ctx: CGContext, time t: Double) {
        ctx.saveGState()
        // Airy light-gray/white canvas matching real FigureLabs workspace screenshot
        ctx.setFillColor(hex(0xF8FAFC))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

        // Top-left origin
        ctx.translateBy(x: 0, y: CGFloat(H))
        ctx.scaleBy(x: 1, y: -1)

        let cursor = computeCursor(t: t)

        // Mode transition factors
        let redrawMode = easeOutQuart(norm(t, tClickRegionRedraw, tClickRegionRedraw + 0.28))
            * (1.0 - easeOutQuart(norm(t, tExitRedraw, tExitRedraw + 0.26)))
        let textMode = easeOutQuart(norm(t, tClickTextEdit, tClickTextEdit + 0.28))
            * (1.0 - easeOutQuart(norm(t, tExitTextEdit, tExitTextEdit + 0.26)))
        let swapP = easeInOutCubic(norm(t, tSwapStart + 0.14, tSwapEnd))
        let textSavedP = easeOutQuart(norm(t, tClickModalSave, tClickModalSave + 0.20))

        // 1. Center Illustration Card
        let frameRect = CGRect(x: imgX, y: imgY, width: imgW, height: imgH)
        drawRoundedCard(ctx, rect: frameRect, radius: 4, fill: hex(0xFFFFFF), shadowBlur: 24, shadowY: 8, shadowAlpha: 0.05)

        // Draw before -> after crossfade cleanly
        if swapP < 0.999 {
            drawImageTopLeft(ctx, beforeImg, in: frameRect, alpha: 1.0)
        }
        if swapP > 0.001 {
            drawImageTopLeft(ctx, afterImg, in: frameRect, alpha: CGFloat(swapP))
        }

        // Clean code-rendered Text Edit update: "Macrophage" -> "M2 Macrophage" right on the white area!
        if textSavedP > 0.001 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(textSavedP))
            // Cover original "Macrophage" pixels cleanly with pure white (keeping the leader line intact!)
            let coverRect = CGRect(x: macrophageBox.minX - 2, y: macrophageBox.minY - 2, width: macrophageBox.width + 2, height: macrophageBox.height + 4)
            ctx.setFillColor(hex(0xFFFFFF))
            ctx.fill(coverRect)

            // Draw crisp "M2 Macrophage" right-aligned cleanly to the leader line!
            let labelFont = FontCache.font(size: 20.5, weight: "Regular")
            drawText(
                ctx,
                "M2 Macrophage",
                x: macrophageBox.maxX - 2,
                centerY: macrophageBox.midY - 0.5,
                font: labelFont,
                color: hex(0x111827),
                tracking: -0.2,
                align: "right"
            )
            ctx.restoreGState()

            // Brief subtle blue confirmation pulse right after saving
            let flashP = norm(t, tClickModalSave, tClickModalSave + 0.45)
            if flashP < 1.0 {
                let flashAlpha = sin(flashP * Double.pi) * 0.22
                let highlightR = CGRect(x: macrophageBox.minX - 38, y: macrophageBox.minY - 3, width: macrophageBox.width + 42, height: macrophageBox.height + 6)
                drawRoundedCard(ctx, rect: highlightR, radius: 6, fill: rgba(59, 130, 246, flashAlpha), stroke: rgba(59, 130, 246, flashAlpha * 2.2), strokeWidth: 1.5)
            }
        }

        // 2. Animated Blue Brush Stroke during Region Redraw
        let brushVis = (t >= tBrushStart) ? (1.0 - easeInOutCubic(norm(t, tSwapStart + 0.10, tSwapEnd - 0.08))) : 0.0
        if brushVis > 0.001 {
            let drawP = easeInOutCubic(norm(t, tBrushStart, tBrushEnd))
            let steps = max(2, Int(round(drawP * 110.0)))
            let strokePath = CGMutablePath()
            let p0 = brushPoint(progress: 0.0)
            strokePath.move(to: CGPoint(x: p0.x, y: p0.y))
            for i in 1...steps {
                let fp = Double(i) / 110.0
                let pt = brushPoint(progress: min(drawP, fp))
                strokePath.addLine(to: CGPoint(x: pt.x, y: pt.y))
            }

            ctx.saveGState()
            ctx.setAlpha(CGFloat(brushVis))
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            // Soft outer blue highlighter halo
            ctx.addPath(strokePath)
            ctx.setStrokeColor(rgba(59, 130, 246, 0.34))
            ctx.setLineWidth(18.0)
            ctx.strokePath()
            // Crisp inner blue ink core
            ctx.addPath(strokePath)
            ctx.setStrokeColor(rgba(37, 99, 235, 0.88))
            ctx.setLineWidth(4.5)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // 3. Soft Shimmer Sweep across redrawn region right after clicking Send
        let shimmerP = norm(t, tSwapStart, tSwapEnd)
        if shimmerP > 0.001 && shimmerP < 0.999 {
            ctx.saveGState()
            let oval = CGRect(x: imgX + imgW * 0.28, y: imgY + imgH * 0.31, width: imgW * 0.43, height: imgH * 0.36)
            ctx.addEllipse(in: oval)
            ctx.clip()
            let sweepX = lerp(Double(oval.minX - 120), Double(oval.maxX + 120), easeInOutCubic(shimmerP))
            let shimAlpha = sin(shimmerP * Double.pi) * 0.55
            let sColors = [
                rgba(255, 255, 255, 0.0),
                rgba(191, 219, 254, shimAlpha),
                rgba(255, 255, 255, shimAlpha * 1.15),
                rgba(191, 219, 254, shimAlpha),
                rgba(255, 255, 255, 0.0)
            ] as CFArray
            let sLocs: [CGFloat] = [0.0, 0.3, 0.5, 0.7, 1.0]
            if let grad = CGGradient(colorsSpace: colorSpace, colors: sColors, locations: sLocs) {
                ctx.drawLinearGradient(
                    grad,
                    start: CGPoint(x: sweepX - 90, y: Double(oval.minY)),
                    end: CGPoint(x: sweepX + 90, y: Double(oval.maxY)),
                    options: []
                )
            }
            ctx.restoreGState()
        }

        // 4. Text Edit Detected Editable Bounding Boxes
        if textMode > 0.001 {
            let detectedBoxes: [(CGRect, Bool)] = [
                (imgRect(12.0/1024, 12.0/764, 336.0/1024, 42.0/764), false),
                (imgRect(584.0/1024, 88.0/764, 686.0/1024, 148.0/764), false),
                (textSavedP > 0.5
                    ? CGRect(x: macrophageBox.minX - 38, y: macrophageBox.minY - 2, width: macrophageBox.width + 40, height: macrophageBox.height + 4)
                    : macrophageBox, true),
                (imgRect(838.0/1024, 276.0/764, 948.0/1024, 330.0/764), false),
                (imgRect(34.0/1024, 722.0/764, 304.0/1024, 754.0/764), false),
                (imgRect(386.0/1024, 722.0/764, 624.0/1024, 754.0/764), false),
                (imgRect(768.0/1024, 722.0/764, 956.0/1024, 754.0/764), false),
            ]
            let hoverMacro = easeOutCubic(norm(t, 4.90, 5.10))
            ctx.saveGState()
            ctx.setAlpha(CGFloat(textMode))
            for (box, isTarget) in detectedBoxes {
                let r = box.insetBy(dx: -5, dy: -3)
                if isTarget {
                    let fillA = lerp(0.06, 0.16, hoverMacro)
                    let strokeA = lerp(0.55, 0.95, hoverMacro)
                    drawRoundedCard(ctx, rect: r, radius: 5, fill: rgba(59, 130, 246, fillA), stroke: rgba(37, 99, 235, strokeA), strokeWidth: CGFloat(lerp(1.3, 2.0, hoverMacro)))
                } else {
                    drawRoundedCard(ctx, rect: r, radius: 5, fill: rgba(59, 130, 246, 0.045), stroke: rgba(59, 130, 246, 0.42), strokeWidth: 1.1, dashed: true)
                }
            }
            ctx.restoreGState()
        }

        // 5. Blue Selection Bounding Frame + Corner/Edge Handles (fades gently when in editing sub-mode)
        let selAlpha = 1.0 - 0.72 * max(redrawMode, textMode)
        ctx.saveGState()
        ctx.setAlpha(CGFloat(selAlpha))
        ctx.setStrokeColor(hex(0x3B82F6))
        ctx.setLineWidth(1.8)
        ctx.stroke(frameRect)

        // 4 square corner handles
        let corners = [
            CGPoint(x: frameRect.minX, y: frameRect.minY),
            CGPoint(x: frameRect.maxX, y: frameRect.minY),
            CGPoint(x: frameRect.minX, y: frameRect.maxY),
            CGPoint(x: frameRect.maxX, y: frameRect.maxY),
        ]
        for pt in corners {
            let hr = CGRect(x: pt.x - 4.5, y: pt.y - 4.5, width: 9, height: 9)
            ctx.setFillColor(hex(0xFFFFFF))
            ctx.fill(hr)
            ctx.setStrokeColor(hex(0x2563EB))
            ctx.setLineWidth(1.8)
            ctx.stroke(hr)
        }
        // 4 edge pill handles
        let hPillTop = CGRect(x: frameRect.midX - 9, y: frameRect.minY - 2.5, width: 18, height: 5)
        let hPillBot = CGRect(x: frameRect.midX - 9, y: frameRect.maxY - 2.5, width: 18, height: 5)
        let vPillL   = CGRect(x: frameRect.minX - 2.5, y: frameRect.midY - 9, width: 5, height: 18)
        let vPillR   = CGRect(x: frameRect.maxX - 2.5, y: frameRect.midY - 9, width: 5, height: 18)
        for pr in [hPillTop, hPillBot, vPillL, vPillR] {
            drawRoundedCard(ctx, rect: pr, radius: 2.5, fill: hex(0x2563EB))
        }

        // Caption below bottom-left: Image 560 × 418
        let capY = frameRect.maxY + 22
        let capRect = CGRect(x: frameRect.minX + 2, y: capY - 7, width: 14, height: 14)
        ctx.setStrokeColor(hex(0x64748B))
        ctx.setLineWidth(1.3)
        ctx.addPath(roundedRectPath(capRect, radius: 2.5))
        ctx.strokePath()
        drawText(ctx, "Image  560 × 418", x: frameRect.minX + 23, centerY: capY, font: FontCache.font(size: 14.5, weight: "Regular"), color: hex(0x64748B))
        ctx.restoreGState()

        // 6. Top Floating Toolbar (Morphs smoothly between Main / Region Redraw / Text Edit)
        drawTopToolbar(ctx, t: t, redrawMode: redrawMode, textMode: textMode)

        // 7. Bottom Floating Dock (Morphs smoothly between Canvas Dock <-> Redraw Prompt Capsule, NO bottom-left zoom widget!)
        drawBottomDock(ctx, t: t, redrawMode: redrawMode)

        // 8. Edit Text Modal (Springs cleanly open when Macrophage is clicked)
        drawEditTextModal(ctx, t: t)

        // 9. Click Ripples
        let clickEvents: [(Double, Vec2)] = [
            (tClickRegionRedraw, pRegionRedrawBtn),
            (tClickInput, pRedrawInput),
            (tClickSend, pRedrawSend),
            (tClickTextEdit, pTextEditBtn),
            (tClickMacrophage, pMacrophageText),
            (tClickModalSave, pModalSaveBtn),
            (tClickApply, pTextApplyBtn),
        ]
        for (ct, cp) in clickEvents {
            drawClickRipple(ctx, pos: cp, t: t, clickTime: ct)
        }

        // 10. Crisp Vector Cursor
        drawCursor(ctx, pos: cursor.pos, scale: cursor.scale, alpha: cursor.alpha)

        ctx.restoreGState()
    }

    // MARK: - Top Floating Toolbar

    private func drawTopToolbar(_ ctx: CGContext, t: Double, redrawMode: Double, textMode: Double) {
        let mainAlpha = clamp01(1.0 - max(redrawMode, textMode) * 1.4)
        let redrawAlpha = clamp01((redrawMode - 0.15) / 0.85)
        let textAlpha = clamp01((textMode - 0.15) / 0.85)

        // Smoothly interpolate outer pill width!
        let baseW: CGFloat = 944
        let redrawW: CGFloat = 860
        let textW: CGFloat = 430
        var curW = baseW
        curW = CGFloat(lerp(Double(curW), Double(redrawW), redrawMode))
        curW = CGFloat(lerp(Double(curW), Double(textW), textMode))

        let barRect = CGRect(x: (CGFloat(W) - curW) * 0.5, y: topBarY, width: curW, height: topBarH)
        drawRoundedCard(
            ctx, rect: barRect, radius: 24,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.065),
            strokeWidth: 1.1,
            shadowBlur: 28, shadowY: 10, shadowAlpha: 0.08
        )

        let font = FontCache.font(size: 18, weight: "Medium")
        let cy = topBarCenterY

        // 6a. Main Toolbar Items
        if mainAlpha > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(mainAlpha))
            let x0 = barRect.minX

            // Quick Edit
            drawSparklesIcon(ctx, cx: x0 + 44, cy: cy, size: 19, color: hex(0x334155))
            drawText(ctx, "Quick Edit", x: x0 + 62, centerY: cy, font: font, color: hex(0x1E293B), tracking: -0.2)

            // Region Redraw (hover/press feedback — strictly while cursor hovers before click)
            let rrHover = (t < tClickRegionRedraw + 0.15) ? easeOutCubic(norm(t, 0.34, 0.50)) * (1.0 - redrawMode) : 0.0
            let rrPress = clickPressScale(t: t, clickTime: tClickRegionRedraw, duration: 0.16, depth: 0.05)
            let rrRect = CGRect(x: x0 + 184, y: cy - 22, width: 174, height: 44)
            ctx.saveGState()
            ctx.translateBy(x: rrRect.midX, y: rrRect.midY)
            ctx.scaleBy(x: CGFloat(rrPress), y: CGFloat(rrPress))
            ctx.translateBy(x: -rrRect.midX, y: -rrRect.midY)
            if rrHover > 0.01 {
                drawRoundedCard(ctx, rect: rrRect, radius: 14, fill: rgba(59, 130, 246, 0.08 * rrHover))
            }
            drawLassoPenIcon(ctx, cx: rrRect.minX + 24, cy: cy, size: 19, color: rrHover > 0.3 ? hex(0x2563EB) : hex(0x334155))
            drawText(ctx, "Region Redraw", x: rrRect.minX + 42, centerY: cy, font: font, color: rrHover > 0.3 ? hex(0x2563EB) : hex(0x1E293B), tracking: -0.2)
            ctx.restoreGState()

            // Text Edit (hover/press feedback — strictly while cursor hovers before click)
            let teHover = (t >= 4.18 && t < tClickTextEdit + 0.15) ? easeOutCubic(norm(t, 4.18, 4.38)) * (1.0 - textMode) : 0.0
            let tePress = clickPressScale(t: t, clickTime: tClickTextEdit, duration: 0.16, depth: 0.05)
            let teRect = CGRect(x: x0 + 372, y: cy - 22, width: 136, height: 44)
            ctx.saveGState()
            ctx.translateBy(x: teRect.midX, y: teRect.midY)
            ctx.scaleBy(x: CGFloat(tePress), y: CGFloat(tePress))
            ctx.translateBy(x: -teRect.midX, y: -teRect.midY)
            if teHover > 0.01 {
                drawRoundedCard(ctx, rect: teRect, radius: 14, fill: rgba(59, 130, 246, 0.08 * teHover))
            }
            drawTextEditIcon(ctx, cx: teRect.minX + 24, cy: cy, size: 18, color: teHover > 0.3 ? hex(0x2563EB) : hex(0x334155))
            drawText(ctx, "Text Edit", x: teRect.minX + 42, centerY: cy, font: font, color: teHover > 0.3 ? hex(0x2563EB) : hex(0x1E293B), tracking: -0.2)
            ctx.restoreGState()

            // Split Layers v
            drawLayersIcon(ctx, cx: x0 + 544, cy: cy, size: 18, color: hex(0x334155))
            drawText(ctx, "Split Layers", x: x0 + 562, centerY: cy, font: font, color: hex(0x1E293B), tracking: -0.2)
            drawChevronDown(ctx, cx: x0 + 676, cy: cy + 1, size: 12, color: hex(0x64748B))

            // More (...) with tiny red dot
            for d in -1...1 {
                ctx.setFillColor(hex(0x334155))
                ctx.fillEllipse(in: CGRect(x: x0 + 732 + CGFloat(d) * 6.5 - 1.8, y: cy - 1.8, width: 3.6, height: 3.6))
            }
            ctx.setFillColor(hex(0xEF4444))
            ctx.fillEllipse(in: CGRect(x: x0 + 744, y: cy - 14, width: 7.5, height: 7.5))

            // Dark Export pill
            let expRect = CGRect(x: barRect.maxX - 154, y: cy - 22, width: 140, height: 44)
            drawRoundedCard(ctx, rect: expRect, radius: 22, fill: hex(0x262626))
            drawDownloadIcon(ctx, cx: expRect.minX + 28, cy: cy, size: 16, color: hex(0xFFFFFF))
            drawText(ctx, "Export", x: expRect.minX + 46, centerY: cy, font: font, color: hex(0xFFFFFF), tracking: -0.15)
            drawChevronDown(ctx, cx: expRect.maxX - 22, cy: cy + 1, size: 11, color: rgba(255, 255, 255, 0.85))
            ctx.restoreGState()
        }

        // 6b. Region Redraw Active Bar (Matching screenshot 3!)
        if redrawAlpha > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(redrawAlpha))
            let x0 = barRect.minX + 12

            // Active soft blue pill: Region Redraw
            let rrPill = CGRect(x: x0, y: cy - 21, width: 176, height: 42)
            drawRoundedCard(ctx, rect: rrPill, radius: 21, fill: hex(0xEEF4FF))
            drawLassoPenIcon(ctx, cx: rrPill.minX + 24, cy: cy, size: 18, color: hex(0x2563EB))
            drawText(ctx, "Region Redraw", x: rrPill.minX + 42, centerY: cy, font: font, color: hex(0x2563EB), tracking: -0.2)

            // Segmented Brush / Rect pill
            let segRect = CGRect(x: rrPill.maxX + 12, y: cy - 22, width: 96, height: 44)
            drawRoundedCard(ctx, rect: segRect, radius: 22, fill: hex(0xFFFFFF), stroke: hex(0xE2E8F0), strokeWidth: 1.2)
            let brushCircle = CGRect(x: segRect.minX + 3, y: segRect.minY + 3, width: 38, height: 38)
            drawRoundedCard(ctx, rect: brushCircle, radius: 19, fill: hex(0x2563EB))
            drawBrushPenIcon(ctx, cx: brushCircle.midX, cy: brushCircle.midY, size: 17, color: hex(0xFFFFFF))
            ctx.setStrokeColor(hex(0x475569))
            ctx.setLineWidth(1.7)
            ctx.addPath(roundedRectPath(CGRect(x: segRect.maxX - 33, y: cy - 6, width: 16, height: 12), radius: 2))
            ctx.strokePath()

            // • 4px v
            let pxRect = CGRect(x: segRect.maxX + 12, y: cy - 21, width: 92, height: 42)
            drawRoundedCard(ctx, rect: pxRect, radius: 21, fill: hex(0xFFFFFF), stroke: hex(0xE2E8F0), strokeWidth: 1.2)
            ctx.setFillColor(hex(0x334155))
            ctx.fillEllipse(in: CGRect(x: pxRect.minX + 16, y: cy - 2.5, width: 5, height: 5))
            drawText(ctx, "4px", x: pxRect.minX + 28, centerY: cy, font: font, color: hex(0x334155))
            drawChevronDown(ctx, cx: pxRect.maxX - 16, cy: cy + 1, size: 11, color: hex(0x64748B))

            // ● Blue v
            let colRect = CGRect(x: pxRect.maxX + 10, y: cy - 21, width: 108, height: 42)
            drawRoundedCard(ctx, rect: colRect, radius: 21, fill: hex(0xFFFFFF), stroke: hex(0xE2E8F0), strokeWidth: 1.2)
            ctx.setFillColor(hex(0x3B82F6))
            ctx.fillEllipse(in: CGRect(x: colRect.minX + 15, y: cy - 6, width: 12, height: 12))
            drawText(ctx, "Blue", x: colRect.minX + 34, centerY: cy, font: font, color: hex(0x334155))
            drawChevronDown(ctx, cx: colRect.maxX - 16, cy: cy + 1, size: 11, color: hex(0x64748B))

            // Dark Undo pill
            let undoRect = CGRect(x: colRect.maxX + 12, y: cy - 21, width: 102, height: 42)
            drawRoundedCard(ctx, rect: undoRect, radius: 21, fill: hex(0x262626))
            drawUndoArrowIcon(ctx, cx: undoRect.minX + 26, cy: cy, size: 16, color: hex(0xFFFFFF))
            drawText(ctx, "Undo", x: undoRect.minX + 42, centerY: cy, font: font, color: hex(0xFFFFFF))

            // Clear all | Close
            drawText(ctx, "Clear all", x: undoRect.maxX + 20, centerY: cy, font: font, color: hex(0x64748B))
            ctx.setStrokeColor(hex(0xE2E8F0))
            ctx.setLineWidth(1.2)
            ctx.move(to: CGPoint(x: barRect.maxX - 88, y: cy - 12))
            ctx.addLine(to: CGPoint(x: barRect.maxX - 88, y: cy + 12))
            ctx.strokePath()
            drawText(ctx, "Close", x: barRect.maxX - 46, centerY: cy, font: font, color: hex(0x1E293B), align: "center")
            ctx.restoreGState()
        }

        // 6c. Text Edit Active Bar
        if textAlpha > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(textAlpha))
            let x0 = barRect.minX + 12

            let tePill = CGRect(x: x0, y: cy - 21, width: 142, height: 42)
            drawRoundedCard(ctx, rect: tePill, radius: 21, fill: hex(0xEEF4FF))
            drawTextEditIcon(ctx, cx: tePill.minX + 24, cy: cy, size: 18, color: hex(0x2563EB))
            drawText(ctx, "Text Edit", x: tePill.minX + 42, centerY: cy, font: font, color: hex(0x2563EB), tracking: -0.2)

            // Apply ✦ 60 pill
            let applyPress = clickPressScale(t: t, clickTime: tClickApply, duration: 0.17, depth: 0.06)
            let applyRect = CGRect(x: tePill.maxX + 14, y: cy - 21, width: 166, height: 42)
            ctx.saveGState()
            ctx.translateBy(x: applyRect.midX, y: applyRect.midY)
            ctx.scaleBy(x: CGFloat(applyPress), y: CGFloat(applyPress))
            ctx.translateBy(x: -applyRect.midX, y: -applyRect.midY)
            let textSavedP = easeOutQuart(norm(t, tClickModalSave, tClickModalSave + 0.20))
            let applyBg = textSavedP > 0.3 ? hex(0x18181B) : hex(0x94A3B8)
            drawRoundedCard(ctx, rect: applyRect, radius: 21, fill: applyBg)
            drawText(ctx, "Apply", x: applyRect.minX + 24, centerY: cy, font: font, color: hex(0xFFFFFF))
            drawMiniSparkleWhite(ctx, cx: applyRect.minX + 94, cy: cy, size: 14, color: hex(0xFBBF24))
            drawText(ctx, "60", x: applyRect.minX + 108, centerY: cy, font: FontCache.font(size: 16.5, weight: "Semibold"), color: hex(0xFFFFFF))
            ctx.restoreGState()

            drawText(ctx, "Close", x: barRect.maxX - 48, centerY: cy, font: font, color: hex(0x334155), align: "center")
            ctx.restoreGState()
        }
    }

    // MARK: - Bottom Floating Dock (Canvas Dock <-> Redraw Prompt Capsule)

    private func drawBottomDock(_ ctx: CGContext, t: Double, redrawMode: Double) {
        let dockW: CGFloat = 532
        let promptW: CGFloat = 780
        let curW = CGFloat(lerp(Double(dockW), Double(promptW), redrawMode))
        let rect = CGRect(x: (CGFloat(W) - curW) * 0.5, y: botBarY, width: curW, height: botBarH)
        let cy = botBarCenterY

        drawRoundedCard(
            ctx, rect: rect, radius: 34,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.065),
            strokeWidth: 1.15,
            shadowBlur: 30, shadowY: 12, shadowAlpha: 0.085
        )

        // Default Canvas Bottom Dock (matching user's bottom bar screenshot!)
        let dockAlpha = clamp01(1.0 - redrawMode * 1.5)
        if dockAlpha > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(dockAlpha))
            let startX = rect.minX + 36
            let step: CGFloat = 56
            let btnR: CGFloat = 22

            for i in 0..<7 {
                let cx = startX + CGFloat(i) * step
                let cRect = CGRect(x: cx - btnR, y: cy - btnR, width: btnR * 2, height: btnR * 2)
                if i == 0 {
                    drawRoundedCard(ctx, rect: cRect, radius: btnR, fill: hex(0xEFF6FF), stroke: hex(0x93C5FD), strokeWidth: 1.5)
                    // Select pointer icon
                    ctx.saveGState()
                    ctx.translateBy(x: cx - 5, y: cy - 6)
                    ctx.setStrokeColor(hex(0x1E293B))
                    ctx.setLineWidth(1.8)
                    ctx.setLineJoin(.round)
                    let p = CGMutablePath()
                    p.move(to: CGPoint(x: 0, y: 0))
                    p.addLine(to: CGPoint(x: 4, y: 14))
                    p.addLine(to: CGPoint(x: 7, y: 8.5))
                    p.addLine(to: CGPoint(x: 13, y: 6.5))
                    p.closeSubpath()
                    ctx.addPath(p)
                    ctx.strokePath()
                    ctx.restoreGState()
                } else {
                    drawRoundedCard(ctx, rect: cRect, radius: btnR, fill: hex(0xFFFFFF), stroke: hex(0xF1F5F9), strokeWidth: 1.2)
                    let icCol = i == 6 ? hex(0xCBD5E1) : hex(0x334155)
                    switch i {
                    case 1: // Image+
                        ctx.setStrokeColor(icCol); ctx.setLineWidth(1.65); ctx.setLineCap(.round); ctx.setLineJoin(.round)
                        ctx.addPath(roundedRectPath(CGRect(x: cx - 8, y: cy - 7, width: 16, height: 14), radius: 2.5))
                        ctx.strokePath()
                        ctx.setFillColor(icCol)
                        ctx.fillEllipse(in: CGRect(x: cx - 4.8, y: cy - 4.2, width: 2.8, height: 2.8))
                        ctx.move(to: CGPoint(x: cx - 6.5, y: cy + 5.2))
                        ctx.addLine(to: CGPoint(x: cx - 1.5, y: cy + 0.5))
                        ctx.addLine(to: CGPoint(x: cx + 2.5, y: cy + 4.2))
                        ctx.addLine(to: CGPoint(x: cx + 5.2, y: cy + 1.8))
                        ctx.addLine(to: CGPoint(x: cx + 7.2, y: cy + 5.2))
                        ctx.strokePath()
                    case 2: // Pin
                        ctx.setStrokeColor(icCol); ctx.setLineWidth(1.7)
                        ctx.strokeEllipse(in: CGRect(x: cx - 6, y: cy - 8, width: 12, height: 12))
                        ctx.move(to: CGPoint(x: cx - 4.5, y: cy + 2)); ctx.addLine(to: CGPoint(x: cx, y: cy + 8.5)); ctx.addLine(to: CGPoint(x: cx + 4.5, y: cy + 2))
                        ctx.strokePath()
                    case 3: // # Grid
                        ctx.setStrokeColor(icCol); ctx.setLineWidth(1.8); ctx.setLineCap(.round)
                        ctx.move(to: CGPoint(x: cx - 3.5, y: cy - 7)); ctx.addLine(to: CGPoint(x: cx - 3.5, y: cy + 7))
                        ctx.move(to: CGPoint(x: cx + 3.5, y: cy - 7)); ctx.addLine(to: CGPoint(x: cx + 3.5, y: cy + 7))
                        ctx.move(to: CGPoint(x: cx - 7, y: cy - 3.5)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy - 3.5))
                        ctx.move(to: CGPoint(x: cx - 7, y: cy + 3.5)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy + 3.5))
                        ctx.strokePath()
                    case 4: // T
                        drawText(ctx, "T", x: cx, centerY: cy, font: FontCache.font(size: 19, weight: "Medium"), color: icCol, align: "center")
                    case 5: // Undo
                        drawUndoArrowIcon(ctx, cx: cx, cy: cy, size: 17, color: icCol)
                    case 6: // Redo
                        drawUndoArrowIcon(ctx, cx: cx, cy: cy, size: 17, color: icCol, flip: true)
                    default: break
                    }
                }
            }

            // Dark "More" pill
            let moreRect = CGRect(x: rect.maxX - 110, y: cy - 23, width: 96, height: 46)
            drawRoundedCard(ctx, rect: moreRect, radius: 23, fill: hex(0x0F172A))
            drawText(ctx, "More", x: moreRect.midX, centerY: cy, font: FontCache.font(size: 18, weight: "Medium"), color: hex(0xFFFFFF), align: "center")
            ctx.restoreGState()
        }

        // Redraw Prompt Capsule ("Describe what to redraw..." + "Send ✦ 50")
        let promptAlpha = clamp01((redrawMode - 0.18) / 0.82)
        if promptAlpha > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(promptAlpha))

            let fullPrompt = "Reverse arrows inward and label Macrophage"
            let typeP = norm(t, tTypeStart, tTypeEnd)
            let charCount = Int(round(typeP * Double(fullPrompt.count)))
            let pFont = FontCache.font(size: 19.5, weight: "Regular")

            if charCount == 0 {
                drawText(ctx, "Describe what to redraw...", x: rect.minX + 30, centerY: cy, font: pFont, color: hex(0x94A3B8))
            } else {
                let shown = String(fullPrompt.prefix(charCount))
                drawText(ctx, shown, x: rect.minX + 30, centerY: cy, font: pFont, color: hex(0x18181B), tracking: -0.15)
                if t < tClickSend {
                    let tw = measureTextWidth(shown, font: pFont, tracking: -0.15)
                    let blink = (sin(t * 14.0) > -0.2) ? 1.0 : 0.0
                    ctx.setFillColor(rgba(37, 99, 235, blink))
                    ctx.fill(CGRect(x: rect.minX + 32 + tw, y: cy - 11, width: 2.0, height: 22))
                }
            }

            // Send ✦ 50 pill (smoothly lights up from muted gray -> solid dark once text is typed!)
            let activeSend = easeOutCubic(norm(Double(charCount), 1.0, 8.0))
            let sendPress = clickPressScale(t: t, clickTime: tClickSend, duration: 0.18, depth: 0.07)
            let sendRect = CGRect(x: rect.maxX - 162, y: cy - 23, width: 148, height: 46)
            ctx.saveGState()
            ctx.translateBy(x: sendRect.midX, y: sendRect.midY)
            ctx.scaleBy(x: CGFloat(sendPress), y: CGFloat(sendPress))
            ctx.translateBy(x: -sendRect.midX, y: -sendRect.midY)
            let bg = rgba(
                lerp(168, 17, activeSend),
                lerp(168, 24, activeSend),
                lerp(172, 39, activeSend),
                1.0
            )
            drawRoundedCard(ctx, rect: sendRect, radius: 23, fill: bg)
            drawPaperPlaneIcon(ctx, cx: sendRect.minX + 26, cy: cy, size: 15, color: hex(0xFFFFFF))
            drawText(ctx, "Send", x: sendRect.minX + 42, centerY: cy, font: FontCache.font(size: 17.5, weight: "Medium"), color: hex(0xFFFFFF))
            drawMiniSparkleWhite(ctx, cx: sendRect.minX + 98, cy: cy, size: 13.5, color: hex(0xFFFFFF))
            drawText(ctx, "50", x: sendRect.minX + 111, centerY: cy, font: FontCache.font(size: 16.5, weight: "Semibold"), color: hex(0xFFFFFF))
            ctx.restoreGState()

            ctx.restoreGState()
        }
    }

    // MARK: - Edit Text Modal ("Macrophage" -> "M2 Macrophage")

    private func drawEditTextModal(_ ctx: CGContext, t: Double) {
        let openP = norm(t, tModalOpen, tModalOpen + 0.22)
        let closeP = norm(t, tModalClose, tModalClose + 0.18)
        if openP <= 0 || closeP >= 1 { return }

        let sc: Double
        let alpha: Double
        let dy: Double
        if closeP > 0 {
            let e = easeInCubic(closeP)
            sc = lerp(1.0, 0.94, e)
            alpha = 1.0 - e
            dy = lerp(0.0, 8.0, e)
        } else {
            sc = lerp(0.92, 1.0, easeOutBackSoft(openP, overshoot: 0.85))
            alpha = easeOutCubic(norm(openP, 0.0, 0.6))
            dy = lerp(10.0, 0.0, easeOutQuart(openP))
        }

        ctx.saveGState()
        ctx.setAlpha(CGFloat(alpha))
        ctx.translateBy(x: modalRect.midX, y: modalRect.midY + CGFloat(dy))
        ctx.scaleBy(x: CGFloat(sc), y: CGFloat(sc))
        ctx.translateBy(x: -modalRect.midX, y: -modalRect.midY)

        drawRoundedCard(
            ctx, rect: modalRect, radius: 20,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.08),
            strokeWidth: 1.2,
            shadowBlur: 42, shadowY: 18, shadowAlpha: 0.16
        )

        drawText(ctx, "Edit text", x: modalRect.minX + 26, centerY: modalRect.minY + 34, font: FontCache.font(size: 18, weight: "Semibold"), color: hex(0x111827))

        // Input box with subtle blue focus ring
        let inRect = CGRect(x: modalRect.minX + 24, y: modalRect.minY + 58, width: modalRect.width - 48, height: 68)
        drawRoundedCard(ctx, rect: inRect, radius: 12, fill: hex(0xFFFFFF), stroke: hex(0x3B82F6), strokeWidth: 1.8)

        // Animate typing "M2 " before "Macrophage"
        let prefix = "M2 "
        let tp = norm(t, tModalTypeStart, tModalTypeEnd)
        let nChars = Int(round(tp * Double(prefix.count)))
        let currentText = String(prefix.prefix(nChars)) + "Macrophage"
        let inFont = FontCache.font(size: 20, weight: "Regular")
        drawText(ctx, currentText, x: inRect.minX + 16, centerY: inRect.midY, font: inFont, color: hex(0x111827))

        // Blinking caret right after the typed prefix
        if t < tClickModalSave {
            let prefixW = measureTextWidth(String(prefix.prefix(nChars)), font: inFont)
            let blink = (sin(t * 14.0) > -0.2) ? 1.0 : 0.0
            ctx.setFillColor(rgba(37, 99, 235, blink))
            ctx.fill(CGRect(x: inRect.minX + 16 + prefixW, y: inRect.midY - 11, width: 2.0, height: 22))
        }

        // Helper hint
        drawText(ctx, "↵ to save · Esc to cancel", x: modalRect.minX + 26, centerY: modalRect.minY + 144, font: FontCache.font(size: 13.5, weight: "Regular"), color: hex(0x94A3B8))

        // Cancel & Save buttons
        let saveRect = CGRect(x: modalRect.maxX - 108, y: modalRect.maxY - 58, width: 84, height: 38)
        let cancelRect = CGRect(x: saveRect.minX - 96, y: modalRect.maxY - 58, width: 84, height: 38)
        drawRoundedCard(ctx, rect: cancelRect, radius: 10, fill: hex(0xF8FAFC), stroke: hex(0xE2E8F0), strokeWidth: 1.1)
        drawText(ctx, "Cancel", x: cancelRect.midX, centerY: cancelRect.midY, font: FontCache.font(size: 15.5, weight: "Medium"), color: hex(0x475569), align: "center")

        let savePress = clickPressScale(t: t, clickTime: tClickModalSave, duration: 0.16, depth: 0.07)
        ctx.saveGState()
        ctx.translateBy(x: saveRect.midX, y: saveRect.midY)
        ctx.scaleBy(x: CGFloat(savePress), y: CGFloat(savePress))
        ctx.translateBy(x: -saveRect.midX, y: -saveRect.midY)
        drawRoundedCard(ctx, rect: saveRect, radius: 10, fill: hex(0x0F172A))
        drawText(ctx, "Save", x: saveRect.midX, centerY: saveRect.midY, font: FontCache.font(size: 15.5, weight: "Medium"), color: hex(0xFFFFFF), align: "center")
        ctx.restoreGState()

        ctx.restoreGState()
    }
}

// MARK: - Output Modes (--preview / --mp4)

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mg-animation"
let renderer = Step2Renderer(assetsDir: "\(baseDir)/assets")
let args = CommandLine.arguments

if args.contains("--preview") {
    let previewDir = "\(baseDir)/preview"
    try FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)

    let sampleTimes: [Double] = [0.30, 1.45, 2.75, 3.40, 3.95, 4.95, 5.75, 6.22, 6.60, 7.15]
    let cols = 5, rows = 2, cellW = 480, cellH = 270
    let sheetW = cols * cellW, sheetH = rows * cellH
    let sheetCtx = CGContext(
        data: nil, width: sheetW, height: sheetH,
        bitsPerComponent: 8, bytesPerRow: sheetW * 4,
        space: renderer.colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    for (idx, t) in sampleTimes.enumerated() {
        let fCtx = CGContext(
            data: nil, width: W, height: H,
            bitsPerComponent: 8, bytesPerRow: W * 4,
            space: renderer.colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        renderer.drawFrame(into: fCtx, time: t)
        if let img = fCtx.makeImage() {
            let col = idx % cols
            let row = idx / cols
            let y = sheetH - (row + 1) * cellH
            sheetCtx.draw(img, in: CGRect(x: col * cellW, y: y, width: cellW, height: cellH))

            if idx == 0 || idx == 2 || idx == 5 || idx == 6 || idx == 9 {
                let url = URL(fileURLWithPath: "\(previewDir)/step2_\(String(format: "%.2f", t))s.png")
                if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
                    CGImageDestinationAddImage(dest, img, nil)
                    CGImageDestinationFinalize(dest)
                }
            }
        }
    }

    if let sheetImg = sheetCtx.makeImage() {
        let url = URL(fileURLWithPath: "\(previewDir)/contact_sheet_step2.png")
        if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, sheetImg, nil)
            CGImageDestinationFinalize(dest)
            print("Step 2 preview rendered to \(previewDir)/contact_sheet_step2.png")
        }
    }
} else if args.contains("--mp4") {
    let outPath = "\(baseDir)/output/FigureLabs-Step2-Refine.mp4"
    let outURL = URL(fileURLWithPath: outPath)
    try? FileManager.default.removeItem(at: outURL)

    let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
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
    guard writer.startWriting() else {
        fatalError("AVAssetWriter failed to start: \(String(describing: writer.error))")
    }
    writer.startSession(atSourceTime: .zero)

    let totalFrames = Int(round(TOTAL_DURATION * Double(FPS)))
    guard let pool = adaptor.pixelBufferPool else {
        fatalError("Pixel buffer pool unavailable")
    }

    for frameIdx in 0..<totalFrames {
        autoreleasepool {
            while !input.isReadyForMoreMediaData {
                Thread.sleep(forTimeInterval: 0.002)
            }
            var pbOpt: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOpt)
            guard let pb = pbOpt else { return }

            CVPixelBufferLockBaseAddress(pb, [])
            if let base = CVPixelBufferGetBaseAddress(pb) {
                let bpr = CVPixelBufferGetBytesPerRow(pb)
                if let ctx = CGContext(
                    data: base,
                    width: W,
                    height: H,
                    bitsPerComponent: 8,
                    bytesPerRow: bpr,
                    space: renderer.colorSpace,
                    bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
                ) {
                    let t = Double(frameIdx) / Double(FPS)
                    renderer.drawFrame(into: ctx, time: t)
                }
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
            adaptor.append(pb, withPresentationTime: CMTime(value: Int64(frameIdx), timescale: Int32(FPS)))
        }
    }

    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()

    if writer.status == .completed {
        print("SUCCESS: \(outPath) (\(totalFrames) frames @ \(FPS)fps, \(W)x\(H))")
    } else {
        fatalError("Writer failed: \(String(describing: writer.error))")
    }
}
