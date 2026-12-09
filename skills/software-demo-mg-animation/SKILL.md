---
name: software-demo-mg-animation
description: >-
  Use for any FigureLabs MG animation in native macOS Swift (60fps, 24 Mbps
  H.264). Part A: crisp 1920×1080 landscape UI motion-graphics product demos,
  Quick Start walkthroughs, interactive canvas/flowchart/plot demos, cross-app
  PPTX editing flows, seamless infinite showcase galleries. Part B: editorial
  9:16 (1080×1920) text-to-video / scientific animation showcase ads with top
  wordmark, hero video, Reference keyframes and scrolling Prompt copy,
  multilingual (EN, zh-TW, KO, zh-CN, JA), original audio preserved. Part C:
  flagship 1920×1080 brand launch & product promo films with synchronized 44.1
  kHz stereo foley audio, multi-scene 60fps stitching, and 4× Retina transparent
  UI PNGs.
---
# FigureLabs MG Animation Skill (UI motion graphics + 9:16 text-to-video showcase + brand promo)

This skill combines three FigureLabs video workflows. Pick the part that matches the job:

- **Part A — UI Motion Graphics (1920×1080 landscape)**: code-built product UI demos, Quick Start walkthroughs, canvas/flowchart/plot editing demos, PPTX editing flows, seamless showcase walls.
- **Part B — Text-to-Video Showcase (1080×1920 vertical, 9:16)**: turn a scientific animation clip into a vertical editorial showcase ad with top wordmark, hero video, Reference keyframes and scrolling Prompt copy, multilingual.
- **Part C — Brand & Product Promo (1920×1080 landscape, with stereo foley audio)**: multi-scene flagship brand launch / product promo films (elastic string launch, co-branded AI tracking shots, macro composer zoom, 34° Split Layers, trampoline finale), frame-aligned 60fps stitching, 4× Retina transparent UI PNG exports.

All three parts render in native macOS Swift at 60fps, 24 Mbps H.264.

## Package location
All files live in this folder (`skills/software-demo-mg-animation/`):
- Part A files: `README.md`, `references/`, `examples/`, `scripts/`.
- Part B files: `t2v-showcase/templates/render_ad.swift` and `t2v-showcase/assets/logo.png`. The two `logo.png` files are identical.
- Part C files: `brand-promo/references/`, `brand-promo/examples/`, `brand-promo/scripts/`.

**Environment note:** the Swift renderers target macOS (CoreGraphics, AVFoundation, WebKit) and require `swiftc`.

---

# Part A — UI Motion Graphics (1920×1080)

## UI Motion-Graphics Animation Skill (Native macOS Swift · v2)

Produces deterministic, Apple/Linear-grade `1920×1080`, `60fps`, `24 Mbps` H.264 UI motion-graphics videos directly in native macOS Swift (`CoreGraphics` + `CoreText` + `AVFoundation`), eliminating blurry screen recordings and external `node`/`ffmpeg` dependencies.

## Core Principles

1. **Code-Built UI, Raster Assets Only**: Draw all UI frames, toolbars, buttons, icons, dropdowns, modals, selection handles, cursors, ripples, and smart guides procedurally in Swift. Load external images only for brand marks, artworks, scientific figures, plots, or style cards.
2. **Match the Communication Goal**:
   - For **product workflow walkthroughs**, build faithful, simplified, proportionally balanced UI with zero peripheral clutter (omit decorative mascots, noisy unused ribbon buttons, or unrequested corner zoom widgets).
   - For **pure catalog / library showcases** (e.g., Style Library, Template Wall), skip fake UI chrome and cursors completely—showcase supersampled artwork cards in a calm, mathematically seamless infinite marquee loop.

## End-to-End Workflow

### 1. Gather Visual References & Assets
- Inspect the user's screenshots, reference videos, and figure/style assets via `read_file`.
- Copy external assets into `<project>/assets/`.
- **SVG Assets**: Never rasterize SVGs with `qlmanage` (it crops wide SVGs into `1:1` squares). Always run the bundled WebKit rasterizer to preserve exact native `viewBox` ratios:
  ```bash
  swift scripts/svg2png.swift <input.svg> <output.png>
  ```

### 2. Choose an Archetype & Lock the Storyboard
Consult [Scene Archetypes](./references/scene-archetypes.md) to select the closest blueprint:
1. **Workbench & Mode Switch** (`5.5–6.5s`)
2. **Prompt / Upload → AI Generation Reveal** (`5.5–8.2s`)
3. **Interactive Canvas / Flowchart / Plot Editing** (`6.8–8.5s`)
4. **Export Dropdown & Zero-Occlusion Completion** (`5.5–6.5s`)
5. **Cross-App Export → Layered Editing (e.g., PPTX → PowerPoint)** (`7.5–8.5s`)
6. **Pure Seamless Infinite Showcase Wall** (`10.0–16.0s` exact periodic loop)

Define explicit timestamp constants (`tClick...`, `tTypeStart`, `tSend`, `tRevealEnd`) at the top of the renderer so timing adjustments take seconds.

### 3. Build the Native Swift Renderer
Follow [Swift Renderer Patterns](./references/swift-renderer-patterns.md) and inspect the closest working example in `./examples/`.
Always support two CLI modes in `<project>/render_<scene>.swift`:
- `--preview`: renders 6–10 keyframe PNGs + a tiled `contact_sheet_<scene>.png` into `<project>/preview/`.
- Default (no flag): encodes the full `1920×1080`, `60fps`, `24 Mbps` H.264 MP4 into `<project>/output/`.

Compile and preview:
```bash
swiftc -O render_<scene>.swift -o render_<scene> && ./render_<scene> --preview
```

### 4. Mandatory Visual Quality Gates
Never deliver a video without passing **both** gates:
1. **Gate 1 — Preview Keyframes & Contact Sheet**: Inspect `contact_sheet_<scene>.png` and critical transition/edge frames via `read_file`. Verify:
   - Optical vertical alignment of all icons and text (`CTFontGetCapHeight`).
   - Zero lingering hover pills after exiting a control or sub-mode.
   - Zero internal alpha bleed on animated popovers/modals (use offscreen unified sheet compositing).
   - Zero occlusion of chart axes, labels, or primary figures by toast cards or tooltips.
   - Clean `00:00` poster frame (no mid-drag chips crossing headers).
2. **Gate 2 — Final MP4 Playback Inspection**: Run `./render_<scene>`, copy the finished MP4 to `~/Desktop/` (when delivering directly to the user), and inspect the encoded `.mp4` end-to-end with `read_file` to verify pacing, smooth transitions, and clean resting/loop frames.

### 5. Deliver
Provide clickable `file://` links to the final `.mp4` (Desktop + `output/`), `contact_sheet_*.png`, and `.swift` source file, plus a concise summary of the animated beats.

## Non-Negotiable Visual & Motion Standards

1. **Optical Vertical Centering**: Always center text using `CTFontGetCapHeight`, never typographic bounding-box height.
2. **Offscreen Unified Sheet Compositing ("套娃")**: Render any animated popover, dropdown, modal, sidebar, or app window into its own offscreen `CGContext` at `100%` opacity, then composite that single `CGImage` with unified `alpha`, `scale`, `translate`, and outer shadow.
3. **Pre-Baked Static Shells & Sprites**: Bake static backdrops and moving card sprites (including shadow bleed padding) once at startup so 500–960 frames of 1080p60 encode in `3–6s`.
4. **Zero Width-Jump Morphing**: When tabs, badges, or submit pills change width (`↑` ↔ `✦ 202 ↑`), interpolate both `x` and `width` smoothly via `lerp`.
5. **Curved Bézier Cursor & Tactile Clicks**: Move pointers on quadratic Bézier arcs with `easeInOutCubic`; pair clicks with cursor dip (`0.86`), button dip (`0.95`), double-ring expanding ripples, and strictly bounded hover windows (`tEnter <= t < tClick + 0.15`).
6. **C²-Smooth Reveals (Zero Line Crawl)**: Reveal high-contrast scientific diagrams with ONE monotonic `easeOutQuart` curve settling cleanly to `0` velocity—never chain a tiny secondary zoom drift.
7. **Broadcast Bitrate**: Encode H.264 High Profile at `24_000_000` bps (`24 Mbps`) with `AVVideoMaxKeyFrameIntervalKey: 120`.

## Bundled Scripts, References & Examples

- **Scripts**:
  - [scripts/svg2png.swift](./scripts/svg2png.swift) — Native `WKWebView` SVG → PNG rasterizer preserving exact `viewBox` aspect ratios.
- **References**:
  - [references/swift-renderer-patterns.md](./references/swift-renderer-patterns.md) — CoreGraphics/CoreText/AVFoundation primitives, offscreen compositing, pre-baking, loop math, layered cutouts, tokens, and pitfalls.
  - [references/scene-archetypes.md](./references/scene-archetypes.md) — 6 reusable storyboard blueprints.
- **Working Examples** (`./examples/`):
  - [examples/render_workspace_switch.swift](./examples/render_workspace_switch.swift) — Smooth gliding & width-morphing tab pills + submit pill morphing.
  - [examples/render_pptx_edit.swift](./examples/render_pptx_edit.swift) — Adaptive toolbar + offscreen dropdown + cross-app PowerPoint layered cutouts + smart alignment guides + live coordinate HUD.
  - [examples/render_style_library.swift](./examples/render_style_library.swift) — Pre-baked retina cards + dual-row opposing mathematically seamless infinite marquee wall.
  - [examples/render_flowchart_step2.swift](./examples/render_flowchart_step2.swift) — 60fps parametric diagram editing (palettes, node drag with live auto-routed connectors, synced X/Y & font sliders).
  - [examples/render.swift](./examples/render.swift) — Workbench prompt flow, popovers, and C² figure reveal.
  - [examples/render_step2.swift](./examples/render_step2.swift) — Canvas Region Redraw brush + Text Edit modal.

---

# Part B — Text-to-Video Showcase (1080×1920, 9:16)

## FigureLabs Text-to-Video Showcase Skill (9:16 Editorial · Native macOS Swift)

Transforms any scientific animation clip (`.mov` / `.mp4`) into a crisp `1080×1920`, `60fps`, `24 Mbps` H.264 vertical showcase video with **original audio preserved**, built directly in native macOS Swift (`CoreGraphics` + `CoreText` + `AVFoundation`) with zero external `ffmpeg` / `node` dependencies.

## Core Aesthetic Principles (Anti-AI-Slop Rules)

1. **Zero Small-Text Clutter**: Never add decorative SaaS pills, subtitle badges under the logo, video caption bars, tiny captions under reference thumbnails, `Fig. 1` / `Fig. 2` side labels, or bottom use-case tag pills (`Video Abstract` / `Conference Talk`). Keep strictly **4 visual elements**:
   - Top `FigureLabs` wordmark
   - Hero 16:9 scientific video frame
   - Lower-left `Reference` column (2 clean keyframe thumbnails)
   - Lower-right `Prompt` column (left-aligned scrolling storyboard prompt)
   - Plus a subtle `6px` progress bar along the very bottom edge.
2. **Warm Editorial Gallery Paper Palette (Default Light Theme)**:
   - Avoid harsh pure `#000000` black backgrounds unless explicitly requested.
   - Canvas: warm alabaster-to-stone vertical gradient (`#F7F6F2` → `#EFECE6`) with a whisper-soft warm radial studio highlight behind the hero video.
   - Brand wordmark (`FigureLabs`): deep editorial ink `#181A1F` (tinted via `ctx.clip(to:mask:)` from bundled `t2v-showcase/assets/logo.png`).
   - Accent color (section headings, timestamps, active reference border, bottom progress bar): burnished bronze `#9A6A2E` → warm gold `#C69553` (or harmonize the accent hue with the dominant warm/cool accent of the user's video while keeping high contrast on warm paper).
   - Body ink: slate `#474C57`; primary section headers (`STYLE`, `MECHANISM`): `#181A1F`.
3. **Symmetric Vertical Centering**:
   - Center the entire composition vertically on `1080×1920` (top margin `~228px` above logo, bottom visual margin `~220px` below the lower two-column grid) so the frame feels balanced and avoids mobile bottom-UI occlusion.
4. **Strict Two-Column Editorial Grid**:
   - Margins: `40px` left and `40px` right (`1000px` content width).
   - Left column (`x = 40`, width `468px`): `Reference` heading, subtle `1px` hairline (`width: 468`), and 2 flush-width 16:9 reference thumbnails (`468×263`, `cornerRadius: 12`, soft paper drop shadow). Active bronze rim smoothly transitions from card 1 to card 2 around the midpoint/key beat (`smoothstep`).
   - Gutter: `48px` (`x = 508..556`).
   - Right column (`x = 556`, width `484px`): `Prompt` heading, subtle `1px` hairline (`width: 484`), and **left-aligned** teleprompter-scrolling text with top/bottom fade masks matching the local background gradient.

## End-to-End Workflow

### 1. Inspect Source Video & Stage Project
- Inspect the user's uploaded video via `read_file` to understand its biological/scientific subject, visual phases, duration, and best 2 keyframe timestamps (`ref1` for initial state, `ref2` for peak interaction/mechanism).
- Create a self-contained project folder (e.g., `/Users/f/.gemini/antigravity/scratch/<project-name>/`):
  - Copy the source video to `assets/source.mov` (or `.mp4`).
  - Copy the bundled wordmark from this skill's `t2v-showcase/assets/logo.png` to `assets/logo.png`.
  - Copy this skill's `t2v-showcase/templates/render_ad.swift` to `render_ad.swift`.

### 2. Author Scientific Prompt Copy & Localizations
Write concise, publication-grade storyboard copy structured into:
- `STYLE` (visual rendering style)
- `MECHANISM` (core scientific phenomenon)
- 3 timestamped phases (`00:00 – 00:03`, `00:03 – 00:06`, `00:06 – 00:09` — adjust timestamps to match the actual clip duration).

**Line-Width Rule**: Every line must fit comfortably inside `484px` width with zero right-edge clipping:
- **English (`en`)**: `HelveticaNeue` `22pt` (`lineSpacing: 35`), max ~38–40 characters/line.
- **Traditional Chinese — Taiwan (`zh-TW`)**: `PingFangTC-Medium` / `PingFangTC-Semibold` / `PingFangTC-Regular` `22pt` (`lineSpacing: 38`), max ~19–21 CJK characters/line. Use authentic Taiwan terminology (`參考圖像`, `提示詞`, `毒殺型 T 細胞`, `辨識`, `介面`, etc.).
- **Korean (`ko`)**: `AppleSDGothicNeo-SemiBold` / `AppleSDGothicNeo-Regular` `22pt` (`lineSpacing: 37`), max ~20–23 characters/line (`참고 이미지`, `프롬프트`, natural Korean academic terminology).
- **Simplified Chinese (`zh-CN`) / Japanese (`ja`)**: If requested, add a `Lang` case using `PingFangSC-*` (`参考图像` / `提示词`) or `HiraginoSans-W5` / `W3` (`参考画像` / `プロンプト`).

### 3. Compile & Preview (Quality Gate 1)
Always compile and run `--preview` first:
```bash
swiftc -O -suppress-warnings render_ad.swift -o render_ad
./render_ad --lang en --preview
# Optional localizations:
./render_ad --lang zh-TW --preview
./render_ad --lang ko --preview
```
Inspect every generated `preview/contact_sheet*.png` with `read_file`. Verify:
- Symmetric vertical centering (top vs. bottom margin).
- Zero text clipping on the right edge of the `Prompt` column.
- Smooth top/bottom fade masks with zero visible color seam against the warm paper gradient.
- Crisp `Reference` thumbnails with smooth bronze active-border transition.
- Final keyframe (`~duration - 0.15s`) shows the last phase cleanly without cutting off.

### 4. Full 60fps Render & Playback Verification (Quality Gate 2)
Render full `1080×1920 @ 60fps` MP4s (automatically preserves original audio via `AVMutableComposition` + `AVAssetExportPresetPassthrough`):
```bash
./render_ad --lang en
./render_ad --lang zh-TW
./render_ad --lang ko
```
Inspect each rendered `output/figurelabs_t2v_ad_9x16*.mp4` with `read_file` to confirm smooth scrolling, audio preservation, and clean resting frames.

### 5. Deliver to Desktop
Copy verified MP4s to `~/Desktop/` when requested and return clickable `file://` links to the Desktop MP4(s), `contact_sheet*.png`, and `render_ad.swift`.

## Technical Gotchas (macOS Swift)

- **CoreText without AppKit**: Always use `NSAttributedString.Key(rawValue: kCTFontAttributeName as String)` and `kCTForegroundColorAttributeName as String` (and `kCTKernAttributeName as String` for tracking).
- **Optical Vertical Centering**: Compute text baseline from `CTFontGetCapHeight(font)`, never bounding-box height.
- **No `%s` with Swift `String`**: Use Swift string interpolation (`"frame\(suffix)_..."`), never `String(format: "%s", swiftString)` (which segfaults).
- **Flipped Shadow Offset**: Inside a top-down flipped `CGContext` (`scaleBy(x: 1, y: -1)`), downward shadows require a **negative** Y offset (`CGSize(width: 0, height: -14)`).
- **VideoToolbox Sandbox Note**: If `AVAssetReader` / `AVAssetWriter` fails with `kVTVideoDecoderMalfunctionErr (-12911)` in a restricted sandbox, run `swiftc` normally and execute `./render_ad` outside the restricted sandbox.

## Bundled Files

- **Logo Mask**: [t2v-showcase/assets/logo.png](./t2v-showcase/assets/logo.png) (official FigureLabs wordmark, black-on-transparent, tinted to `#181A1F` at render time)
- **Renderer Template**: [t2v-showcase/templates/render_ad.swift](./t2v-showcase/templates/render_ad.swift) (complete multi-language 60fps Swift renderer supporting `--lang en | zh-TW | ko` and `--preview`)

---

# Part C — Brand & Product Promo (1920×1080, with stereo foley audio)

Part C files live in `./brand-promo/`. Note: the renderers reference `assets/agents/{openai,claude,gemini}.svg.png` and `assets/nano/` layer images, which were not included in the uploaded package; supply them per project. The FigureLabs wordmark is available at `examples/assets/logo.png`.

# FigureLabs Brand & Product Promo MG Video Skill (Native macOS Swift)

Produces broadcast-grade `1920×1080 @ 60fps` H.264 + 44.1 kHz stereo AAC brand/product promo videos (and 4× Retina transparent PNG UI assets) entirely in native macOS Swift—no After Effects, no `ffmpeg`, no external audio libraries.

## Brand & Visual Standards (Non-Negotiable)

1. **Official Surface**: `#FDFDFD` (`R:253 G:253 B:253`) studio light canvas throughout every scene.
2. **Official Brand Mark Only**: Always render the official pure-black `FigureLabs` wordmark (`examples/assets/logo.png`). Never invent a separate badge or icon next to it.
3. **Official Third-Party AI Icons Only**: Never hand-draw approximations of OpenAI, Claude, or Gemini logos. Always rasterize official SimpleIcons SVG paths to `512×512` transparent PNGs (`brand-promo/assets/agents/{openai,claude,gemini}.svg.png`).
4. **Poised Jet-Black MG Pointer**: Upright, large (`1.92×`–`2.25×`) rounded jet-black arrow (`#111827` with `1.35px` crisp white separation rim), moving strictly on smooth cubic Bézier arcs with zero jitter.
5. **Product-First Copy**: Emphasize FigureLabs' real creative capabilities (`Text Edit`, `Region Redraw`, `Split Layers`, `Style`, `Upscale HD`, `Resize`, `Remove BG`) rather than developer/MCP jargon.

## Modular Multi-Scene Workflow

Build and iterate complex promo films as **independent scene renderers** (`render_s1_to_s3.swift`, `render_s3_chatgpt_zoom.swift`, `render_s4_product.swift`, `render_s5_finale.swift`), each supporting `--preview` (16-frame PNG contact sheet) and default full MP4 + stereo foley render, then stitch into one continuous 60fps master.

### 1. Five-Act Flagship Promo Architecture (`~22s`)
Consult [Promo Architecture & Recipes](./brand-promo/references/promo-architecture.md) for exact math and code patterns:
- **S1 — Elastic String Launch (`0.00–1.28s`)**: Delicate cosine-bell hairline string (`1.4–2.2px`) plucks and catapults the official `FigureLabs` wordmark.
- **S2 — Hero Value Proposition (`1.28–4.73s`)**: `FigureLabs | Use it in your Agent [OpenAI] [Claude]` morphs cleanly into centered `Your AI Scientific Illustrator` (`HelveticaNeue-Medium 84pt`, tracking `-2.0`) + dual CTA pills (`Enter FigureLabs Canvas →` and `Use it in your Agent`).
- **S3 — Co-Branded Tracking Shot & Macro Composer (`5.76s`)**:
  - Click collapses headline + CTA into black balls → top ball expands to `FigureLabs` alongside a sculptural tapered `#18181B` `×` (`-45° → 0°` elastic rotate-in) cycling matched-weight `Claude → Gemini → ChatGPT` (`~0.76s` each).
  - Lower ball glides right along a calligraphic organic Bézier curve (`~2.3s`, unhurried) and morphs into a sleek single-line ChatGPT pill (`+ Ask ChatGPT ... 6.0 ⌄  🎙  ●↑`).
  - Snappy `0.32s` macro zoom-in (`1.80×`) holds clearly on `+ Ask ChatGPT` (`~0.46s`), types the prompt while panning right to center `6.0 ⌄  🎙  ●↑`, clicks `↑` → spinner.
- **S4 — Pure Figure Product Demo & 34° Split Layers (`8.67s`)**:
  - Opens directly from S3's exact `1.80×` zoomed pill with **zero deceleration stop** (`easeInOutQuart(norm(t, 0.00, 0.72))`), blooming into a pure scientific mechanism figure.
  - Click slides figure LEFT and reveals a clean 7-row Icon+Title right panel → demonstrates **`Text Edit`** (floating inspector card + live text swap), **`Region Redraw`** (smooth freehand lasso + shimmer + asset swap), and **`Split Layers`** (stationary-camera `34°` GPU `CIPerspectiveTransform` 4-tier camera-closer floating stack).
- **S5 — Trampoline-Line Relay Finale (`2.90s`)**: Left figure collapses into the S1 hairline string; right panel condenses into a black ball that leaps left, plucks the string to catapult `FigureLabs` on the left, bounces right onto the gliding string to launch `Scientific figures, made simple.` on the right, and lands home on the `'i'` dot.

### 2. Zero-Hitch Seam Continuity Rules (Critical!)
Whenever joining two standalone Swift renderers (`Scene A` → `Scene B`):
1. **Sub-Pixel Geometry Match**: Match font size, tracking, card `cx/cy/w/h/r`, spinner angle (`ang0 + t * 9.5`), pointer `(x, y)`, and pointer `scale` analytically between `Scene A (t = end)` and `Scene B (t = 0)`.
2. **Eliminate Double-Stop Easing**: Never end `Scene A` with an `easeInOut` deceleration into a still pose AND start `Scene B` with a second `easeInOut` from zero velocity on the same transition. Keep the entire camera pull-back + morph inside **one single curve** in `Scene B` starting at `t = 0.00s`.
3. **Never Use `AVAssetExportPresetPassthrough` for Splices**: Cutting H.264 mid-GOP or joining separate MP4s with `Passthrough` creates multi-segment edit lists (`elst`) and visible 2–4 frame decoder stutters in QuickTime. Always stitch with **`scripts/stitch_full_promo.swift`**, which quantizes every segment to exact `1/60s` frames and exports a **single continuous 60fps H.264 + AAC stream** via `AVMutableVideoComposition` + `AVAssetExportPresetHighestQuality`.

### 3. Visual Verification Gates
- **Per-Scene Gate**: Compile with `swiftc -O render_<scene>.swift -o render_<scene> && ./render_<scene> --preview`, then inspect `preview/<scene>_sheet.png` via `read_file`.
- **Full-Film Seam Gate**: Run `stitch_full_promo.swift`, which automatically extracts a 16-frame contact sheet sampling `±0.02s` on **both sides of every splice** (`full_promo_sheet.png`), and inspect via `read_file` before delivering to `~/Desktop/`.

### 4. Exporting 4× Retina Transparent UI PNGs
When the user requests an HD PNG of any UI pill, badge, or card from the video, adapt `scripts/export_hd_ui_png.swift` to render directly at `4.0×` CoreGraphics scale onto a transparent canvas with clean drop-shadow padding and official vector/512px icons.

## Bundled Scripts, References & Examples

- **References**:
  - [references/promo-architecture.md](./brand-promo/references/promo-architecture.md) — Exact seam math, GPU `CIPerspectiveTransform` 34° Split Layers, stereo 44.1 kHz foley synthesizer, and common pitfalls.
- **Scripts**:
  - [scripts/stitch_full_promo.swift](./brand-promo/scripts/stitch_full_promo.swift) — Frame-aligned 60fps single-GOP re-encoder + automated seam contact sheet verifier.
  - [scripts/export_hd_ui_png.swift](./brand-promo/scripts/export_hd_ui_png.swift) — 4× Retina transparent-background PNG UI exporter.
- **Flagship Reference Renderers** (`./examples/`):
  - [examples/render_s1_to_s3.swift](./brand-promo/examples/render_s1_to_s3.swift) — S1 elastic string launch + S2 Hero layout.
  - [examples/render_s3_chatgpt_zoom.swift](./brand-promo/examples/render_s3_chatgpt_zoom.swift) — S3 co-branded `FigureLabs × AI` tracking shot + macro single-line ChatGPT `6.0` pill.
  - [examples/render_s4_product.swift](./brand-promo/examples/render_s4_product.swift) — S4 pure figure bloom + `Text Edit`, `Region Redraw`, and GPU 34° `Split Layers`.
  - [examples/render_s5_finale.swift](./brand-promo/examples/render_s5_finale.swift) — S5 symmetrical trampoline-line relay finale.
