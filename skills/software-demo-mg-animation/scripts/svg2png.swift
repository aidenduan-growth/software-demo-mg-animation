#!/usr/bin/env swift
import Foundation
import AppKit
import WebKit

// Reusable macOS WKWebView SVG -> PNG rasterizer (preserves exact native viewBox aspect ratio;
// avoids macOS qlmanage's 1:1 square cropping bug).
//
// Usage:
//   swift svg2png.swift <input.svg> <output.png> [width] [height] [--transparent]
//
// If width/height are omitted, parses the SVG's viewBox (or width/height attributes) and scales
// to 2x for retina crispness.

let args = Array(CommandLine.arguments.dropFirst())
let transparent = args.contains("--transparent")
let positional = args.filter { !$0.hasPrefix("--") }

guard positional.count >= 2 else {
    fputs("Usage: swift svg2png.swift <input.svg> <output.png> [width] [height] [--transparent]\n", stderr)
    exit(1)
}

let inputPath = positional[0]
let outputPath = positional[1]

guard let svgContent = try? String(contentsOfFile: inputPath, encoding: .utf8) else {
    fputs("Error: Could not read SVG file at \(inputPath)\n", stderr)
    exit(1)
}

func parseSVGDimensions(_ svg: String) -> (Int, Int) {
    // 1. Try viewBox="minX minY width height"
    if let range = svg.range(of: #"viewBox\s*=\s*["']([^"']+)["']"#, options: .regularExpression) {
        let match = String(svg[range])
        let nums = match
            .components(separatedBy: CharacterSet(charactersIn: "0123456789.-").inverted)
            .compactMap { Double($0) }
        if nums.count >= 4, nums[2] > 0, nums[3] > 0 {
            return (Int(ceil(nums[2] * 2.0)), Int(ceil(nums[3] * 2.0)))
        }
    }
    // 2. Fallback to width/height attributes
    var w = 1200, h = 900
    if let wr = svg.range(of: #"\bwidth\s*=\s*["']([0-9.]+)"#, options: .regularExpression) {
        let digits = String(svg[wr]).components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted).compactMap { Double($0) }
        if let v = digits.first, v > 0 { w = Int(ceil(v * 2.0)) }
    }
    if let hr = svg.range(of: #"\bheight\s*=\s*["']([0-9.]+)"#, options: .regularExpression) {
        let digits = String(svg[hr]).components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted).compactMap { Double($0) }
        if let v = digits.first, v > 0 { h = Int(ceil(v * 2.0)) }
    }
    return (w, h)
}

let parsed = parseSVGDimensions(svgContent)
let targetW = positional.count >= 3 ? (Int(positional[2]) ?? parsed.0) : parsed.0
let targetH = positional.count >= 4 ? (Int(positional[3]) ?? parsed.1) : parsed.1

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

class SVGRasterizer: NSObject, WKNavigationDelegate {
    let svgContent: String
    let outputPath: String
    let width: Int
    let height: Int
    let transparent: Bool
    var webView: WKWebView!

    init(svgContent: String, outputPath: String, width: Int, height: Int, transparent: Bool) {
        self.svgContent = svgContent
        self.outputPath = outputPath
        self.width = width
        self.height = height
        self.transparent = transparent
    }

    func run() {
        let cfg = WKWebViewConfiguration()
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: width, height: height), configuration: cfg)
        if transparent {
            webView.setValue(false, forKey: "drawsBackground")
        }
        webView.navigationDelegate = self
        let bgCSS = transparent ? "transparent" : "#ffffff"
        let html = """
        <!doctype html><html><head><style>
        html,body{margin:0;padding:0;width:\(width)px;height:\(height)px;background:\(bgCSS);overflow:hidden;display:flex;align-items:center;justify-content:center;}
        svg{width:\(width)px;height:\(height)px;display:block;}
        </style></head><body>\(svgContent)</body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let snapCfg = WKSnapshotConfiguration()
        snapCfg.rect = CGRect(x: 0, y: 0, width: width, height: height)
        snapCfg.snapshotWidth = NSNumber(value: width)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            webView.takeSnapshot(with: snapCfg) { image, err in
                guard let img = image,
                      let tiff = img.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let png = rep.representation(using: .png, properties: [:]) else {
                    fputs("Error: Snapshot failed: \(String(describing: err))\n", stderr)
                    exit(1)
                }
                let outURL = URL(fileURLWithPath: self.outputPath)
                try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                do {
                    try png.write(to: outURL)
                    print("Rasterized \(self.outputPath) (\(self.width)x\(self.height))")
                    exit(0)
                } catch {
                    fputs("Error writing PNG: \(error)\n", stderr)
                    exit(1)
                }
            }
        }
    }
}

let rasterizer = SVGRasterizer(
    svgContent: svgContent,
    outputPath: outputPath,
    width: targetW,
    height: targetH,
    transparent: transparent
)
rasterizer.run()
app.run()
