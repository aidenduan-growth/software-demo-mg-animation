import Foundation
import CoreGraphics
import CoreText
import ImageIO
import AVFoundation
import AppKit

// ============================================================================
// FigureLabs Quick Start — AI Flowchart Generator Step 2: Edit Your Flowchart
// Seamless continuation from Flowchart Step 1's final Generated Editor screen!
// Features:
//   1. Open Format Panel (unified offscreen sheet) & live-morph color themes
//      (Original -> Fresh Green -> Warm Amber -> Tech Blue)
//   2. Select & drag biomedical node ("Return to Researcher") with live-routed
//      arrows and synced X/Y sliders in Selected Rect inspector
//   3. Select diagram title & live-drag Scale / Font Size slider at 60fps
// 1920x1080 @ 60fps, 24 Mbps H.264
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let DURATION: Double = 8.50
let TOTAL_FRAMES = Int(round(DURATION * Double(FPS)))

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mg-animation"
let previewDir = "\(baseDir)/preview"
let outputDir = "\(baseDir)/output"
let outputMP4 = "\(outputDir)/FigureLabs-Flowchart-Step2.mp4"

// Timeline constants (seconds)
let tHoverFormatBtn: Double  = 0.45
let tClickFormatBtn: Double  = 0.72
let tPanelOpenEnd: Double    = 1.15

let tClickGreen: Double      = 1.65
let tClickAmber: Double      = 2.38
let tClickTechBlue: Double   = 3.10

let tClickNodeDown: Double   = 3.92
let tNodeDragOutEnd: Double  = 4.60
let tNodeDragBackEnd: Double = 5.18

let tClickTitle: Double      = 5.75
let tSliderGrab: Double      = 6.32
let tSliderPeak: Double      = 7.10
let tSliderSettle: Double    = 7.62

// ============================================================================
// Math & Easing Helpers
// ============================================================================

@inline(__always) func clamp01(_ x: Double) -> Double { min(1.0, max(0.0, x)) }
@inline(__always) func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) func lerpCG(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat { a + (b - a) * CGFloat(t) }
@inline(__always) func progress(_ t: Double, _ start: Double, _ end: Double) -> Double {
    guard end > start else { return t >= end ? 1.0 : 0.0 }
    return clamp01((t - start) / (end - start))
}
@inline(__always) func easeOutQuart(_ p: Double) -> Double {
    let x = clamp01(p)
    return 1.0 - pow(1.0 - x, 4.0)
}
@inline(__always) func easeInOutCubic(_ p: Double) -> Double {
    let x = clamp01(p)
    return x < 0.5 ? 4.0 * x * x * x : 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0
}
@inline(__always) func easeOutCubic(_ p: Double) -> Double {
    let x = clamp01(p)
    return 1.0 - pow(1.0 - x, 3.0)
}

func quadBezier(_ p0: CGPoint, _ pc: CGPoint, _ p1: CGPoint, _ u: Double) -> CGPoint {
    let t = CGFloat(clamp01(u))
    let inv = 1.0 - t
    return CGPoint(
        x: inv * inv * p0.x + 2.0 * inv * t * pc.x + t * t * p1.x,
        y: inv * inv * p0.y + 2.0 * inv * t * pc.y + t * t * p1.y
    )
}

func clickPressDip(_ t: Double, at clickTime: Double) -> Double {
    let dt = t - clickTime
    guard dt >= -0.04 && dt <= 0.16 else { return 0.0 }
    return sin(clamp01((dt + 0.04) / 0.20) * .pi)
}

// ============================================================================
// Color & Typography Primitives
// ============================================================================

struct RGB {
    var r: CGFloat
    var g: CGFloat
    var b: CGFloat
    func cg(_ a: CGFloat = 1.0) -> CGColor { rgba(r, g, b, a) }
}

func mixRGB(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
    let f = CGFloat(clamp01(t))
    return RGB(r: a.r + (b.r - a.r) * f, g: a.g + (b.g - a.g) * f, b: a.b + (b.b - a.b) * f)
}

let colorSpace = CGColorSpaceCreateDeviceRGB()

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r/255.0, g/255.0, b/255.0, a])!
}

func mixColor(_ c1: (CGFloat, CGFloat, CGFloat), _ c2: (CGFloat, CGFloat, CGFloat), _ t: Double, alpha: CGFloat = 1.0) -> CGColor {
    let f = CGFloat(clamp01(t))
    return rgba(c1.0 + (c2.0 - c1.0) * f, c1.1 + (c2.1 - c1.1) * f, c1.2 + (c2.2 - c1.2) * f, alpha)
}

func makeFont(_ size: CGFloat, weight: NSFont.Weight = .regular) -> CTFont {
    NSFont.systemFont(ofSize: size, weight: weight) as CTFont
}

func makeMonoFont(_ size: CGFloat, weight: NSFont.Weight = .regular) -> CTFont {
    NSFont.monospacedSystemFont(ofSize: size, weight: weight) as CTFont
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

func fillShadowedRoundedRect(
    _ ctx: CGContext, _ rect: CGRect, radius: CGFloat, fill: CGColor,
    border: CGColor? = nil, borderWidth: CGFloat = 1.0,
    shadowColor: CGColor = rgba(15, 23, 42, 0.07),
    shadowBlur: CGFloat = 24, shadowOffsetY: CGFloat = 8
) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -shadowOffsetY), blur: shadowBlur, color: shadowColor)
    ctx.addPath(roundedRectPath(rect, radius: radius))
    ctx.setFillColor(fill)
    ctx.fillPath()
    ctx.restoreGState()

    if let b = border {
        strokeRoundedRect(ctx, rect, radius: radius, color: b, lineWidth: borderWidth)
    }
}

func drawImageFlipped(_ ctx: CGContext, _ img: CGImage, in rect: CGRect, alpha: CGFloat = 1.0) {
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1.0, y: -1.0)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func measureTextWidth(_ text: String, font: CTFont) -> CGFloat {
    let attr = NSAttributedString(string: text, attributes: [.font: font])
    let line = CTLineCreateWithAttributedString(attr)
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

func drawText(
    _ ctx: CGContext, _ text: String, x: CGFloat, centerY: CGFloat,
    font: CTFont, color: CGColor, align: NSTextAlignment = .left
) {
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    let line = CTLineCreateWithAttributedString(attr)
    let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let capH = CTFontGetCapHeight(font)

    let drawX: CGFloat
    switch align {
    case .center: drawX = x - w / 2.0
    case .right:  drawX = x - w
    default:      drawX = x
    }
    let baselineY = centerY + capH / 2.0

    ctx.saveGState()
    ctx.textMatrix = .identity
    ctx.translateBy(x: drawX, y: baselineY)
    ctx.scaleBy(x: 1.0, y: -1.0)
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawRotatedText(_ ctx: CGContext, _ text: String, cx: CGFloat, cy: CGFloat, angleDeg: CGFloat, font: CTFont, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    ctx.rotate(by: angleDeg * .pi / 180.0)
    drawText(ctx, text, x: 0, centerY: 0, font: font, color: color, align: .center)
    ctx.restoreGState()
}

func createBitmapContext(width: Int, height: Int) -> CGContext {
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    return CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo.rawValue
    )!
}

func drawUnifiedOffscreenSheet(
    _ ctx: CGContext,
    rect: CGRect,
    cornerRadius: CGFloat,
    alpha: CGFloat,
    scale: CGFloat,
    offsetX: CGFloat,
    shadowBlur: CGFloat = 34,
    shadowOffsetY: CGFloat = 12,
    shadowAlpha: CGFloat = 0.14,
    renderContent: (CGContext) -> Void
) {
    guard alpha > 0.01 else { return }
    let bw = Int(ceil(rect.width))
    let bh = Int(ceil(rect.height))
    let offCtx = createBitmapContext(width: bw, height: bh)

    offCtx.saveGState()
    offCtx.translateBy(x: 0, y: CGFloat(bh))
    offCtx.scaleBy(x: 1.0, y: -1.0)
    offCtx.addPath(roundedRectPath(CGRect(x: 0, y: 0, width: rect.width, height: rect.height), radius: cornerRadius))
    offCtx.clip()
    offCtx.translateBy(x: -rect.minX, y: -rect.minY)
    renderContent(offCtx)
    offCtx.restoreGState()

    guard let sheetImg = offCtx.makeImage() else { return }

    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: rect.minX + offsetX, y: rect.midY)
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -rect.minX, y: -rect.midY)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -shadowOffsetY), blur: shadowBlur, color: rgba(15, 23, 42, shadowAlpha))
    ctx.addPath(roundedRectPath(rect, radius: cornerRadius))
    ctx.setFillColor(rgba(255, 255, 255, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    drawImageFlipped(ctx, sheetImg, in: rect, alpha: 1.0)
    strokeRoundedRect(ctx, rect, radius: cornerRadius, color: rgba(226, 232, 240, 1.0), lineWidth: 1.2)
    ctx.restoreGState()
}

// ============================================================================
// Flowchart Theme Presets (Matches 2.2.mp4 Global Format Palettes!)
// ============================================================================

struct FlowTheme {
    var phase1: RGB
    var phase2: RGB
    var phase3: RGB
    var phase4: RGB
    var primaryFill: RGB
    var primaryStroke: RGB
    var neutralFill: RGB
    var neutralStroke: RGB
    var decisionFill: RGB
    var decisionStroke: RGB
    var failFill: RGB
    var failStroke: RGB
    var failText: RGB
    var finalFill: RGB
    var finalStroke: RGB
    var finalText: RGB
    var passBadgeFill: RGB
    var passBadgeStroke: RGB
    var passBadgeText: RGB
    var connDark: RGB
    var connPass: RGB
}

// 1. Original (exact match to flow_cytometry_result.svg from Step 1!)
let themeOriginal = FlowTheme(
    phase1: RGB(r: 59, g: 155, b: 142), phase2: RGB(r: 70, g: 168, b: 154),
    phase3: RGB(r: 59, g: 155, b: 142), phase4: RGB(r: 47, g: 133, b: 121),
    primaryFill: RGB(r: 235, g: 242, b: 250), primaryStroke: RGB(r: 91, g: 134, b: 184),
    neutralFill: RGB(r: 241, g: 245, b: 249), neutralStroke: RGB(r: 148, g: 163, b: 184),
    decisionFill: RGB(r: 254, g: 249, b: 236), decisionStroke: RGB(r: 217, g: 155, b: 56),
    failFill: RGB(r: 252, g: 236, b: 231), failStroke: RGB(r: 220, g: 107, b: 74), failText: RGB(r: 154, g: 52, b: 18),
    finalFill: RGB(r: 227, g: 245, b: 238), finalStroke: RGB(r: 44, g: 165, b: 141), finalText: RGB(r: 15, g: 81, b: 69),
    passBadgeFill: RGB(r: 230, g: 247, b: 242), passBadgeStroke: RGB(r: 153, g: 223, b: 202), passBadgeText: RGB(r: 15, g: 118, b: 110),
    connDark: RGB(r: 71, g: 85, b: 105), connPass: RGB(r: 29, g: 154, b: 126)
)

// 2. Fresh Green (emerald/botanical palette)
let themeFreshGreen = FlowTheme(
    phase1: RGB(r: 22, g: 163, b: 74), phase2: RGB(r: 34, g: 197, b: 94),
    phase3: RGB(r: 16, g: 185, b: 129), phase4: RGB(r: 21, g: 128, b: 61),
    primaryFill: RGB(r: 236, g: 253, b: 245), primaryStroke: RGB(r: 34, g: 170, b: 102),
    neutralFill: RGB(r: 240, g: 253, b: 244), neutralStroke: RGB(r: 110, g: 185, b: 138),
    decisionFill: RGB(r: 254, g: 252, b: 232), decisionStroke: RGB(r: 180, g: 160, b: 40),
    failFill: RGB(r: 254, g: 243, b: 226), failStroke: RGB(r: 217, g: 119, b: 6), failText: RGB(r: 146, g: 64, b: 14),
    finalFill: RGB(r: 209, g: 250, b: 229), finalStroke: RGB(r: 5, g: 150, b: 105), finalText: RGB(r: 6, g: 78, b: 59),
    passBadgeFill: RGB(r: 220, g: 252, b: 231), passBadgeStroke: RGB(r: 134, g: 239, b: 172), passBadgeText: RGB(r: 21, g: 128, b: 61),
    connDark: RGB(r: 55, g: 110, b: 80), connPass: RGB(r: 16, g: 160, b: 96)
)

// 3. Warm Amber (terracotta/gold academic palette)
let themeWarmAmber = FlowTheme(
    phase1: RGB(r: 217, g: 119, b: 6), phase2: RGB(r: 234, g: 138, b: 28),
    phase3: RGB(r: 202, g: 103, b: 18), phase4: RGB(r: 180, g: 83, b: 9),
    primaryFill: RGB(r: 255, g: 247, b: 235), primaryStroke: RGB(r: 217, g: 132, b: 48),
    neutralFill: RGB(r: 254, g: 249, b: 240), neutralStroke: RGB(r: 196, g: 158, b: 112),
    decisionFill: RGB(r: 254, g: 243, b: 199), decisionStroke: RGB(r: 217, g: 119, b: 6),
    failFill: RGB(r: 254, g: 226, b: 226), failStroke: RGB(r: 220, g: 68, b: 68), failText: RGB(r: 153, g: 27, b: 27),
    finalFill: RGB(r: 254, g: 240, b: 215), finalStroke: RGB(r: 194, g: 100, b: 24), finalText: RGB(r: 124, g: 45, b: 18),
    passBadgeFill: RGB(r: 254, g: 243, b: 199), passBadgeStroke: RGB(r: 252, g: 211, b: 77), passBadgeText: RGB(r: 146, g: 64, b: 14),
    connDark: RGB(r: 130, g: 82, b: 44), connPass: RGB(r: 194, g: 100, b: 24)
)

// 4. Tech Blue (clean cobalt/indigo academic palette)
let themeTechBlue = FlowTheme(
    phase1: RGB(r: 37, g: 99, b: 235), phase2: RGB(r: 59, g: 130, b: 246),
    phase3: RGB(r: 37, g: 99, b: 235), phase4: RGB(r: 29, g: 78, b: 216),
    primaryFill: RGB(r: 239, g: 246, b: 255), primaryStroke: RGB(r: 59, g: 130, b: 246),
    neutralFill: RGB(r: 241, g: 245, b: 252), neutralStroke: RGB(r: 125, g: 158, b: 212),
    decisionFill: RGB(r: 238, g: 242, b: 255), decisionStroke: RGB(r: 99, g: 102, b: 241),
    failFill: RGB(r: 254, g: 236, b: 236), failStroke: RGB(r: 225, g: 78, b: 78), failText: RGB(r: 159, g: 29, b: 45),
    finalFill: RGB(r: 219, g: 234, b: 254), finalStroke: RGB(r: 37, g: 99, b: 235), finalText: RGB(r: 30, g: 58, b: 138),
    passBadgeFill: RGB(r: 224, g: 242, b: 254), passBadgeStroke: RGB(r: 125, g: 211, b: 252), passBadgeText: RGB(r: 3, g: 105, b: 161),
    connDark: RGB(r: 51, g: 78, b: 128), connPass: RGB(r: 37, g: 99, b: 235)
)

func mixTheme(_ a: FlowTheme, _ b: FlowTheme, _ t: Double) -> FlowTheme {
    FlowTheme(
        phase1: mixRGB(a.phase1, b.phase1, t), phase2: mixRGB(a.phase2, b.phase2, t),
        phase3: mixRGB(a.phase3, b.phase3, t), phase4: mixRGB(a.phase4, b.phase4, t),
        primaryFill: mixRGB(a.primaryFill, b.primaryFill, t), primaryStroke: mixRGB(a.primaryStroke, b.primaryStroke, t),
        neutralFill: mixRGB(a.neutralFill, b.neutralFill, t), neutralStroke: mixRGB(a.neutralStroke, b.neutralStroke, t),
        decisionFill: mixRGB(a.decisionFill, b.decisionFill, t), decisionStroke: mixRGB(a.decisionStroke, b.decisionStroke, t),
        failFill: mixRGB(a.failFill, b.failFill, t), failStroke: mixRGB(a.failStroke, b.failStroke, t), failText: mixRGB(a.failText, b.failText, t),
        finalFill: mixRGB(a.finalFill, b.finalFill, t), finalStroke: mixRGB(a.finalStroke, b.finalStroke, t), finalText: mixRGB(a.finalText, b.finalText, t),
        passBadgeFill: mixRGB(a.passBadgeFill, b.passBadgeFill, t), passBadgeStroke: mixRGB(a.passBadgeStroke, b.passBadgeStroke, t), passBadgeText: mixRGB(a.passBadgeText, b.passBadgeText, t),
        connDark: mixRGB(a.connDark, b.connDark, t), connPass: mixRGB(a.connPass, b.connPass, t)
    )
}

func currentFlowTheme(_ t: Double) -> FlowTheme {
    if t < tClickGreen {
        return themeOriginal
    } else if t < tClickAmber {
        return mixTheme(themeOriginal, themeFreshGreen, easeOutQuart(progress(t, tClickGreen, tClickGreen + 0.34)))
    } else if t < tClickTechBlue {
        return mixTheme(themeFreshGreen, themeWarmAmber, easeOutQuart(progress(t, tClickAmber, tClickAmber + 0.34)))
    } else {
        return mixTheme(themeWarmAmber, themeTechBlue, easeOutQuart(progress(t, tClickTechBlue, tClickTechBlue + 0.34)))
    }
}

// ============================================================================
// Vector Icons (Exact Step 1 Editor Toolbar + Format Sidebar Icons)
// ============================================================================

func drawUndoIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor, flip: Bool = false) {
    ctx.saveGState()
    ctx.translateBy(x: cx, y: cy)
    if flip { ctx.scaleBy(x: -1, y: 1) }
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: -5.5, y: -2)); ctx.addLine(to: CGPoint(x: 2.5, y: -2))
    ctx.addArc(center: CGPoint(x: 2.5, y: 2.0), radius: 4.0, startAngle: -.pi/2, endAngle: .pi/2, clockwise: false)
    ctx.addLine(to: CGPoint(x: -2.0, y: 6.0))
    ctx.strokePath()
    ctx.move(to: CGPoint(x: -2.5, y: -5.2)); ctx.addLine(to: CGPoint(x: -6.0, y: -2.0)); ctx.addLine(to: CGPoint(x: -2.5, y: 1.2))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawGridIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.4)
    let r = CGRect(x: cx - 7, y: cy - 7, width: 14, height: 14)
    ctx.addPath(roundedRectPath(r, radius: 2))
    ctx.move(to: CGPoint(x: cx - 2.3, y: r.minY)); ctx.addLine(to: CGPoint(x: cx - 2.3, y: r.maxY))
    ctx.move(to: CGPoint(x: cx + 2.3, y: r.minY)); ctx.addLine(to: CGPoint(x: cx + 2.3, y: r.maxY))
    ctx.move(to: CGPoint(x: r.minX, y: cy - 2.3)); ctx.addLine(to: CGPoint(x: r.maxX, y: cy - 2.3))
    ctx.move(to: CGPoint(x: r.minX, y: cy + 2.3)); ctx.addLine(to: CGPoint(x: r.maxX, y: cy + 2.3))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawSaveIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - 6, y: cy - 6)); p.addLine(to: CGPoint(x: cx + 3, y: cy - 6))
    p.addLine(to: CGPoint(x: cx + 6, y: cy - 3)); p.addLine(to: CGPoint(x: cx + 6, y: cy + 6))
    p.addLine(to: CGPoint(x: cx - 6, y: cy + 6)); p.closeSubpath()
    ctx.addPath(p); ctx.strokePath()
    ctx.stroke(CGRect(x: cx - 3, y: cy - 6, width: 5.5, height: 3.8))
    ctx.stroke(CGRect(x: cx - 3, y: cy + 1, width: 6, height: 5))
    ctx.restoreGState()
}

func drawCodeIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - 4.5, y: cy - 4)); ctx.addLine(to: CGPoint(x: cx - 8.5, y: cy)); ctx.addLine(to: CGPoint(x: cx - 4.5, y: cy + 4))
    ctx.move(to: CGPoint(x: cx + 4.5, y: cy - 4)); ctx.addLine(to: CGPoint(x: cx + 8.5, y: cy)); ctx.addLine(to: CGPoint(x: cx + 4.5, y: cy + 4))
    ctx.move(to: CGPoint(x: cx + 1.5, y: cy - 5.5)); ctx.addLine(to: CGPoint(x: cx - 1.5, y: cy + 5.5))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawDownloadIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.6); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx, y: cy - 6)); ctx.addLine(to: CGPoint(x: cx, y: cy + 2.5))
    ctx.move(to: CGPoint(x: cx - 3.5, y: cy - 1)); ctx.addLine(to: CGPoint(x: cx, y: cy + 2.5)); ctx.addLine(to: CGPoint(x: cx + 3.5, y: cy - 1))
    ctx.move(to: CGPoint(x: cx - 6, y: cy + 3)); ctx.addLine(to: CGPoint(x: cx - 6, y: cy + 6)); ctx.addLine(to: CGPoint(x: cx + 6, y: cy + 6)); ctx.addLine(to: CGPoint(x: cx + 6, y: cy + 3))
    ctx.strokePath()
    ctx.restoreGState()
}

func drawSlidersIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round)
    for (dy, kx) in [(-4.5 as CGFloat, -2.5 as CGFloat), (0.0, 3.0), (4.5, -1.0)] {
        ctx.move(to: CGPoint(x: cx - 7, y: cy + dy)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy + dy))
        ctx.strokePath()
        ctx.setFillColor(rgba(255, 255, 255, 1.0))
        ctx.fillEllipse(in: CGRect(x: cx + kx - 2.3, y: cy + dy - 2.3, width: 4.6, height: 4.6))
        ctx.strokeEllipse(in: CGRect(x: cx + kx - 2.3, y: cy + dy - 2.3, width: 4.6, height: 4.6))
    }
    ctx.restoreGState()
}

func drawArrowHead(_ ctx: CGContext, tip: CGPoint, angleRad: CGFloat, size: CGFloat = 10, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: tip.x, y: tip.y)
    ctx.rotate(by: angleRad)
    let p = CGMutablePath()
    p.move(to: .zero)
    p.addLine(to: CGPoint(x: -size, y: -size * 0.48))
    p.addLine(to: CGPoint(x: -size * 0.85, y: 0))
    p.addLine(to: CGPoint(x: -size, y: size * 0.48))
    p.closeSubpath()
    ctx.setFillColor(color)
    ctx.addPath(p)
    ctx.fillPath()
    ctx.restoreGState()
}

// ============================================================================
// Tactile Click Feedback & Cursor
// ============================================================================

func drawRipple(_ ctx: CGContext, at pt: CGPoint, clickTime: Double, t: Double, color: (CGFloat, CGFloat, CGFloat) = (37, 99, 235)) {
    let dt = t - clickTime
    guard dt >= 0 && dt <= 0.48 else { return }
    let p = easeOutQuart(dt / 0.48)
    let pFast = easeOutCubic(dt / 0.24)
    ctx.saveGState()
    if pFast < 1.0 {
        let burstR = CGFloat(5.0 + 18.0 * pFast)
        ctx.setFillColor(rgba(color.0, color.1, color.2, CGFloat((1.0 - pFast) * 0.24)))
        ctx.fillEllipse(in: CGRect(x: pt.x - burstR, y: pt.y - burstR, width: burstR * 2, height: burstR * 2))
    }
    let r1 = CGFloat(7.0 + 32.0 * p)
    ctx.setStrokeColor(rgba(color.0, color.1, color.2, CGFloat((1.0 - p) * 0.58)))
    ctx.setLineWidth(CGFloat(2.8 - 1.4 * p))
    ctx.strokeEllipse(in: CGRect(x: pt.x - r1, y: pt.y - r1, width: r1 * 2, height: r1 * 2))
    if dt > 0.06 {
        let p2 = easeOutQuart((dt - 0.06) / 0.42)
        let r2 = CGFloat(6.0 + 22.0 * p2)
        ctx.setStrokeColor(rgba(color.0, color.1, color.2, CGFloat((1.0 - p2) * 0.30)))
        ctx.setLineWidth(1.5)
        ctx.strokeEllipse(in: CGRect(x: pt.x - r2, y: pt.y - r2, width: r2 * 2, height: r2 * 2))
    }
    ctx.restoreGState()
}

func drawCursor(_ ctx: CGContext, at pt: CGPoint, pressScale: CGFloat = 1.0, alpha: CGFloat = 1.0) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: pt.x, y: pt.y)
    ctx.scaleBy(x: pressScale, y: pressScale)

    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: 0))
    path.addLine(to: CGPoint(x: 0, y: 24))
    path.addLine(to: CGPoint(x: 6.2, y: 18.6))
    path.addLine(to: CGPoint(x: 11.2, y: 27.6))
    path.addLine(to: CGPoint(x: 14.8, y: 25.8))
    path.addLine(to: CGPoint(x: 9.8, y: 16.8))
    path.addLine(to: CGPoint(x: 17.5, y: 16.8))
    path.closeSubpath()

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 8, color: rgba(15, 23, 42, 0.28))
    ctx.addPath(path)
    ctx.setFillColor(rgba(17, 24, 39, 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.addPath(path)
    ctx.setStrokeColor(rgba(255, 255, 255, 1.0))
    ctx.setLineWidth(2.2)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()
}

// ============================================================================
// Exact Shared Layout Geometry (Matches Flowchart Step 1 Final Frame!)
// ============================================================================

let barW: CGFloat = 1140
let barRect = CGRect(x: (CGFloat(W) - barW) / 2.0, y: 28, width: barW, height: 64)
let formatBtnRect = CGRect(x: barRect.minX + 16, y: barRect.midY - 19, width: 88, height: 38)

let canvasW: CGFloat = 1520
let canvasRect = CGRect(x: (CGFloat(W) - canvasW) / 2.0, y: barRect.maxY + 20, width: canvasW, height: CGFloat(H) - barRect.maxY - 52)

// Floating Format Sidebar inside left of canvas area (matches 2.2.mp4 clean card)
let panelRect = CGRect(x: canvasRect.minX + 22, y: canvasRect.minY + 22, width: 326, height: 610)

// Palette swatch button centers inside panelRect
let swCol0X: CGFloat = panelRect.minX + 20
let swW: CGFloat = 136
let swH: CGFloat = 44
let swGapX: CGFloat = 14
let swGapY: CGFloat = 12
let swRow0Y: CGFloat = panelRect.minY + 204

func paletteRect(row: Int, col: Int) -> CGRect {
    CGRect(x: swCol0X + CGFloat(col) * (swW + swGapX), y: swRow0Y + CGFloat(row) * (swH + swGapY), width: swW, height: swH)
}
let greenSwatchRect = paletteRect(row: 1, col: 0)
let amberSwatchRect = paletteRect(row: 2, col: 0)
let techBlueSwatchRect = paletteRect(row: 0, col: 1)

// Text Scale Slider Geometry inside panelRect (Selected Text mode)
let textSliderTrackRect = CGRect(x: panelRect.minX + 22, y: panelRect.minY + 354, width: panelRect.width - 44, height: 6)

// Diagram coordinate transform (SVG 1120x780 fitted cleanly inside canvasRect, gently shifting right when panel opens!)
let svgW: CGFloat = 1120
let svgH: CGFloat = 780
let diagBaseScale: CGFloat = min((canvasRect.width - 68) / svgW, (canvasRect.height - 68) / svgH)  // ~1.1128

func diagramOrigin(_ t: Double) -> CGPoint {
    let panelOpenP = easeOutQuart(progress(t, tClickFormatBtn, tPanelOpenEnd))
    let baseCenterX = canvasRect.midX
    let shiftedCenterX = canvasRect.minX + 356 + (canvasRect.width - 356) / 2.0
    let cx = lerpCG(baseCenterX, shiftedCenterX, panelOpenP)
    let cy = canvasRect.midY
    let sc = diagBaseScale * CGFloat(1.0 - 0.07 * panelOpenP)
    return CGPoint(x: cx - (svgW * sc) / 2.0, y: cy - (svgH * sc) / 2.0)
}

func diagramScale(_ t: Double) -> CGFloat {
    let panelOpenP = easeOutQuart(progress(t, tClickFormatBtn, tPanelOpenEnd))
    return diagBaseScale * CGFloat(1.0 - 0.07 * panelOpenP)
}

func svgToCanvas(_ pt: CGPoint, at t: Double) -> CGPoint {
    let o = diagramOrigin(t)
    let s = diagramScale(t)
    return CGPoint(x: o.x + pt.x * s, y: o.y + pt.y * s)
}

func svgRectToCanvas(_ r: CGRect, at t: Double) -> CGRect {
    let o = diagramOrigin(t)
    let s = diagramScale(t)
    return CGRect(x: o.x + r.minX * s, y: o.y + r.minY * s, width: r.width * s, height: r.height * s)
}

// Live Node Drag Offset (in SVG coords) for "Return to Researcher" box (base: 764, 362, 290, 102)
func nodeDragOffsetSVG(_ t: Double) -> CGPoint {
    if t < tClickNodeDown { return .zero }
    let maxDx: CGFloat = 14
    let maxDy: CGFloat = 108
    if t < tNodeDragOutEnd {
        let u = easeInOutCubic(progress(t, tClickNodeDown + 0.08, tNodeDragOutEnd))
        return CGPoint(x: maxDx * CGFloat(u), y: maxDy * CGFloat(u))
    } else if t < tNodeDragBackEnd {
        let u = easeInOutCubic(progress(t, tNodeDragOutEnd + 0.08, tNodeDragBackEnd))
        return CGPoint(x: maxDx * CGFloat(1.0 - u), y: maxDy * CGFloat(1.0 - u))
    }
    return .zero
}

// Live Title Scale (1.00 -> 1.34 -> 1.18)
func titleLiveScale(_ t: Double) -> Double {
    if t < tSliderGrab { return 1.0 }
    if t < tSliderPeak {
        let u = easeInOutCubic(progress(t, tSliderGrab, tSliderPeak))
        return lerp(1.0, 1.34, u)
    }
    let u = easeInOutCubic(progress(t, tSliderPeak + 0.05, tSliderSettle))
    return lerp(1.34, 1.18, u)
}

func sliderThumbX(scaleVal: Double) -> CGFloat {
    // Slider range: 0.60 .. 1.60
    let norm = clamp01((scaleVal - 0.60) / 1.00)
    return textSliderTrackRect.minX + textSliderTrackRect.width * CGFloat(norm)
}

// ============================================================================
// Parametric Biomedical Flowchart Renderer (100% Live 60fps Vector!)
// Matches flow_cytometry_result.svg pixel-for-pixel at t = 0!
// ============================================================================

func drawSelectionHandles(_ ctx: CGContext, rect: CGRect, alpha: CGFloat) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let blue = rgba(37, 99, 235, 1.0)
    strokeRoundedRect(ctx, rect, radius: 4, color: blue, lineWidth: 1.8)
    let pts = [
        CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
        CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)
    ]
    for p in pts {
        let hr = CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)
        fillRoundedRect(ctx, hr, radius: 2, color: rgba(255, 255, 255, 1.0))
        strokeRoundedRect(ctx, hr, radius: 2, color: blue, lineWidth: 1.8)
    }
    ctx.restoreGState()
}

func drawBiomedicalFlowchart(_ ctx: CGContext, t: Double) {
    let th = currentFlowTheme(t)
    let origin = diagramOrigin(t)
    let sc = diagramScale(t)
    let nodeOff = nodeDragOffsetSVG(t)
    let tScale = titleLiveScale(t)

    ctx.saveGState()
    ctx.translateBy(x: origin.x, y: origin.y)
    ctx.scaleBy(x: sc, y: sc)

    let phaseFont = makeFont(14, weight: .semibold)
    let nodeTitleFont = makeFont(16, weight: .semibold)
    let nodeSubFont = makeFont(13.5, weight: .regular)
    let badgeFont = makeFont(12.5, weight: .semibold)
    let darkNodeText = rgba(30, 41, 59, 1.0)
    let subNodeText = rgba(71, 85, 105, 1.0)

    // 1. Diagram Title (live scalable!)
    let titleFontSize = CGFloat(22.0 * tScale)
    let titleFont = makeFont(titleFontSize, weight: .bold)
    let titleText = "Standardized Flow Cytometry Testing Workflow"
    drawText(ctx, titleText, x: 580, centerY: 42, font: titleFont, color: rgba(15, 23, 42, 1.0), align: .center)

    // Selection box on title when selected
    if t >= tClickTitle {
        let selP = easeOutQuart(progress(t, tClickTitle, tClickTitle + 0.16))
        let tw = measureTextWidth(titleText, font: titleFont)
        let thBox = titleFontSize * 1.45
        let tBox = CGRect(x: 580 - tw / 2.0 - 12, y: 42 - thBox / 2.0, width: tw + 24, height: thBox)
        fillRoundedRect(ctx, tBox, radius: 6, color: rgba(59, 130, 246, CGFloat(0.06 * selP)))
        drawSelectionHandles(ctx, rect: tBox, alpha: CGFloat(selP))
    }

    // 2. Left Vertical Phase Bars
    let phases: [(CGRect, String, RGB)] = [
        (CGRect(x: 64, y: 88, width: 40, height: 122), "Intake", th.phase1),
        (CGRect(x: 64, y: 232, width: 40, height: 232), "Quality Control", th.phase2),
        (CGRect(x: 64, y: 486, width: 40, height: 114), "Acquisition", th.phase3),
        (CGRect(x: 64, y: 622, width: 40, height: 106), "Reporting", th.phase4),
    ]
    for (pr, label, col) in phases {
        fillRoundedRect(ctx, pr, radius: 6, color: col.cg())
        drawRotatedText(ctx, label, cx: pr.midX, cy: pr.midY, angleDeg: -90, font: phaseFont, color: rgba(255, 255, 255, 1.0))
    }

    // 3. Row 1: Two Parallel Intake Inputs
    let r1L = CGRect(x: 150, y: 96, width: 290, height: 104)
    fillRoundedRect(ctx, r1L, radius: 10, color: th.primaryFill.cg())
    strokeRoundedRect(ctx, r1L, radius: 10, color: th.primaryStroke.cg(), lineWidth: 1.8)
    drawText(ctx, "Receive Test Request", x: r1L.midX, centerY: 134, font: nodeTitleFont, color: darkNodeText, align: .center)
    drawText(ctx, "Verify panel & antibody protocol", x: r1L.midX, centerY: 162, font: nodeSubFont, color: subNodeText, align: .center)

    let r1R = CGRect(x: 520, y: 96, width: 290, height: 104)
    fillRoundedRect(ctx, r1R, radius: 10, color: th.neutralFill.cg())
    strokeRoundedRect(ctx, r1R, radius: 10, color: th.neutralStroke.cg(), lineWidth: 1.8)
    drawText(ctx, "Receive Cell Samples", x: r1R.midX, centerY: 134, font: nodeTitleFont, color: darkNodeText, align: .center)
    drawText(ctx, "Log ID, viability & cell count", x: r1R.midX, centerY: 162, font: nodeSubFont, color: subNodeText, align: .center)

    // Merge Connectors Row 1 -> Row 2
    ctx.saveGState()
    ctx.setStrokeColor(th.connDark.cg()); ctx.setLineWidth(2.0); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: 295, y: 200)); ctx.addLine(to: CGPoint(x: 295, y: 224)); ctx.addLine(to: CGPoint(x: 665, y: 224)); ctx.addLine(to: CGPoint(x: 665, y: 200))
    ctx.move(to: CGPoint(x: 480, y: 224)); ctx.addLine(to: CGPoint(x: 480, y: 248))
    ctx.strokePath()
    drawArrowHead(ctx, tip: CGPoint(x: 480, y: 253), angleRad: .pi / 2, size: 10, color: th.connDark.cg())
    ctx.restoreGState()

    // 4. Row 2: Sample & Protocol QC
    let r2 = CGRect(x: 300, y: 254, width: 360, height: 84)
    fillRoundedRect(ctx, r2, radius: 10, color: th.primaryFill.cg())
    strokeRoundedRect(ctx, r2, radius: 10, color: th.primaryStroke.cg(), lineWidth: 1.8)
    drawText(ctx, "Sample & Protocol QC", x: r2.midX, centerY: 286, font: nodeTitleFont, color: darkNodeText, align: .center)
    drawText(ctx, "Check singlets, viability & spillover controls", x: r2.midX, centerY: 312, font: nodeSubFont, color: subNodeText, align: .center)

    // Connector Row 2 -> Row 3
    ctx.saveGState()
    ctx.setStrokeColor(th.connDark.cg()); ctx.setLineWidth(2.0)
    ctx.move(to: CGPoint(x: 480, y: 338)); ctx.addLine(to: CGPoint(x: 480, y: 366)); ctx.strokePath()
    drawArrowHead(ctx, tip: CGPoint(x: 480, y: 371), angleRad: .pi / 2, size: 10, color: th.connDark.cg())
    ctx.restoreGState()

    // 5. Row 3: QC Criteria Met?
    let r3 = CGRect(x: 335, y: 372, width: 290, height: 82)
    fillRoundedRect(ctx, r3, radius: 10, color: th.decisionFill.cg())
    strokeRoundedRect(ctx, r3, radius: 10, color: th.decisionStroke.cg(), lineWidth: 1.8)
    drawText(ctx, "QC Criteria Met?", x: r3.midX, centerY: 403, font: nodeTitleFont, color: darkNodeText, align: .center)
    drawText(ctx, "No clumping · Compensation valid", x: r3.midX, centerY: 429, font: nodeSubFont, color: subNodeText, align: .center)

    // 6. Live-Routed Connectors & Draggable "Return to Researcher" Box!
    let failBox = CGRect(x: 764 + nodeOff.x, y: 362 + nodeOff.y, width: 290, height: 102)
    let failCol = th.failStroke.cg()

    // QC Fail arrow (dynamically routes with orthogonal elbow when dragged!)
    ctx.saveGState()
    ctx.setStrokeColor(failCol); ctx.setLineWidth(2.0); ctx.setLineJoin(.round)
    let midX: CGFloat = 695
    ctx.move(to: CGPoint(x: 625, y: 413))
    ctx.addLine(to: CGPoint(x: midX, y: 413))
    ctx.addLine(to: CGPoint(x: midX, y: failBox.midY))
    ctx.addLine(to: CGPoint(x: failBox.minX - 6, y: failBox.midY))
    ctx.strokePath()
    drawArrowHead(ctx, tip: CGPoint(x: failBox.minX - 1, y: failBox.midY), angleRad: 0, size: 10, color: failCol)
    ctx.restoreGState()

    // QC Fail badge
    let failBadge = CGRect(x: 662, y: 400, width: 66, height: 26)
    fillRoundedRect(ctx, failBadge, radius: 13, color: th.failFill.cg())
    strokeRoundedRect(ctx, failBadge, radius: 13, color: th.failStroke.cg(0.5), lineWidth: 1.0)
    drawText(ctx, "QC Fail", x: failBadge.midX, centerY: failBadge.midY, font: badgeFont, color: th.failText.cg(), align: .center)

    // Dashed loop-back arrow from top of failBox -> Sample QC
    ctx.saveGState()
    ctx.setStrokeColor(failCol); ctx.setLineWidth(2.0); ctx.setLineDash(phase: 0, lengths: [6, 4])
    ctx.move(to: CGPoint(x: failBox.midX, y: failBox.minY))
    ctx.addLine(to: CGPoint(x: failBox.midX, y: 296))
    ctx.addLine(to: CGPoint(x: 666, y: 296))
    ctx.strokePath()
    ctx.setLineDash(phase: 0, lengths: [])
    drawArrowHead(ctx, tip: CGPoint(x: 662, y: 296), angleRad: .pi, size: 10, color: failCol)
    ctx.restoreGState()
    drawText(ctx, "Re-submit for QC", x: (666 + failBox.midX) * 0.5, centerY: 282, font: badgeFont, color: th.failText.cg(), align: .center)

    // Draggable "Return to Researcher" Box (elevated shadow while dragged!)
    let isDraggingNode = (t >= tClickNodeDown && t < tClickTitle)
    let liftAmt = (t >= tClickNodeDown && t <= tNodeDragBackEnd)
        ? min(easeOutCubic(progress(t, tClickNodeDown, tClickNodeDown + 0.14)), 1.0 - easeOutCubic(progress(t, tNodeDragBackEnd - 0.10, tNodeDragBackEnd + 0.05)))
        : 0.0
    if liftAmt > 0.01 {
        fillShadowedRoundedRect(ctx, failBox, radius: 10, fill: th.failFill.cg(), border: failCol, borderWidth: 1.8, shadowColor: rgba(15, 23, 42, CGFloat(0.16 * liftAmt)), shadowBlur: CGFloat(20 * liftAmt), shadowOffsetY: CGFloat(10 * liftAmt))
    } else {
        fillRoundedRect(ctx, failBox, radius: 10, color: th.failFill.cg())
        strokeRoundedRect(ctx, failBox, radius: 10, color: failCol, lineWidth: 1.8)
    }
    drawText(ctx, "Return to Researcher", x: failBox.midX, centerY: failBox.minY + 32, font: nodeTitleFont, color: th.failText.cg(), align: .center)
    drawText(ctx, "Re-filter cells (40 µm strainer)", x: failBox.midX, centerY: failBox.minY + 57, font: nodeSubFont, color: th.failText.cg(0.85), align: .center)
    drawText(ctx, "or adjust single-color controls", x: failBox.midX, centerY: failBox.minY + 78, font: nodeSubFont, color: th.failText.cg(0.85), align: .center)

    if isDraggingNode {
        let selIn = easeOutCubic(progress(t, tClickNodeDown, tClickNodeDown + 0.14))
        drawSelectionHandles(ctx, rect: failBox.insetBy(dx: -5, dy: -5), alpha: CGFloat(selIn))
    }

    // 7. QC Pass Connector -> Row 4
    ctx.saveGState()
    ctx.setStrokeColor(th.connPass.cg()); ctx.setLineWidth(2.0)
    ctx.move(to: CGPoint(x: 480, y: 454)); ctx.addLine(to: CGPoint(x: 480, y: 498)); ctx.strokePath()
    drawArrowHead(ctx, tip: CGPoint(x: 480, y: 503), angleRad: .pi / 2, size: 10, color: th.connPass.cg())
    ctx.restoreGState()

    let passBadge = CGRect(x: 494, y: 464, width: 68, height: 24)
    fillRoundedRect(ctx, passBadge, radius: 12, color: th.passBadgeFill.cg())
    strokeRoundedRect(ctx, passBadge, radius: 12, color: th.passBadgeStroke.cg(), lineWidth: 1.0)
    drawText(ctx, "QC Pass", x: passBadge.midX, centerY: passBadge.midY, font: badgeFont, color: th.passBadgeText.cg(), align: .center)

    // 8. Row 4: Instrument Sample Acquisition
    let r4 = CGRect(x: 300, y: 504, width: 360, height: 86)
    fillRoundedRect(ctx, r4, radius: 10, color: th.primaryFill.cg())
    strokeRoundedRect(ctx, r4, radius: 10, color: th.primaryStroke.cg(), lineWidth: 1.8)
    drawText(ctx, "Instrument Sample Acquisition", x: r4.midX, centerY: 537, font: nodeTitleFont, color: darkNodeText, align: .center)
    drawText(ctx, "Record events · Apply gating & compensation", x: r4.midX, centerY: 564, font: nodeSubFont, color: subNodeText, align: .center)

    // Connector Row 4 -> Row 5
    ctx.saveGState()
    ctx.setStrokeColor(th.connPass.cg()); ctx.setLineWidth(2.0)
    ctx.move(to: CGPoint(x: 480, y: 590)); ctx.addLine(to: CGPoint(x: 480, y: 626)); ctx.strokePath()
    drawArrowHead(ctx, tip: CGPoint(x: 480, y: 631), angleRad: .pi / 2, size: 10, color: th.connPass.cg())
    ctx.restoreGState()

    // 9. Row 5: Final Output (Emerald / Theme Final)
    let r5 = CGRect(x: 275, y: 632, width: 410, height: 92)
    fillRoundedRect(ctx, r5, radius: 12, color: th.finalFill.cg())
    strokeRoundedRect(ctx, r5, radius: 12, color: th.finalStroke.cg(), lineWidth: 2.0)
    drawText(ctx, "Export Raw FCS Data & Send Report", x: r5.midX, centerY: 666, font: nodeTitleFont, color: th.finalText.cg(), align: .center)
    drawText(ctx, "Deliver .fcs files + QC summary for confirmation", x: r5.midX, centerY: 694, font: nodeSubFont, color: th.finalText.cg(0.82), align: .center)

    ctx.restoreGState()
}

// ============================================================================
// Centered Top Editor Toolbar (Matches Flowchart Step 1 Final Frame!)
// ============================================================================

func drawTopToolbar(_ ctx: CGContext, t: Double) {
    fillShadowedRoundedRect(
        ctx, barRect, radius: 18,
        fill: rgba(255, 255, 255, 1.0),
        border: rgba(226, 232, 240, 1.0), borderWidth: 1.0,
        shadowColor: rgba(15, 23, 42, 0.06), shadowBlur: 18, shadowOffsetY: 5
    )

    let cy = barRect.midY
    let iconDark = rgba(51, 65, 85, 1.0)
    let iconMuted = rgba(148, 163, 184, 1.0)
    let pillBorder = rgba(226, 232, 240, 1.0)

    // Format button (lights up dark pill once clicked, with tactile press!)
    let fmtActiveP = easeOutCubic(progress(t, tClickFormatBtn, tClickFormatBtn + 0.18))
    let fmtHover = (t >= tHoverFormatBtn && t < tClickFormatBtn + 0.14) ? easeOutCubic(progress(t, tHoverFormatBtn, tHoverFormatBtn + 0.12)) : 0.0
    let fmtDip = clickPressDip(t, at: tClickFormatBtn)
    ctx.saveGState()
    if fmtDip > 0.01 {
        let sc = CGFloat(1.0 - 0.07 * fmtDip)
        ctx.translateBy(x: formatBtnRect.midX, y: formatBtnRect.midY); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -formatBtnRect.midX, y: -formatBtnRect.midY)
    }
    let fmtBg = fmtActiveP > 0.01
        ? mixColor((255, 255, 255), (24, 24, 27), fmtActiveP)
        : mixColor((255, 255, 255), (239, 246, 255), fmtHover)
    let fmtBorder = fmtActiveP > 0.01
        ? mixColor((226, 232, 240), (24, 24, 27), fmtActiveP)
        : mixColor((226, 232, 240), (147, 197, 253), fmtHover)
    let fmtTextCol = fmtActiveP > 0.01
        ? mixColor((30, 41, 59), (255, 255, 255), fmtActiveP)
        : mixColor((30, 41, 59), (37, 99, 235), fmtHover)
    fillRoundedRect(ctx, formatBtnRect, radius: 19, color: fmtBg)
    strokeRoundedRect(ctx, formatBtnRect, radius: 19, color: fmtBorder, lineWidth: 1.1)
    drawText(ctx, "Format", x: formatBtnRect.midX, centerY: cy, font: makeFont(14.5, weight: .medium), color: fmtTextCol, align: .center)
    ctx.restoreGState()

    let circleX: [CGFloat] = [formatBtnRect.maxX + 30, formatBtnRect.maxX + 78, formatBtnRect.maxX + 126, formatBtnRect.maxX + 174, formatBtnRect.maxX + 222]
    for cx in circleX {
        let cr = CGRect(x: cx - 19, y: cy - 19, width: 38, height: 38)
        fillRoundedRect(ctx, cr, radius: 19, color: rgba(255, 255, 255, 1.0))
        strokeRoundedRect(ctx, cr, radius: 19, color: pillBorder, lineWidth: 1.1)
    }
    drawText(ctx, "T", x: circleX[0], centerY: cy, font: makeFont(16.5, weight: .medium), color: iconDark, align: .center)
    strokeRoundedRect(ctx, CGRect(x: circleX[1] - 6.5, y: cy - 6.5, width: 13, height: 13), radius: 2.5, color: iconDark, lineWidth: 1.5)
    ctx.saveGState(); ctx.setStrokeColor(iconDark); ctx.setLineWidth(1.6); ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: circleX[2] - 6, y: cy)); ctx.addLine(to: CGPoint(x: circleX[2] + 6, y: cy)); ctx.strokePath(); ctx.restoreGState()
    drawUndoIcon(ctx, cx: circleX[3], cy: cy, color: t >= tClickGreen ? iconDark : iconMuted, flip: false)
    drawUndoIcon(ctx, cx: circleX[4], cy: cy, color: iconMuted, flip: true)

    ctx.setFillColor(rgba(226, 232, 240, 0.9))
    ctx.fill(CGRect(x: circleX[4] + 38, y: cy - 13, width: 1.2, height: 26))

    let exportR = CGRect(x: barRect.maxX - 128, y: cy - 19, width: 112, height: 38)
    fillRoundedRect(ctx, exportR, radius: 19, color: rgba(31, 41, 55, 1.0))
    drawDownloadIcon(ctx, cx: exportR.minX + 23, cy: cy, color: rgba(255, 255, 255, 1.0))
    drawText(ctx, "Export", x: exportR.minX + 41, centerY: cy, font: makeFont(14.5, weight: .semibold), color: rgba(255, 255, 255, 1.0))

    let srcR = CGRect(x: exportR.minX - 150, y: cy - 19, width: 138, height: 38)
    fillRoundedRect(ctx, srcR, radius: 19, color: rgba(255, 255, 255, 1.0))
    strokeRoundedRect(ctx, srcR, radius: 19, color: pillBorder, lineWidth: 1.1)
    drawCodeIcon(ctx, cx: srcR.minX + 22, cy: cy, color: iconDark)
    drawText(ctx, "Source Code", x: srcR.minX + 38, centerY: cy, font: makeFont(14, weight: .medium), color: rgba(30, 41, 59, 1.0))

    let savedR = CGRect(x: srcR.minX - 108, y: cy - 19, width: 96, height: 38)
    fillRoundedRect(ctx, savedR, radius: 19, color: rgba(248, 250, 252, 0.9))
    strokeRoundedRect(ctx, savedR, radius: 19, color: rgba(241, 245, 249, 1.0), lineWidth: 1.0)
    drawSaveIcon(ctx, cx: savedR.minX + 20, cy: cy, color: iconMuted)
    drawText(ctx, "Saved", x: savedR.minX + 36, centerY: cy, font: makeFont(14, weight: .medium), color: iconMuted)

    let bgR = CGRect(x: savedR.minX - 148, y: cy - 19, width: 136, height: 38)
    fillRoundedRect(ctx, bgR, radius: 19, color: rgba(255, 255, 255, 1.0))
    strokeRoundedRect(ctx, bgR, radius: 19, color: pillBorder, lineWidth: 1.1)
    strokeRoundedRect(ctx, CGRect(x: bgR.minX + 13, y: cy - 8.5, width: 17, height: 17), radius: 8.5, color: rgba(203, 213, 225, 1.0), lineWidth: 1.2)
    drawText(ctx, "Background", x: bgR.minX + 38, centerY: cy, font: makeFont(14, weight: .medium), color: rgba(30, 41, 59, 1.0))

    let gridR = CGRect(x: bgR.minX - 50, y: cy - 19, width: 38, height: 38)
    fillRoundedRect(ctx, gridR, radius: 19, color: rgba(255, 255, 255, 1.0))
    strokeRoundedRect(ctx, gridR, radius: 19, color: pillBorder, lineWidth: 1.1)
    drawGridIcon(ctx, cx: gridR.midX, cy: cy, color: iconDark)
}

// ============================================================================
// Floating Format Sidebar (Unified Offscreen Compositing -> 3 Modes!)
// Mode A: Global Format (Palettes) | Mode B: Selected Rect | Mode C: Selected Text
// ============================================================================

func drawSliderRow(_ ctx: CGContext, x: CGFloat, y: CGFloat, width: CGFloat, label: String, valueText: String, normVal: Double, activeBlue: Bool = true) {
    drawText(ctx, label, x: x, centerY: y, font: makeFont(13.5, weight: .medium), color: rgba(71, 85, 105, 1.0))
    drawText(ctx, valueText, x: x + width, centerY: y, font: makeMonoFont(13, weight: .medium), color: rgba(100, 116, 139, 1.0), align: .right)

    let tr = CGRect(x: x, y: y + 18, width: width, height: 6)
    fillRoundedRect(ctx, tr, radius: 3, color: rgba(226, 232, 240, 1.0))
    let fillW = max(6, tr.width * CGFloat(clamp01(normVal)))
    fillRoundedRect(ctx, CGRect(x: tr.minX, y: tr.minY, width: fillW, height: tr.height), radius: 3, color: activeBlue ? rgba(37, 99, 235, 1.0) : rgba(15, 23, 42, 1.0))

    let tx = tr.minX + tr.width * CGFloat(clamp01(normVal))
    let thumb = CGRect(x: tx - 9, y: tr.midY - 9, width: 18, height: 18)
    fillShadowedRoundedRect(ctx, thumb, radius: 9, fill: rgba(255, 255, 255, 1.0), border: activeBlue ? rgba(37, 99, 235, 1.0) : rgba(15, 23, 42, 1.0), borderWidth: 2.2, shadowColor: rgba(15, 23, 42, 0.16), shadowBlur: 6, shadowOffsetY: 2)
}

func drawFormatSidebar(_ ctx: CGContext, t: Double) {
    guard t >= tClickFormatBtn else { return }
    let openP = easeOutQuart(progress(t, tClickFormatBtn, tPanelOpenEnd))
    guard openP > 0.01 else { return }

    let offX = lerpCG(-28, 0, openP)
    let sc = CGFloat(0.96 + 0.04 * openP)

    drawUnifiedOffscreenSheet(
        ctx, rect: panelRect, cornerRadius: 20,
        alpha: CGFloat(openP), scale: sc, offsetX: offX,
        shadowBlur: 32, shadowOffsetY: 12, shadowAlpha: 0.12
    ) { pCtx in
        pCtx.setFillColor(rgba(255, 255, 255, 1.0))
        pCtx.fill(panelRect)

        // Header Row: [sliders] Format     [↶] [↷] [×]
        let hy = panelRect.minY + 34
        drawSlidersIcon(pCtx, cx: panelRect.minX + 28, cy: hy, color: rgba(30, 41, 59, 1.0))
        drawText(pCtx, "Format", x: panelRect.minX + 46, centerY: hy, font: makeFont(16, weight: .semibold), color: rgba(15, 23, 42, 1.0))
        drawUndoIcon(pCtx, cx: panelRect.maxX - 90, cy: hy, color: rgba(100, 116, 139, 1.0), flip: false)
        drawUndoIcon(pCtx, cx: panelRect.maxX - 58, cy: hy, color: rgba(148, 163, 184, 1.0), flip: true)
        drawText(pCtx, "×", x: panelRect.maxX - 28, centerY: hy - 1, font: makeFont(20, weight: .regular), color: rgba(100, 116, 139, 1.0), align: .center)

        pCtx.setFillColor(rgba(241, 245, 249, 1.0))
        pCtx.fill(CGRect(x: panelRect.minX, y: panelRect.minY + 62, width: panelRect.width, height: 1.0))

        // Crossfade between 3 inspector modes
        let rectModeP = easeInOutCubic(progress(t, tClickNodeDown, tClickNodeDown + 0.20))
        let textModeP = easeInOutCubic(progress(t, tClickTitle, tClickTitle + 0.20))

        let globalAlpha = CGFloat(1.0 - rectModeP)
        let rectAlpha = CGFloat(rectModeP * (1.0 - textModeP))
        let textAlpha = CGFloat(textModeP)

        let px = panelRect.minX + 20
        let pw = panelRect.width - 40
        let titleFont = makeFont(15.5, weight: .semibold)
        let subFont = makeFont(13, weight: .regular)
        let darkCol = rgba(15, 23, 42, 1.0)
        let mutedCol = rgba(100, 116, 139, 1.0)

        // --- MODE A: GLOBAL FORMAT (Palettes — exact 2.2.mp4 00:01-00:03) ---
        if globalAlpha > 0.01 {
            pCtx.saveGState()
            pCtx.setAlpha(globalAlpha)

            drawText(pCtx, "Global Format", x: px, centerY: panelRect.minY + 90, font: titleFont, color: darkCol)
            drawText(pCtx, "Color Mode", x: px, centerY: panelRect.minY + 124, font: makeFont(13.5, weight: .medium), color: rgba(71, 85, 105, 1.0))

            // Color | Grayscale toggle
            let colBtn = CGRect(x: px, y: panelRect.minY + 144, width: 78, height: 34)
            fillRoundedRect(pCtx, colBtn, radius: 17, color: rgba(15, 23, 42, 1.0))
            drawText(pCtx, "Color", x: colBtn.midX, centerY: colBtn.midY, font: makeFont(13.5, weight: .medium), color: rgba(255, 255, 255, 1.0), align: .center)

            let grayBtn = CGRect(x: colBtn.maxX + 10, y: panelRect.minY + 144, width: 96, height: 34)
            fillRoundedRect(pCtx, grayBtn, radius: 17, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(pCtx, grayBtn, radius: 17, color: rgba(226, 232, 240, 1.0), lineWidth: 1.0)
            drawText(pCtx, "Grayscale", x: grayBtn.midX, centerY: grayBtn.midY, font: makeFont(13.5, weight: .medium), color: rgba(71, 85, 105, 1.0), align: .center)

            // 6 Theme Swatch Pills
            let presets: [(Int, Int, String, RGB, Double)] = [
                (0, 0, "Original",       RGB(r: 59, g: 155, b: 142), 0.0),
                (0, 1, "Tech Blue",      RGB(r: 37, g: 99, b: 235),  tClickTechBlue),
                (1, 0, "Fresh Green",    RGB(r: 22, g: 163, b: 74),  tClickGreen),
                (1, 1, "Elegant Purple", RGB(r: 139, g: 92, b: 246), 99.0),
                (2, 0, "Warm Amber",     RGB(r: 217, g: 119, b: 6),  tClickAmber),
                (2, 1, "Soft Rose",      RGB(r: 236, g: 72, b: 153), 99.0),
            ]
            let activeIdx: Int = t < tClickGreen ? 0 : (t < tClickAmber ? 2 : (t < tClickTechBlue ? 4 : 1))

            for (i, (row, col, name, dotCol, clickT)) in presets.enumerated() {
                let r = paletteRect(row: row, col: col)
                let isSelected = (i == activeIdx)
                let dip = clickT > 0.1 && clickT < 50 ? clickPressDip(t, at: clickT) : 0.0

                pCtx.saveGState()
                if dip > 0.01 {
                    let bsc = CGFloat(1.0 - 0.06 * dip)
                    pCtx.translateBy(x: r.midX, y: r.midY); pCtx.scaleBy(x: bsc, y: bsc); pCtx.translateBy(x: -r.midX, y: -r.midY)
                }
                fillRoundedRect(pCtx, r, radius: 12, color: isSelected ? rgba(239, 246, 255, 1.0) : rgba(255, 255, 255, 1.0))
                strokeRoundedRect(pCtx, r, radius: 12, color: isSelected ? rgba(59, 130, 246, 1.0) : rgba(226, 232, 240, 1.0), lineWidth: isSelected ? 1.6 : 1.0)
                // Color dot
                pCtx.setFillColor(dotCol.cg())
                pCtx.fillEllipse(in: CGRect(x: r.minX + 12, y: r.midY - 7, width: 14, height: 14))
                drawText(pCtx, name, x: r.minX + 33, centerY: r.midY, font: makeFont(13, weight: isSelected ? .semibold : .medium), color: isSelected ? rgba(30, 64, 175, 1.0) : rgba(30, 41, 59, 1.0))
                pCtx.restoreGState()
            }

            // Grow font slider + Reset
            drawSliderRow(pCtx, x: px, y: panelRect.minY + 392, width: pw, label: "Grow font", valueText: "100%", normVal: 0.42, activeBlue: false)
            drawText(pCtx, "Reset", x: panelRect.maxX - 22, centerY: panelRect.minY + 454, font: makeFont(13.5, weight: .medium), color: rgba(71, 85, 105, 1.0), align: .right)

            pCtx.restoreGState()
        }

        // --- MODE B: SELECTED RECT (Live X/Y Sync while Dragging — exact 2.2.mp4 00:04!) ---
        if rectAlpha > 0.01 {
            pCtx.saveGState()
            pCtx.setAlpha(rectAlpha)

            let off = nodeDragOffsetSVG(t)
            let curX = Int(round(764 + off.x))
            let curY = Int(round(362 + off.y))

            drawText(pCtx, "Selected Rect", x: px, centerY: panelRect.minY + 90, font: titleFont, color: darkCol)
            drawText(pCtx, "Rectangle changes apply instantly", x: px, centerY: panelRect.minY + 114, font: subFont, color: mutedCol)
            drawText(pCtx, "to the preview and source.", x: px, centerY: panelRect.minY + 132, font: subFont, color: mutedCol)

            drawSliderRow(pCtx, x: px, y: panelRect.minY + 170, width: pw, label: "X", valueText: "\(curX)", normVal: Double(curX - 640) / 260.0)
            let xBox = CGRect(x: px, y: panelRect.minY + 206, width: pw, height: 38)
            fillRoundedRect(pCtx, xBox, radius: 10, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(pCtx, xBox, radius: 10, color: rgba(226, 232, 240, 1.0), lineWidth: 1.0)
            drawText(pCtx, "\(curX)", x: xBox.minX + 12, centerY: xBox.midY, font: makeMonoFont(14, weight: .medium), color: darkCol)

            drawSliderRow(pCtx, x: px, y: panelRect.minY + 266, width: pw, label: "Y", valueText: "\(curY)", normVal: Double(curY - 260) / 300.0)
            let yBox = CGRect(x: px, y: panelRect.minY + 302, width: pw, height: 38)
            fillRoundedRect(pCtx, yBox, radius: 10, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(pCtx, yBox, radius: 10, color: rgba(226, 232, 240, 1.0), lineWidth: 1.0)
            drawText(pCtx, "\(curY)", x: yBox.minX + 12, centerY: yBox.midY, font: makeMonoFont(14, weight: .medium), color: darkCol)

            drawText(pCtx, "Scale", x: px, centerY: panelRect.minY + 366, font: makeFont(13.5, weight: .medium), color: rgba(71, 85, 105, 1.0))
            drawText(pCtx, "1.0", x: px + pw, centerY: panelRect.minY + 366, font: makeMonoFont(13, weight: .medium), color: mutedCol, align: .right)

            // Action Buttons (matches 2.2.mp4 00:04)
            let btns: [(String, CGColor, CGColor)] = [
                ("Duplicate Element", rgba(30, 41, 59, 1.0), rgba(248, 250, 252, 1.0)),
                ("Copy Source",       rgba(30, 41, 59, 1.0), rgba(248, 250, 252, 1.0)),
                ("Delete Element",    rgba(220, 38, 38, 1.0), rgba(254, 242, 242, 1.0)),
            ]
            for (i, (label, tc, bg)) in btns.enumerated() {
                let br = CGRect(x: px, y: panelRect.minY + 412 + CGFloat(i) * 52, width: pw, height: 42)
                fillRoundedRect(pCtx, br, radius: 12, color: bg)
                strokeRoundedRect(pCtx, br, radius: 12, color: i == 2 ? rgba(254, 202, 202, 1.0) : rgba(226, 232, 240, 1.0), lineWidth: 1.0)
                drawText(pCtx, label, x: br.midX, centerY: br.midY, font: makeFont(14, weight: .medium), color: tc, align: .center)
            }

            pCtx.restoreGState()
        }

        // --- MODE C: SELECTED TEXT (Live Font Size & Scale Slider — exact 2.2.mp4 00:07-00:08!) ---
        if textAlpha > 0.01 {
            pCtx.saveGState()
            pCtx.setAlpha(textAlpha)

            let scVal = titleLiveScale(t)
            let fsVal = 22.0 * scVal

            drawText(pCtx, "Text Content", x: px, centerY: panelRect.minY + 90, font: makeFont(13.5, weight: .semibold), color: rgba(71, 85, 105, 1.0))
            let txtBox = CGRect(x: px, y: panelRect.minY + 108, width: pw, height: 82)
            fillRoundedRect(pCtx, txtBox, radius: 12, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(pCtx, txtBox, radius: 12, color: rgba(147, 197, 253, 1.0), lineWidth: 1.3)
            drawText(pCtx, "Standardized Flow Cytometry", x: txtBox.minX + 12, centerY: txtBox.minY + 28, font: makeFont(14.5, weight: .medium), color: darkCol)
            drawText(pCtx, "Testing Workflow", x: txtBox.minX + 12, centerY: txtBox.minY + 52, font: makeFont(14.5, weight: .medium), color: darkCol)

            // Font Size + Opacity cards
            let halfW = (pw - 12) / 2.0
            drawText(pCtx, "Font Size", x: px, centerY: panelRect.minY + 216, font: makeFont(13, weight: .medium), color: rgba(71, 85, 105, 1.0))
            drawText(pCtx, "Opacity", x: px + halfW + 12, centerY: panelRect.minY + 216, font: makeFont(13, weight: .medium), color: rgba(71, 85, 105, 1.0))

            let fsBox = CGRect(x: px, y: panelRect.minY + 234, width: halfW, height: 42)
            fillRoundedRect(pCtx, fsBox, radius: 10, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(pCtx, fsBox, radius: 10, color: rgba(147, 197, 253, 1.0), lineWidth: 1.2)
            drawText(pCtx, String(format: "%.1f", fsVal), x: fsBox.minX + 12, centerY: fsBox.midY, font: makeMonoFont(15, weight: .semibold), color: rgba(37, 99, 235, 1.0))

            let opBox = CGRect(x: px + halfW + 12, y: panelRect.minY + 234, width: halfW, height: 42)
            fillRoundedRect(pCtx, opBox, radius: 10, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(pCtx, opBox, radius: 10, color: rgba(226, 232, 240, 1.0), lineWidth: 1.0)
            drawText(pCtx, "1", x: opBox.minX + 12, centerY: opBox.midY, font: makeMonoFont(15, weight: .medium), color: darkCol)

            // Live Scale Slider (dragged by cursor!)
            let normSc = clamp01((scVal - 0.60) / 1.00)
            drawSliderRow(pCtx, x: px, y: panelRect.minY + 336, width: pw, label: "Scale", valueText: String(format: "%.2f", scVal), normVal: normSc, activeBlue: true)

            // Action Buttons
            let btns: [(String, CGColor, CGColor)] = [
                ("Duplicate Element", rgba(30, 41, 59, 1.0), rgba(248, 250, 252, 1.0)),
                ("Copy Source",       rgba(30, 41, 59, 1.0), rgba(248, 250, 252, 1.0)),
                ("Delete Element",    rgba(220, 38, 38, 1.0), rgba(254, 242, 242, 1.0)),
            ]
            for (i, (label, tc, bg)) in btns.enumerated() {
                let br = CGRect(x: px, y: panelRect.minY + 412 + CGFloat(i) * 52, width: pw, height: 42)
                fillRoundedRect(pCtx, br, radius: 12, color: bg)
                strokeRoundedRect(pCtx, br, radius: 12, color: i == 2 ? rgba(254, 202, 202, 1.0) : rgba(226, 232, 240, 1.0), lineWidth: 1.0)
                drawText(pCtx, label, x: br.midX, centerY: br.midY, font: makeFont(14, weight: .medium), color: tc, align: .center)
            }

            pCtx.restoreGState()
        }
    }
}

// ============================================================================
// Cursor Choreography
// ============================================================================

func cursorState(at t: Double) -> (CGPoint, CGFloat, CGFloat) {
    let pStart     = CGPoint(x: 960, y: 500)
    let pFormat    = CGPoint(x: formatBtnRect.midX, y: formatBtnRect.midY)
    let pGreen     = CGPoint(x: greenSwatchRect.midX, y: greenSwatchRect.midY)
    let pAmber     = CGPoint(x: amberSwatchRect.midX, y: amberSwatchRect.midY)
    let pTechBlue  = CGPoint(x: techBlueSwatchRect.midX, y: techBlueSwatchRect.midY)
    let pNodeBase  = svgToCanvas(CGPoint(x: 909, y: 413), at: tClickNodeDown)
    let pTitle     = svgToCanvas(CGPoint(x: 580, y: 42), at: tClickTitle)
    let pSliderY   = textSliderTrackRect.midY

    let pos: CGPoint
    if t < 0.16 {
        pos = pStart
    } else if t < tClickFormatBtn {
        let u = easeInOutCubic(progress(t, 0.16, tClickFormatBtn - 0.04))
        pos = quadBezier(pStart, CGPoint(x: 640, y: 240), pFormat, u)
    } else if t < tPanelOpenEnd {
        pos = pFormat
    } else if t < tClickGreen {
        let u = easeInOutCubic(progress(t, tPanelOpenEnd, tClickGreen - 0.04))
        pos = quadBezier(pFormat, CGPoint(x: 340, y: 210), pGreen, u)
    } else if t < tClickAmber {
        let u = easeInOutCubic(progress(t, tClickGreen + 0.22, tClickAmber - 0.04))
        pos = quadBezier(pGreen, CGPoint(x: pGreen.x - 16, y: (pGreen.y + pAmber.y) * 0.5), pAmber, u)
    } else if t < tClickTechBlue {
        let u = easeInOutCubic(progress(t, tClickAmber + 0.22, tClickTechBlue - 0.04))
        pos = quadBezier(pAmber, CGPoint(x: pAmber.x + 88, y: pAmber.y - 36), pTechBlue, u)
    } else if t < tClickNodeDown {
        let u = easeInOutCubic(progress(t, tClickTechBlue + 0.24, tClickNodeDown - 0.04))
        pos = quadBezier(pTechBlue, CGPoint(x: 920, y: 310), pNodeBase, u)
    } else if t < tNodeDragBackEnd + 0.06 {
        let off = nodeDragOffsetSVG(t)
        pos = svgToCanvas(CGPoint(x: 909 + off.x, y: 413 + off.y), at: t)
    } else if t < tClickTitle {
        let u = easeInOutCubic(progress(t, tNodeDragBackEnd + 0.08, tClickTitle - 0.04))
        pos = quadBezier(pNodeBase, CGPoint(x: 1320, y: 260), pTitle, u)
    } else if t < tSliderGrab {
        let u = easeInOutCubic(progress(t, tClickTitle + 0.14, tSliderGrab - 0.04))
        let startThumb = CGPoint(x: sliderThumbX(scaleVal: 1.0), y: pSliderY)
        pos = quadBezier(pTitle, CGPoint(x: 720, y: 280), startThumb, u)
    } else if t < tSliderSettle + 0.08 {
        pos = CGPoint(x: sliderThumbX(scaleVal: titleLiveScale(t)), y: pSliderY)
    } else {
        let endThumb = CGPoint(x: sliderThumbX(scaleVal: 1.18), y: pSliderY)
        let u = easeOutQuart(progress(t, tSliderSettle + 0.08, tSliderSettle + 0.45))
        pos = quadBezier(endThumb, CGPoint(x: endThumb.x + 40, y: endThumb.y + 35), CGPoint(x: endThumb.x + 70, y: endThumb.y + 75), u)
    }

    let clicks = [tClickFormatBtn, tClickGreen, tClickAmber, tClickTechBlue, tClickTitle]
    var scale: CGFloat = 1.0
    for ct in clicks {
        let dip = clickPressDip(t, at: ct)
        if dip > 0.0 { scale = min(scale, CGFloat(1.0 - 0.16 * dip)) }
    }
    // Held grab scale while dragging node or slider
    if t >= tClickNodeDown && t <= tNodeDragBackEnd {
        let gIn = easeOutCubic(progress(t, tClickNodeDown, tClickNodeDown + 0.08))
        let gOut = 1.0 - easeOutCubic(progress(t, tNodeDragBackEnd - 0.06, tNodeDragBackEnd + 0.04))
        scale = min(scale, CGFloat(1.0 - 0.10 * min(gIn, gOut)))
    }
    if t >= tSliderGrab && t <= tSliderSettle {
        let gIn = easeOutCubic(progress(t, tSliderGrab, tSliderGrab + 0.08))
        let gOut = 1.0 - easeOutCubic(progress(t, tSliderSettle - 0.06, tSliderSettle + 0.04))
        scale = min(scale, CGFloat(1.0 - 0.10 * min(gIn, gOut)))
    }

    let alpha: CGFloat = t < 0.18 ? CGFloat(easeOutCubic(t / 0.18)) : (t > 8.05 ? CGFloat(1.0 - easeOutCubic(progress(t, 8.05, 8.42))) : 1.0)
    return (pos, scale, alpha)
}

// ============================================================================
// Master Frame Renderer
// ============================================================================

func renderFrame(_ ctx: CGContext, frameIndex: Int) {
    let t = Double(frameIndex) / Double(FPS)

    ctx.saveGState()
    ctx.translateBy(x: 0, y: CGFloat(H))
    ctx.scaleBy(x: 1.0, y: -1.0)

    // 1. Airy #F8FAFC background (exact match to Flowchart Step 1)
    ctx.setFillColor(rgba(248, 250, 252, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // 2. Centered Top Toolbar
    drawTopToolbar(ctx, t: t)

    // 3. Centered Pure-White Rounded Canvas Card
    fillShadowedRoundedRect(
        ctx, canvasRect, radius: 22,
        fill: rgba(255, 255, 255, 1.0),
        border: rgba(226, 232, 240, 1.0), borderWidth: 1.0,
        shadowColor: rgba(15, 23, 42, 0.04), shadowBlur: 20, shadowOffsetY: 6
    )

    // 4. Live Parametric Biomedical Flowchart (clipped cleanly inside canvas)
    ctx.saveGState()
    ctx.addPath(roundedRectPath(canvasRect, radius: 22))
    ctx.clip()
    drawBiomedicalFlowchart(ctx, t: t)
    ctx.restoreGState()

    // 5. Floating Format Sidebar (unified offscreen sheet)
    drawFormatSidebar(ctx, t: t)

    // 6. Tactile Double-Ring Ripples & Cursor
    drawRipple(ctx, at: CGPoint(x: formatBtnRect.midX, y: formatBtnRect.midY), clickTime: tClickFormatBtn, t: t)
    drawRipple(ctx, at: CGPoint(x: greenSwatchRect.midX, y: greenSwatchRect.midY), clickTime: tClickGreen, t: t, color: (22, 163, 74))
    drawRipple(ctx, at: CGPoint(x: amberSwatchRect.midX, y: amberSwatchRect.midY), clickTime: tClickAmber, t: t, color: (217, 119, 6))
    drawRipple(ctx, at: CGPoint(x: techBlueSwatchRect.midX, y: techBlueSwatchRect.midY), clickTime: tClickTechBlue, t: t, color: (37, 99, 235))
    drawRipple(ctx, at: svgToCanvas(CGPoint(x: 909, y: 413), at: tClickNodeDown), clickTime: tClickNodeDown, t: t)
    drawRipple(ctx, at: svgToCanvas(CGPoint(x: 580, y: 42), at: tClickTitle), clickTime: tClickTitle, t: t)

    let (cPos, cScale, cAlpha) = cursorState(at: t)
    drawCursor(ctx, at: cPos, pressScale: cScale, alpha: cAlpha)

    ctx.restoreGState()
}

// ============================================================================
// Preview Mode & Full MP4 Export
// ============================================================================

func savePNG(_ img: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else {
        fatalError("Cannot create PNG: \(path)")
    }
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

func runPreview() {
    try? FileManager.default.createDirectory(atPath: previewDir, withIntermediateDirectories: true)
    let sampleTimes: [Double] = [0.10, 1.95, 2.75, 3.45, 4.55, 6.00, 7.10, 8.20]
    var imgs: [CGImage] = []

    for st in sampleTimes {
        let fIdx = min(TOTAL_FRAMES - 1, max(0, Int(round(st * Double(FPS)))))
        let ctx = createBitmapContext(width: W, height: H)
        renderFrame(ctx, frameIndex: fIdx)
        let cg = ctx.makeImage()!
        savePNG(cg, to: String(format: "%@/flowchart2_%.2fs.png", previewDir, st))
        imgs.append(cg)
    }

    let cols = 4, rows = 2, tw = 640, th = 360
    let sheetCtx = createBitmapContext(width: cols * tw, height: rows * th)
    sheetCtx.setFillColor(rgba(15, 23, 42, 1.0))
    sheetCtx.fill(CGRect(x: 0, y: 0, width: cols * tw, height: rows * th))
    for (i, img) in imgs.enumerated() {
        let col = i % cols
        let row = i / cols
        sheetCtx.draw(img, in: CGRect(x: col * tw, y: (rows - 1 - row) * th, width: tw, height: th))
    }
    savePNG(sheetCtx.makeImage()!, to: "\(previewDir)/contact_sheet_flowchart2.png")
    print("Preview generated: \(previewDir)/contact_sheet_flowchart2.png")
}

func runEncodeMP4() {
    try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)
    try? FileManager.default.removeItem(atPath: outputMP4)

    let writer = try! AVAssetWriter(outputURL: URL(fileURLWithPath: outputMP4), fileType: .mp4)
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: W,
        AVVideoHeightKey: H,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 24_000_000,
            AVVideoMaxKeyFrameIntervalKey: 120,
            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            AVVideoExpectedSourceFrameRateKey: FPS
        ]
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    input.expectsMediaDataInRealTime = false
    let pbAttrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        kCVPixelBufferWidthKey as String: W,
        kCVPixelBufferHeightKey as String: H
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: pbAttrs)
    writer.add(input)
    guard writer.startWriting() else { fatalError("Failed to start writer") }
    writer.startSession(atSourceTime: .zero)

    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    let startWall = Date()

    for f in 0..<TOTAL_FRAMES {
        while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
        var pbOpt: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pbOpt)
        guard let pb = pbOpt else { fatalError("No pixel buffer") }
        CVPixelBufferLockBaseAddress(pb, [])
        let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(pb), width: W, height: H, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: colorSpace, bitmapInfo: bitmapInfo.rawValue
        )!
        renderFrame(ctx, frameIndex: f)
        CVPixelBufferUnlockBaseAddress(pb, [])
        if !adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(FPS))) {
            fatalError("Failed to append frame \(f)")
        }
    }

    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    let elapsed = Date().timeIntervalSince(startWall)
    print(String(format: "Encoded %d frames (%.2fs @ %dfps) in %.2fs -> %@", TOTAL_FRAMES, DURATION, FPS, elapsed, outputMP4))
}

if CommandLine.arguments.contains("--preview") {
    runPreview()
} else {
    runEncodeMP4()
}
