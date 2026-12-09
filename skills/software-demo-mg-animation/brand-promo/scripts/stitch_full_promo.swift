import Foundation
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let baseDir = "/Users/f/.gemini/antigravity/scratch/figurelabs-mcp-promo"
let desktop = "/Users/f/Desktop"
let outPath = "\(desktop)/FigureLabs-Full-Promo.mp4"
let sheetPath = "\(baseDir)/preview/full_promo_sheet.png"

// Exact 60fps frame-aligned cut at 4.7333s (frame 284 of S1-S2 = 284/60) so zero sub-frame duplicate!
let segments: [(String, Double, Double?)] = [
    ("\(desktop)/FigureLabs-S1-to-S3.mp4", 0.0, 284.0 / 60.0),
    ("\(desktop)/FigureLabs-S3-ChatGPTZoom.mp4", 0.0, nil),
    ("\(desktop)/FigureLabs-S4-Product.mp4", 0.0, nil),
    ("\(desktop)/FigureLabs-S5-Finale.mp4", 0.0, nil),
]

let comp = AVMutableComposition()
guard let vTrack = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
      let aTrack = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
    fatalError("Failed to create composition tracks")
}

var cursor = CMTime.zero
for (path, startSec, endSecOpt) in segments {
    let url = URL(fileURLWithPath: path)
    let asset = AVURLAsset(url: url)
    let dur = CMTimeGetSeconds(asset.duration)
    let endSec = min(endSecOpt ?? dur, dur)
    // Quantize strictly to 60fps frames so every segment joins on exact 1/60s boundaries!
    let startF = Int64(round(startSec * 60.0))
    let endF   = Int64(round(endSec * 60.0))
    let range = CMTimeRange(
        start: CMTime(value: startF, timescale: 60),
        duration: CMTime(value: endF - startF, timescale: 60)
    )
    if let sv = asset.tracks(withMediaType: .video).first {
        try vTrack.insertTimeRange(range, of: sv, at: cursor)
    }
    if let sa = asset.tracks(withMediaType: .audio).first {
        try aTrack.insertTimeRange(range, of: sa, at: cursor)
    }
    let fname = (path as NSString).lastPathComponent
    print("Added \(fname)  [\(startF)..\(endF)f]  at \(String(format: "%.3f", CMTimeGetSeconds(cursor)))s")
    cursor = CMTimeAdd(cursor, range.duration)
}

// Explicit 60fps video composition -> clean continuous single-GOP H.264 re-encode (ZERO passthrough splice hitches!)
let vComp = AVMutableVideoComposition()
vComp.renderSize = CGSize(width: 1920, height: 1080)
vComp.frameDuration = CMTime(value: 1, timescale: 60)
let instr = AVMutableVideoCompositionInstruction()
instr.timeRange = CMTimeRange(start: .zero, duration: cursor)
let layerInstr = AVMutableVideoCompositionLayerInstruction(assetTrack: vTrack)
instr.layerInstructions = [layerInstr]
vComp.instructions = [instr]

try? FileManager.default.removeItem(atPath: outPath)
guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
    fatalError("Failed to create export session")
}
exporter.videoComposition = vComp
exporter.outputURL = URL(fileURLWithPath: outPath)
exporter.outputFileType = .mp4
exporter.shouldOptimizeForNetworkUse = true

let sem = DispatchSemaphore(value: 0)
exporter.exportAsynchronously { sem.signal() }
sem.wait()

guard exporter.status == .completed else {
    fatalError("Export failed: \(exporter.error?.localizedDescription ?? "unknown")")
}

let finalAsset = AVURLAsset(url: URL(fileURLWithPath: outPath))
let totalDur = CMTimeGetSeconds(finalAsset.duration)
let fileSize = (try? FileManager.default.attributesOfItem(atPath: outPath)[.size] as? Int) ?? 0
print(String(format: "STITCH OK: %@  (%.2fs, %.2f MB)", outPath, totalDur, Double(fileSize) / (1024.0 * 1024.0)))

// Extract 16-frame verification contact sheet focusing tightly on BOTH seams (4.73s & 10.49s)!
let gen = AVAssetImageGenerator(asset: finalAsset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter  = .zero

let sampleTimes: [Double] = [
    4.70, 4.75, 4.92, 5.98,   // Seam 1: S2 end (4.70) -> S3 start (4.75) -> collapse (4.92) -> Claude
    6.66, 7.66, 8.38, 10.16,  // Gemini -> ChatGPT pill -> Ask ChatGPT -> 6.0 ↑ send click
    10.47, 10.51, 10.75, 11.20, // Seam 2: S3 end (10.47) -> S4 start (10.51) -> fluid bloom (10.75) -> full figure
    13.80, 16.15, 17.80, 21.85  // Edit Text -> Region Redraw -> 34° Split Layers -> Finale
]

let cols = 4, rows = 4, tw = 480, th = 270
let sw = cols * tw, sh = rows * th
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: sw, height: sh, bitsPerComponent: 8, bytesPerRow: sw * 4,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: sw, height: sh))

let font = CTFontCreateWithName("Menlo-Bold" as CFString, 14, nil)
for (idx, sec) in sampleTimes.enumerated() {
    let t = CMTime(seconds: min(sec, totalDur - 0.03), preferredTimescale: 600)
    if let img = try? gen.copyCGImage(at: t, actualTime: nil) {
        let col = idx % cols, row = idx / cols
        let dx = col * tw, dy = (rows - 1 - row) * th
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: dx, y: dy, width: tw, height: th))
        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(sh))
        ctx.scaleBy(x: 1, y: -1)
        let lbl = String(format: "#%02d  t = %.2fs", idx + 1, sec)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(srgbRed: 37/255.0, green: 99/255.0, blue: 235/255.0, alpha: 1)
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: lbl, attributes: attrs))
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: dx + 12, y: row * th + 20)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}

let outImg = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: sheetPath) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, outImg, nil)
CGImageDestinationFinalize(dest)
print("SHEET OK: \(sheetPath)")
