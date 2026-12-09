import Foundation
import CoreGraphics
import CoreText
import ImageIO
import AVFoundation
import AppKit

// ============================================================================
// FigureLabs Quick Start — Editable PPTX Export & PowerPoint Editing
// Flow:
//   1. FigureLabs Canvas (simplified adaptive toolbar) -> Export ▾ -> PPTX ✦ 150
//   2. Silky unified offscreen transition into clean macOS PowerPoint window
//   3. Live PowerPoint editing:
//      - Grab & drag vector graphic ("Apoptotic cell") with PPT handles
//      - Grab & drag text box ("Antigen clearance") with smart guides & Left/Top HUD
// 1920x1080 @ 60fps, 24 Mbps H.264
// ============================================================================

let W = 1920
let H = 1080
let FPS = 60
let DURATION: Double = 7.80
let TOTAL_FRAMES = Int(round(DURATION * Double(FPS)))

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mg-animation"
let assetsDir = "\(baseDir)/assets"
let previewDir = "\(baseDir)/preview"
let outputDir = "\(baseDir)/output"
let outputMP4 = "\(outputDir)/FigureLabs-PPTX-Edit.mp4"

// Timeline constants (seconds)
let tHoverExportBtn: Double  = 0.52
let tClickExportBtn: Double  = 0.82
let tMenuOpenEnd: Double     = 1.15

let tHoverPPTX: Double       = 1.55
let tClickPPTX: Double       = 1.85

let tPPTTransStart: Double   = 2.02
let tPPTTransEnd: Double     = 2.75

let tClickCellDown: Double   = 3.40
let tCellDragOutEnd: Double  = 4.15
let tCellDragBackEnd: Double = 4.78

let tClickTextDown: Double   = 5.40
let tTextDragEnd: Double     = 6.48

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
@inline(__always) func springPop(_ p: Double) -> Double {
    let x = clamp01(p)
    let c1 = 1.35
    let c3 = c1 + 1.0
    return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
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

func makeMonoFont(_ size: CGFloat, weight: NSFont.Weight = .regular) -> CTFont {
    NSFont.monospacedSystemFont(ofSize: size, weight: weight) as CTFont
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
    shadowColor: CGColor = rgba(15, 23, 42, 0.08),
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

func drawUnifiedOffscreenSheet(
    _ ctx: CGContext,
    rect: CGRect,
    cornerRadius: CGFloat,
    alpha: CGFloat,
    scale: CGFloat,
    anchor: CGPoint,
    offsetX: CGFloat = 0,
    offsetY: CGFloat = 0,
    shadowBlur: CGFloat = 34,
    shadowOffsetY: CGFloat = 14,
    shadowAlpha: CGFloat = 0.16,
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
    ctx.translateBy(x: anchor.x + offsetX, y: anchor.y + offsetY)
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -anchor.x, y: -anchor.y)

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
// Vector Icons (FigureLabs Simplified Toolbar + Export Menu + PowerPoint Chrome)
// ============================================================================

func drawChevronDown(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat = 9, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - size * 0.45, y: cy - size * 0.22))
    ctx.addLine(to: CGPoint(x: cx, y: cy + size * 0.25))
    ctx.addLine(to: CGPoint(x: cx + size * 0.45, y: cy - size * 0.22))
    ctx.strokePath(); ctx.restoreGState()
}

func drawSparklesIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineJoin(.round)
    func star(x: CGFloat, y: CGFloat, r: CGFloat) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x, y: y - r))
        p.addQuadCurve(to: CGPoint(x: x + r, y: y), control: CGPoint(x: x + r*0.2, y: y - r*0.2))
        p.addQuadCurve(to: CGPoint(x: x, y: y + r), control: CGPoint(x: x + r*0.2, y: y + r*0.2))
        p.addQuadCurve(to: CGPoint(x: x - r, y: y), control: CGPoint(x: x - r*0.2, y: y + r*0.2))
        p.addQuadCurve(to: CGPoint(x: x, y: y - r), control: CGPoint(x: x - r*0.2, y: y - r*0.2))
        p.closeSubpath(); ctx.addPath(p); ctx.strokePath()
    }
    star(x: cx - 2, y: cy + 1, r: 6.2); star(x: cx + 5.2, y: cy - 4.8, r: 2.8)
    ctx.restoreGState()
}

func drawFilledSparkle(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat = 6.5, color: CGColor) {
    ctx.saveGState()
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx, y: cy - r))
    p.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + r*0.22, y: cy - r*0.22))
    p.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + r*0.22, y: cy + r*0.22))
    p.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - r*0.22, y: cy + r*0.22))
    p.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - r*0.22, y: cy - r*0.22))
    p.closeSubpath(); ctx.setFillColor(color); ctx.addPath(p); ctx.fillPath()
    // tiny secondary sparkle dot
    ctx.fillEllipse(in: CGRect(x: cx + r*0.65, y: cy - r*0.95, width: 3.2, height: 3.2))
    ctx.restoreGState()
}

func drawRegionIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [3, 2.5])
    ctx.addEllipse(in: CGRect(x: cx - 7, y: cy - 6, width: 13, height: 12)); ctx.strokePath()
    ctx.setLineDash(phase: 0, lengths: [])
    ctx.move(to: CGPoint(x: cx + 1, y: cy + 1)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy - 5)); ctx.strokePath()
    ctx.restoreGState()
}

func drawPencilLineIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx - 6, y: cy + 6)); ctx.addLine(to: CGPoint(x: cx + 5, y: cy - 5))
    ctx.addLine(to: CGPoint(x: cx + 7, y: cy - 3)); ctx.addLine(to: CGPoint(x: cx - 4, y: cy + 8)); ctx.closePath(); ctx.strokePath()
    ctx.move(to: CGPoint(x: cx - 7, y: cy + 8)); ctx.addLine(to: CGPoint(x: cx + 7, y: cy + 8)); ctx.strokePath()
    ctx.restoreGState()
}

func drawLayersIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let top = CGMutablePath()
    top.move(to: CGPoint(x: cx, y: cy - 7)); top.addLine(to: CGPoint(x: cx + 8, y: cy - 2.5))
    top.addLine(to: CGPoint(x: cx, y: cy + 2)); top.addLine(to: CGPoint(x: cx - 8, y: cy - 2.5)); top.closeSubpath()
    ctx.addPath(top); ctx.strokePath()
    ctx.move(to: CGPoint(x: cx - 8, y: cy + 1.8)); ctx.addLine(to: CGPoint(x: cx, y: cy + 6.0)); ctx.addLine(to: CGPoint(x: cx + 8, y: cy + 1.8)); ctx.strokePath()
    ctx.move(to: CGPoint(x: cx - 8, y: cy + 5.5)); ctx.addLine(to: CGPoint(x: cx, y: cy + 9.5)); ctx.addLine(to: CGPoint(x: cx + 8, y: cy + 5.5)); ctx.strokePath()
    ctx.restoreGState()
}

func drawDiagPencilIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.5); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx - 6.5, y: cy + 6.5)); p.addLine(to: CGPoint(x: cx - 4.5, y: cy + 1.5))
    p.addLine(to: CGPoint(x: cx + 3.8, y: cy - 6.8)); p.addLine(to: CGPoint(x: cx + 7.0, y: cy - 3.6))
    p.addLine(to: CGPoint(x: cx - 1.3, y: cy + 4.7)); p.closeSubpath()
    ctx.addPath(p); ctx.strokePath(); ctx.restoreGState()
}

func drawDownloadIcon(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color); ctx.setLineWidth(1.6); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: cx, y: cy - 6)); ctx.addLine(to: CGPoint(x: cx, y: cy + 2.5))
    ctx.move(to: CGPoint(x: cx - 3.5, y: cy - 1)); ctx.addLine(to: CGPoint(x: cx, y: cy + 2.5)); ctx.addLine(to: CGPoint(x: cx + 3.5, y: cy - 1))
    ctx.move(to: CGPoint(x: cx - 6, y: cy + 3)); ctx.addLine(to: CGPoint(x: cx - 6, y: cy + 6)); ctx.addLine(to: CGPoint(x: cx + 6, y: cy + 6)); ctx.addLine(to: CGPoint(x: cx + 6, y: cy + 3))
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

// Authentic PowerPoint Selection Box (8 white square handles + curved circular rotate arrow above!)
func drawPPTSelectionBox(_ ctx: CGContext, rect: CGRect, alpha: CGFloat, isTextBox: Bool = false) {
    guard alpha > 0.01 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    let lineCol = rgba(100, 116, 139, 0.85)
    ctx.setStrokeColor(lineCol)
    ctx.setLineWidth(1.3)
    if isTextBox {
        ctx.setLineDash(phase: 0, lengths: [4, 3])
    }
    ctx.stroke(rect)
    ctx.setLineDash(phase: 0, lengths: [])

    // Curved circular rotation arrow above top-center (classic PowerPoint!)
    let rx = rect.midX
    let ry = rect.minY - 22
    ctx.setStrokeColor(rgba(71, 85, 105, 0.9))
    ctx.setLineWidth(1.6)
    ctx.addArc(center: CGPoint(x: rx, y: ry), radius: 6.5, startAngle: -0.35, endAngle: .pi * 1.45, clockwise: false)
    ctx.strokePath()
    // Tiny arrowhead on rotate arc
    let ax = rx + 6.5 * cos(-0.35), ay = ry + 6.5 * sin(-0.35)
    ctx.move(to: CGPoint(x: ax - 3.5, y: ay - 2.0)); ctx.addLine(to: CGPoint(x: ax + 0.5, y: ay + 1.0)); ctx.addLine(to: CGPoint(x: ax + 2.5, y: ay - 3.5))
    ctx.strokePath()

    // 8 classic white square handles with crisp dark gray border
    let pts: [CGPoint] = [
        CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
        CGPoint(x: rect.minX, y: rect.midY),                                       CGPoint(x: rect.maxX, y: rect.midY),
        CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)
    ]
    for p in pts {
        let hr = CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)
        ctx.setFillColor(rgba(255, 255, 255, 1.0)); ctx.fill(hr)
        ctx.setStrokeColor(rgba(100, 116, 139, 1.0)); ctx.setLineWidth(1.3); ctx.stroke(hr)
    }
    ctx.restoreGState()
}

// ============================================================================
// Layout Constants
// ============================================================================

// Scene 1: FigureLabs Canvas + Simplified Adaptive Toolbar
let s1ImgRect = CGRect(x: 416, y: 186, width: 1088, height: 812)
let s1ToolbarRect = CGRect(x: 402, y: 78, width: 1116, height: 74)
let s1ExportBtnRect = CGRect(x: s1ToolbarRect.maxX - 164, y: s1ToolbarRect.midY - 24, width: 146, height: 48)

// Export Dropdown (1:1 match to Image 3: Resolution 1376x768 | PNG | JPG | PPTX ✦150 | SVG ✦150 | Cert)
let expMenuW: CGFloat = 412
let expMenuRowH: CGFloat = 52
let expMenuH: CGFloat = 374
let expMenuRect = CGRect(x: s1ExportBtnRect.maxX - expMenuW + 8, y: s1ToolbarRect.maxY + 10, width: expMenuW, height: expMenuH)
let pptxOptCenter = CGPoint(x: expMenuRect.midX - 40, y: expMenuRect.minY + 62 + 2.5 * expMenuRowH)

// Scene 2+: Clean macOS PowerPoint Window (full-bleed sleek desktop app inside 1920x1080)
let pptWinRect = CGRect(x: 44, y: 28, width: CGFloat(W) - 88, height: CGFloat(H) - 56)
let pptTopChromeH: CGFloat = 136
let pptRailW: CGFloat = 236
let pptWorkspaceRect = CGRect(
    x: pptWinRect.minX + pptRailW,
    y: pptWinRect.minY + pptTopChromeH,
    width: pptWinRect.width - pptRailW,
    height: pptWinRect.height - pptTopChromeH - 28
)
// 16:9 white slide card centered inside PowerPoint workspace
let slideW: CGFloat = 1320
let slideH: CGFloat = 742
let slideRect = CGRect(
    x: pptWorkspaceRect.midX - slideW / 2.0,
    y: pptWorkspaceRect.midY - slideH / 2.0,
    width: slideW, height: slideH
)
// High-res 1024x764 diagram centered cleanly on the 16:9 PowerPoint slide
let figH: CGFloat = slideH - 36
let figW: CGFloat = figH * (1024.0 / 764.0)
let slideFigRect = CGRect(
    x: slideRect.midX - figW / 2.0,
    y: slideRect.midY - figH / 2.0,
    width: figW, height: figH
)

// Exact surgical pixel cutouts on step3_illust.jpg (1024x764)
let cellCropPx = CGRect(x: 894, y: 85, width: 104, height: 98)
let textCropPx = CGRect(x: 732, y: 26, width: 167, height: 27)

func figPxRectToSlide(_ px: CGRect) -> CGRect {
    CGRect(
        x: slideFigRect.minX + slideFigRect.width * (px.minX / 1024.0),
        y: slideFigRect.minY + slideFigRect.height * (px.minY / 764.0),
        width: slideFigRect.width * (px.width / 1024.0),
        height: slideFigRect.height * (px.height / 764.0)
    )
}
let slideCellRect = figPxRectToSlide(cellCropPx)
let slideTextRect = figPxRectToSlide(textCropPx)

func cellDragOffset(_ t: Double) -> CGPoint {
    if t < tClickCellDown { return .zero }
    let maxDx: CGFloat = 24, maxDy: CGFloat = -48
    if t < tCellDragOutEnd {
        let u = easeInOutCubic(progress(t, tClickCellDown + 0.08, tCellDragOutEnd))
        return CGPoint(x: maxDx * CGFloat(u), y: maxDy * CGFloat(u))
    } else if t < tCellDragBackEnd {
        let u = easeInOutCubic(progress(t, tCellDragOutEnd + 0.08, tCellDragBackEnd))
        return CGPoint(x: maxDx * CGFloat(1.0 - u), y: maxDy * CGFloat(1.0 - u))
    }
    return .zero
}

func textDragOffset(_ t: Double) -> CGPoint {
    if t < tClickTextDown { return .zero }
    let u = easeInOutCubic(progress(t, tClickTextDown + 0.08, tTextDragEnd))
    return CGPoint(x: -54 * CGFloat(u), y: -10 * CGFloat(u))
}

// ============================================================================
// Load Assets & Pre-crop Editable Vector/Text Cutouts
// ============================================================================

let illustImg   = loadImage("\(assetsDir)/step3_illust.jpg")
let cellCropImg = illustImg.cropping(to: cellCropPx)!
let textCropImg = illustImg.cropping(to: textCropPx)!

// ============================================================================
// Scene 1: FigureLabs Canvas + Simplified Toolbar + Export Menu (Image 3!)
// ============================================================================

func drawScene1FigureLabs(_ ctx: CGContext, t: Double) {
    // Figure card + blue selection border
    fillRoundedRect(ctx, s1ImgRect, radius: 0, color: rgba(255, 255, 255, 1.0))
    drawImageFlipped(ctx, illustImg, in: s1ImgRect)
    let blue = rgba(37, 99, 235, 1.0)
    strokeRoundedRect(ctx, s1ImgRect, radius: 0, color: blue, lineWidth: 2.0)
    for c in [
        CGPoint(x: s1ImgRect.minX, y: s1ImgRect.minY), CGPoint(x: s1ImgRect.maxX, y: s1ImgRect.minY),
        CGPoint(x: s1ImgRect.minX, y: s1ImgRect.maxY), CGPoint(x: s1ImgRect.maxX, y: s1ImgRect.maxY)
    ] {
        let hr = CGRect(x: c.x - 5.5, y: c.y - 5.5, width: 11, height: 11)
        fillRoundedRect(ctx, hr, radius: 2, color: rgba(255, 255, 255, 1.0))
        strokeRoundedRect(ctx, hr, radius: 2, color: blue, lineWidth: 2.0)
    }

    // Simplified Adaptive Top Toolbar
    let r = s1ToolbarRect
    fillShadowedRoundedRect(ctx, r, radius: 20, fill: rgba(255, 255, 255, 0.98), border: rgba(226, 232, 240, 1.0), borderWidth: 1.2, shadowColor: rgba(15, 23, 42, 0.09), shadowBlur: 26, shadowOffsetY: 8)
    let cy = r.midY
    let labelFont = makeFont(18, weight: .medium)
    let darkText = rgba(30, 41, 59, 1.0)

    drawSparklesIcon(ctx, cx: r.minX + 34, cy: cy, color: darkText)
    drawText(ctx, "Quick Edit", x: r.minX + 52, centerY: cy, font: labelFont, color: darkText)
    drawRegionIcon(ctx, cx: r.minX + 186, cy: cy, color: darkText)
    drawText(ctx, "Region Redraw", x: r.minX + 204, centerY: cy, font: labelFont, color: darkText)
    drawPencilLineIcon(ctx, cx: r.minX + 374, cy: cy, color: darkText)
    drawText(ctx, "Text Edit", x: r.minX + 392, centerY: cy, font: labelFont, color: darkText)
    drawLayersIcon(ctx, cx: r.minX + 516, cy: cy, color: darkText)
    drawText(ctx, "Split Layers", x: r.minX + 534, centerY: cy, font: labelFont, color: darkText)
    drawChevronDown(ctx, cx: r.minX + 648, cy: cy + 1, color: darkText)
    drawDiagPencilIcon(ctx, cx: r.minX + 716, cy: cy, color: darkText)
    drawText(ctx, "Edit in Canvas", x: r.minX + 734, centerY: cy, font: labelFont, color: darkText)

    let dotsX = r.minX + 906
    for i in -1...1 {
        ctx.setFillColor(darkText)
        ctx.fillEllipse(in: CGRect(x: dotsX + CGFloat(i) * 7 - 2, y: cy - 2, width: 4, height: 4))
    }
    ctx.setFillColor(rgba(239, 68, 68, 1.0))
    ctx.fillEllipse(in: CGRect(x: dotsX + 12, y: cy - 16, width: 8, height: 8))

    // Export dark pill
    let expHover = (t >= tHoverExportBtn && t < tClickExportBtn + 0.14) ? easeOutCubic(progress(t, tHoverExportBtn, tHoverExportBtn + 0.12)) : 0.0
    let expDip = clickPressDip(t, at: tClickExportBtn)
    ctx.saveGState()
    if expDip > 0.01 {
        let sc = CGFloat(1.0 - 0.07 * expDip)
        ctx.translateBy(x: s1ExportBtnRect.midX, y: s1ExportBtnRect.midY); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -s1ExportBtnRect.midX, y: -s1ExportBtnRect.midY)
    }
    fillRoundedRect(ctx, s1ExportBtnRect, radius: 24, color: mixColor((31, 41, 55), (55, 65, 81), max(expHover * 0.4, expDip * 0.8)))
    drawDownloadIcon(ctx, cx: s1ExportBtnRect.minX + 28, cy: cy, color: rgba(255, 255, 255, 1.0))
    drawText(ctx, "Export", x: s1ExportBtnRect.minX + 48, centerY: cy, font: makeFont(18, weight: .semibold), color: rgba(255, 255, 255, 1.0))
    drawChevronDown(ctx, cx: s1ExportBtnRect.maxX - 24, cy: cy + 1, color: rgba(255, 255, 255, 0.9))
    ctx.restoreGState()

    // Export Dropdown (1:1 match to Image 3!)
    if t >= tClickExportBtn && t < tPPTTransEnd {
        let openP = springPop(progress(t, tClickExportBtn, tMenuOpenEnd))
        let alphaP = easeOutCubic(progress(t, tClickExportBtn, tClickExportBtn + 0.16))
        drawUnifiedOffscreenSheet(
            ctx, rect: expMenuRect, cornerRadius: 20,
            alpha: CGFloat(alphaP), scale: CGFloat(0.94 + 0.06 * min(1.02, openP)),
            anchor: CGPoint(x: expMenuRect.maxX - 48, y: expMenuRect.minY)
        ) { mCtx in
            mCtx.setFillColor(rgba(255, 255, 255, 1.0))
            mCtx.fill(expMenuRect)

            // Header: Resolution 1376x768 + 4:3 pill
            let hy = expMenuRect.minY + 32
            drawText(mCtx, "Resolution 1376×768", x: expMenuRect.minX + 24, centerY: hy, font: makeFont(17, weight: .medium), color: rgba(30, 41, 59, 1.0))
            let ratioPill = CGRect(x: expMenuRect.maxX - 76, y: hy - 14, width: 52, height: 28)
            fillRoundedRect(mCtx, ratioPill, radius: 8, color: rgba(241, 245, 249, 1.0))
            drawText(mCtx, "4:3", x: ratioPill.midX, centerY: hy, font: makeFont(14.5, weight: .medium), color: rgba(71, 85, 105, 1.0), align: .center)

            mCtx.setFillColor(rgba(226, 232, 240, 1.0))
            mCtx.fill(CGRect(x: expMenuRect.minX, y: expMenuRect.minY + 60, width: expMenuRect.width, height: 1.0))

            let items: [(String, String?)] = [("PNG", nil), ("JPG", nil), ("PPTX", "150"), ("SVG", "150")]
            let pHov = (t >= tHoverPPTX && t < tClickPPTX + 0.16) ? easeOutCubic(progress(t, tHoverPPTX, tHoverPPTX + 0.12)) : 0.0
            let pDip = clickPressDip(t, at: tClickPPTX)

            for (idx, (name, credit)) in items.enumerated() {
                let rowR = CGRect(x: expMenuRect.minX + 10, y: expMenuRect.minY + 68 + CGFloat(idx) * expMenuRowH, width: expMenuRect.width - 20, height: expMenuRowH - 4)
                if idx == 2 && (pHov > 0.01 || pDip > 0.01) {
                    fillRoundedRect(mCtx, rowR, radius: 12, color: mixColor((239, 246, 255), (219, 234, 254), pDip, alpha: CGFloat(max(pHov, pDip))))
                }
                let tCol = (idx == 2 && (pHov > 0.3 || pDip > 0.1)) ? rgba(37, 99, 235, 1.0) : rgba(30, 41, 59, 1.0)
                drawText(mCtx, name, x: rowR.minX + 16, centerY: rowR.midY, font: makeFont(18, weight: (idx == 2 && pHov > 0.3) ? .semibold : .regular), color: tCol)
                if let cr = credit {
                    let gold = rgba(245, 158, 11, 1.0)
                    drawFilledSparkle(mCtx, cx: rowR.maxX - 58, cy: rowR.midY, r: 6.5, color: gold)
                    drawText(mCtx, cr, x: rowR.maxX - 14, centerY: rowR.midY, font: makeFont(16.5, weight: .semibold), color: gold, align: .right)
                }
            }

            let div2Y = expMenuRect.minY + 74 + 4 * expMenuRowH
            mCtx.setFillColor(rgba(226, 232, 240, 1.0))
            mCtx.fill(CGRect(x: expMenuRect.minX, y: div2Y, width: expMenuRect.width, height: 1.0))

            let cbRect = CGRect(x: expMenuRect.minX + 24, y: div2Y + 32, width: 22, height: 22)
            fillRoundedRect(mCtx, cbRect, radius: 5, color: rgba(255, 255, 255, 1.0))
            strokeRoundedRect(mCtx, cbRect, radius: 5, color: rgba(100, 116, 139, 1.0), lineWidth: 1.5)
            drawText(mCtx, "Include authorization certificate", x: cbRect.maxX + 14, centerY: div2Y + 32, font: makeFont(16, weight: .regular), color: rgba(51, 65, 85, 1.0))
            drawText(mCtx, "with this export", x: cbRect.maxX + 14, centerY: div2Y + 56, font: makeFont(16, weight: .regular), color: rgba(51, 65, 85, 1.0))
            let qC = CGPoint(x: expMenuRect.maxX - 30, y: div2Y + 44)
            strokeRoundedRect(mCtx, CGRect(x: qC.x - 10, y: qC.y - 10, width: 20, height: 20), radius: 10, color: rgba(100, 116, 139, 1.0), lineWidth: 1.5)
            drawText(mCtx, "?", x: qC.x, centerY: qC.y + 0.5, font: makeFont(13, weight: .semibold), color: rgba(100, 116, 139, 1.0), align: .center)
        }
    }
}

// ============================================================================
// Scene 2+: Clean, Simplified macOS PowerPoint Window (Unified Offscreen Layer!)
// ============================================================================

func drawPowerPointWindow(_ ctx: CGContext, t: Double) {
    guard t >= tPPTTransStart else { return }
    let p = easeOutQuart(progress(t, tPPTTransStart, tPPTTransEnd))
    guard p > 0.01 else { return }

    let offX = lerpCG(-54, 0, p)
    let sc = CGFloat(0.95 + 0.05 * p)

    drawUnifiedOffscreenSheet(
        ctx, rect: pptWinRect, cornerRadius: 16,
        alpha: CGFloat(p), scale: sc,
        anchor: CGPoint(x: pptWinRect.midX, y: pptWinRect.midY),
        offsetX: offX,
        shadowBlur: 44, shadowOffsetY: 16, shadowAlpha: 0.22
    ) { wCtx in
        // Base window light gray workspace
        wCtx.setFillColor(rgba(243, 244, 246, 1.0))
        wCtx.fill(pptWinRect)

        // 1. Top Title Bar (y: 0..42 inside window)
        let tbR = CGRect(x: pptWinRect.minX, y: pptWinRect.minY, width: pptWinRect.width, height: 44)
        wCtx.setFillColor(rgba(255, 255, 255, 1.0)); wCtx.fill(tbR)

        // macOS traffic lights
        let tlCols = [rgba(255, 95, 86), rgba(255, 189, 46), rgba(39, 201, 63)]
        for (i, c) in tlCols.enumerated() {
            wCtx.setFillColor(c)
            wCtx.fillEllipse(in: CGRect(x: tbR.minX + 18 + CGFloat(i) * 20, y: tbR.midY - 6, width: 12, height: 12))
        }

        // PowerPoint orange "P" badge + clean document filename
        let pBadge = CGRect(x: tbR.midX - 246, y: tbR.midY - 10, width: 20, height: 20)
        fillRoundedRect(wCtx, pBadge, radius: 5, color: rgba(209, 68, 36, 1.0))
        drawText(wCtx, "P", x: pBadge.midX, centerY: pBadge.midY, font: makeFont(12, weight: .bold), color: rgba(255, 255, 255, 1.0), align: .center)
        drawText(wCtx, "CD8_T_Cell_Differentiation.pptx", x: pBadge.maxX + 10, centerY: tbR.midY, font: makeFont(14, weight: .semibold), color: rgba(30, 41, 59, 1.0))
        drawText(wCtx, "—  Saved to my Mac", x: pBadge.maxX + 244, centerY: tbR.midY, font: makeFont(13.5, weight: .regular), color: rgba(148, 163, 184, 1.0))

        // Top-right PowerPoint Share pill
        let shareR = CGRect(x: tbR.maxX - 102, y: tbR.midY - 14, width: 82, height: 28)
        fillRoundedRect(wCtx, shareR, radius: 7, color: rgba(209, 68, 36, 1.0))
        drawText(wCtx, "Share", x: shareR.midX, centerY: shareR.midY, font: makeFont(13, weight: .semibold), color: rgba(255, 255, 255, 1.0), align: .center)

        // 2. Simplified Ribbon Tabs (y: 44..78)
        let tabR = CGRect(x: pptWinRect.minX, y: tbR.maxY, width: pptWinRect.width, height: 34)
        wCtx.setFillColor(rgba(255, 255, 255, 1.0)); wCtx.fill(tabR)
        let rTabs = ["Home", "Insert", "Draw", "Design", "Transitions", "Animations", "Slide Show", "Shape Format"]
        var rx = tabR.minX + 24
        for (i, name) in rTabs.enumerated() {
            let isHome = (i == 0)
            let isFormat = (i == 7)
            let col = isHome ? rgba(209, 68, 36, 1.0) : (isFormat ? rgba(194, 65, 12, 0.9) : rgba(71, 85, 105, 1.0))
            drawText(wCtx, name, x: rx, centerY: tabR.midY, font: makeFont(13.5, weight: isHome ? .semibold : .medium), color: col)
            if isHome {
                wCtx.setFillColor(rgba(209, 68, 36, 1.0))
                wCtx.fill(CGRect(x: rx, y: tabR.maxY - 2.5, width: 40, height: 2.5))
            }
            rx += CGFloat(name.count * 8 + 28)
        }

        // 3. Clean Simplified Ribbon Toolbar Strip (y: 78..136)
        let ribR = CGRect(x: pptWinRect.minX, y: tabR.maxY, width: pptWinRect.width, height: 58)
        wCtx.setFillColor(rgba(252, 252, 253, 1.0)); wCtx.fill(ribR)
        wCtx.setFillColor(rgba(226, 232, 240, 1.0))
        wCtx.fill(CGRect(x: ribR.minX, y: ribR.minY, width: ribR.width, height: 1.0))
        wCtx.fill(CGRect(x: ribR.minX, y: ribR.maxY - 1, width: ribR.width, height: 1.0))

        let rcy = ribR.midY
        // Compact, minimalist PPT controls (Font family, Font size, B/I/U, Shapes, Text Box, Arrange)
        let fontPill = CGRect(x: ribR.minX + 24, y: rcy - 15, width: 146, height: 30)
        fillRoundedRect(wCtx, fontPill, radius: 6, color: rgba(255, 255, 255, 1.0))
        strokeRoundedRect(wCtx, fontPill, radius: 6, color: rgba(203, 213, 225, 1.0), lineWidth: 1.0)
        drawText(wCtx, "Arial", x: fontPill.minX + 10, centerY: rcy, font: makeFont(13.5, weight: .regular), color: rgba(30, 41, 59, 1.0))
        drawChevronDown(wCtx, cx: fontPill.maxX - 14, cy: rcy + 1, size: 7.5, color: rgba(100, 116, 139, 1.0))

        let sizePill = CGRect(x: fontPill.maxX + 8, y: rcy - 15, width: 58, height: 30)
        fillRoundedRect(wCtx, sizePill, radius: 6, color: rgba(255, 255, 255, 1.0))
        strokeRoundedRect(wCtx, sizePill, radius: 6, color: rgba(203, 213, 225, 1.0), lineWidth: 1.0)
        drawText(wCtx, "18", x: sizePill.minX + 10, centerY: rcy, font: makeFont(13.5, weight: .regular), color: rgba(30, 41, 59, 1.0))
        drawChevronDown(wCtx, cx: sizePill.maxX - 12, cy: rcy + 1, size: 7.5, color: rgba(100, 116, 139, 1.0))

        let fmtBtns = ["B", "I", "U", "A"]
        for (i, ch) in fmtBtns.enumerated() {
            let bx = sizePill.maxX + 26 + CGFloat(i) * 32
            drawText(wCtx, ch, x: bx, centerY: rcy, font: makeFont(15, weight: i == 0 ? .bold : .medium), color: rgba(51, 65, 85, 1.0), align: .center)
        }
        wCtx.setFillColor(rgba(226, 232, 240, 1.0)); wCtx.fill(CGRect(x: sizePill.maxX + 150, y: rcy - 14, width: 1.0, height: 28))

        let quickTools = ["Picture", "Shapes", "Text Box", "Arrange", "Quick Styles"]
        var qx = sizePill.maxX + 174
        for tool in quickTools {
            let tw = CGFloat(tool.count * 8 + 26)
            let qr = CGRect(x: qx, y: rcy - 15, width: tw, height: 30)
            fillRoundedRect(wCtx, qr, radius: 6, color: rgba(248, 250, 252, 1.0))
            strokeRoundedRect(wCtx, qr, radius: 6, color: rgba(226, 232, 240, 1.0), lineWidth: 1.0)
            drawText(wCtx, tool, x: qr.midX, centerY: rcy, font: makeFont(13, weight: .medium), color: rgba(51, 65, 85, 1.0), align: .center)
            qx += tw + 10
        }

        // 4. Left Slide Thumbnail Rail
        let railR = CGRect(x: pptWinRect.minX, y: ribR.maxY, width: pptRailW, height: pptWinRect.height - pptTopChromeH)
        wCtx.setFillColor(rgba(249, 250, 251, 1.0)); wCtx.fill(railR)
        wCtx.setFillColor(rgba(226, 232, 240, 1.0)); wCtx.fill(CGRect(x: railR.maxX - 1, y: railR.minY, width: 1.0, height: railR.height))

        drawText(wCtx, "1", x: railR.minX + 18, centerY: railR.minY + 34, font: makeFont(13, weight: .semibold), color: rgba(209, 68, 36, 1.0))
        let thumbR = CGRect(x: railR.minX + 34, y: railR.minY + 22, width: 180, height: 102)
        fillShadowedRoundedRect(wCtx, thumbR, radius: 5, fill: rgba(255, 255, 255, 1.0), border: rgba(209, 68, 36, 1.0), borderWidth: 2.2, shadowColor: rgba(15, 23, 42, 0.08), shadowBlur: 8, shadowOffsetY: 2)
        let tInner = thumbR.insetBy(dx: 24, dy: 5)
        drawImageFlipped(wCtx, illustImg, in: tInner)

        // 5. Centered 16:9 White Slide Card
        fillShadowedRoundedRect(wCtx, slideRect, radius: 3, fill: rgba(255, 255, 255, 1.0), border: rgba(226, 232, 240, 1.0), borderWidth: 1.0, shadowColor: rgba(15, 23, 42, 0.10), shadowBlur: 24, shadowOffsetY: 8)

        // Draw Base Editable Illustration + Live Cutout Layers!
        wCtx.saveGState()
        wCtx.clip(to: slideRect)
        drawImageFlipped(wCtx, illustImg, in: slideFigRect)

        let cOff = cellDragOffset(t)
        let tOff = textDragOffset(t)

        // Mask & draw live-dragged Apoptotic cell layer
        if t >= tClickCellDown && t < tClickTextDown {
            wCtx.setFillColor(rgba(255, 255, 255, 1.0))
            wCtx.fill(slideCellRect)
            drawImageFlipped(wCtx, cellCropImg, in: slideCellRect.offsetBy(dx: cOff.x, dy: cOff.y))
        }

        // Mask & draw live-dragged "Antigen clearance" text box layer
        if t >= tClickTextDown {
            wCtx.setFillColor(rgba(255, 255, 255, 1.0))
            wCtx.fill(slideTextRect)
            drawImageFlipped(wCtx, textCropImg, in: slideTextRect.offsetBy(dx: tOff.x, dy: tOff.y))
        }
        wCtx.restoreGState()

        // PowerPoint Selection Chrome for Apoptotic Cell
        if t >= tClickCellDown && t < tClickTextDown {
            let selIn = easeOutCubic(progress(t, tClickCellDown, tClickCellDown + 0.14))
            let selOut = t >= tCellDragBackEnd + 0.06 ? (1.0 - easeOutCubic(progress(t, tCellDragBackEnd + 0.06, tClickTextDown))) : 1.0
            let box = slideCellRect.offsetBy(dx: cOff.x, dy: cOff.y).insetBy(dx: -4, dy: -4)
            drawPPTSelectionBox(wCtx, rect: box, alpha: CGFloat(selIn * selOut), isTextBox: false)
        }

        // PowerPoint Selection Chrome + Smart Alignment Guides + Left/Top Coordinate HUD for "Antigen clearance"!
        if t >= tClickTextDown {
            let selIn = easeOutCubic(progress(t, tClickTextDown, tClickTextDown + 0.14))
            let movedBox = slideTextRect.offsetBy(dx: tOff.x, dy: tOff.y).insetBy(dx: -8, dy: -5)

            // Authentic PowerPoint Orange Dashed Smart Guides while dragging/snapping!
            let guideP = (t >= tClickTextDown + 0.25 && t <= tTextDragEnd + 0.45)
                ? min(easeOutCubic(progress(t, tClickTextDown + 0.25, tClickTextDown + 0.45)),
                      1.0 - easeOutCubic(progress(t, tTextDragEnd + 0.15, tTextDragEnd + 0.45)))
                : 0.0
            if guideP > 0.01 {
                wCtx.saveGState()
                wCtx.setStrokeColor(rgba(234, 88, 12, CGFloat(0.65 * guideP)))
                wCtx.setLineWidth(1.3)
                wCtx.setLineDash(phase: 0, lengths: [5, 4])
                // Vertical center guide snapping to Target Cell / T_eff midpoint
                wCtx.move(to: CGPoint(x: movedBox.midX, y: slideRect.minY + 12))
                wCtx.addLine(to: CGPoint(x: movedBox.midX, y: slideRect.maxY - 12))
                // Horizontal top alignment guide
                wCtx.move(to: CGPoint(x: slideRect.minX + 20, y: movedBox.minY))
                wCtx.addLine(to: CGPoint(x: slideRect.maxX - 20, y: movedBox.minY))
                wCtx.strokePath()
                wCtx.restoreGState()
            }

            drawPPTSelectionBox(wCtx, rect: movedBox, alpha: CGFloat(selIn), isTextBox: true)

            // Live macOS PowerPoint Coordinate Tooltip ("Left: xx.x cm / Top: x.x cm" — exact PPT编辑v1.mp4 detail!)
            let hudP = (t >= tClickTextDown + 0.12 && t <= tTextDragEnd + 0.35)
                ? min(easeOutCubic(progress(t, tClickTextDown + 0.12, tClickTextDown + 0.28)),
                      1.0 - easeOutCubic(progress(t, tTextDragEnd + 0.08, tTextDragEnd + 0.35)))
                : 0.0
            if hudP > 0.01 {
                let leftCM = 20.6 + Double(tOff.x) * 0.042
                let topCM  = 1.9 + Double(tOff.y) * 0.042
                let hudR = CGRect(x: movedBox.maxX + 14, y: movedBox.maxY + 8, width: 132, height: 48)
                wCtx.saveGState()
                wCtx.setAlpha(CGFloat(hudP))
                fillShadowedRoundedRect(wCtx, hudR, radius: 7, fill: rgba(255, 255, 255, 0.96), border: rgba(203, 213, 225, 1.0), borderWidth: 1.0, shadowColor: rgba(15, 23, 42, 0.14), shadowBlur: 12, shadowOffsetY: 4)
                drawText(wCtx, String(format: "Left: %.2f cm", leftCM), x: hudR.minX + 12, centerY: hudR.minY + 16, font: makeMonoFont(12, weight: .medium), color: rgba(30, 41, 59, 1.0))
                drawText(wCtx, String(format: "Top:  %.2f cm", topCM), x: hudR.minX + 12, centerY: hudR.minY + 34, font: makeMonoFont(12, weight: .medium), color: rgba(30, 41, 59, 1.0))
                wCtx.restoreGState()
            }
        }

        // Bottom minimal status bar
        let stR = CGRect(x: pptWinRect.minX, y: pptWinRect.maxY - 28, width: pptWinRect.width, height: 28)
        wCtx.setFillColor(rgba(255, 255, 255, 1.0)); wCtx.fill(stR)
        wCtx.setFillColor(rgba(226, 232, 240, 1.0)); wCtx.fill(CGRect(x: stR.minX, y: stR.minY, width: stR.width, height: 1.0))
        drawText(wCtx, "Slide 1 of 1   ·   Editable Vector Shapes & Text", x: stR.minX + 18, centerY: stR.midY, font: makeFont(12, weight: .regular), color: rgba(100, 116, 139, 1.0))
        drawText(wCtx, "100%", x: stR.maxX - 24, centerY: stR.midY, font: makeFont(12, weight: .medium), color: rgba(100, 116, 139, 1.0), align: .right)
    }
}

// ============================================================================
// Cursor Choreography
// ============================================================================

func cursorState(at t: Double) -> (CGPoint, CGFloat, CGFloat) {
    let pStart   = CGPoint(x: 960, y: 480)
    let pExport  = CGPoint(x: s1ExportBtnRect.midX, y: s1ExportBtnRect.midY)
    let pPPTX    = pptxOptCenter
    let pCell    = CGPoint(x: slideCellRect.midX + 4, y: slideCellRect.midY + 4)
    let pText    = CGPoint(x: slideTextRect.midX + 6, y: slideTextRect.midY + 2)

    let pos: CGPoint
    if t < 0.18 {
        pos = pStart
    } else if t < tClickExportBtn {
        let u = easeInOutCubic(progress(t, 0.18, tClickExportBtn - 0.04))
        pos = quadBezier(pStart, CGPoint(x: 1260, y: 220), pExport, u)
    } else if t < tMenuOpenEnd {
        pos = pExport
    } else if t < tClickPPTX {
        let u = easeInOutCubic(progress(t, tMenuOpenEnd, tClickPPTX - 0.04))
        pos = quadBezier(pExport, CGPoint(x: pExport.x - 45, y: 230), pPPTX, u)
    } else if t < tPPTTransEnd {
        pos = pPPTX
    } else if t < tClickCellDown {
        let u = easeInOutCubic(progress(t, tPPTTransEnd, tClickCellDown - 0.04))
        pos = quadBezier(pPPTX, CGPoint(x: 1460, y: 310), pCell, u)
    } else if t < tCellDragBackEnd + 0.06 {
        let off = cellDragOffset(t)
        pos = CGPoint(x: pCell.x + off.x, y: pCell.y + off.y)
    } else if t < tClickTextDown {
        let u = easeInOutCubic(progress(t, tCellDragBackEnd + 0.08, tClickTextDown - 0.04))
        pos = quadBezier(pCell, CGPoint(x: 1460, y: 260), pText, u)
    } else if t < tTextDragEnd + 0.10 {
        let off = textDragOffset(t)
        pos = CGPoint(x: pText.x + off.x, y: pText.y + off.y)
    } else {
        let endPt = CGPoint(x: pText.x - 54, y: pText.y - 10)
        let u = easeOutQuart(progress(t, tTextDragEnd + 0.10, tTextDragEnd + 0.65))
        pos = quadBezier(endPt, CGPoint(x: endPt.x + 50, y: endPt.y + 40), CGPoint(x: endPt.x + 90, y: endPt.y + 80), u)
    }

    var scale: CGFloat = 1.0
    for ct in [tClickExportBtn, tClickPPTX] {
        let dip = clickPressDip(t, at: ct)
        if dip > 0.0 { scale = min(scale, CGFloat(1.0 - 0.16 * dip)) }
    }
    if t >= tClickCellDown && t <= tCellDragBackEnd {
        let gIn = easeOutCubic(progress(t, tClickCellDown, tClickCellDown + 0.08))
        let gOut = 1.0 - easeOutCubic(progress(t, tCellDragBackEnd - 0.06, tCellDragBackEnd + 0.04))
        scale = min(scale, CGFloat(1.0 - 0.10 * min(gIn, gOut)))
    }
    if t >= tClickTextDown && t <= tTextDragEnd {
        let gIn = easeOutCubic(progress(t, tClickTextDown, tClickTextDown + 0.08))
        let gOut = 1.0 - easeOutCubic(progress(t, tTextDragEnd - 0.06, tTextDragEnd + 0.04))
        scale = min(scale, CGFloat(1.0 - 0.10 * min(gIn, gOut)))
    }

    let alpha: CGFloat = t < 0.18 ? CGFloat(easeOutCubic(t / 0.18)) : (t > 7.15 ? CGFloat(1.0 - easeOutCubic(progress(t, 7.15, 7.60))) : 1.0)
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

    // Scene 1 underneath gently pushes back as PowerPoint window glides in
    let pushP = easeOutQuart(progress(t, tPPTTransStart, tPPTTransEnd))
    if pushP < 0.999 {
        ctx.saveGState()
        let sc = CGFloat(1.0 - 0.025 * pushP)
        ctx.translateBy(x: CGFloat(W)/2.0, y: CGFloat(H)/2.0); ctx.scaleBy(x: sc, y: sc); ctx.translateBy(x: -CGFloat(W)/2.0, y: -CGFloat(H)/2.0)
        drawScene1FigureLabs(ctx, t: t)
        ctx.restoreGState()
    }

    // Scene 2+: Clean macOS PowerPoint Window
    drawPowerPointWindow(ctx, t: t)

    // Ripples & Cursor
    drawRipple(ctx, at: CGPoint(x: s1ExportBtnRect.midX, y: s1ExportBtnRect.midY), clickTime: tClickExportBtn, t: t, color: (96, 165, 250))
    drawRipple(ctx, at: pptxOptCenter, clickTime: tClickPPTX, t: t, color: (37, 99, 235))
    drawRipple(ctx, at: CGPoint(x: slideCellRect.midX + 4, y: slideCellRect.midY + 4), clickTime: tClickCellDown, t: t, color: (209, 68, 36))
    drawRipple(ctx, at: CGPoint(x: slideTextRect.midX + 6, y: slideTextRect.midY + 2), clickTime: tClickTextDown, t: t, color: (209, 68, 36))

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
    let sampleTimes: [Double] = [0.20, 1.75, 2.45, 3.05, 4.15, 5.55, 6.25, 7.40]
    var imgs: [CGImage] = []

    for st in sampleTimes {
        let fIdx = min(TOTAL_FRAMES - 1, max(0, Int(round(st * Double(FPS)))))
        let ctx = createBitmapContext(width: W, height: H)
        renderFrame(ctx, frameIndex: fIdx)
        let cg = ctx.makeImage()!
        savePNG(cg, to: String(format: "%@/pptx_%.2fs.png", previewDir, st))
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
    savePNG(sheetCtx.makeImage()!, to: "\(previewDir)/contact_sheet_pptx.png")
    print("Preview generated: \(previewDir)/contact_sheet_pptx.png")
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
