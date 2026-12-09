# FigureLabs Brand Promo MG — Technical Architecture & Recipes

## 1. Sub-Pixel Camera-to-Screen Seam Handoff Math

When `Scene A` uses a world-space camera (`camFocusX`, `camFocusY`, `camZoom`) and `Scene B` renders in screen space (`1920×1080`), convert the final world rectangle `(wx, wy, ww, wh, wr)` and pointer `(px, py)` at `t = A_END` analytically:

```swift
let sCX = (wx - camFocusX) * camZoom + 960.0
let sCY = (wy - camFocusY) * camZoom + 540.0
let sW  = ww * camZoom
let sH  = wh * camZoom
let sR  = wr * camZoom
let pScreenX = (px - camFocusX) * camZoom + 960.0
let pScreenY = (py - camFocusY) * camZoom + 540.0
```

- Pass those exact screen coordinates as the `t = 0.00s` start values of `Scene B`'s single continuous `expandP = easeInOutQuart(norm(t, 0.00, 0.72))`.
- Carry continuous phase variables across the cut (e.g., spinner angle `ang_B(t) = ang_A(A_END) + t * 9.5`) so rotating indicators never jump a single degree.

## 2. Stationary-Camera 34° Pseudo-3D Split Layers (`CIPerspectiveTransform`)

Keep the figure on the left (`cx = 678`) with a stationary camera while pitching the stack back `34°` and floating 4 pre-baked transparent `CIImage` layers **upward and closer to the viewer** (progressive scale boost `1.032× → 1.132×`):

1. Pre-render each semantic tier (`Base Plate`, `Cell Membrane`, `Nanoparticles`, `Organelles`, `Labels`) once at startup into aligned `FIG_W × FIG_H` transparent `CIImage`s.
2. Project the 4 corners of a tilted rectangle (`pitchDeg` in `0°..34°`) with perspective foreshortening (`topScale = lerp(1.0, 0.84, pNorm)`, `botScale = lerp(1.0, 1.08, pNorm)`), apply `CIFilter(name: "CIPerspectiveTransform")` rendered via GPU `CIContext`, and composite back-to-front with soft ground drop shadows.
3. Stagger layer lift-in (`0.055s` per tier) with `easeOutQuint`, add subtle sinusoidal breath while hovering, and return cleanly to flat 2D with `easeInOutQuart`.

## 3. Sculptural Co-Branded `×` & Matched-Weight AI Lockups

- Draw `×` as two rounded-end geometric bars (`thick = max(2.6, size * 0.125)`) in `#18181B` rotated `±45°`, entering with an elastic `-45° → 0°` rotation (`easeOutBackSoft`).
- Match optical weight across `FigureLabs` (`324px` wide wordmark) × `AI Logo` (`68px` official PNG icon + `46pt HelveticaNeue-Medium`, tracking `-1.1`).
- Give each partner AI (`Claude → Gemini → ChatGPT`) at least `0.70–0.76s` of dwell time during the rightward tracking shot so viewers read every brand effortlessly.

## 4. Built-in 44.1 kHz Stereo Procedural Foley Audio

Synthesize all SFX directly into `[Int16]` interleaved stereo PCM and feed `AVAssetWriterInput(mediaType: .audio)` (`kAudioFormatMPEG4AAC`, `44100 Hz`, `2 ch`, `192 kbps`):
- **Tactile Click**: `sin(2π·f·dt) * exp(-dt * 115)` (`f = 1280–1420 Hz`, `45ms`).
- **Harmonic Pop**: `(1 - exp(-dt * 140)) * exp(-dt * 16) * sin(2π·f·dt)` (`C5 / E5 / G5 / A5` ascending triad for `FigureLabs → Claude → Gemini → ChatGPT`).
- **Camera Whoosh**: Frequency-swept sine `lerp(f0, f1, easeOutCubic(u))` enveloped by `sin(u·π)`.
- **Typing Keystrokes**: Rapid `5.5%` gain micro-clicks at `1450–1690 Hz` synchronized to `typeP`.

## 5. Common Pitfalls & Fixes

| Pitfall | Fix |
| :--- | :--- |
| Mid-GOP H.264 stutter at splice points | Never use `AVAssetExportPresetPassthrough`. Use `AVMutableVideoComposition` (`frameDuration = 1/60`) + `AVAssetExportPresetHighestQuality` with frame-quantized `CMTime(value: frame, timescale: 60)`. |
| `String(format: "%s", swiftString)` segfault (`exit 139`) | Always use Swift string interpolation `"\(str)"` or `%@` with `NSString`. |
| `CGContext(data: &buf)` crash | Always wrap buffer access in `buf.withUnsafeMutableBytes { ptr in ... }`. |
| Double-stop hitch between scenes | Never end Scene A with an `easeInOut` pull-back if Scene B starts with an `easeInOut` expand; combine into one continuous curve in Scene B. |
| Calling `read_file` on large MP4s | Always verify visually via 16-frame PNG contact sheets (`--preview` / `full_promo_sheet.png`). |
