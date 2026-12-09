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

func easeOutCubic(_ t: Double) -> Double {
    let x = clamp01(t)
    return 1.0 - pow(1.0 - x, 3.0)
}

func easeOutQuart(_ t: Double) -> Double {
    let x = clamp01(t)
    return 1.0 - pow(1.0 - x, 4.0)
}

func easeOutQuint(_ t: Double) -> Double {
    let x = clamp01(t)
    return 1.0 - pow(1.0 - x, 5.0)
}

func easeOutExpo(_ t: Double) -> Double {
    let x = clamp01(t)
    return x >= 1.0 ? 1.0 : 1.0 - pow(2.0, -10.0 * x)
}

func easeInCubic(_ t: Double) -> Double {
    let x = clamp01(t)
    return x * x * x
}

// Smooth asymmetric ease-in-out for natural mouse movement (gentle acceleration, silky settle)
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

func easeOutBackSoft(_ t: Double, overshoot: Double = 0.95) -> Double {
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
    let ctrl = mid + perp * bend
    return quadBezier(p0, ctrl, p1, t)
}

func clickPressScale(t: Double, clickTime: Double, duration: Double = 0.18, depth: Double = 0.06) -> Double {
    let dt = t - clickTime
    if dt < 0 || dt > duration { return 1.0 }
    let p = dt / duration
    if p < 0.35 {
        return 1.0 - depth * easeOutCubic(p / 0.35)
    } else {
        return (1.0 - depth) + depth * easeOutBackSoft((p - 0.35) / 0.65, overshoot: 0.65)
    }
}

// MARK: - Color Helpers

func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) -> CGColor {
    CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
}

func hex(_ value: UInt32, alpha: Double = 1.0) -> CGColor {
    let r = Double((value >> 16) & 0xFF)
    let g = Double((value >> 8) & 0xFF)
    let b = Double(value & 0xFF)
    return rgba(r, g, b, alpha)
}

// MARK: - CoreGraphics Drawing Primitives (Top-Left Origin)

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
        if dashed {
            ctx.setLineDash(phase: 0, lengths: [6, 5])
        }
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
            let actual = CTFontCopyPostScriptName(f) as String
            if actual == name || name == names.last {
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
    let astr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(astr)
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
    let astr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(astr)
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

// Draw a transparent PNG icon cleanly tinted to `color`, centered at (cx, cy)
func drawTintedIcon(_ ctx: CGContext, _ image: CGImage, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    let rect = CGRect(x: cx - size * 0.5, y: cy - size * 0.5, width: size, height: size)
    ctx.saveGState()
    ctx.interpolationQuality = .high
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    let localRect = CGRect(x: 0, y: 0, width: size, height: size)
    ctx.clip(to: localRect, mask: image)
    ctx.setFillColor(color)
    ctx.fill(localRect)
    ctx.restoreGState()
}

// MARK: - Authentic Redrawn Vector Icons (Matching Real Workbench Screenshot)

// Tab 1: Illustration Icon (Image frame with curve + top-right sparkle)
func drawIllustrationTabIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setFillColor(color)
    ctx.setLineWidth(1.85)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Partial rounded frame (open on top-right for sparkle)
    let frame = CGMutablePath()
    frame.move(to: CGPoint(x: 1.0, y: -8.5))
    frame.addLine(to: CGPoint(x: -5.5, y: -8.5))
    frame.addQuadCurve(to: CGPoint(x: -8.5, y: -5.5), control: CGPoint(x: -8.5, y: -8.5))
    frame.addLine(to: CGPoint(x: -8.5, y: 5.5))
    frame.addQuadCurve(to: CGPoint(x: -5.5, y: 8.5), control: CGPoint(x: -8.5, y: 8.5))
    frame.addLine(to: CGPoint(x: 5.5, y: 8.5))
    frame.addQuadCurve(to: CGPoint(x: 8.5, y: 5.5), control: CGPoint(x: 8.5, y: 8.5))
    frame.addLine(to: CGPoint(x: 8.5, y: 0.5))
    ctx.addPath(frame)
    ctx.strokePath()

    // Inner landscape hill curve
    let hill = CGMutablePath()
    hill.move(to: CGPoint(x: -8.0, y: 5.2))
    hill.addCurve(to: CGPoint(x: 2.5, y: 8.2), control1: CGPoint(x: -3.8, y: 0.5), control2: CGPoint(x: -0.2, y: 3.5))
    ctx.addPath(hill)
    ctx.strokePath()

    // 4-point sparkle top-right
    let star = CGMutablePath()
    let sx: CGFloat = 6.2, sy: CGFloat = -6.2, sr: CGFloat = 4.5
    star.move(to: CGPoint(x: sx, y: sy - sr))
    star.addQuadCurve(to: CGPoint(x: sx + sr, y: sy), control: CGPoint(x: sx + 0.8, y: sy - 0.8))
    star.addQuadCurve(to: CGPoint(x: sx, y: sy + sr), control: CGPoint(x: sx + 0.8, y: sy + 0.8))
    star.addQuadCurve(to: CGPoint(x: sx - sr, y: sy), control: CGPoint(x: sx - 0.8, y: sy + 0.8))
    star.addQuadCurve(to: CGPoint(x: sx, y: sy - sr), control: CGPoint(x: sx - 0.8, y: sy - 0.8))
    star.closeSubpath()
    ctx.addPath(star)
    ctx.fillPath()

    ctx.restoreGState()
}

// Tab 2: Flowchart Icon (Node tree branching into two horizontal boxes)
func drawFlowchartTabIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.8)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Top-left circle node
    ctx.strokeEllipse(in: CGRect(x: -8.5, y: -8.5, width: 5.0, height: 5.0))
    // Vertical trunk down + two horizontal branches
    ctx.move(to: CGPoint(x: -6.0, y: -3.5))
    ctx.addLine(to: CGPoint(x: -6.0, y: 6.2))
    ctx.move(to: CGPoint(x: -6.0, y: 0.5))
    ctx.addLine(to: CGPoint(x: 0.0, y: 0.5))
    ctx.move(to: CGPoint(x: -6.0, y: 6.2))
    ctx.addLine(to: CGPoint(x: 0.0, y: 6.2))
    ctx.strokePath()

    // Two small rounded node boxes on the right
    ctx.addPath(roundedRectPath(CGRect(x: 0.5, y: -2.0, width: 8.0, height: 4.8), radius: 1.5))
    ctx.addPath(roundedRectPath(CGRect(x: 0.5, y: 3.8, width: 8.0, height: 4.8), radius: 1.5))
    ctx.strokePath()

    ctx.restoreGState()
}

// Tab 3: Plot Icon (Presentation chart board on stand with scatter/bars)
func drawPlotTabIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setFillColor(color)
    ctx.setLineWidth(1.8)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Board rectangle
    ctx.addPath(roundedRectPath(CGRect(x: -8.5, y: -7.8, width: 17.0, height: 11.5), radius: 2.0))
    ctx.strokePath()
    // Stand legs
    ctx.move(to: CGPoint(x: 0, y: 3.7))
    ctx.addLine(to: CGPoint(x: 0, y: 8.2))
    ctx.move(to: CGPoint(x: -4.5, y: 8.2))
    ctx.addLine(to: CGPoint(x: 4.5, y: 8.2))
    ctx.strokePath()
    // Inner tiny plot bars/dots
    ctx.move(to: CGPoint(x: -4.5, y: 0.5))
    ctx.addLine(to: CGPoint(x: -4.5, y: -2.5))
    ctx.move(to: CGPoint(x: 0.0, y: 0.5))
    ctx.addLine(to: CGPoint(x: 0.0, y: -4.2))
    ctx.move(to: CGPoint(x: 4.5, y: 0.5))
    ctx.addLine(to: CGPoint(x: 4.5, y: -1.5))
    ctx.strokePath()

    ctx.restoreGState()
}

// Bottom-Left: Palette Icon (Crisp artist palette)
func drawPaletteIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setFillColor(color)
    ctx.setLineWidth(1.9)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0, y: -9.5))
    p.addCurve(to: CGPoint(x: 9.5, y: 0), control1: CGPoint(x: 5.5, y: -9.5), control2: CGPoint(x: 9.5, y: -5.3))
    p.addCurve(to: CGPoint(x: 5.5, y: 4.0), control1: CGPoint(x: 9.5, y: 2.5), control2: CGPoint(x: 7.8, y: 4.0))
    p.addLine(to: CGPoint(x: 3.5, y: 4.0))
    p.addCurve(to: CGPoint(x: 1.5, y: 6.2), control1: CGPoint(x: 2.2, y: 4.0), control2: CGPoint(x: 1.5, y: 4.8))
    p.addCurve(to: CGPoint(x: 2.4, y: 8.1), control1: CGPoint(x: 1.5, y: 7.0), control2: CGPoint(x: 1.9, y: 7.5))
    p.addCurve(to: CGPoint(x: 0.0, y: 9.5), control1: CGPoint(x: 2.8, y: 8.8), control2: CGPoint(x: 1.8, y: 9.5))
    p.addCurve(to: CGPoint(x: -9.5, y: 0.0), control1: CGPoint(x: -5.3, y: 9.5), control2: CGPoint(x: -9.5, y: 5.3))
    p.addCurve(to: CGPoint(x: 0.0, y: -9.5), control1: CGPoint(x: -9.5, y: -5.3), control2: CGPoint(x: -5.3, y: -9.5))
    p.closeSubpath()
    ctx.addPath(p)
    ctx.strokePath()

    let dots: [(CGFloat, CGFloat)] = [(-4.4, -1.6), (-1.8, -5.0), (2.6, -5.0), (5.0, -1.5)]
    for (dx, dy) in dots {
        ctx.fillEllipse(in: CGRect(x: dx - 1.3, y: dy - 1.3, width: 2.6, height: 2.6))
    }
    ctx.restoreGState()
}

// Bottom-Right: Authentic 3D Isometric Cube Icon (Model "Auto" icon from screenshot!)
func drawModelCubeIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setFillColor(color)
    ctx.setLineWidth(1.85)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let r: CGFloat = 9.2
    let pts: [CGPoint] = (0..<6).map { i in
        let a = CGFloat(i) * (.pi / 3.0) - .pi / 2.0
        return CGPoint(x: cos(a) * r, y: sin(a) * r)
    }

    // Outer hexagon
    let hexPath = CGMutablePath()
    hexPath.move(to: pts[0])
    for i in 1..<6 { hexPath.addLine(to: pts[i]) }
    hexPath.closeSubpath()
    ctx.addPath(hexPath)
    ctx.strokePath()

    // Inner Y spokes (top-left, top-right, bottom -> center)
    ctx.move(to: pts[5]); ctx.addLine(to: .zero)
    ctx.move(to: pts[1]); ctx.addLine(to: .zero)
    ctx.move(to: pts[3]); ctx.addLine(to: .zero)
    ctx.strokePath()

    // Subtle center node dot matching screenshot
    ctx.fillEllipse(in: CGRect(x: -1.8, y: -1.8, width: 3.6, height: 3.6))
    ctx.restoreGState()
}

// OpenAI Rosette Icon (for GPT models inside dropdown)
func drawRosetteIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.65)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    for i in 0..<6 {
        ctx.saveGState()
        ctx.rotate(by: CGFloat(i) * (.pi / 3.0))
        let petal = CGMutablePath()
        petal.move(to: CGPoint(x: -1.8, y: -2.2))
        petal.addLine(to: CGPoint(x: -1.8, y: -7.5))
        petal.addCurve(to: CGPoint(x: 5.2, y: -6.2), control1: CGPoint(x: -1.8, y: -10.2), control2: CGPoint(x: 3.4, y: -10.0))
        petal.addLine(to: CGPoint(x: 5.2, y: -2.0))
        ctx.addPath(petal)
        ctx.strokePath()
        ctx.restoreGState()
    }
    ctx.restoreGState()
}

// Minimalist Banana Icon (Nano Banana Pro / 2)
func drawBananaIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.9)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let body = CGMutablePath()
    body.move(to: CGPoint(x: -7.5, y: 6.5))
    body.addCurve(to: CGPoint(x: 2.0, y: -8.0), control1: CGPoint(x: 2.5, y: 6.0), control2: CGPoint(x: 6.8, y: -0.5))
    body.addLine(to: CGPoint(x: 3.6, y: -9.2))
    body.addCurve(to: CGPoint(x: 6.2, y: 2.8), control1: CGPoint(x: 7.5, y: -5.2), control2: CGPoint(x: 9.2, y: -0.2))
    body.addCurve(to: CGPoint(x: -7.5, y: 6.5), control1: CGPoint(x: 3.0, y: 7.6), control2: CGPoint(x: -3.5, y: 8.6))
    ctx.addPath(body)
    ctx.strokePath()

    let peel = CGMutablePath()
    peel.move(to: CGPoint(x: 3.2, y: -1.8))
    peel.addCurve(to: CGPoint(x: 8.5, y: 6.0), control1: CGPoint(x: 6.8, y: -0.5), control2: CGPoint(x: 8.8, y: 2.8))
    ctx.addPath(peel)
    ctx.strokePath()
    ctx.restoreGState()
}

// Bottom-Right: Authentic 3-Circle Triad Styles Icon (matching screenshot!)
func drawStylesTriadIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.85)

    let r: CGFloat = 4.2
    // Top-left, top-right, bottom-center circles
    ctx.strokeEllipse(in: CGRect(x: -4.4 - r, y: -3.5 - r, width: r * 2, height: r * 2))
    ctx.strokeEllipse(in: CGRect(x:  4.4 - r, y: -3.5 - r, width: r * 2, height: r * 2))
    ctx.strokeEllipse(in: CGRect(x:  0.0 - r, y:  4.2 - r, width: r * 2, height: r * 2))
    ctx.restoreGState()
}

// Bottom-Right: Authentic Aspect Ratio / Resize Frame + Sparkle Icon (matching screenshot!)
func drawAspectSparkleIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 24.0
    ctx.scaleBy(x: s, y: s)
    ctx.setStrokeColor(color)
    ctx.setFillColor(color)
    ctx.setLineWidth(1.85)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Clean sleek frame-brackets with opposing horizontal cues matching screenshot
    let p = CGMutablePath()
    // Top-left corner + top bar
    p.move(to: CGPoint(x: -8.5, y: 1.5))
    p.addLine(to: CGPoint(x: -8.5, y: -4.2))
    p.addQuadCurve(to: CGPoint(x: -5.5, y: -7.0), control: CGPoint(x: -8.5, y: -7.0))
    p.addLine(to: CGPoint(x: 1.5, y: -7.0))
    // Bottom-right corner + bottom bar
    p.move(to: CGPoint(x: 8.5, y: -1.5))
    p.addLine(to: CGPoint(x: 8.5, y: 4.2))
    p.addQuadCurve(to: CGPoint(x: 5.5, y: 7.0), control: CGPoint(x: 8.5, y: 7.0))
    p.addLine(to: CGPoint(x: -1.5, y: 7.0))
    ctx.addPath(p)
    ctx.strokePath()

    // Tiny sparkle accent top-right
    let star = CGMutablePath()
    let sx: CGFloat = 6.2, sy: CGFloat = -6.2, sr: CGFloat = 3.6
    star.move(to: CGPoint(x: sx, y: sy - sr))
    star.addQuadCurve(to: CGPoint(x: sx + sr, y: sy), control: CGPoint(x: sx + 0.7, y: sy - 0.7))
    star.addQuadCurve(to: CGPoint(x: sx, y: sy + sr), control: CGPoint(x: sx + 0.7, y: sy + 0.7))
    star.addQuadCurve(to: CGPoint(x: sx - sr, y: sy), control: CGPoint(x: sx - 0.7, y: sy + 0.7))
    star.addQuadCurve(to: CGPoint(x: sx, y: sy - sr), control: CGPoint(x: sx - 0.7, y: sy - 0.7))
    star.closeSubpath()
    ctx.addPath(star)
    ctx.fillPath()

    ctx.restoreGState()
}

// Gold Sparkle Icon (for model badge ✦ 50)
func drawGoldSparkle(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    let s = size / 18.0
    ctx.scaleBy(x: s, y: s)
    ctx.setFillColor(hex(0xFFB800))

    let star = CGMutablePath()
    star.move(to: CGPoint(x: 0, y: -7.5))
    star.addQuadCurve(to: CGPoint(x: 7.5, y: 0), control: CGPoint(x: 1.2, y: -1.2))
    star.addQuadCurve(to: CGPoint(x: 0, y: 7.5), control: CGPoint(x: 1.2, y: 1.2))
    star.addQuadCurve(to: CGPoint(x: -7.5, y: 0), control: CGPoint(x: -1.2, y: 1.2))
    star.addQuadCurve(to: CGPoint(x: 0, y: -7.5), control: CGPoint(x: -1.2, y: -1.2))
    star.closeSubpath()
    ctx.addPath(star)
    ctx.fillPath()

    ctx.fillEllipse(in: CGRect(x: -7.2, y: 4.2, width: 3.0, height: 3.0))
    ctx.setStrokeColor(hex(0xFFB800))
    ctx.setLineWidth(1.6)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: 5.5, y: -7.5))
    ctx.addLine(to: CGPoint(x: 5.5, y: -3.5))
    ctx.move(to: CGPoint(x: 3.5, y: -5.5))
    ctx.addLine(to: CGPoint(x: 7.5, y: -5.5))
    ctx.strokePath()
    ctx.restoreGState()
}

// Aspect Ratio Frame Icon inside Size Grid
func drawRatioTileIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, w: CGFloat, h: CGFloat, isAuto: Bool, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(1.6)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let rect = CGRect(x: -w * 0.5, y: -h * 0.5, width: w, height: h)
    ctx.addPath(roundedRectPath(rect, radius: 3.5))
    ctx.strokePath()

    if isAuto {
        ctx.setFillColor(color)
        let sx = w * 0.5 - 1.0
        let sy = -h * 0.5 + 1.0
        let star = CGMutablePath()
        star.move(to: CGPoint(x: sx, y: sy - 6.5))
        star.addQuadCurve(to: CGPoint(x: sx + 6.5, y: sy), control: CGPoint(x: sx + 1.2, y: sy - 1.2))
        star.addQuadCurve(to: CGPoint(x: sx, y: sy + 6.5), control: CGPoint(x: sx + 1.2, y: sy + 1.2))
        star.addQuadCurve(to: CGPoint(x: sx - 6.5, y: sy), control: CGPoint(x: sx - 1.2, y: sy + 1.2))
        star.addQuadCurve(to: CGPoint(x: sx, y: sy - 6.5), control: CGPoint(x: sx - 1.2, y: sy - 1.2))
        star.closeSubpath()
        ctx.addPath(star)
        ctx.fillPath()
    } else {
        let inset: CGFloat = 3.5
        let tick: CGFloat = 3.2
        ctx.setLineWidth(1.2)
        ctx.move(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset + tick))
        ctx.addLine(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset))
        ctx.addLine(to: CGPoint(x: rect.minX + inset + tick, y: rect.minY + inset))
        ctx.move(to: CGPoint(x: rect.maxX - inset, y: rect.maxY - inset - tick))
        ctx.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY - inset))
        ctx.addLine(to: CGPoint(x: rect.maxX - inset - tick, y: rect.maxY - inset))
        ctx.strokePath()
    }
    ctx.restoreGState()
}

// Crisp macOS Pointer Cursor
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

func drawClickRipple(_ ctx: CGContext, pos: Vec2, t: Double, clickTime: Double, color: CGColor = rgba(15, 23, 42, 1.0)) {
    let dt = t - clickTime
    let dur = 0.38
    if dt < 0 || dt > dur { return }
    let p = easeOutQuart(dt / dur)
    let radius = CGFloat(6.0 + p * 28.0)
    let alpha = CGFloat((1.0 - p) * 0.22)
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(2.0)
    ctx.strokeEllipse(in: CGRect(x: CGFloat(pos.x) - radius, y: CGFloat(pos.y) - radius, width: radius * 2, height: radius * 2))
    ctx.restoreGState()
}

// MARK: - Scene Data

struct PaletteDef {
    let name: String
    let isCustom: Bool
    let colors: [UInt32]
}

let palettes: [PaletteDef] = [
    PaletteDef(name: "Custom Palette", isCustom: true, colors: []),
    PaletteDef(name: "Nature Classic", isCustom: false, colors: [0xD8DDE2, 0xBDE2F2, 0xF2D483, 0xDE6B6E]),
    PaletteDef(name: "H&E Inspired", isCustom: false, colors: [0xE7C0BC, 0xF7E3E1, 0x99B7D4, 0xC1DFEB]),
    PaletteDef(name: "Warm Biotech", isCustom: false, colors: [0x469FD6, 0xEBD071, 0xD18257, 0xEFEFEF]),
    PaletteDef(name: "In Vitro Violet", isCustom: false, colors: [0xEEDAE8, 0xF5EFF7, 0xCBD5E5, 0xEFF4F9]),
    PaletteDef(name: "Violet Scale", isCustom: false, colors: [0x9A81B4, 0xC4B3D4, 0xF2ECF4, 0xEFF3F8]),
]

struct ModelDef {
    let name: String
    let isBanana: Bool
    let credits: String
}

let models: [ModelDef] = [
    ModelDef(name: "GPT Image 2.6 Sunburst", isBanana: false, credits: "50"),
    ModelDef(name: "GPT Image 2.6 Flare", isBanana: false, credits: "50"),
    ModelDef(name: "Nano Banana Pro", isBanana: true, credits: "50"),
    ModelDef(name: "Nano Banana 2", isBanana: true, credits: "50"),
]

struct RatioDef {
    let label: String
    let w: CGFloat
    let h: CGFloat
    let isAuto: Bool
}

let ratios: [RatioDef] = [
    RatioDef(label: "Auto", w: 24, h: 17, isAuto: true),
    RatioDef(label: "16:9", w: 26, h: 15, isAuto: false),
    RatioDef(label: "1:1",  w: 22, h: 22, isAuto: false),
    RatioDef(label: "2:3",  w: 16, h: 24, isAuto: false),
    RatioDef(label: "3:2",  w: 24, h: 16, isAuto: false),
    RatioDef(label: "3:4",  w: 17, h: 22, isAuto: false),
    RatioDef(label: "4:3",  w: 23, h: 17, isAuto: false),
    RatioDef(label: "4:5",  w: 18, h: 22, isAuto: false),
]

// MARK: - Calmer, Relaxed Timeline (5.60s @ 60fps = 336 frames)

let W = 1920
let H = 1080
let FPS = 60
let TOTAL_DURATION = 5.70

// Event timestamps (relaxed ~22% slower than v1 for effortless readability)
let tPaletteOpen: Double    = 0.24
let tPaletteClick: Double   = 1.04
let tPaletteClose: Double   = 1.16

let tModelClickBtn: Double  = 1.72
let tModelOpen: Double      = 1.74
let tModelClickItem: Double = 2.40
let tModelClose: Double     = 2.52

let tSizeClickBtn: Double   = 3.00
let tSizeOpen: Double       = 3.02
let tSizeClickItem: Double  = 3.58
let tSizeClose: Double      = 3.72

let tSubmitClick: Double    = 4.22
let tSceneOutStart: Double  = 4.38
let tSceneOutEnd: Double    = 4.74
let tResultInStart: Double  = 4.54
let tResultInEnd: Double    = 5.14

// Workbench Geometry (Top fade-right tab header + clean pure-white input card, no bottom wrapper!)
let outerW: CGFloat = 1320
let outerH: CGFloat = 376
let outerX: CGFloat = (CGFloat(W) - outerW) * 0.5
let outerY: CGFloat = 296
let tabBarH: CGFloat = 66

let innerX: CGFloat = outerX
let innerY: CGFloat = outerY + tabBarH
let innerW: CGFloat = outerW
let innerH: CGFloat = outerH - tabBarH

let toolbarCenterY: CGFloat = innerY + innerH - 48
let toolbarLeftX: CGFloat = innerX + 28
let sendBtnR: CGFloat = 28
let sendBtnCenter = Vec2(x: Double(innerX + innerW - 50), y: Double(toolbarCenterY))

// Dynamic Smooth Split-Aligned Toolbar Layout (Left: Palette | Right: Model, Styles, Size, Send)
// Anchoring right-side controls to the right edge means expanding Model leftward NEVER moves Styles, Size, or Send!
struct ToolbarLayout {
    let palX: CGFloat, palW: CGFloat, palProg: Double
    let modX: CGFloat, modW: CGFloat, modProg: Double
    let styX: CGFloat, styW: CGFloat
    let sizX: CGFloat, sizW: CGFloat, sizProg: Double
}

func computeToolbarLayout(t: Double) -> ToolbarLayout {
    let palProg = easeOutQuint(norm(t, tPaletteClose, tPaletteClose + 0.42))
    let modProg = easeOutQuint(norm(t, tModelClose, tModelClose + 0.42))
    let sizProg = easeOutQuint(norm(t, tSizeClose, tSizeClose + 0.36))

    let palW = CGFloat(lerp(46.0, 178.0, palProg))
    let modW = CGFloat(lerp(96.0, 214.0, modProg))
    let styW: CGFloat = 108.0
    let sizW = CGFloat(lerp(96.0, 84.0, sizProg))

    let gap: CGFloat = 22.0
    let palX = toolbarLeftX

    // Right-aligned group anchored cleanly left of the circular Send button
    let rightAnchor = CGFloat(sendBtnCenter.x) - sendBtnR - 22.0
    let sizX = rightAnchor - sizW
    let styX = sizX - gap - styW
    let modX = styX - gap - modW

    return ToolbarLayout(
        palX: palX, palW: palW, palProg: palProg,
        modX: modX, modW: modW, modProg: modProg,
        styX: styX, styW: styW,
        sizX: sizX, sizW: sizW, sizProg: sizProg
    )
}

// Popover Rects (Smartly positioned under left/right controls, always cleanly inside screen)
func palettePopoverRect() -> CGRect {
    CGRect(x: toolbarLeftX - 4, y: innerY + innerH + 14, width: 564, height: 326)
}

func paletteItemRect(index: Int, in pop: CGRect) -> CGRect {
    let pad: CGFloat = 14
    let gap: CGFloat = 11
    let itemW = (pop.width - pad * 2 - gap) * 0.5
    let itemH = (pop.height - pad * 2 - gap * 2) / 3.0
    let col = CGFloat(index % 2)
    let row = CGFloat(index / 2)
    return CGRect(
        x: pop.minX + pad + col * (itemW + gap),
        y: pop.minY + pad + row * (itemH + gap),
        width: itemW,
        height: itemH
    )
}

func modelPopoverRect(modX: CGFloat, modW: CGFloat) -> CGRect {
    let popW: CGFloat = 432
    let idealX = modX + modW * 0.5 - popW * 0.5
    let clampedX = min(innerX + innerW - popW - 8, max(innerX + 8, idealX))
    return CGRect(x: clampedX, y: innerY + innerH + 14, width: popW, height: 244)
}

func modelItemRect(index: Int, in pop: CGRect) -> CGRect {
    let pad: CGFloat = 10
    let itemH = (pop.height - pad * 2) / 4.0
    return CGRect(
        x: pop.minX + pad,
        y: pop.minY + pad + CGFloat(index) * itemH,
        width: pop.width - pad * 2,
        height: itemH
    )
}

func sizePopoverRect(sizX: CGFloat, sizW: CGFloat) -> CGRect {
    let popW: CGFloat = 356
    let idealX = sizX + sizW - popW + 24
    let clampedX = min(innerX + innerW - popW - 4, idealX)
    return CGRect(x: clampedX, y: innerY + innerH + 14, width: popW, height: 184)
}

func sizeItemRect(index: Int, in pop: CGRect) -> CGRect {
    let pad: CGFloat = 12
    let gap: CGFloat = 8
    let cols: CGFloat = 4
    let rows: CGFloat = 2
    let itemW = (pop.width - pad * 2 - gap * (cols - 1)) / cols
    let itemH = (pop.height - pad * 2 - gap * (rows - 1)) / rows
    let col = CGFloat(index % 4)
    let row = CGFloat(index / 4)
    return CGRect(
        x: pop.minX + pad + col * (itemW + gap),
        y: pop.minY + pad + row * (itemH + gap),
        width: itemW,
        height: itemH
    )
}

// MARK: - Smooth Curved Cursor Trajectory

func computeCursor(t: Double) -> (pos: Vec2, scale: Double, alpha: Double) {
    let lay0 = computeToolbarLayout(t: 0.0)
    let pStart = Vec2(x: Double(lay0.palX - 52), y: Double(toolbarCenterY + 52))
    let pPalBtn = Vec2(x: Double(lay0.palX + 23), y: Double(toolbarCenterY))

    let palPop = palettePopoverRect()
    let heRect = paletteItemRect(index: 2, in: palPop)
    let pHE = Vec2(x: Double(heRect.midX + 12), y: Double(heRect.midY + 6))

    let layAtModBtn = computeToolbarLayout(t: tModelClickBtn)
    let pModBtn = Vec2(x: Double(layAtModBtn.modX + layAtModBtn.modW * 0.52), y: Double(toolbarCenterY))

    let modPop = modelPopoverRect(modX: layAtModBtn.modX, modW: layAtModBtn.modW)
    let nanoRect = modelItemRect(index: 2, in: modPop)
    let pNano = Vec2(x: Double(nanoRect.midX + 14), y: Double(nanoRect.midY + 2))

    let layAtSizeBtn = computeToolbarLayout(t: tSizeClickBtn)
    let pSizeBtn = Vec2(x: Double(layAtSizeBtn.sizX + layAtSizeBtn.sizW * 0.52), y: Double(toolbarCenterY))

    let sizePop = sizePopoverRect(sizX: layAtSizeBtn.sizX, sizW: layAtSizeBtn.sizW)
    let r43Rect = sizeItemRect(index: 6, in: sizePop)
    let p43 = Vec2(x: Double(r43Rect.midX + 4), y: Double(r43Rect.midY + 4))

    let pSend = Vec2(x: sendBtnCenter.x + 2, y: sendBtnCenter.y + 3)

    var pos = pStart
    if t < 0.22 {
        let p = easeCursor(norm(t, 0.0, 0.22))
        pos = arcPoint(pStart, pPalBtn, bend: -0.14, t: p)
    } else if t < 0.38 {
        pos = pPalBtn
    } else if t < 0.92 {
        let p = easeCursor(norm(t, 0.38, 0.92))
        pos = arcPoint(pPalBtn, pHE, bend: 0.16, t: p)
    } else if t < 1.16 {
        pos = pHE
    } else if t < 1.64 {
        // Wide graceful sweep across the workbench to far-right Model control
        let p = easeCursor(norm(t, 1.16, 1.64))
        pos = arcPoint(pHE, pModBtn, bend: -0.11, t: p)
    } else if t < 1.82 {
        pos = pModBtn
    } else if t < 2.28 {
        let p = easeCursor(norm(t, 1.82, 2.28))
        pos = arcPoint(pModBtn, pNano, bend: 0.09, t: p)
    } else if t < 2.52 {
        pos = pNano
    } else if t < 2.92 {
        let p = easeCursor(norm(t, 2.52, 2.92))
        pos = arcPoint(pNano, pSizeBtn, bend: -0.14, t: p)
    } else if t < 3.10 {
        pos = pSizeBtn
    } else if t < 3.48 {
        let p = easeCursor(norm(t, 3.10, 3.48))
        pos = arcPoint(pSizeBtn, p43, bend: 0.12, t: p)
    } else if t < 3.72 {
        pos = p43
    } else if t < 4.12 {
        let p = easeCursor(norm(t, 3.72, 4.12))
        pos = arcPoint(p43, pSend, bend: -0.16, t: p)
    } else {
        pos = pSend
    }

    let clicks = [tPaletteOpen, tPaletteClick, tModelClickBtn, tModelClickItem, tSizeClickBtn, tSizeClickItem, tSubmitClick]
    var scale = 1.0
    for c in clicks {
        scale *= clickPressScale(t: t, clickTime: c, duration: 0.17, depth: 0.13)
    }

    let alphaIn = easeOutCubic(norm(t, 0.0, 0.16))
    let alphaOut = 1.0 - easeInCubic(norm(t, tSceneOutStart, tSceneOutStart + 0.24))
    return (pos, scale, alphaIn * alphaOut)
}

// MARK: - Main Frame Renderer

final class Renderer {
    let logoImg: CGImage
    let resultImg: CGImage
    let iconIllustration: CGImage
    let iconFlowchart: CGImage
    let iconPlot: CGImage
    let iconPalette: CGImage
    let colorSpace = CGColorSpaceCreateDeviceRGB()

    init(assetsDir: String) {
        func load(_ name: String) -> CGImage {
            let path = "\(assetsDir)/\(name)"
            let url = URL(fileURLWithPath: path)
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                fatalError("Failed to load image: \(path)")
            }
            return img
        }
        self.logoImg = load("logo.png")
        self.resultImg = load("result.jpg")
        self.iconIllustration = load("icon_illustration.png")
        self.iconFlowchart = load("icon_flowchart.png")
        self.iconPlot = load("icon_plot.png")
        self.iconPalette = load("icon_palette.png")
    }

    func drawFrame(into ctx: CGContext, time t: Double) {
        ctx.saveGState()
        ctx.setFillColor(hex(0xFFFFFF))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

        // Flip to top-left origin
        ctx.translateBy(x: 0, y: CGFloat(H))
        ctx.scaleBy(x: 1, y: -1)

        // Scene 1: Authentic FigureLabs Workbench UI
        let outP = easeInCubic(norm(t, tSceneOutStart, tSceneOutEnd))
        let uiAlpha = 1.0 - outP
        if uiAlpha > 0.001 {
            ctx.saveGState()
            if outP > 0 {
                let cx = CGFloat(W) * 0.5
                let cy = CGFloat(H) * 0.48
                let sc = CGFloat(lerp(1.0, 0.955, outP))
                let dy = CGFloat(lerp(0.0, -18.0, outP))
                ctx.translateBy(x: cx, y: cy + dy)
                ctx.scaleBy(x: sc, y: sc)
                ctx.translateBy(x: -cx, y: -cy)
            }
            ctx.setAlpha(CGFloat(uiAlpha))
            drawUIScene(ctx, t: t)
            ctx.restoreGState()
        }

        // Scene 2: Final Illustration Reveal (Single C2-smooth monotonic curve, zero velocity kink or sub-pixel crawl!)
        let rawIn = norm(t, tResultInStart, tResultInEnd)
        if rawIn > 0.001 {
            // Smooth, even deceleration (easeOutQuart) without harsh expo stall or secondary velocity jump
            let resIn = easeOutQuart(rawIn)
            let scale = lerp(0.94, 1.0, resIn)
            let dy = lerp(14.0, 0.0, resIn)
            let alpha = easeOutCubic(norm(t, tResultInStart, tResultInStart + 0.34))

            let aspect = CGFloat(resultImg.width) / CGFloat(resultImg.height)
            let drawH: CGFloat = 940
            let drawW = round(drawH * aspect)

            ctx.saveGState()
            ctx.setShouldAntialias(true)
            ctx.setAllowsAntialiasing(true)
            let cx = CGFloat(W) * 0.5
            let cy = CGFloat(H) * 0.5 + CGFloat(dy)
            ctx.translateBy(x: cx, y: cy)
            ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            let rect = CGRect(x: -drawW * 0.5, y: -drawH * 0.5, width: drawW, height: drawH)
            drawImageTopLeft(ctx, resultImg, in: rect, alpha: CGFloat(alpha))
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    private func drawUIScene(_ ctx: CGContext, t: Double) {
        let layout = computeToolbarLayout(t: t)
        let cursor = computeCursor(t: t)

        // 1. Logo centered above workbench
        let logoW: CGFloat = 418
        let logoH: CGFloat = logoW * CGFloat(logoImg.height) / CGFloat(logoImg.width)
        let logoRect = CGRect(x: (CGFloat(W) - logoW) * 0.5, y: 142, width: logoW, height: logoH)
        drawImageTopLeft(ctx, logoImg, in: logoRect)

        // 2. Top Tab Header Strip ONLY (fades smoothly to transparent on the right, does NOT wrap bottom!)
        let headerRect = CGRect(x: outerX, y: outerY, width: outerW, height: tabBarH + 28)
        let headerPath = roundedRectPath(headerRect, radius: 26)

        // Pale ice-blue fill fading smoothly to 0% alpha toward the right
        ctx.saveGState()
        ctx.addPath(headerPath)
        ctx.clip()
        let gradColors = [
            rgba(218, 234, 254, 0.92),
            rgba(232, 242, 254, 0.68),
            rgba(241, 247, 255, 0.24),
            rgba(255, 255, 255, 0.0)
        ] as CFArray
        let gradLocs: [CGFloat] = [0.0, 0.26, 0.56, 0.84]
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: gradLocs) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: headerRect.minX, y: headerRect.minY),
                end: CGPoint(x: headerRect.maxX, y: headerRect.minY),
                options: []
            )
        }
        ctx.restoreGState()

        // Hairline top/left border that ALSO fades smoothly to 0% alpha toward the right
        ctx.saveGState()
        ctx.addPath(headerPath)
        ctx.setLineWidth(1.3)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        let borderColors = [
            rgba(147, 197, 253, 0.50),
            rgba(186, 214, 250, 0.30),
            rgba(203, 213, 225, 0.08),
            rgba(255, 255, 255, 0.0)
        ] as CFArray
        let borderLocs: [CGFloat] = [0.0, 0.28, 0.58, 0.82]
        if let bGrad = CGGradient(colorsSpace: colorSpace, colors: borderColors, locations: borderLocs) {
            ctx.drawLinearGradient(
                bGrad,
                start: CGPoint(x: headerRect.minX, y: headerRect.minY),
                end: CGPoint(x: headerRect.maxX, y: headerRect.minY),
                options: []
            )
        }
        ctx.restoreGState()

        // 3. Top Tab Bar (Illustration [active pill] | Flowchart | Plot [Beta] — NO mouse mascot!)
        let tabCenterY = outerY + tabBarH * 0.5
        let tabFont = FontCache.font(size: 19.5, weight: "Medium")

        // Tab 1: Active White Pill ("Illustration")
        let tab1Rect = CGRect(x: outerX + 10, y: outerY + 9, width: 176, height: tabBarH - 18)
        drawRoundedCard(
            ctx,
            rect: tab1Rect,
            radius: 24,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.05),
            strokeWidth: 1.0,
            shadowBlur: 10,
            shadowY: 3,
            shadowAlpha: 0.07
        )
        drawTintedIcon(ctx, iconIllustration, cx: tab1Rect.minX + 31, cy: tabCenterY, size: 21, color: hex(0x18181B))
        drawText(ctx, "Illustration", x: tab1Rect.minX + 52, centerY: tabCenterY, font: tabFont, color: hex(0x18181B), tracking: -0.2)

        // Tab 2: Flowchart
        let tab2X = tab1Rect.maxX + 26
        drawTintedIcon(ctx, iconFlowchart, cx: tab2X + 12, cy: tabCenterY, size: 20, color: hex(0x475569))
        drawText(ctx, "Flowchart", x: tab2X + 32, centerY: tabCenterY, font: tabFont, color: hex(0x475569), tracking: -0.2)

        // Tab 3: Plot + Beta badge
        let tab3X = tab2X + 154
        drawTintedIcon(ctx, iconPlot, cx: tab3X + 12, cy: tabCenterY, size: 20, color: hex(0x475569))
        drawText(ctx, "Plot", x: tab3X + 32, centerY: tabCenterY, font: tabFont, color: hex(0x475569), tracking: -0.2)
        let betaRect = CGRect(x: tab3X + 78, y: tabCenterY - 12, width: 48, height: 24)
        drawRoundedCard(ctx, rect: betaRect, radius: 12, fill: rgba(255, 255, 255, 0.45), stroke: hex(0x64748B), strokeWidth: 1.2)
        drawText(ctx, "Beta", x: betaRect.midX, centerY: betaRect.midY, font: FontCache.font(size: 13.5, weight: "Medium"), color: hex(0x475569), align: "center")

        // 4. Inner Pure White Input Card (Stands cleanly on its own with soft shadow, NO outer bottom wrapper!)
        let innerRect = CGRect(x: innerX, y: innerY, width: innerW, height: innerH)
        drawRoundedCard(
            ctx,
            rect: innerRect,
            radius: 24,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.085),
            strokeWidth: 1.15,
            shadowBlur: 38,
            shadowY: 14,
            shadowAlpha: 0.075
        )

        // Dashed Reference Image "+" Button (top-left inside inner card, matching screenshot!)
        let plusRect = CGRect(x: innerX + 24, y: innerY + 20, width: 58, height: 58)
        drawRoundedCard(ctx, rect: plusRect, radius: 14, fill: hex(0xFFFFFF), stroke: hex(0xCBD5E1), strokeWidth: 1.35, dashed: true)
        ctx.saveGState()
        ctx.setStrokeColor(hex(0x475569))
        ctx.setLineWidth(1.9)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: plusRect.midX - 7, y: plusRect.midY))
        ctx.addLine(to: CGPoint(x: plusRect.midX + 7, y: plusRect.midY))
        ctx.move(to: CGPoint(x: plusRect.midX, y: plusRect.midY - 7))
        ctx.addLine(to: CGPoint(x: plusRect.midX, y: plusRect.midY + 7))
        ctx.strokePath()
        ctx.restoreGState()

        // Prompt Text (cleanly positioned below the "+" box)
        let promptFont = FontCache.font(size: 27, weight: "Regular")
        drawText(
            ctx,
            "Illustrate gas exchange in a lung alveolus.",
            x: innerX + 26,
            centerY: innerY + 114,
            font: promptFont,
            color: hex(0x18181B),
            tracking: -0.3
        )

        // 5. Bottom Toolbar Controls (Far-Left Palette | Far-Right Model, Styles, Size, Send)
        let ctrlFont = FontCache.font(size: 20, weight: "Medium")
        let pillH: CGFloat = 42

        func drawToolbarPill(x: CGFloat, w: CGFloat, isActive: Bool, clickTime: Double) {
            let sc = CGFloat(clickPressScale(t: t, clickTime: clickTime, duration: 0.18, depth: 0.05))
            let rect = CGRect(x: x, y: toolbarCenterY - pillH * 0.5, width: w, height: pillH)
            ctx.saveGState()
            ctx.translateBy(x: rect.midX, y: rect.midY)
            ctx.scaleBy(x: sc, y: sc)
            ctx.translateBy(x: -rect.midX, y: -rect.midY)
            if isActive {
                drawRoundedCard(ctx, rect: rect, radius: 12, fill: rgba(15, 23, 42, 0.055))
            }
            ctx.restoreGState()
        }

        // 5a. Far-Left Palette Control
        let palMenuOpen = (t >= tPaletteOpen && t <= tPaletteClose + 0.18)
        drawToolbarPill(x: layout.palX, w: layout.palW, isActive: palMenuOpen, clickTime: tPaletteOpen)
        let palIconColor = layout.palProg > 0.3 ? hex(0x18181B) : hex(0x3F3F46)
        drawTintedIcon(ctx, iconPalette, cx: layout.palX + 23, cy: toolbarCenterY, size: 22, color: palIconColor)
        if layout.palProg > 0.02 {
            let textAlpha = easeOutCubic(norm(layout.palProg, 0.14, 0.95))
            let slideY = CGFloat(lerp(5.0, 0.0, textAlpha))
            ctx.saveGState()
            ctx.clip(to: CGRect(x: layout.palX + 36, y: toolbarCenterY - 20, width: max(0, layout.palW - 36), height: 40))
            drawText(
                ctx,
                "H&E Inspired",
                x: layout.palX + 43,
                centerY: toolbarCenterY + slideY,
                font: ctrlFont,
                color: rgba(24, 24, 27, textAlpha),
                tracking: -0.2
            )
            ctx.restoreGState()
        }

        // 5b. Far-Right Model Control (3D Cube "Auto" -> Banana "Nano Banana Pro")
        let modMenuOpen = (t >= tModelOpen && t <= tModelClose + 0.18)
        drawToolbarPill(x: layout.modX, w: layout.modW, isActive: modMenuOpen, clickTime: tModelClickBtn)
        if layout.modProg < 0.99 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(1.0 - layout.modProg))
            drawModelCubeIcon(ctx, cx: layout.modX + 22, cy: toolbarCenterY, size: 22, color: hex(0x3F3F46))
            ctx.restoreGState()
        }
        if layout.modProg > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(layout.modProg))
            drawBananaIcon(ctx, cx: layout.modX + 22, cy: toolbarCenterY, size: 22, color: hex(0x18181B))
            ctx.restoreGState()
        }
        ctx.saveGState()
        ctx.clip(to: CGRect(x: layout.modX + 36, y: toolbarCenterY - 20, width: max(0, layout.modW - 30), height: 40))
        if layout.modProg < 0.55 {
            let a = 1.0 - easeOutCubic(norm(layout.modProg, 0.0, 0.50))
            let dy = CGFloat(lerp(0.0, -5.0, 1.0 - a))
            drawText(ctx, "Auto", x: layout.modX + 42, centerY: toolbarCenterY + dy, font: ctrlFont, color: rgba(39, 39, 42, a), tracking: -0.2)
        }
        if layout.modProg > 0.15 {
            let a = easeOutCubic(norm(layout.modProg, 0.18, 0.95))
            let dy = CGFloat(lerp(6.0, 0.0, a))
            drawText(ctx, "Nano Banana Pro", x: layout.modX + 42, centerY: toolbarCenterY + dy, font: ctrlFont, color: rgba(24, 24, 27, a), tracking: -0.2)
        }
        ctx.restoreGState()

        // 5c. Far-Right Styles Control (Authentic 3-Circle Triad Icon)
        drawStylesTriadIcon(ctx, cx: layout.styX + 22, cy: toolbarCenterY, size: 21, color: hex(0x3F3F46))
        drawText(ctx, "Styles", x: layout.styX + 42, centerY: toolbarCenterY, font: ctrlFont, color: hex(0x27272A), tracking: -0.2)

        // 5d. Far-Right Aspect Ratio / Size Control (Auto -> 4:3)
        let sizMenuOpen = (t >= tSizeOpen && t <= tSizeClose + 0.18)
        drawToolbarPill(x: layout.sizX, w: layout.sizW, isActive: sizMenuOpen, clickTime: tSizeClickBtn)
        let sizColor = layout.sizProg > 0.3 ? hex(0x18181B) : hex(0x3F3F46)
        drawAspectSparkleIcon(ctx, cx: layout.sizX + 22, cy: toolbarCenterY, size: 20, color: sizColor)
        ctx.saveGState()
        ctx.clip(to: CGRect(x: layout.sizX + 36, y: toolbarCenterY - 20, width: max(0, layout.sizW - 28), height: 40))
        if layout.sizProg < 0.55 {
            let a = 1.0 - easeOutCubic(norm(layout.sizProg, 0.0, 0.50))
            let dy = CGFloat(lerp(0.0, -5.0, 1.0 - a))
            drawText(ctx, "Auto", x: layout.sizX + 42, centerY: toolbarCenterY + dy, font: ctrlFont, color: rgba(39, 39, 42, a), tracking: -0.2)
        }
        if layout.sizProg > 0.15 {
            let a = easeOutCubic(norm(layout.sizProg, 0.18, 0.95))
            let dy = CGFloat(lerp(6.0, 0.0, a))
            drawText(ctx, "4:3", x: layout.sizX + 42, centerY: toolbarCenterY + dy, font: ctrlFont, color: rgba(24, 24, 27, a), tracking: -0.2)
        }
        ctx.restoreGState()

        // 6. Right Circular Submit Button (↑)
        let distToSend = hypot(cursor.pos.x - sendBtnCenter.x, cursor.pos.y - sendBtnCenter.y)
        let hoverSend = distToSend < 46 && t > 3.90 ? easeOutCubic(clamp01((46 - distToSend) / 22)) : 0.0
        let sendClickSc = clickPressScale(t: t, clickTime: tSubmitClick, duration: 0.20, depth: 0.10)
        let sendScale = (1.0 + 0.045 * hoverSend) * sendClickSc

        drawClickRipple(ctx, pos: sendBtnCenter, t: t, clickTime: tSubmitClick, color: hex(0x18181B))

        ctx.saveGState()
        ctx.translateBy(x: CGFloat(sendBtnCenter.x), y: CGFloat(sendBtnCenter.y))
        ctx.scaleBy(x: CGFloat(sendScale), y: CGFloat(sendScale))
        let btnRect = CGRect(x: -sendBtnR, y: -sendBtnR, width: sendBtnR * 2, height: sendBtnR * 2)
        drawRoundedCard(
            ctx,
            rect: btnRect,
            radius: sendBtnR,
            fill: hoverSend > 0.1 ? hex(0x1E1E22) : hex(0x0F172A),
            shadowBlur: CGFloat(12 + hoverSend * 10),
            shadowY: 5,
            shadowAlpha: 0.16 + hoverSend * 0.08
        )
        ctx.setStrokeColor(hex(0xFFFFFF))
        ctx.setLineWidth(2.6)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: 0, y: 8.5))
        ctx.addLine(to: CGPoint(x: 0, y: -8.5))
        ctx.move(to: CGPoint(x: -6.5, y: -2.0))
        ctx.addLine(to: CGPoint(x: 0, y: -8.5))
        ctx.addLine(to: CGPoint(x: 6.5, y: -2.0))
        ctx.strokePath()
        ctx.restoreGState()

        // 7. Popovers
        drawPalettePopover(ctx, t: t)
        let layMod = computeToolbarLayout(t: tModelClickBtn)
        drawModelPopover(ctx, t: t, modX: layMod.modX, modW: layMod.modW)
        let laySiz = computeToolbarLayout(t: tSizeClickBtn)
        drawSizePopover(ctx, t: t, sizX: laySiz.sizX, sizW: laySiz.sizW)

        // 8. Click Ripples
        let clickEvents: [(Double, Vec2)] = [
            (tPaletteClick, computeCursor(t: tPaletteClick).pos),
            (tModelClickBtn, computeCursor(t: tModelClickBtn).pos),
            (tModelClickItem, computeCursor(t: tModelClickItem).pos),
            (tSizeClickBtn, computeCursor(t: tSizeClickBtn).pos),
            (tSizeClickItem, computeCursor(t: tSizeClickItem).pos),
        ]
        for (ct, cp) in clickEvents {
            drawClickRipple(ctx, pos: cp, t: t, clickTime: ct)
        }

        // 9. Cursor
        drawCursor(ctx, pos: cursor.pos, scale: cursor.scale, alpha: cursor.alpha)
    }

    // MARK: - Popover A: Palette Grid

    private func drawPalettePopover(_ ctx: CGContext, t: Double) {
        let openP = norm(t, tPaletteOpen, tPaletteOpen + 0.26)
        let closeP = norm(t, tPaletteClose, tPaletteClose + 0.20)
        if openP <= 0 || closeP >= 1 { return }

        let pop = palettePopoverRect()
        let scale: Double
        let alpha: Double
        let dy: Double
        if closeP > 0 {
            let e = easeInCubic(closeP)
            scale = lerp(1.0, 0.95, e)
            alpha = 1.0 - e
            dy = lerp(0.0, -8.0, e)
        } else {
            scale = lerp(0.92, 1.0, easeOutBackSoft(openP, overshoot: 0.85))
            alpha = easeOutCubic(norm(openP, 0.0, 0.6))
            dy = lerp(-10.0, 0.0, easeOutQuart(openP))
        }

        ctx.saveGState()
        ctx.setAlpha(CGFloat(alpha))
        let anchorX = pop.minX + 34
        let anchorY = pop.minY
        ctx.translateBy(x: anchorX, y: anchorY + CGFloat(dy))
        ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        ctx.translateBy(x: -anchorX, y: -anchorY)

        drawRoundedCard(
            ctx, rect: pop, radius: 22,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.08),
            strokeWidth: 1.2,
            shadowBlur: 36, shadowY: 16, shadowAlpha: 0.11
        )

        let labelFont = FontCache.font(size: 17, weight: "Medium")
        let hoverHE = easeOutCubic(norm(t, 0.72, 0.94))
        let selectedHE = t >= tPaletteClick ? 1.0 : 0.0

        for (i, pal) in palettes.enumerated() {
            let r = paletteItemRect(index: i, in: pop)
            let isHE = (i == 2)
            let pressSc = isHE ? clickPressScale(t: t, clickTime: tPaletteClick, duration: 0.18, depth: 0.03) : 1.0

            ctx.saveGState()
            if pressSc != 1.0 {
                ctx.translateBy(x: r.midX, y: r.midY)
                ctx.scaleBy(x: CGFloat(pressSc), y: CGFloat(pressSc))
                ctx.translateBy(x: -r.midX, y: -r.midY)
            }

            if pal.isCustom {
                drawRoundedCard(ctx, rect: r, radius: 14, fill: hex(0xF8FAFC), stroke: hex(0xCBD5E1), strokeWidth: 1.3, dashed: true)
                let cRect = CGRect(x: r.minX + 16, y: r.minY + 14, width: 30, height: 30)
                ctx.saveGState()
                ctx.setStrokeColor(hex(0x94A3B8))
                ctx.setLineWidth(1.3)
                ctx.setLineDash(phase: 0, lengths: [3.5, 3])
                ctx.strokeEllipse(in: cRect)
                ctx.restoreGState()
                ctx.setStrokeColor(hex(0x475569))
                ctx.setLineWidth(1.8)
                ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: cRect.midX - 5.2, y: cRect.midY))
                ctx.addLine(to: CGPoint(x: cRect.midX + 5.2, y: cRect.midY))
                ctx.move(to: CGPoint(x: cRect.midX, y: cRect.midY - 5.2))
                ctx.addLine(to: CGPoint(x: cRect.midX, y: cRect.midY + 5.2))
                ctx.strokePath()
            } else {
                let bgFill = isHE
                    ? rgba(lerp(255, 245, hoverHE), lerp(255, 247, hoverHE), lerp(255, 252, hoverHE), 1.0)
                    : hex(0xFFFFFF)
                let borderCol = isHE && selectedHE > 0
                    ? hex(0x64748B)
                    : (isHE ? rgba(100, 116, 139, lerp(0.18, 0.55, hoverHE)) : rgba(15, 23, 42, 0.11))
                let bw: CGFloat = isHE ? CGFloat(lerp(1.1, 1.8, hoverHE)) : 1.1

                drawRoundedCard(ctx, rect: r, radius: 14, fill: bgFill, stroke: borderCol, strokeWidth: bw)

                for (ci, colHex) in pal.colors.enumerated() {
                    let dotR: CGFloat = 13.0
                    let dotX = r.minX + 16 + dotR + CGFloat(ci) * 34.0
                    let dotY = r.minY + 16 + dotR
                    let dotRect = CGRect(x: dotX - dotR, y: dotY - dotR, width: dotR * 2, height: dotR * 2)
                    ctx.setFillColor(hex(colHex))
                    ctx.fillEllipse(in: dotRect)
                    ctx.setStrokeColor(rgba(255, 255, 255, 0.7))
                    ctx.setLineWidth(1.5)
                    ctx.strokeEllipse(in: dotRect.insetBy(dx: 1.4, dy: 1.4))
                    ctx.setStrokeColor(rgba(15, 23, 42, 0.12))
                    ctx.setLineWidth(1.0)
                    ctx.strokeEllipse(in: dotRect)
                }
            }

            drawText(
                ctx,
                pal.name,
                x: r.minX + 16,
                centerY: r.maxY - 22,
                font: labelFont,
                color: isHE && hoverHE > 0.3 ? hex(0x0F172A) : hex(0x475569),
                tracking: -0.15
            )
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    // MARK: - Popover B: Model Dropdown

    private func drawModelPopover(_ ctx: CGContext, t: Double, modX: CGFloat, modW: CGFloat) {
        let openP = norm(t, tModelOpen, tModelOpen + 0.24)
        let closeP = norm(t, tModelClose, tModelClose + 0.20)
        if openP <= 0 || closeP >= 1 { return }

        let pop = modelPopoverRect(modX: modX, modW: modW)
        let scale: Double
        let alpha: Double
        let dy: Double
        if closeP > 0 {
            let e = easeInCubic(closeP)
            scale = lerp(1.0, 0.95, e)
            alpha = 1.0 - e
            dy = lerp(0.0, -8.0, e)
        } else {
            scale = lerp(0.92, 1.0, easeOutBackSoft(openP, overshoot: 0.85))
            alpha = easeOutCubic(norm(openP, 0.0, 0.6))
            dy = lerp(-10.0, 0.0, easeOutQuart(openP))
        }

        ctx.saveGState()
        ctx.setAlpha(CGFloat(alpha))
        let anchorX = pop.midX
        let anchorY = pop.minY
        ctx.translateBy(x: anchorX, y: anchorY + CGFloat(dy))
        ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        ctx.translateBy(x: -anchorX, y: -anchorY)

        drawRoundedCard(
            ctx, rect: pop, radius: 18,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.08),
            strokeWidth: 1.2,
            shadowBlur: 36, shadowY: 16, shadowAlpha: 0.11
        )

        let glideP = easeCursor(norm(t, 1.88, 2.28))
        let activeRowFloat = lerp(0.0, 2.0, glideP)
        let r0 = modelItemRect(index: 0, in: pop)
        let pillY = r0.minY + CGFloat(activeRowFloat) * r0.height
        let pillRect = CGRect(x: r0.minX, y: pillY + 2, width: r0.width, height: r0.height - 4)
        let pillPressSc = clickPressScale(t: t, clickTime: tModelClickItem, duration: 0.18, depth: 0.03)

        ctx.saveGState()
        if pillPressSc != 1.0 {
            ctx.translateBy(x: pillRect.midX, y: pillRect.midY)
            ctx.scaleBy(x: CGFloat(pillPressSc), y: CGFloat(pillPressSc))
            ctx.translateBy(x: -pillRect.midX, y: -pillRect.midY)
        }
        drawRoundedCard(
            ctx,
            rect: pillRect,
            radius: 12,
            fill: hex(0xF3F4F6),
            stroke: t >= tModelClickItem ? rgba(15, 23, 42, 0.12) : nil,
            strokeWidth: 1.0
        )
        ctx.restoreGState()

        let itemFont = FontCache.font(size: 19.5, weight: "Medium")
        let badgeFont = FontCache.font(size: 15.5, weight: "Semibold")

        for (i, m) in models.enumerated() {
            let r = modelItemRect(index: i, in: pop)
            let dist = abs(Double(i) - activeRowFloat)
            let focus = clamp01(1.0 - dist * 1.15)
            let itemAlpha = lerp(0.42, 1.0, focus)

            ctx.saveGState()
            if i == 2 && pillPressSc != 1.0 {
                ctx.translateBy(x: r.midX, y: r.midY)
                ctx.scaleBy(x: CGFloat(pillPressSc), y: CGFloat(pillPressSc))
                ctx.translateBy(x: -r.midX, y: -r.midY)
            }
            let fg = rgba(17, 24, 39, itemAlpha)
            if m.isBanana {
                drawBananaIcon(ctx, cx: r.minX + 24, cy: r.midY, size: 22, color: fg)
            } else {
                drawRosetteIcon(ctx, cx: r.minX + 24, cy: r.midY, size: 22, color: fg)
            }
            drawText(ctx, m.name, x: r.minX + 48, centerY: r.midY, font: itemFont, color: fg, tracking: -0.2)

            let nameW = measureTextWidth(m.name, font: itemFont, tracking: -0.2)
            let badgeX = r.minX + 48 + nameW + 18
            ctx.saveGState()
            ctx.setAlpha(CGFloat(lerp(0.55, 1.0, focus)))
            drawGoldSparkle(ctx, cx: badgeX, cy: r.midY, size: 15)
            drawText(ctx, m.credits, x: badgeX + 12, centerY: r.midY, font: badgeFont, color: hex(0xF59E0B), tracking: -0.1)
            ctx.restoreGState()

            ctx.restoreGState()
        }

        ctx.restoreGState()
    }

    // MARK: - Popover C: Aspect Ratio 4x2 Grid

    private func drawSizePopover(_ ctx: CGContext, t: Double, sizX: CGFloat, sizW: CGFloat) {
        let openP = norm(t, tSizeOpen, tSizeOpen + 0.22)
        let closeP = norm(t, tSizeClose, tSizeClose + 0.20)
        if openP <= 0 || closeP >= 1 { return }

        let pop = sizePopoverRect(sizX: sizX, sizW: sizW)
        let scale: Double
        let alpha: Double
        let dy: Double
        if closeP > 0 {
            let e = easeInCubic(closeP)
            scale = lerp(1.0, 0.95, e)
            alpha = 1.0 - e
            dy = lerp(0.0, -8.0, e)
        } else {
            scale = lerp(0.92, 1.0, easeOutBackSoft(openP, overshoot: 0.85))
            alpha = easeOutCubic(norm(openP, 0.0, 0.6))
            dy = lerp(-10.0, 0.0, easeOutQuart(openP))
        }

        ctx.saveGState()
        ctx.setAlpha(CGFloat(alpha))
        let anchorX = pop.maxX - 60
        let anchorY = pop.minY
        ctx.translateBy(x: anchorX, y: anchorY + CGFloat(dy))
        ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        ctx.translateBy(x: -anchorX, y: -anchorY)

        drawRoundedCard(
            ctx, rect: pop, radius: 20,
            fill: hex(0xFFFFFF),
            stroke: rgba(15, 23, 42, 0.08),
            strokeWidth: 1.2,
            shadowBlur: 36, shadowY: 16, shadowAlpha: 0.11
        )

        let selectP = easeOutQuart(norm(t, tSizeClickItem, tSizeClickItem + 0.16))
        let hover43 = easeOutCubic(norm(t, 3.26, 3.48))
        let press43 = clickPressScale(t: t, clickTime: tSizeClickItem, duration: 0.18, depth: 0.06)

        let tileFont = FontCache.font(size: 16.5, weight: "Medium")
        for (i, item) in ratios.enumerated() {
            let r = sizeItemRect(index: i, in: pop)
            ctx.saveGState()

            var darkAmount = 0.0
            if i == 0 {
                darkAmount = 1.0 - selectP
            } else if i == 6 {
                darkAmount = selectP
                if press43 != 1.0 {
                    ctx.translateBy(x: r.midX, y: r.midY)
                    ctx.scaleBy(x: CGFloat(press43), y: CGFloat(press43))
                    ctx.translateBy(x: -r.midX, y: -r.midY)
                }
            }

            if i == 6 && hover43 > 0.01 && darkAmount < 0.99 {
                drawRoundedCard(ctx, rect: r, radius: 13, fill: rgba(15, 23, 42, 0.065 * hover43 * (1.0 - darkAmount)))
            }
            if darkAmount > 0.01 {
                drawRoundedCard(ctx, rect: r, radius: 13, fill: rgba(43, 43, 46, darkAmount))
            }

            let fg = rgba(
                lerp(63.0, 255.0, darkAmount),
                lerp(63.0, 255.0, darkAmount),
                lerp(70.0, 255.0, darkAmount),
                1.0
            )
            drawRatioTileIcon(ctx, cx: r.midX, cy: r.minY + 27, w: item.w, h: item.h, isAuto: item.isAuto, color: fg)
            drawText(ctx, item.label, x: r.midX, centerY: r.maxY - 19, font: tileFont, color: fg, tracking: -0.1, align: "center")
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }
}

// MARK: - Output Modes (--preview PNGs / --mp4 H.264)

// Example assets live beside this source file. Output can be redirected without
// changing the renderer or depending on the original author's machine.
let sourceDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let baseDir = ProcessInfo.processInfo.environment["DEMO_OUTPUT_DIR"]
    ?? FileManager.default.currentDirectoryPath
let assetsDir = ProcessInfo.processInfo.environment["DEMO_ASSETS_DIR"]
    ?? "\(sourceDir)/assets"
let renderer = Renderer(assetsDir: assetsDir)

let args = CommandLine.arguments

if args.contains("--preview") {
    let previewDir = "\(baseDir)/preview"
    try FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)

    let sampleTimes: [Double] = [0.60, 0.98, 1.50, 2.15, 2.38, 3.30, 3.68, 4.16, 4.58, 5.20]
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

            if idx == 1 || idx == 4 || idx == 6 || idx == 7 {
                let url = URL(fileURLWithPath: "\(previewDir)/v2_frame_\(String(format: "%.2f", t))s.png")
                if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
                    CGImageDestinationAddImage(dest, img, nil)
                    CGImageDestinationFinalize(dest)
                }
            }
        }
    }

    if let sheetImg = sheetCtx.makeImage() {
        let url = URL(fileURLWithPath: "\(previewDir)/contact_sheet_v2.png")
        if let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, sheetImg, nil)
            CGImageDestinationFinalize(dest)
            print("Preview v2 rendered to \(previewDir)/contact_sheet_v2.png")
        }
    }
} else if args.contains("--mp4") {
    let outPath = "\(baseDir)/output/FigureLabs-MG-Optimized-v3.mp4"
    let outURL = URL(fileURLWithPath: outPath)
    try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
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

            let pts = CMTime(value: Int64(frameIdx), timescale: Int32(FPS))
            adaptor.append(pb, withPresentationTime: pts)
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
} else {
    print("Usage: render [--preview | --mp4]")
}
