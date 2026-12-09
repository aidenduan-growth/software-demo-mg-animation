import Foundation
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

// MARK: - Configuration
let W: Int = 1080
let H: Int = 1920
let FPS: Int = 60

let projectDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assetsDir = projectDir.appendingPathComponent("assets")
let previewDir = projectDir.appendingPathComponent("preview")
let outputDir = projectDir.appendingPathComponent("output")

let sourceVideoURL = assetsDir.appendingPathComponent("source.mov")
let logoURL = assetsDir.appendingPathComponent("logo.png")

// Warm Editorial Paper Palette (Nature / Gallery aesthetic, harmonized with golden T-cell & plum tumor)
let bgTop           = CGColor(red: 0.969, green: 0.965, blue: 0.949, alpha: 1.0) // #F7F6F2 warm alabaster
let bgBottom        = CGColor(red: 0.937, green: 0.925, blue: 0.902, alpha: 1.0) // #EFECE6 soft stone
let bgMidLower      = CGColor(red: 0.949, green: 0.941, blue: 0.921, alpha: 1.0)
let bgMidLowerClear = CGColor(red: 0.949, green: 0.941, blue: 0.921, alpha: 0.0)
let bgBottomFade    = CGColor(red: 0.941, green: 0.930, blue: 0.908, alpha: 1.0)
let bgBottomClear   = CGColor(red: 0.941, green: 0.930, blue: 0.908, alpha: 0.0)

let accentBronze    = CGColor(red: 0.604, green: 0.416, blue: 0.180, alpha: 1.0) // #9A6A2E burnished bronze
let accentGold      = CGColor(red: 0.776, green: 0.584, blue: 0.325, alpha: 1.0) // #C69553 warm gold
let inkPrimary      = CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 1.0) // #181A1F deep ink
let inkBody         = CGColor(red: 0.278, green: 0.298, blue: 0.341, alpha: 1.0) // #474C57 slate body
let frameStroke     = CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 0.10)
let dividerHair     = CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 0.11)

// MARK: - Localization
enum Lang: String {
    case en = "en"
    case zhTW = "zh-TW"
    case ko = "ko"
}

enum PromptLineStyle {
    case header
    case timestamp
    case body
    case spacer
}

struct PromptLine {
    let text: String
    let style: PromptLineStyle
}

struct LocalizedSpec {
    let lang: Lang
    let fileSuffix: String
    let refHeading: String
    let promptHeading: String
    let headingFont: CTFont
    let promptHeaderFont: CTFont
    let promptTimeFont: CTFont
    let promptBodyFont: CTFont
    let lineSpacing: CGFloat
    let spacerHeight: CGFloat
    let headerKern: CGFloat
    let lines: [PromptLine]
}

func makeFont(_ name: String, size: CGFloat) -> CTFont {
    return CTFontCreateWithName(name as CFString, size, nil)
}

func specFor(lang: Lang) -> LocalizedSpec {
    switch lang {
    case .en:
        return LocalizedSpec(
            lang: .en,
            fileSuffix: "",
            refHeading: "Reference",
            promptHeading: "Prompt",
            headingFont: makeFont("HelveticaNeue-Medium", size: 33),
            promptHeaderFont: makeFont("HelveticaNeue-Medium", size: 21),
            promptTimeFont: makeFont("HelveticaNeue-Medium", size: 21),
            promptBodyFont: makeFont("HelveticaNeue", size: 22),
            lineSpacing: 35,
            spacerHeight: 22,
            headerKern: 1.4,
            lines: [
                PromptLine(text: "STYLE", style: .header),
                PromptLine(text: "3D biomedical scientific animation,", style: .body),
                PromptLine(text: "volumetric subsurface scattering,", style: .body),
                PromptLine(text: "photorealistic lipid membrane and", style: .body),
                PromptLine(text: "microvilli surface topology.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "MECHANISM", style: .header),
                PromptLine(text: "CD8+ cytotoxic T lymphocyte targeting", style: .body),
                PromptLine(text: "a solid tumor cluster: recognition,", style: .body),
                PromptLine(text: "immunological synapse, exocytosis,", style: .body),
                PromptLine(text: "and caspase-mediated apoptotic lysis.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:00 – 00:03", style: .timestamp),
                PromptLine(text: "A luminous golden CD8+ T cell migrates", style: .body),
                PromptLine(text: "through fibrous extracellular matrix", style: .body),
                PromptLine(text: "toward a dense cluster of purple", style: .body),
                PromptLine(text: "carcinoma cells, scanning MHC-I.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:03 – 00:06", style: .timestamp),
                PromptLine(text: "Effector–target docking establishes", style: .body),
                PromptLine(text: "a polarized immunological synapse.", style: .body),
                PromptLine(text: "Perforin and granzyme B granules", style: .body),
                PromptLine(text: "polarize and release at the interface.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:06 – 00:09", style: .timestamp),
                PromptLine(text: "The target carcinoma cell undergoes", style: .body),
                PromptLine(text: "rapid membrane blebbing and structural", style: .body),
                PromptLine(text: "collapse, while the effector T cell", style: .body),
                PromptLine(text: "remains intact for serial killing.", style: .body),
            ]
        )

    case .zhTW:
        return LocalizedSpec(
            lang: .zhTW,
            fileSuffix: "_zh-TW",
            refHeading: "參考圖像",
            promptHeading: "提示詞",
            headingFont: makeFont("PingFangTC-Medium", size: 32),
            promptHeaderFont: makeFont("PingFangTC-Semibold", size: 22),
            promptTimeFont: makeFont("HelveticaNeue-Medium", size: 21),
            promptBodyFont: makeFont("PingFangTC-Regular", size: 22),
            lineSpacing: 38,
            spacerHeight: 24,
            headerKern: 0.8,
            lines: [
                PromptLine(text: "視覺風格", style: .header),
                PromptLine(text: "3D 生物醫學科研動畫，體積次表面散射，", style: .body),
                PromptLine(text: "擬真呈現細胞脂質雙層膜結構，以及微絨毛", style: .body),
                PromptLine(text: "表面的細微拓撲質感。", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "作用機制", style: .header),
                PromptLine(text: "CD8+ 毒殺型 T 細胞鎖定實體腫瘤細胞團：", style: .body),
                PromptLine(text: "涵蓋抗原辨識、免疫突觸形成、胞吐作用，", style: .body),
                PromptLine(text: "以及凋亡蛋白酶介導的細胞凋亡裂解。", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:00 – 00:03", style: .timestamp),
                PromptLine(text: "散發金光的 CD8+ T 細胞穿越纖維狀細胞外", style: .body),
                PromptLine(text: "基質，朝向緻密的紫色癌細胞團遷移，並主", style: .body),
                PromptLine(text: "動掃描細胞表面的 MHC-I 分子。", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:03 – 00:06", style: .timestamp),
                PromptLine(text: "效應細胞與目標細胞穩定結合，建立極化的", style: .body),
                PromptLine(text: "免疫突觸；穿孔素與顆粒酶 B 顆粒向接觸", style: .body),
                PromptLine(text: "介面極化並瞬間釋放。", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:06 – 00:09", style: .timestamp),
                PromptLine(text: "目標癌細胞迅速發生細胞膜起泡與結構崩解，", style: .body),
                PromptLine(text: "而效應 T 細胞則保持結構完整，準備執行", style: .body),
                PromptLine(text: "下一輪連續毒殺。", style: .body),
            ]
        )

    case .ko:
        return LocalizedSpec(
            lang: .ko,
            fileSuffix: "_ko",
            refHeading: "참고 이미지",
            promptHeading: "프롬프트",
            headingFont: makeFont("AppleSDGothicNeo-SemiBold", size: 32),
            promptHeaderFont: makeFont("AppleSDGothicNeo-SemiBold", size: 22),
            promptTimeFont: makeFont("HelveticaNeue-Medium", size: 21),
            promptBodyFont: makeFont("AppleSDGothicNeo-Regular", size: 22),
            lineSpacing: 37,
            spacerHeight: 23,
            headerKern: 0.4,
            lines: [
                PromptLine(text: "스타일", style: .header),
                PromptLine(text: "3D 바이오메디컬 과학 애니메이션,", style: .body),
                PromptLine(text: "볼류메트릭 서브서피스 스캐터링,", style: .body),
                PromptLine(text: "사실적인 지질 이중층 세포막과", style: .body),
                PromptLine(text: "미세융모 표면 구조를 정밀 구현.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "작용 기전", style: .header),
                PromptLine(text: "고형 종양 세포군을 표적하는 CD8+", style: .body),
                PromptLine(text: "세포독성 T 림프구: 항원 인식, 면역", style: .body),
                PromptLine(text: "시냅스 형성, 세포외배출, 그리고", style: .body),
                PromptLine(text: "카스파제 매개 세포자멸사 용해.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:00 – 00:03", style: .timestamp),
                PromptLine(text: "황금빛 CD8+ T 세포가 섬유상 세포외", style: .body),
                PromptLine(text: "기질을 통과해 보라색 암세포 군집으로", style: .body),
                PromptLine(text: "이동하며 표면의 MHC-I을 탐색한다.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:03 – 00:06", style: .timestamp),
                PromptLine(text: "효과 세포와 표적 세포가 결합해 극성화된", style: .body),
                PromptLine(text: "면역 시냅스를 형성하고, 퍼포린과", style: .body),
                PromptLine(text: "그랜자임 B 과립이 계면으로 방출된다.", style: .body),
                PromptLine(text: "", style: .spacer),
                PromptLine(text: "00:06 – 00:09", style: .timestamp),
                PromptLine(text: "표적 암세포는 급격한 세포막 수포 형성과", style: .body),
                PromptLine(text: "구조 붕괴를 겪으며, 효과 T 세포는", style: .body),
                PromptLine(text: "연속 살상을 위해 온전한 상태를 유지한다.", style: .body),
            ]
        )
    }
}

// MARK: - Utilities
func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double {
    return min(max(x, lo), hi)
}

func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
}

func loadCGImage(url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

func savePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Cannot create PNG destination at \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

func drawLeftText(
    _ ctx: CGContext,
    text: String,
    x: CGFloat,
    centerY: CGFloat,
    font: CTFont,
    color: CGColor,
    kern: CGFloat = 0
) {
    var attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
        NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): color
    ]
    if kern != 0 {
        attrs[NSAttributedString.Key(rawValue: kCTKernAttributeName as String)] = kern
    }
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    let capH = CTFontGetCapHeight(font)
    let baselineY = centerY + capH / 2.0

    ctx.saveGState()
    ctx.translateBy(x: 0, y: baselineY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: x, y: 0)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawCenteredText(
    _ ctx: CGContext,
    text: String,
    centerX: CGFloat,
    centerY: CGFloat,
    font: CTFont,
    color: CGColor
) {
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
        NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): color
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    let bounds = CTLineGetBoundsWithOptions(line, [])
    let capH = CTFontGetCapHeight(font)
    let drawX = centerX - bounds.width / 2.0 - bounds.origin.x
    let baselineY = centerY + capH / 2.0

    ctx.saveGState()
    ctx.translateBy(x: 0, y: baselineY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: drawX, y: 0)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawImageTopDown(_ ctx: CGContext, image: CGImage, rect: CGRect, cornerRadius: CGFloat = 0) {
    ctx.saveGState()
    if cornerRadius > 0 {
        let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        ctx.addPath(path)
        ctx.clip()
    }
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func drawTintedLogo(_ ctx: CGContext, maskImage: CGImage, rect: CGRect, color: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.clip(to: CGRect(x: 0, y: 0, width: rect.width, height: rect.height), mask: maskImage)
    ctx.setFillColor(color)
    ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func extractFrame(asset: AVAsset, at seconds: Double) -> CGImage {
    let gen = AVAssetImageGenerator(asset: asset)
    gen.appliesPreferredTrackTransform = true
    gen.requestedTimeToleranceBefore = .zero
    gen.requestedTimeToleranceAfter = .zero
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    do {
        return try gen.copyCGImage(at: time, actualTime: nil)
    } catch {
        fatalError("Failed to extract frame at \(seconds)s: \(error)")
    }
}

// MARK: - Sequential Video Frame Streamer
class SequentialFrameReader {
    private let reader: AVAssetReader
    private let output: AVAssetReaderTrackOutput
    private var currentImage: CGImage?
    private var nextImage: CGImage?
    private var nextTime: Double = -1.0
    private var finished = false

    init(asset: AVAsset) {
        guard let track = asset.tracks(withMediaType: .video).first else {
            fatalError("No video track found in source video")
        }
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            fatalError("Failed to create AVAssetReader: \(error)")
        }
        let settings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.startReading()
        advance()
        currentImage = nextImage
        advance()
    }

    private func decode(_ sampleBuffer: CMSampleBuffer) -> (CGImage, Double)? {
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }
        let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let w = CVPixelBufferGetWidth(pb)
        let h = CVPixelBufferGetHeight(pb)
        let bpr = CVPixelBufferGetBytesPerRow(pb)
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        let cs = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let ctx = CGContext(data: base, width: w, height: h, bitsPerComponent: 8, bytesPerRow: bpr, space: cs, bitmapInfo: bitmapInfo),
              let img = ctx.makeImage() else { return nil }
        return (img, pts)
    }

    private func advance() {
        if finished { return }
        if let sb = output.copyNextSampleBuffer(), let (img, pts) = decode(sb) {
            nextImage = img
            nextTime = pts
        } else {
            finished = true
            nextImage = nil
        }
    }

    func frame(at t: Double) -> CGImage {
        while !finished, let nImg = nextImage, nextTime <= t + 0.001 {
            currentImage = nImg
            advance()
        }
        return currentImage!
    }
}

// MARK: - Scene Renderer
struct SceneAssets {
    let logo: CGImage
    let ref1: CGImage
    let ref2: CGImage
    let duration: Double
    let spec: LocalizedSpec
}

func renderFrame(
    into ctx: CGContext,
    t: Double,
    videoFrame: CGImage,
    assets: SceneAssets
) {
    let width = CGFloat(W)
    let height = CGFloat(H)
    let progress = clamp(t / assets.duration, 0.0, 1.0)
    let cs = CGColorSpaceCreateDeviceRGB()
    let spec = assets.spec

    // 1. Top-down flipped coordinate space
    ctx.saveGState()
    ctx.translateBy(x: 0, y: height)
    ctx.scaleBy(x: 1, y: -1)

    // Warm alabaster editorial gradient background
    let bgColors = [bgTop, bgBottom] as CFArray
    if let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: width / 2, y: 0),
            end: CGPoint(x: width / 2, y: height),
            options: []
        )
    }

    // Subtle warm radial studio highlight behind center
    ctx.saveGState()
    let studioGlow = [
        CGColor(red: 1.0, green: 0.995, blue: 0.985, alpha: 0.55),
        CGColor(red: 0.969, green: 0.965, blue: 0.949, alpha: 0.0)
    ] as CFArray
    if let sg = CGGradient(colorsSpace: cs, colors: studioGlow, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            sg,
            startCenter: CGPoint(x: width / 2, y: 580),
            startRadius: 60,
            endCenter: CGPoint(x: width / 2, y: 580),
            endRadius: 680,
            options: []
        )
    }
    ctx.restoreGState()

    // Vertical centering offset (+108px so top & bottom margins balance symmetrically)
    let shiftY: CGFloat = 108

    // 2. Top FigureLabs Brand Wordmark (deep editorial ink)
    let logoAspect = CGFloat(assets.logo.width) / CGFloat(assets.logo.height)
    let logoW: CGFloat = 336
    let logoH: CGFloat = logoW / logoAspect
    let logoRect = CGRect(
        x: (width - logoW) / 2.0,
        y: 120 + shiftY,
        width: logoW,
        height: logoH
    )
    drawTintedLogo(ctx, maskImage: assets.logo, rect: logoRect, color: inkPrimary)

    // 3. Main Video Frame with soft gallery drop shadow
    let videoRect = CGRect(x: 40, y: 248 + shiftY, width: 1000, height: 562)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14),
        blur: 36,
        color: CGColor(red: 0.14, green: 0.12, blue: 0.10, alpha: 0.18)
    )
    let vPath = CGPath(roundedRect: videoRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
    ctx.addPath(vPath)
    ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    drawImageTopDown(ctx, image: videoFrame, rect: videoRect, cornerRadius: 16)
    ctx.saveGState()
    ctx.addPath(vPath)
    ctx.setStrokeColor(frameStroke)
    ctx.setLineWidth(1.5)
    ctx.strokePath()
    ctx.restoreGState()

    // 4. Lower Two-Column Editorial Grid
    let leftX: CGFloat = 40
    let rightX: CGFloat = 556
    let headingY: CGFloat = 918 + shiftY

    drawLeftText(ctx, text: spec.refHeading, x: leftX, centerY: headingY, font: spec.headingFont, color: accentBronze)
    drawLeftText(ctx, text: spec.promptHeading, x: rightX, centerY: headingY, font: spec.headingFont, color: accentBronze)

    // Subtle editorial hairlines under headings
    ctx.setFillColor(dividerHair)
    ctx.fill(CGRect(x: leftX, y: headingY + 34, width: 468, height: 1))
    ctx.fill(CGRect(x: rightX, y: headingY + 34, width: 484, height: 1))

    // Left Column: Two clean reference thumbnails (flush with 468px column grid)
    let cardW: CGFloat = 468
    let cardH: CGFloat = 263
    let card1Y: CGFloat = 986 + shiftY
    let card2Y: CGFloat = 1289 + shiftY

    let phase2 = smoothstep(3.0, 3.8, t)
    let card1Active = 1.0 - phase2
    let card2Active = phase2

    func drawRefCard(
        image: CGImage,
        y: CGFloat,
        activeAmount: Double
    ) {
        let rect = CGRect(x: leftX, y: y, width: cardW, height: cardH)
        let p = CGPath(roundedRect: rect, cornerWidth: 12, cornerHeight: 12, transform: nil)

        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -8),
            blur: CGFloat(16.0 + 10.0 * activeAmount),
            color: CGColor(red: 0.16, green: 0.13, blue: 0.09, alpha: CGFloat(0.11 + 0.08 * activeAmount))
        )
        ctx.addPath(p)
        ctx.setFillColor(CGColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        drawImageTopDown(ctx, image: image, rect: rect, cornerRadius: 12)

        ctx.saveGState()
        ctx.addPath(p)
        let r = 0.094 + (0.65 - 0.094) * activeAmount
        let g = 0.102 + (0.45 - 0.102) * activeAmount
        let b = 0.122 + (0.20 - 0.122) * activeAmount
        let a = 0.12 + (0.85 - 0.12) * activeAmount
        ctx.setStrokeColor(CGColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a)))
        ctx.setLineWidth(activeAmount > 0.5 ? 2.5 : 1.25)
        ctx.strokePath()
        ctx.restoreGState()
    }

    drawRefCard(image: assets.ref1, y: card1Y, activeAmount: card1Active)
    drawRefCard(image: assets.ref2, y: card2Y, activeAmount: card2Active)

    // Right Column: Left-Aligned Scrolling Prompt Viewport
    let promptBox = CGRect(x: rightX, y: 974 + shiftY, width: 484, height: 646)

    var totalContentH: CGFloat = 0
    var lineYs: [CGFloat] = []
    for line in spec.lines {
        lineYs.append(totalContentH)
        totalContentH += (line.style == .spacer ? spec.spacerHeight : spec.lineSpacing)
    }

    let startOffset: CGFloat = 34
    let endOffset: CGFloat = min(startOffset, -(totalContentH - promptBox.height + 64))
    let scrollY = startOffset + (endOffset - startOffset) * CGFloat(progress)

    ctx.saveGState()
    ctx.clip(to: promptBox)

    for (idx, line) in spec.lines.enumerated() {
        if line.style == .spacer { continue }
        let y = promptBox.minY + scrollY + lineYs[idx]
        if y < promptBox.minY - 40 || y > promptBox.maxY + 40 { continue }

        switch line.style {
        case .header:
            drawLeftText(ctx, text: line.text, x: rightX, centerY: y, font: spec.promptHeaderFont, color: inkPrimary, kern: spec.headerKern)
        case .timestamp:
            drawLeftText(ctx, text: line.text, x: rightX, centerY: y, font: spec.promptTimeFont, color: accentBronze, kern: 0.6)
        case .body:
            drawLeftText(ctx, text: line.text, x: rightX, centerY: y, font: spec.promptBodyFont, color: inkBody)
        case .spacer:
            continue
        }
    }

    // Soft top & bottom fade masks matching the warm stone background gradient
    let topMaskColors = [bgMidLower, bgMidLowerClear] as CFArray
    if let topGrad = CGGradient(colorsSpace: cs, colors: topMaskColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            topGrad,
            start: CGPoint(x: promptBox.midX, y: promptBox.minY),
            end: CGPoint(x: promptBox.midX, y: promptBox.minY + 38),
            options: []
        )
    }
    let botMaskColors = [bgBottomClear, bgBottomFade] as CFArray
    if let botGrad = CGGradient(colorsSpace: cs, colors: botMaskColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            botGrad,
            start: CGPoint(x: promptBox.midX, y: promptBox.maxY - 84),
            end: CGPoint(x: promptBox.midX, y: promptBox.maxY),
            options: []
        )
    }
    ctx.restoreGState()

    // 5. Sleek Warm Bronze Progress Bar at Bottom Edge
    let barH: CGFloat = 6
    let barY: CGFloat = height - barH
    ctx.setFillColor(CGColor(red: 0.094, green: 0.102, blue: 0.122, alpha: 0.08))
    ctx.fill(CGRect(x: 0, y: barY, width: width, height: barH))

    let fillW = width * CGFloat(progress)
    if fillW > 0.5 {
        ctx.saveGState()
        ctx.clip(to: CGRect(x: 0, y: barY, width: fillW, height: barH))
        let barColors = [accentBronze, accentGold] as CFArray
        if let barGrad = CGGradient(colorsSpace: cs, colors: barColors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                barGrad,
                start: CGPoint(x: 0, y: barY),
                end: CGPoint(x: fillW, y: barY),
                options: []
            )
        }
        ctx.restoreGState()
    }

    ctx.restoreGState()
}

// MARK: - Preview Contact Sheet Mode
func runPreview(asset: AVAsset, sceneAssets: SceneAssets) {
    let times: [Double] = [0.0, 1.8, 3.6, 5.4, 7.2, max(0.0, sceneAssets.duration - 0.15)]
    let cs = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    var frames: [(Double, CGImage)] = []
    for (idx, t) in times.enumerated() {
        let vf = extractFrame(asset: asset, at: t)
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs, bitmapInfo: bitmapInfo) else {
            fatalError("Failed to create CGContext")
        }
        renderFrame(into: ctx, t: t, videoFrame: vf, assets: sceneAssets)
        let img = ctx.makeImage()!
        let frameURL = previewDir.appendingPathComponent("frame\(sceneAssets.spec.fileSuffix)_\(String(format: "%02d_%.1fs", idx + 1, t)).png")
        savePNG(img, to: frameURL)
        frames.append((t, img))
    }

    let cols = 3
    let rows = 2
    let thumbW = 360
    let thumbH = 640
    let pad = 20
    let sheetW = cols * thumbW + (cols + 1) * pad
    let sheetH = rows * thumbH + (rows + 1) * pad

    guard let sCtx = CGContext(data: nil, width: sheetW, height: sheetH, bitsPerComponent: 8, bytesPerRow: sheetW * 4, space: cs, bitmapInfo: bitmapInfo) else {
        fatalError("Failed to create contact sheet context")
    }
    sCtx.setFillColor(CGColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1.0))
    sCtx.fill(CGRect(x: 0, y: 0, width: sheetW, height: sheetH))

    sCtx.translateBy(x: 0, y: CGFloat(sheetH))
    sCtx.scaleBy(x: 1, y: -1)

    let badgeFont = makeFont("HelveticaNeue-Bold", size: 22)
    for (i, (t, img)) in frames.enumerated() {
        let c = i % cols
        let r = i / cols
        let x = CGFloat(pad + c * (thumbW + pad))
        let y = CGFloat(pad + r * (thumbH + pad))
        let rect = CGRect(x: x, y: y, width: CGFloat(thumbW), height: CGFloat(thumbH))
        drawImageTopDown(sCtx, image: img, rect: rect, cornerRadius: 8)

        let pill = CGRect(x: x + 12, y: y + 12, width: 92, height: 32)
        sCtx.setFillColor(CGColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 0.80))
        sCtx.addPath(CGPath(roundedRect: pill, cornerWidth: 8, cornerHeight: 8, transform: nil))
        sCtx.fillPath()
        drawCenteredText(sCtx, text: String(format: "%.1fs", t), centerX: pill.midX, centerY: pill.midY, font: badgeFont, color: CGColor(red: 0.96, green: 0.94, blue: 0.88, alpha: 1.0))
    }

    let sheetURL = previewDir.appendingPathComponent("contact_sheet\(sceneAssets.spec.fileSuffix).png")
    savePNG(sCtx.makeImage()!, to: sheetURL)
    print("Preview complete: \(sheetURL.path)")
}

// MARK: - Full Video Render + Audio Mux
func runFullRender(asset: AVAsset, sceneAssets: SceneAssets) {
    let suffix = sceneAssets.spec.fileSuffix
    let tempVideoURL = outputDir.appendingPathComponent("temp_video_only\(suffix).mp4")
    let finalVideoURL = outputDir.appendingPathComponent("figurelabs_t2v_ad_9x16\(suffix).mp4")
    try? FileManager.default.removeItem(at: tempVideoURL)
    try? FileManager.default.removeItem(at: finalVideoURL)

    let writer: AVAssetWriter
    do {
        writer = try AVAssetWriter(outputURL: tempVideoURL, fileType: .mp4)
    } catch {
        fatalError("Failed to create AVAssetWriter: \(error)")
    }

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
    let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    writerInput.expectsMediaDataInRealTime = false

    let pbAttrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: W,
        kCVPixelBufferHeightKey as String: H
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: writerInput, sourcePixelBufferAttributes: pbAttrs)
    writer.add(writerInput)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let totalFrames = Int(round(sceneAssets.duration * Double(FPS)))
    let reader = SequentialFrameReader(asset: asset)
    let cs = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    print("Rendering [\(sceneAssets.spec.lang.rawValue)] \(totalFrames) frames at \(W)x\(H) @ \(FPS)fps...")

    for frameIdx in 0..<totalFrames {
        while !writerInput.isReadyForMoreMediaData {
            Thread.sleep(forTimeInterval: 0.002)
        }
        autoreleasepool {
            let t = Double(frameIdx) / Double(FPS)
            let vf = reader.frame(at: t)

            var pbOut: CVPixelBuffer?
            guard let pool = adaptor.pixelBufferPool else { fatalError("No pixel buffer pool") }
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOut)
            guard let pb = pbOut else { fatalError("Failed to allocate pixel buffer") }

            CVPixelBufferLockBaseAddress(pb, [])
            if let base = CVPixelBufferGetBaseAddress(pb) {
                let bpr = CVPixelBufferGetBytesPerRow(pb)
                if let ctx = CGContext(data: base, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bpr, space: cs, bitmapInfo: bitmapInfo) {
                    renderFrame(into: ctx, t: t, videoFrame: vf, assets: sceneAssets)
                }
            }
            CVPixelBufferUnlockBaseAddress(pb, [])

            let pts = CMTime(value: CMTimeValue(frameIdx), timescale: CMTimeScale(FPS))
            adaptor.append(pb, withPresentationTime: pts)
        }
        if frameIdx % 120 == 0 {
            print("  frame \(frameIdx)/\(totalFrames)")
        }
    }

    writerInput.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()

    if writer.status != .completed {
        fatalError("AVAssetWriter failed: \(String(describing: writer.error))")
    }
    print("Video track encoded. Muxing original audio...")

    let comp = AVMutableComposition()
    let renderedAsset = AVURLAsset(url: tempVideoURL)
    let timeRange = CMTimeRange(start: .zero, duration: renderedAsset.duration)

    if let vTrack = renderedAsset.tracks(withMediaType: .video).first,
       let compV = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) {
        try? compV.insertTimeRange(timeRange, of: vTrack, at: .zero)
    }

    if let aTrack = asset.tracks(withMediaType: .audio).first,
       let compA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
        let aDur = min(asset.duration, renderedAsset.duration)
        try? compA.insertTimeRange(CMTimeRange(start: .zero, duration: aDur), of: aTrack, at: .zero)
    }

    guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough) else {
        fatalError("Failed to create AVAssetExportSession")
    }
    exporter.outputURL = finalVideoURL
    exporter.outputFileType = .mp4
    exporter.shouldOptimizeForNetworkUse = true

    let expSem = DispatchSemaphore(value: 0)
    exporter.exportAsynchronously { expSem.signal() }
    expSem.wait()

    if exporter.status == .completed {
        try? FileManager.default.removeItem(at: tempVideoURL)
        print("Final video with audio saved: \(finalVideoURL.path)")
    } else {
        fatalError("Audio mux failed: \(String(describing: exporter.error))")
    }
}

// MARK: - Main
try? FileManager.default.createDirectory(at: previewDir, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

var selectedLang: Lang = .en
if let langIdx = CommandLine.arguments.firstIndex(of: "--lang"), langIdx + 1 < CommandLine.arguments.count {
    if let parsed = Lang(rawValue: CommandLine.arguments[langIdx + 1]) {
        selectedLang = parsed
    } else {
        fatalError("Unsupported --lang value: \(CommandLine.arguments[langIdx + 1]). Use en, zh-TW, or ko.")
    }
}

let asset = AVURLAsset(url: sourceVideoURL)
let duration = CMTimeGetSeconds(asset.duration)
guard duration > 0.5 else { fatalError("Invalid source video duration: \(duration)") }

guard let logo = loadCGImage(url: logoURL) else {
    fatalError("Failed to load logo at \(logoURL.path)")
}

let ref1 = extractFrame(asset: asset, at: 0.0)
let ref2 = extractFrame(asset: asset, at: min(5.6, duration - 0.5))
let sceneAssets = SceneAssets(logo: logo, ref1: ref1, ref2: ref2, duration: duration, spec: specFor(lang: selectedLang))

if CommandLine.arguments.contains("--preview") {
    runPreview(asset: asset, sceneAssets: sceneAssets)
} else {
    runFullRender(asset: asset, sceneAssets: sceneAssets)
}
