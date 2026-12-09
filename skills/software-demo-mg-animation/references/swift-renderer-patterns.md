# Swift Renderer Patterns & Visual Design Playbook

Production-tested CoreGraphics / CoreText / ImageIO / AVFoundation patterns distilled from 12 shipped 1080p60 UI motion-graphics videos.

---

## 1. Build, Preview & Encode Commands

```bash
# 1. Compile optimized native binary (~2–4s)
swiftc -O render_<scene>.swift -o render_<scene>

# 2. Generate keyframes + labeled contact sheet (~1s) — ALWAYS inspect before full render
./render_<scene> --preview

# 3. Encode full 1920x1080 @ 60fps 24 Mbps H.264 MP4 (~3–12s depending on pre-baking)
./render_<scene>

# 4. Copy to Desktop for immediate handoff
cp output/<Name>.mp4 ~/Desktop/<Name>.mp4
```

### Rasterizing SVGs Safely (Never use `qlmanage`)
macOS `qlmanage -t` forces wide SVGs into cropped `1:1` squares. Always rasterize SVGs using the bundled WebKit tool:
```bash
swift scripts/svg2png.swift input.svg output.png           # Auto 2x from viewBox
swift scripts/svg2png.swift input.svg output.png 2240 1560 # Explicit pixel dimensions
```

---

## 2. AVAssetWriter Configuration (Broadcast-Crisp UI Lines & Text)

```swift
let videoSettings: [String: Any] = [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: 1920,
    AVVideoHeightKey: 1080,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 24_000_000,
        AVVideoMaxKeyFrameIntervalKey: 120,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
    ]
]
```

Pixel buffer setup:
- `kCVPixelBufferPixelFormatTypeKey`: `kCVPixelFormatType_32BGRA`
- `CGColorSpaceCreateDeviceRGB()`
- `bitmapInfo`: `CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue`

---

## 3. Top-Left Coordinate System, Optical Text Centering & Top-Down Images

Flip the root `CGContext` once per frame so all layout uses standard top-left UI coordinates (`y = 0` at top):

```swift
ctx.translateBy(x: 0, y: CGFloat(H))
ctx.scaleBy(x: 1.0, y: -1.0)
```

### Optical Vertical Centering (`CTFontGetCapHeight`)
Never vertically center using `CTLine` bounding box (descenders shift baselines unevenly). Always align via `CTFontGetCapHeight`:

```swift
func drawText(
    _ ctx: CGContext, _ text: String, x: CGFloat, centerY: CGFloat,
    font: CTFont, color: CGColor, align: NSTextAlignment = .left, tracking: CGFloat = 0.0
) {
    var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    if tracking != 0.0 { attrs[.kern] = tracking }
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let capH = CTFontGetCapHeight(font)

    let drawX: CGFloat = align == .center ? (x - width * 0.5) : (align == .right ? (x - width) : x)
    let baselineY = centerY + capH * 0.5

    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1.0, y: -1.0)
    ctx.textPosition = CGPoint(x: drawX, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}
```

### Drawing `CGImage` Right-Side-Up in a Flipped Context

```swift
func drawImageTopDown(_ ctx: CGContext, _ image: CGImage, in rect: CGRect, alpha: CGFloat = 1.0, cornerRadius: CGFloat = 0) {
    ctx.saveGState()
    if alpha < 1.0 { ctx.setAlpha(alpha) }
    if cornerRadius > 0 {
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
        ctx.clip()
    }
    ctx.interpolationQuality = .high
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1.0, y: -1.0)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}
```

---

## 4. Offscreen Unified Sheet Compositing ("套娃" Rule)

**Problem**: Fading/scaling a popover, dropdown, modal, sidebar, or app window by multiplying individual element alphas makes internal strokes/fills bleed through each other during transitions.

**Solution**: Render the entire composite sheet into a standalone `CGContext` at `100%` opacity (cached once if static, or rendered offscreen per animated frame), extract `sheetCtx.makeImage()!`, and composite that single `CGImage` with ONE unified `alpha`, `scale`, `translate`, and drop shadow.

```swift
func compositeUnifiedSheet(
    _ ctx: CGContext, sheet: CGImage, targetRect: CGRect,
    alpha: CGFloat, scale: CGFloat, anchor: CGPoint, dy: CGFloat = 0
) {
    guard alpha > 0.004 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.translateBy(x: anchor.x, y: anchor.y + dy)
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -anchor.x, y: -anchor.y)
    ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 32, color: rgba(15, 23, 42, 0.14))
    drawImageTopDown(ctx, sheet, in: targetRect)
    ctx.restoreGState()
}
```

---

## 5. Pre-Baking Static Shells & Sprites (150+ fps Encoding Speed)

Whenever a scene has static backdrops, window frames, or repeating cards (e.g., Style Library marquee, Workspace Shell):
1. Pre-render the static shell once into a cached `CGImage` at startup.
2. For moving cards with drop shadows, bake each card WITH generous bleed padding (`padL/R: 36, padT: 26, padB: 46`) so its multi-layer shadow is baked right into the sprite and never clips.
3. Result: `500–960` frames of `1920×1080 @ 60fps 24 Mbps H.264` encode in **2.5–6 seconds** total!

---

## 6. Motion Curves, Curved Cursor & Tactile Click Feedback

```swift
@inline(__always) func clamp01(_ x: Double) -> Double { min(1.0, max(0.0, x)) }
@inline(__always) func progress(_ t: Double, _ a: Double, _ b: Double) -> Double {
    guard b > a else { return t >= b ? 1.0 : 0.0 }
    return clamp01((t - a) / (b - a))
}
@inline(__always) func easeOutQuart(_ p: Double) -> Double { 1.0 - pow(1.0 - clamp01(p), 4.0) }
@inline(__always) func easeOutCubic(_ p: Double) -> Double { 1.0 - pow(1.0 - clamp01(p), 3.0) }
@inline(__always) func easeInOutCubic(_ p: Double) -> Double {
    let x = clamp01(p)
    return x < 0.5 ? 4.0 * x * x * x : 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0
}
func quadBezier(_ p0: CGPoint, _ pc: CGPoint, _ p1: CGPoint, _ u: Double) -> CGPoint {
    let t = CGFloat(clamp01(u)), inv = 1.0 - t
    return CGPoint(
        x: inv*inv*p0.x + 2*inv*t*pc.x + t*t*p1.x,
        y: inv*inv*p0.y + 2*inv*t*pc.y + t*t*p1.y
    )
}
func clickPressDip(_ t: Double, at clickTime: Double) -> Double {
    let dt = t - clickTime
    guard dt >= -0.04 && dt <= 0.16 else { return 0.0 }
    return sin(clamp01((dt + 0.04) / 0.20) * .pi)
}
```

### Tactile Click Standard (Combine All 4!)
1. **Cursor scale dip**: `scale = 1.0 - 0.14 * clickPressDip(t, at: tClick)`
2. **Target button/card press dip**: `scale = 1.0 - 0.05 * clickPressDip(t, at: tClick)`
3. **Double-ring expanding ripple**: Outer ring (`r: 8→44`, `0.42s`, `easeOutQuart`) + faster inner ring (`r: 4→24`, `0.28s`, `easeOutCubic`) + subtle center glow flash (`0.14s`).
4. **Strictly bounded hover window**: `t >= tHoverStart && t < tClick + 0.15` so hover pills NEVER stick after leaving a control.

---

## 7. Seamless Infinite Loop Math (Marquee / Gallery Walls)

To guarantee `frame 0` and `frame TOTAL_FRAMES` wrap with zero pixel jump:
```swift
let cycleW = strideX * CGFloat(cardsPerRow) // Exact period of N unique cards
let u = Double(frame) / Double(TOTAL_FRAMES) // Strictly [0, 1) across 0..<TOTAL_FRAMES
let travel = CGFloat(u) * cycleW

func wrapPeriodic(_ x: CGFloat, period: CGFloat) -> CGFloat {
    var v = x.truncatingRemainder(dividingBy: period)
    if v < 0 { v += period }
    return v
}
```
- Use opposite scroll directions (`-travel` on Row 1, `+travel` on Row 2) with half-stride brick stagger (`+strideX / 2`) and subtle edge feather masks (`~110px` gradient matching canvas background).

---

## 8. Surgical Layered Cutouts (White-Background Illustrations)

To animate individual elements inside a static raster figure (e.g., dragging a cell or text label inside Canvas or PowerPoint):
1. Identify the clean bounding box in source pixel coordinates `(srcX, srcY, srcW, srcH)`.
2. Paint a pure white patch (`#FFFFFF`) over the original region in the base image layer so the lifted object leaves a seamless void.
3. Crop the element via `baseImg.cropping(to: CGRect(...))` (remember `CGImage.cropping(to:)` uses top-left image pixel coordinates!) and render it at `(origPos + dragOffset)` with authentic selection handles, smart alignment guides, and live coordinate HUD.
4. **Pitfall — Top-Down Pixel Buffer Scans**: If scanning raw pixel bytes in a fresh `CGContext` to detect bounds/colors, do NOT vertically flip before `ctx.draw`—row `0` in memory already maps to top-of-image when drawn unflipped!

---

## 9. FigureLabs Visual Tokens (Customize per Product)

| Token | Value | Usage |
| :--- | :--- | :--- |
| Canvas Backdrop | `#F4F6FA` / `#F8FAFC` | Airy workspace / docs surface |
| Card / Toolbar Fill | `#FFFFFF` | Floating bars, cards, popovers, sheets |
| Hairline Stroke | `#E2E8F0` / `#DCE4EE` | `1.0–1.25px` subtle crisp borders |
| Primary CTA Dark | `#111827` / `#18181B` | Primary actions (`Export`, `Send`, `Apply`) |
| Active Accent Blue | `#2563EB` | Focus rings, selection frames, brush strokes |
| Soft Accent Tint | `#EFF6FF` / `#EEF2FF` | Active pills, category badges |
| Success Emerald | `#10B981` | Export complete badges, applied states |
| Primary Text | `#0F172A` / `#111827` | Headings, active labels |
| Muted Text | `#64748B` / `#9CA3AF` | Subtitles, placeholders, secondary metadata |
| Ambient Shadow | `rgba(15,23,42, 0.06–0.09)`, `blur: 24–48`, `dy: 8–18` | Multi-layer Apple elevation |

---

## 10. Hard-Won Pitfalls & Permanent Fixes

1. **Sub-pixel line crawl on scientific art**: Never chain `easeOutExpo` into a slow secondary drift zoom (`1.00 → 1.015`). Use ONE continuous `easeOutQuart` curve that settles smoothly to `0` velocity.
2. **Hard pill width jumps**: Whenever a tab/pill switches between labels of different widths (e.g. `↑` ↔ `✦ 202 ↑`, `Illustration` ↔ `Video [Beta]`), interpolate both `x` and `width` smoothly via `lerp` so neighbors glide instead of snapping.
3. **Oversized toolbars**: Match floating editor toolbar widths proportionally to the canvas below; collapse overflow actions cleanly into `•••`.
4. **Zero-occlusion export feedback**: Always place `Export complete` toast cards in an open margin corner (never covering chart axes, legends, or figure labels).
5. **Fast prompt typing (`~2×`)**: Keep simulated prompt typing brisk (`0.75–0.95s` total) so viewers never feel dragged down waiting for characters.
6. **File drag-and-drop framing**: Start dragged file chips from a clean open margin (e.g., bottom-left) after `t > 0.3s` so the `00:00` poster frame opens unobstructed and the dragged item never crosses header headlines.
