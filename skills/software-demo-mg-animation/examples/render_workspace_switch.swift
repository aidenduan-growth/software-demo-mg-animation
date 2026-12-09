import Foundation
import CoreGraphics
import CoreText
import ImageIO
import AVFoundation
import AppKit

// ============================================================================
// FigureLabs Quick Start — Workspace Switch (Illustration -> Video -> Flowchart -> Plot)
// Features:
//   - Smoothly gliding & width-morphing active white tab pill (zero jump!)
//   - Smooth crossfade of exact mode subtitles, placeholders & bottom controls
//   - Zero-jump submit button morph (circle ↑ <-> Video [✦ 202 ↑] pill)
//   - Crisp double-ring tactile click ripples & curved Bézier cursor
// 1920x1080 @ 60fps, 24 Mbps H.264
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let DURATION: Double = 5.80
let TOTAL_FRAMES = Int(round(DURATION * Double(FPS)))

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mg-animation"
let assetsDir = "\(baseDir)/assets"
let previewDir = "\(baseDir)/preview"
let outputDir = "\(baseDir)/output"
let outputMP4 = "\(outputDir)/FigureLabs-Workspace-Switch.mp4"

// Timeline constants (seconds)
let tClickVideo: Double     = 1.10
let tClickFlowchart: Double = 2.60
let tClickPlot: Double      = 4.10

let tTransDur: Double       = 0.38

// ============================================================================
// Math & Easing Helpers
// ============================================================================

@inline(__always) func clamp01(_ x: Double) -> Double { min(1.0, max(0.0, x)) }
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
// Color, Font & Drawing Primitives
// ============================================================================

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

func drawTintedIcon(_ ctx: CGContext, _ icon: CGImage, in rect: CGRect, tint: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1.0, y: -1.0)
    let local = CGRect(x: 0, y: 0, width: rect.width, height: rect.height)
    ctx.clip(to: local, mask: icon)
    ctx.setFillColor(tint)
    ctx.fill(local)
    ctx.restoreGState()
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

func createBitmapContext(width: Int, height: Int) -> CGContext {
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    return CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo.rawValue
    )!
}

// ============================================================================
// Vector Icons (All 4 Modes: Cube, Triad, Sparkle-Frame, Video Cam, Monitor, Mute, etc.)
// ============================================================================

func drawChevronDown(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat = 8, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.4); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - size * 0.45, y: cy - size * 0.22))
    ctx.addLine(to: CGPoint(x: cx, y: cy + size * 0.25))
    ctx.addLine(to: CGPoint(x: cx + size * 0.45, y: cy - size * 0.22))
    ctx.strokePath(); ctx.restoreGState()
}

func drawVideoCamIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.addPath(roundedRectPath(CGRect(x: cx - 8.5, y: cy - 5.2, width: 11.5, height: 10.4), radius: 2.2))
    ctx.strokePath()
    let tri = CGMutablePath()
    tri.move(to: CGPoint(x: cx + 3.5, y: cy - 1.8)); tri.addLine(to: CGPoint(x: cx + 8.5, y: cy - 4.8))
    tri.addLine(to: CGPoint(x: cx + 8.5, y: cy + 4.8)); tri.addLine(to: CGPoint(x: cx + 3.5, y: cy + 1.8)); tri.closeSubpath()
    ctx.addPath(tri); ctx.strokePath(); ctx.restoreGState()
}

func drawCubeIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let r: CGFloat = 8.0
    let pts: [CGPoint] = (0..<6).map { i in
        let a = CGFloat(i) * .pi / 3.0 - .pi / 2.0
        return CGPoint(x: cx + r * cos(a), y: cy + r * sin(a))
    }
    ctx.move(to: pts[0]); for i in 1..<6 { ctx.addLine(to: pts[i]) }; ctx.closePath()
    ctx.move(to: CGPoint(x: cx, y: cy)); ctx.addLine(to: pts[1])
    ctx.move(to: CGPoint(x: cx, y: cy)); ctx.addLine(to: pts[3])
    ctx.move(to: CGPoint(x: cx, y: cy)); ctx.addLine(to: pts[5])
    ctx.strokePath(); ctx.restoreGState()
}

func drawStylesTriadIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.45)
    ctx.strokeEllipse(in: CGRect(x: cx - 6.8, y: cy - 5.8, width: 6.4, height: 6.4))
    ctx.strokeEllipse(in: CGRect(x: cx + 0.4, y: cy - 5.8, width: 6.4, height: 6.4))
    ctx.strokeEllipse(in: CGRect(x: cx - 3.2, y: cy + 0.6, width: 6.4, height: 6.4))
    ctx.restoreGState()
}

func drawSparkleFrameIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - 7, y: cy - 3)); ctx.addLine(to: CGPoint(x: cx - 7, y: cy - 6.5)); ctx.addLine(to: CGPoint(x: cx - 3, y: cy - 6.5))
    ctx.move(to: CGPoint(x: cx - 7, y: cy + 3)); ctx.addLine(to: CGPoint(x: cx - 7, y: cy + 6.5)); ctx.addLine(to: CGPoint(x: cx - 3, y: cy + 6.5))
    ctx.move(to: CGPoint(x: cx + 3, y: cy + 6.5)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy + 6.5)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy + 3))
    ctx.strokePath()
    let sx = cx + 4.5, sy = cy - 4.5, r: CGFloat = 4.0
    let p = CGMutablePath()
    p.move(to: CGPoint(x: sx, y: sy - r))
    p.addQuadCurve(to: CGPoint(x: sx + r, y: sy), control: CGPoint(x: sx + r*0.2, y: sy - r*0.2))
    p.addQuadCurve(to: CGPoint(x: sx, y: sy + r), control: CGPoint(x: sx + r*0.2, y: sy + r*0.2))
    p.addQuadCurve(to: CGPoint(x: sx - r, y: sy), control: CGPoint(x: sx - r*0.2, y: sy + r*0.2))
    p.addQuadCurve(to: CGPoint(x: sx, y: sy - r), control: CGPoint(x: sx - r*0.2, y: sy - r*0.2))
    p.closeSubpath(); ctx.setFillColor(color); ctx.addPath(p); ctx.fillPath(); ctx.restoreGState()
}

func drawRatioRectIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    strokeRoundedRect(ctx, CGRect(x: cx - 8, y: cy - 5.5, width: 16, height: 11), radius: 2.2, color: color, lineWidth: 1.5)
}

func drawMuteIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.4); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - 6, y: cy - 2.5)); p.addLine(to: CGPoint(x: cx - 3, y: cy - 2.5))
    p.addLine(to: CGPoint(x: cx + 1, y: cy - 6)); p.addLine(to: CGPoint(x: cx + 1, y: cy + 6))
    p.addLine(to: CGPoint(x: cx - 3, y: cy + 2.5)); p.addLine(to: CGPoint(x: cx - 6, y: cy + 2.5)); p.closeSubpath()
    ctx.addPath(p); ctx.strokePath()
    ctx.move(to: CGPoint(x: cx + 4, y: cy - 2.5)); ctx.addLine(to: CGPoint(x: cx + 8, y: cy + 2.5))
    ctx.move(to: CGPoint(x: cx + 8, y: cy - 2.5)); ctx.addLine(to: CGPoint(x: cx + 4, y: cy + 2.5))
    ctx.strokePath(); ctx.restoreGState()
}

func drawSparkleTiny(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    let r: CGFloat = 5.5
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx, y: cy - r))
    p.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + r*0.2, y: cy - r*0.2))
    p.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + r*0.2, y: cy + r*0.2))
    p.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - r*0.2, y: cy + r*0.2))
    p.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - r*0.2, y: cy - r*0.2))
    p.closeSubpath(); ctx.setFillColor(color); ctx.addPath(p); ctx.fillPath(); ctx.restoreGState()
}

func drawChartBarsIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.6); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - 8, y: cy - 7)); ctx.addLine(to: CGPoint(x: cx - 8, y: cy + 7)); ctx.addLine(to: CGPoint(x: cx + 8, y: cy + 7))
    ctx.move(to: CGPoint(x: cx - 4, y: cy + 7)); ctx.addLine(to: CGPoint(x: cx - 4, y: cy + 1))
    ctx.move(to: CGPoint(x: cx,     y: cy + 7)); ctx.addLine(to: CGPoint(x: cx,     y: cy - 3))
    ctx.move(to: CGPoint(x: cx + 4, y: cy + 7)); ctx.addLine(to: CGPoint(x: cx + 4, y: cy - 1))
    ctx.strokePath(); ctx.restoreGState()
}

func drawBookIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx, y: cy - 5.5)); ctx.addLine(to: CGPoint(x: cx - 7.5, y: cy - 6.5)); ctx.addLine(to: CGPoint(x: cx - 7.5, y: cy + 5.5)); ctx.addLine(to: CGPoint(x: cx, y: cy + 6.5))
    ctx.move(to: CGPoint(x: cx, y: cy - 5.5)); ctx.addLine(to: CGPoint(x: cx + 7.5, y: cy - 6.5)); ctx.addLine(to: CGPoint(x: cx + 7.5, y: cy + 5.5)); ctx.addLine(to: CGPoint(x: cx, y: cy + 6.5))
    ctx.move(to: CGPoint(x: cx, y: cy - 5.5)); ctx.addLine(to: CGPoint(x: cx, y: cy + 6.5))
    ctx.strokePath(); ctx.restoreGState()
}

func drawTemplateBtnIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.4)
    ctx.addPath(roundedRectPath(CGRect(x: cx - 7.5, y: cy - 6.5, width: 15, height: 5.5), radius: 1.5))
    ctx.addPath(roundedRectPath(CGRect(x: cx - 7.5, y: cy + 1.5, width: 6.2, height: 5.5), radius: 1.5))
    ctx.addPath(roundedRectPath(CGRect(x: cx + 1.2, y: cy + 1.5, width: 6.2, height: 5.5), radius: 1.5))
    ctx.strokePath(); ctx.restoreGState()
}

func drawUpArrowIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(2.1); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx, y: cy + 6.5)); ctx.addLine(to: CGPoint(x: cx, y: cy - 6.5))
    ctx.move(to: CGPoint(x: cx - 5.2, y: cy - 1.2)); ctx.addLine(to: CGPoint(x: cx, y: cy - 6.5)); ctx.addLine(to: CGPoint(x: cx + 5.2, y: cy - 1.2))
    ctx.strokePath(); ctx.restoreGState()
}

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
// Layout & Mode Weights (Gliding Pill Across All 4 Tabs!)
// ============================================================================

let contentX: CGFloat = 280
let contentW: CGFloat = 1360

let headerTitleY: CGFloat = 248
let headerSubY: CGFloat   = 298
let tabStripRect = CGRect(x: contentX, y: 356, width: contentW, height: 68)
let inputCardRect = CGRect(x: contentX, y: 414, width: contentW, height: 320)
let uploadBoxRect = CGRect(x: inputCardRect.minX + 28, y: inputCardRect.minY + 26, width: 58, height: 58)
let tabY: CGFloat = tabStripRect.minY + 30

// Exact pill rects for the 4 tabs so the active white pill glides & morphs seamlessly!
let tabRects: [CGRect] = [
    CGRect(x: tabStripRect.minX + 12,  y: tabY - 21, width: 158, height: 42), // 0: Illustration
    CGRect(x: tabStripRect.minX + 180, y: tabY - 21, width: 158, height: 42), // 1: Video [Beta]
    CGRect(x: tabStripRect.minX + 348, y: tabY - 21, width: 152, height: 42), // 2: Flowchart
    CGRect(x: tabStripRect.minX + 510, y: tabY - 21, width: 112, height: 42), // 3: Plot
]

// Returns normalized weights [w0, w1, w2, w3] summing to 1.0 for silky crossfades
func modeWeights(_ t: Double) -> [Double] {
    if t < tClickVideo {
        return [1, 0, 0, 0]
    } else if t < tClickFlowchart {
        let p = easeOutQuart(progress(t, tClickVideo, tClickVideo + tTransDur))
        return [1 - p, p, 0, 0]
    } else if t < tClickPlot {
        let p = easeOutQuart(progress(t, tClickFlowchart, tClickFlowchart + tTransDur))
        return [0, 1 - p, p, 0]
    } else {
        let p = easeOutQuart(progress(t, tClickPlot, tClickPlot + tTransDur))
        return [0, 0, 1 - p, p]
    }
}

func activeTabPillRect(_ t: Double) -> CGRect {
    let w = modeWeights(t)
    var x: CGFloat = 0
    var width: CGFloat = 0
    for i in 0..<4 {
        x += tabRects[i].minX * CGFloat(w[i])
        width += tabRects[i].width * CGFloat(w[i])
    }
    return CGRect(x: x, y: tabY - 21, width: width, height: 42)
}

// ============================================================================
// Load Official Icons
// ============================================================================

let iconIllust    = loadImage("\(assetsDir)/icon_illustration.png")
let iconFlowchart = loadImage("\(assetsDir)/icon_flowchart.png")
let iconPlot      = loadImage("\(assetsDir)/icon_plot.png")
let iconPalette   = loadImage("\(assetsDir)/icon_palette.png")

// ============================================================================
// Master Workbench Renderer (All 4 Modes Smoothly Morphing!)
// ============================================================================

let subtitles = [
    "Turn text, sketches, and reference images into editable, publication-ready figures.",
    "Turn text and images into scientific animations that show how mechanisms work.",
    "Turn text, complex logic, and research steps into editable, publication-ready diagrams.",
    "Upload CSV or Excel data and describe the chart to get publication-ready figures instantly."
]

let placeholders = [
    "Generate a cell apoptosis pathway based on this reference style...",
    "Describe the mechanism and the dynamic process you'd like to see, as you would explain it to a colleague...",
    "Create a step-by-step workflow for a Western Blot experiment...",
    "Create Kaplan–Meier curves for treatment and control groups."
]

func drawWorkbench(_ ctx: CGContext, t: Double) {
    let w = modeWeights(t)

    // 1. Greeting Title
    drawText(ctx, "Good afternoon, researcher.", x: contentX, centerY: headerTitleY, font: makeFont(42, weight: .bold), color: rgba(15, 23, 42, 1.0))

    // Crossfading Subtitles with gentle 4px optical slide
    for i in 0..<4 where w[i] > 0.01 {
        let dy = CGFloat((1.0 - w[i]) * 5.0)
        drawText(ctx, subtitles[i], x: contentX, centerY: headerSubY + dy, font: makeFont(18, weight: .regular), color: rgba(100, 116, 139, CGFloat(w[i])))
    }

    // 2. Top Pale-Blue Fade-Right Tab Strip (No Mouse Mascot)
    ctx.saveGState()
    ctx.addPath(roundedRectPath(CGRect(x: tabStripRect.minX, y: tabStripRect.minY, width: tabStripRect.width, height: tabStripRect.height + 24), radius: 22))
    ctx.clip()
    let tabGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [rgba(224, 238, 255, 0.92), rgba(236, 245, 255, 0.52), rgba(248, 250, 252, 0.0)] as CFArray,
        locations: [0.0, 0.48, 0.92]
    )!
    ctx.drawLinearGradient(tabGrad, start: CGPoint(x: tabStripRect.minX, y: tabStripRect.midY), end: CGPoint(x: tabStripRect.maxX, y: tabStripRect.midY), options: [])
    ctx.restoreGState()

    // Gliding White Active Tab Pill (zero jump, smooth width morph!)
    let pill = activeTabPillRect(t)
    fillShadowedRoundedRect(ctx, pill, radius: 16, fill: rgba(255, 255, 255, 1.0), border: rgba(226, 232, 240, 0.95), shadowColor: rgba(15, 23, 42, 0.07), shadowBlur: 12, shadowOffsetY: 3)

    let tabFontReg = makeFont(16.5, weight: .medium)
    let tabFontBold = makeFont(16.5, weight: .semibold)
    let mutedRGB: (CGFloat, CGFloat, CGFloat) = (71, 85, 105)
    let darkRGB:  (CGFloat, CGFloat, CGFloat) = (15, 23, 42)

    // Tab 0: Illustration
    let c0 = mixColor(mutedRGB, darkRGB, w[0])
    drawTintedIcon(ctx, iconIllust, in: CGRect(x: tabRects[0].minX + 18, y: tabY - 9.5, width: 19, height: 19), tint: c0)
    drawText(ctx, "Illustration", x: tabRects[0].minX + 45, centerY: tabY, font: w[0] > 0.5 ? tabFontBold : tabFontReg, color: c0)

    // Tab 1: Video [Beta]
    let c1 = mixColor(mutedRGB, darkRGB, w[1])
    let dip1 = clickPressDip(t, at: tClickVideo)
    ctx.saveGState()
    if dip1 > 0.01 {
        let sc = CGFloat(1.0 - 0.05 * dip1)
        ctx.translateBy(x: tabRects[1].midX, y: tabRects[1].midY); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -tabRects[1].midX, y: -tabRects[1].midY)
    }
    drawVideoCamIcon(ctx, cx: tabRects[1].minX + 26, cy: tabY, color: c1)
    drawText(ctx, "Video", x: tabRects[1].minX + 44, centerY: tabY, font: w[1] > 0.5 ? tabFontBold : tabFontReg, color: c1)
    let betaR = CGRect(x: tabRects[1].minX + 98, y: tabY - 9.5, width: 42, height: 19)
    fillRoundedRect(ctx, betaR, radius: 9.5, color: rgba(255, 255, 255, 0.90))
    strokeRoundedRect(ctx, betaR, radius: 9.5, color: mixColor((148, 163, 184), (71, 85, 105), w[1], alpha: 0.65), lineWidth: 1.0)
    drawText(ctx, "Beta", x: betaR.midX, centerY: betaR.midY, font: makeFont(11, weight: .medium), color: c1, align: .center)
    ctx.restoreGState()

    // Tab 2: Flowchart
    let c2 = mixColor(mutedRGB, darkRGB, w[2])
    let dip2 = clickPressDip(t, at: tClickFlowchart)
    ctx.saveGState()
    if dip2 > 0.01 {
        let sc = CGFloat(1.0 - 0.05 * dip2)
        ctx.translateBy(x: tabRects[2].midX, y: tabRects[2].midY); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -tabRects[2].midX, y: -tabRects[2].midY)
    }
    drawTintedIcon(ctx, iconFlowchart, in: CGRect(x: tabRects[2].minX + 18, y: tabY - 9.5, width: 19, height: 19), tint: c2)
    drawText(ctx, "Flowchart", x: tabRects[2].minX + 45, centerY: tabY, font: w[2] > 0.5 ? tabFontBold : tabFontReg, color: c2)
    ctx.restoreGState()

    // Tab 3: Plot
    let c3 = mixColor(mutedRGB, darkRGB, w[3])
    let dip3 = clickPressDip(t, at: tClickPlot)
    ctx.saveGState()
    if dip3 > 0.01 {
        let sc = CGFloat(1.0 - 0.05 * dip3)
        ctx.translateBy(x: tabRects[3].midX, y: tabRects[3].midY); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -tabRects[3].midX, y: -tabRects[3].midY)
    }
    drawTintedIcon(ctx, iconPlot, in: CGRect(x: tabRects[3].minX + 20, y: tabY - 9.5, width: 19, height: 19), tint: c3)
    drawText(ctx, "Plot", x: tabRects[3].minX + 47, centerY: tabY, font: w[3] > 0.5 ? tabFontBold : tabFontReg, color: c3)
    ctx.restoreGState()

    // 3. White Input Card
    fillShadowedRoundedRect(
        ctx, inputCardRect, radius: 22,
        fill: rgba(255, 255, 255, 1.0),
        border: rgba(226, 232, 240, 1.0), borderWidth: 1.2,
        shadowColor: rgba(15, 23, 42, 0.06), shadowBlur: 28, shadowOffsetY: 10
    )

    // Dashed "+" upload box
    ctx.saveGState()
    ctx.setStrokeColor(rgba(203, 213, 225, 1.0)); ctx.setLineWidth(1.5); ctx.setLineDash(phase: 0, lengths: [4, 3])
    ctx.addPath(roundedRectPath(uploadBoxRect, radius: 14)); ctx.strokePath()
    ctx.restoreGState()
    drawText(ctx, "+", x: uploadBoxRect.midX, centerY: uploadBoxRect.midY - 1, font: makeFont(24, weight: .light), color: rgba(71, 85, 105, 1.0), align: .center)

    // Crossfading Placeholders
    let phX = inputCardRect.minX + 30
    let phY = uploadBoxRect.maxY + 38
    let phFont = makeFont(19.5, weight: .regular)
    for i in 0..<4 where w[i] > 0.01 {
        let dy = CGFloat((1.0 - w[i]) * 5.0)
        drawText(ctx, placeholders[i], x: phX, centerY: phY + dy, font: phFont, color: rgba(148, 163, 184, CGFloat(w[i])))
    }
    // Subtle blinking caret at start of placeholder
    let blink = (sin(t * 7.5) > -0.15) ? 0.75 : 0.0
    ctx.setFillColor(rgba(100, 116, 139, CGFloat(blink)))
    ctx.fill(CGRect(x: phX - 2, y: phY - 11, width: 1.8, height: 22))

    // 4. Bottom-Left & Bottom-Right Mode-Specific Controls (Zero-Jump Smooth Transitions!)
    let btmY = inputCardRect.maxY - 46
    let ctrlFont = makeFont(16.5, weight: .medium)
    let darkCtrl = rgba(30, 41, 59, 1.0)
    let mutedChev = rgba(100, 116, 139, 1.0)

    // Submit Button (smoothly morphs width between 48px circle ↑ and 106px pill [✦ 202 ↑] for Video mode!)
    let videoW = w[1]
    let subW = lerpCG(48, 108, videoW)
    let subH: CGFloat = 48
    let subRight = inputCardRect.maxX - 24
    let subRect = CGRect(x: subRight - subW, y: btmY - subH / 2.0, width: subW, height: subH)
    fillRoundedRect(ctx, subRect, radius: 24, color: rgba(235, 240, 246, 1.0))
    if videoW > 0.02 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(videoW))
        drawSparkleTiny(ctx, cx: subRect.minX + 20, cy: btmY, color: rgba(71, 85, 105, 1.0))
        drawText(ctx, "202", x: subRect.minX + 31, centerY: btmY, font: makeFont(15, weight: .semibold), color: rgba(51, 65, 85, 1.0))
        ctx.restoreGState()
    }
    drawUpArrowIcon(ctx, cx: subRect.maxX - 24, cy: btmY, color: rgba(71, 85, 105, 1.0))

    // Mode 0 (Illustration) controls: [Palette] on left | [Cube Auto] [Triad Styles] [Sparkle Auto] on right
    if w[0] > 0.01 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(w[0]))
        drawTintedIcon(ctx, iconPalette, in: CGRect(x: inputCardRect.minX + 32, y: btmY - 10, width: 20, height: 20), tint: darkCtrl)

        let autoR = subRight - 134
        drawSparkleFrameIcon(ctx, cx: autoR, cy: btmY, color: darkCtrl)
        drawText(ctx, "Auto", x: autoR + 18, centerY: btmY, font: ctrlFont, color: darkCtrl)

        let styX = autoR - 114
        drawStylesTriadIcon(ctx, cx: styX, cy: btmY, color: darkCtrl)
        drawText(ctx, "Styles", x: styX + 18, centerY: btmY, font: ctrlFont, color: darkCtrl)

        let modX = styX - 106
        drawCubeIcon(ctx, cx: modX, cy: btmY, color: darkCtrl)
        drawText(ctx, "Auto", x: modX + 18, centerY: btmY, font: ctrlFont, color: darkCtrl)
        ctx.restoreGState()

        // Floating "Create from Templates" pill below card (fades/glides cleanly with Mode 0!)
        let tplW: CGFloat = 248
        let tplH: CGFloat = 46
        let tplY = inputCardRect.maxY + 24 + CGFloat((1.0 - w[0]) * 10.0)
        let tplR = CGRect(x: inputCardRect.midX - tplW / 2.0, y: tplY, width: tplW, height: tplH)
        ctx.saveGState(); ctx.setAlpha(CGFloat(w[0]))
        fillShadowedRoundedRect(ctx, tplR, radius: 14, fill: rgba(255, 255, 255, 1.0), border: rgba(226, 232, 240, 0.9), shadowColor: rgba(15, 23, 42, 0.05), shadowBlur: 14, shadowOffsetY: 4)
        drawTemplateBtnIcon(ctx, cx: tplR.minX + 30, cy: tplR.midY, color: rgba(71, 85, 105, 1.0))
        drawText(ctx, "Create from Templates", x: tplR.minX + 48, centerY: tplR.midY, font: makeFont(15.5, weight: .medium), color: rgba(51, 65, 85, 1.0))
        ctx.restoreGState()
    }

    // Mode 1 (Video) controls: [Cube Auto ▾]  [Rect Auto · 480p · 4s [Mute] ▾]
    if w[1] > 0.01 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(w[1]))
        let vidOptEnd = subRect.minX - 24
        drawChevronDown(ctx, cx: vidOptEnd, cy: btmY + 1, color: mutedChev)
        drawMuteIcon(ctx, cx: vidOptEnd - 24, cy: btmY, color: darkCtrl)
        drawText(ctx, "Auto · 480p · 4s", x: vidOptEnd - 44, centerY: btmY, font: ctrlFont, color: darkCtrl, align: .right)
        drawRatioRectIcon(ctx, cx: vidOptEnd - 186, cy: btmY, color: darkCtrl)

        let modChev = vidOptEnd - 234
        drawChevronDown(ctx, cx: modChev, cy: btmY + 1, color: mutedChev)
        drawText(ctx, "Auto", x: modChev - 14, centerY: btmY, font: ctrlFont, color: darkCtrl, align: .right)
        drawCubeIcon(ctx, cx: modChev - 66, cy: btmY, color: darkCtrl)
        ctx.restoreGState()
    }

    // Mode 2 (Flowchart) & Mode 3 (Plot) shared right-side [Sparkle-Frame Auto]
    let fpW = w[2] + w[3]
    if fpW > 0.01 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(fpW))
        let autoR = subRight - 134
        drawSparkleFrameIcon(ctx, cx: autoR, cy: btmY, color: darkCtrl)
        drawText(ctx, "Auto", x: autoR + 18, centerY: btmY, font: ctrlFont, color: darkCtrl)
        ctx.restoreGState()
    }

    // Mode 3 (Plot) left-side 3 icons: [Chart (blue)] [Book] [Palette]
    if w[3] > 0.01 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(w[3]))
        drawChartBarsIcon(ctx, cx: inputCardRect.minX + 42, cy: btmY, color: rgba(37, 99, 235, 1.0))
        drawBookIcon(ctx, cx: inputCardRect.minX + 90, cy: btmY, color: darkCtrl)
        drawTintedIcon(ctx, iconPalette, in: CGRect(x: inputCardRect.minX + 128, y: btmY - 10, width: 20, height: 20), tint: darkCtrl)
        ctx.restoreGState()
    }
}

// ============================================================================
// Cursor Choreography
// ============================================================================

func cursorState(at t: Double) -> (CGPoint, CGFloat, CGFloat) {
    let pStart = CGPoint(x: tabRects[0].midX + 20, y: inputCardRect.midY + 20)
    let pVid   = CGPoint(x: tabRects[1].midX - 8, y: tabRects[1].midY + 2)
    let pFlow  = CGPoint(x: tabRects[2].midX, y: tabRects[2].midY + 2)
    let pPlot  = CGPoint(x: tabRects[3].midX, y: tabRects[3].midY + 2)
    let pRest  = CGPoint(x: tabRects[3].midX + 90, y: inputCardRect.midY + 10)

    let pos: CGPoint
    if t < 0.35 {
        pos = pStart
    } else if t < tClickVideo {
        let u = easeInOutCubic(progress(t, 0.35, tClickVideo - 0.05))
        pos = quadBezier(pStart, CGPoint(x: 420, y: 450), pVid, u)
    } else if t < 1.85 {
        pos = pVid
    } else if t < tClickFlowchart {
        let u = easeInOutCubic(progress(t, 1.85, tClickFlowchart - 0.05))
        pos = quadBezier(pVid, CGPoint(x: (pVid.x + pFlow.x) * 0.5, y: pVid.y + 34), pFlow, u)
    } else if t < 3.35 {
        pos = pFlow
    } else if t < tClickPlot {
        let u = easeInOutCubic(progress(t, 3.35, tClickPlot - 0.05))
        pos = quadBezier(pFlow, CGPoint(x: (pFlow.x + pPlot.x) * 0.5, y: pFlow.y + 34), pPlot, u)
    } else {
        let u = easeOutQuart(progress(t, tClickPlot + 0.25, tClickPlot + 0.90))
        pos = quadBezier(pPlot, CGPoint(x: pPlot.x + 80, y: pPlot.y + 70), pRest, u)
    }

    var scale: CGFloat = 1.0
    for ct in [tClickVideo, tClickFlowchart, tClickPlot] {
        let dip = clickPressDip(t, at: ct)
        if dip > 0.0 { scale = min(scale, CGFloat(1.0 - 0.16 * dip)) }
    }

    let alpha: CGFloat = t < 0.22 ? CGFloat(easeOutCubic(t / 0.22)) : (t > 5.20 ? CGFloat(1.0 - easeOutCubic(progress(t, 5.20, 5.65))) : 1.0)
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

    ctx.setFillColor(rgba(248, 250, 252, 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    drawWorkbench(ctx, t: t)

    drawRipple(ctx, at: CGPoint(x: tabRects[1].midX - 8, y: tabRects[1].midY + 2), clickTime: tClickVideo, t: t)
    drawRipple(ctx, at: CGPoint(x: tabRects[2].midX, y: tabRects[2].midY + 2), clickTime: tClickFlowchart, t: t)
    drawRipple(ctx, at: CGPoint(x: tabRects[3].midX, y: tabRects[3].midY + 2), clickTime: tClickPlot, t: t)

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
    let sampleTimes: [Double] = [0.25, 1.55, 3.05, 4.65]
    var imgs: [CGImage] = []

    for st in sampleTimes {
        let fIdx = min(TOTAL_FRAMES - 1, max(0, Int(round(st * Double(FPS)))))
        let ctx = createBitmapContext(width: W, height: H)
        renderFrame(ctx, frameIndex: fIdx)
        let cg = ctx.makeImage()!
        savePNG(cg, to: String(format: "%@/ws_switch_%.2fs.png", previewDir, st))
        imgs.append(cg)
    }

    let cols = 2, rows = 2, tw = 960, th = 540
    let sheetCtx = createBitmapContext(width: cols * tw, height: rows * th)
    sheetCtx.setFillColor(rgba(15, 23, 42, 1.0))
    sheetCtx.fill(CGRect(x: 0, y: 0, width: cols * tw, height: rows * th))
    for (i, img) in imgs.enumerated() {
        let col = i % cols
        let row = i / cols
        sheetCtx.draw(img, in: CGRect(x: col * tw, y: (rows - 1 - row) * th, width: tw, height: th))
    }
    savePNG(sheetCtx.makeImage()!, to: "\(previewDir)/contact_sheet_ws_switch.png")
    print("Preview generated: \(previewDir)/contact_sheet_ws_switch.png")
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
