# Software Demo MG Animation Skill

A portable Agent Skill for making software product demo motion-graphics (MG) videos in native macOS Swift (`CoreGraphics`, `CoreText`, `CoreImage`, `ImageIO`, `AVFoundation`, `WebKit`): crisp, deterministic `60fps` H.264, with no After Effects, `node`, or `ffmpeg`.

The examples use FigureLabs as the product, but the method is not tied to it. For another software product, swap in its logo, redraw the UI from its screenshots, and switch to its brand colors.

## What's inside

| Part | Format | What it makes |
| --- | --- | --- |
| **Part A — UI Motion Graphics** | 1920×1080 landscape | Code-built product UI demos, Quick Start walkthroughs, canvas/flowchart/plot editing demos, PPTX editing flows, seamless infinite showcase galleries |
| **Part B — Text-to-Video Showcase** | 1080×1920 vertical (9:16) | Editorial showcase ads built around a scientific animation clip: top wordmark, hero video, Reference keyframes, scrolling Prompt copy; multilingual (EN, zh-TW, KO, zh-CN, JA); original audio preserved |
| **Part C — Brand & Product Promo** | 1920×1080 landscape, stereo audio | Multi-scene brand launch and product promo films with 44.1 kHz stereo foley, frame-aligned 60fps stitching, and 4× Retina transparent UI PNG exports |

Start with [`SKILL.md`](./SKILL.md). It explains when to use each part and holds the workflow, quality gates, and visual and motion standards.

## Requirements
- **macOS** with Xcode Command Line Tools (`swiftc` available in `$PATH`; check with `swiftc --version`).
- No `node`, `python`, or `ffmpeg` needed.


## Run the bundled UI example

From the repository root on macOS:

```bash
mkdir -p .build
swiftc -O "$PWD/skills/software-demo-mg-animation/examples/render.swift" -o .build/render-demo
DEMO_OUTPUT_DIR="$PWD/.build/demo" .build/render-demo --preview
DEMO_OUTPUT_DIR="$PWD/.build/demo" .build/render-demo --mp4
```

The renderer reads assets beside its source file. Preview PNGs are written to `.build/demo/preview/`; the MP4 is written to `.build/demo/output/FigureLabs-MG-Optimized-v3.mp4`. Use `DEMO_ASSETS_DIR` for a different asset directory. The Skills CLI installation below requires Node.js/`npx`; the renderer itself does not.

## Installation

From this repository, with the Skills CLI:

```bash
npx skills add aidenduan-growth/software-demo-mg-animation --skill software-demo-mg-animation
```

Or copy the `software-demo-mg-animation/` folder into the `skills/` directory of your coding agent:

- **Antigravity (Global)**: `~/.gemini/config/skills/software-demo-mg-animation/`
- **Antigravity (Project / Team Git Repo)**: `<repo>/.agents/skills/software-demo-mg-animation/`
- **Claude Code**: `~/.claude/skills/software-demo-mg-animation/` (or `<repo>/.claude/skills/`)
- **Cursor**: `<repo>/.cursor/skills/software-demo-mg-animation/`
- **Codex**: `~/.codex/skills/software-demo-mg-animation/`

## Contents
- [`SKILL.md`](./SKILL.md): overview of the three parts, workflows, quality gates, and standards.
- **Part A**
  - [`references/swift-renderer-patterns.md`](./references/swift-renderer-patterns.md): CoreGraphics/CoreText/AVFoundation playbook (offscreen compositing, pre-baking, Bézier cursors, ripples, layered cutouts, seamless loop math, visual tokens).
  - [`references/scene-archetypes.md`](./references/scene-archetypes.md): 6 reusable storyboard blueprints.
  - [`scripts/svg2png.swift`](./scripts/svg2png.swift): native `WKWebView` SVG to PNG rasterizer.
  - [`examples/`](./examples/): 6 production Swift renderers and sample assets.
- **Part B** ([`t2v-showcase/`](./t2v-showcase/))
  - [`templates/render_ad.swift`](./t2v-showcase/templates/render_ad.swift): multi-language 60fps vertical showcase renderer (`--lang en | zh-TW | ko`, `--preview`).
  - [`assets/logo.png`](./t2v-showcase/assets/logo.png): wordmark mask.
- **Part C** ([`brand-promo/`](./brand-promo/))
  - [`references/promo-architecture.md`](./brand-promo/references/promo-architecture.md): seam handoff math, 34° pseudo-3D Split Layers, procedural stereo foley, pitfalls.
  - [`scripts/stitch_full_promo.swift`](./brand-promo/scripts/stitch_full_promo.swift): frame-aligned 60fps single-stream stitcher with seam contact sheet.
  - [`scripts/export_hd_ui_png.swift`](./brand-promo/scripts/export_hd_ui_png.swift): 4× Retina transparent UI PNG exporter.
  - [`examples/`](./brand-promo/examples/): 4 scene renderers (S1–S3, S3 ChatGPT zoom, S4 product, S5 finale).

> Note: the Part C renderers also reference AI-partner icons (`assets/agents/`) and layered figure images (`assets/nano/`), which are not bundled. Supply them per project.
