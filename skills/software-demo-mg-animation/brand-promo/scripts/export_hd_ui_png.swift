import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mcp-promo"
let agentsDir = "\(baseDir)/assets/agents"
let outPath = "/Users/f/Desktop/Use-it-in-your-Agent-HD.png"

func loadImage(_ path: String) -> CGImage {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load \(path)")
    }
    return img
}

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

func drawImageTL(_ ctx: CGContext, _ img: CGImage, in rect: CGRect) {
    ctx.saveGState()
    ctx.interpolationQuality = .high
    ctx.translateBy(x: rect.minX, y: rect.minY + rect.height)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func measureText(_ text: String, font: CTFont, tracking: CGFloat = 0) -> CGFloat {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
    return CGFloat(CTLineGetTypographicBounds(line, &asc, &desc, &lead))
}

func drawText(_ ctx: CGContext, _ text: String, x: CGFloat, centerY: CGFloat, font: CTFont, color: CGColor, tracking: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
    _ = CTLineGetTypographicBounds(line, &asc, &desc, &lead)
    let baselineY = centerY + (asc - desc) * 0.5
    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = CGPoint(x: x, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

let imgOpenAI = loadImage("\(agentsDir)/openai.svg.png")
let imgClaude = loadImage("\(agentsDir)/claude.svg.png")

// 4x Retina resolution around the exact 512x88 pill (with generous padding for soft drop shadow)
let scale: CGFloat = 4.0
let padX: CGFloat = 40.0
let padY: CGFloat = 34.0
let pillW: CGFloat = 512.0
let pillH: CGFloat = 88.0

let logicalW = pillW + padX * 2
let logicalH = pillH + padY * 2
let pxW = Int(logicalW * scale)
let pxH = Int(logicalH * scale)

let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(
    data: nil,
    width: pxW,
    height: pxH,
    bitsPerComponent: 8,
    bytesPerRow: pxW * 4,
    space: cs,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

// Clear transparent canvas
ctx.clear(CGRect(x: 0, y: 0, width: pxW, height: pxH))

// Top-left logical coordinate system scaled 4x
ctx.translateBy(x: 0, y: CGFloat(pxH))
ctx.scaleBy(x: scale, y: -scale)

let boxRect = CGRect(x: padX, y: padY, width: pillW, height: pillH)
let cardPath = roundedRectPath(boxRect, radius: pillH * 0.5)

// Soft studio elevation shadow + pure white fill
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: rgba(15, 23, 42, 0.085))
ctx.addPath(cardPath)
ctx.setFillColor(hex(0xFFFFFF))
ctx.fillPath()
ctx.restoreGState()

// Crisp hairline border matching the video pill
ctx.addPath(cardPath)
ctx.setStrokeColor(hex(0xCBD5E1, alpha: 0.92))
ctx.setLineWidth(1.75)
ctx.strokePath()

// Centered interior layout: "Use it in your Agent" + Official OpenAI + Official Claude
let font = CTFontCreateWithName("HelveticaNeue" as CFString, 27.5, nil)
let labelText = "Use it in your Agent"
let labelW = measureText(labelText, font: font, tracking: -0.3)
let iconSz: CGFloat = 35.0
let gap1: CGFloat = 22.0
let gap2: CGFloat = 14.0
let totalContentW = labelW + gap1 + iconSz + gap2 + iconSz
let startX = boxRect.midX - totalContentW * 0.5
let cy = boxRect.midY

drawText(ctx, labelText, x: startX, centerY: cy + 0.5, font: font, color: hex(0x18181B), tracking: -0.3)

let ic1X = startX + labelW + gap1
drawImageTL(ctx, imgOpenAI, in: CGRect(x: ic1X, y: cy - iconSz * 0.5, width: iconSz, height: iconSz))

let ic2X = ic1X + iconSz + gap2
drawImageTL(ctx, imgClaude, in: CGRect(x: ic2X, y: cy - iconSz * 0.5, width: iconSz, height: iconSz))

let outImg = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, outImg, nil)
CGImageDestinationFinalize(dest)
print("PNG OK: \(outPath) (\(pxW)x\(pxH))")
