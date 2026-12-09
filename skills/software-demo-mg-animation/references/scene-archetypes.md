# UI Motion-Graphics Scene Archetypes

Use these 6 battle-tested storyboard blueprints when planning a new product or documentation MG clip. Pick the closest archetype (or blend two) and adapt durations, labels, and assets.

---

## Archetype 1 — Workbench & Mode Switch (`5.5–6.5s`)
**Best for**: Multi-module product overview, tab switching, feature entry points.  
**Reference example**: `examples/render_workspace_switch.swift`

- **Beat 1 (`0.0–1.1s`)**: Clean idle workbench on Mode 1. Cursor glides on curved Bézier arc to Tab 2.
- **Beat 2–4 (`1.1–5.8s`)**: Click each tab (`~1.5s` cadence):
  - Active white tab pill smoothly glides (`x`) and width-morphs (`w`) across tabs.
  - Subtitles, placeholders, and bottom action controls crossfade cleanly; submit button smoothly morphs width when credits/options appear.
  - Double-ring tactile ripple + press dip on every click.
- **Rules**: Omit decorative mascots or cluttered sidebars; keep header + card vertically centered with generous whitespace.

---

## Archetype 2 — Prompt / Upload → AI Generation Reveal (`5.5–8.2s`)
**Best for**: "Describe or upload data → generate publication-ready result" Quick Start Step 1 clips.  
**Reference example**: `examples/render.swift`

- **Beat 1 (`0.0–1.2s`)**: Open cleanly on unobstructed workbench (`00:00` poster frame). Optional: drag-and-drop file chip from open bottom-left margin into `+` slot, or open an offscreen-composited `Template library` sheet.
- **Beat 2 (`1.2–2.2s`)**: Brisk `2×` prompt typing (`0.75–0.95s`) with blinking caret.
- **Beat 3 (`2.2–3.3s`)**: Click primary dark `↑` submit button → crisp progress pulse/shimmer transition into the centered Editor view.
- **Beat 4 (`3.3–6.2s`)**: Reveal final high-res output with ONE continuous `easeOutQuart` scale+fade settle (`0.96 → 1.00`), zero secondary drift.

---

## Archetype 3 — Interactive Canvas / Diagram Editing (`6.8–8.5s`)
**Best for**: Region Redraw, Text Edit, live color palettes, node drag + auto-routed connectors, chart type/recolor switching.  
**Reference examples**: `examples/render_step2.swift`, `examples/render_flowchart_step2.swift`

- **Beat 1 (`0.0–0.6s`)**: Start seamlessly on the generated result from Step 1 (visual continuity across docs steps!).
- **Beat 2 (`0.6–4.0s`)**: Demonstrate primary interactive edit:
  - *Canvas / Illustration*: Brush loop (`Region Redraw`) + shimmer before/after crossfade, OR vivid HSV background color picker (`#B0DAFF → #FEDCA8 → Reset`).
  - *Flowchart*: Open `Format` panel → switch color palettes live (`Original → Fresh Green → Tech Blue`) → drag a node with 60fps auto-routed orthogonal/dashed connectors + live synced `X/Y` sliders.
  - *Plot*: Open chart-type dropdown (`Violin plot ▾ → Box plot`) → open `Recolor ▾` (`Nature (NPG)`).
- **Beat 3 (`4.0–8.0s`)**: Demonstrate secondary precision edit (e.g., `Text Edit` modal updating a label in-place, or live Font Size / Scale slider), then clean exit to resting frame with zero lingering hover states.

---

## Archetype 4 — Export Dropdown & Zero-Occlusion Completion (`5.5–6.5s`)
**Best for**: Multi-format export (SVG, PNG, PPTX, Python, Authorization Certificate).

- **Beat 1 (`0.0–0.8s`)**: Seamless continuation from Step 2's final polished result.
- **Beat 2 (`0.8–2.4s`)**: Click `Export ▾` → unified offscreen dropdown springs open cleanly showing exact formats + certificate checkbox.
- **Beat 3 (`2.4–3.6s`)**: Check `Include authorization certificate` (optional if not pre-checked) → click target format (`SVG` / `PPTX` / `Python`).
- **Beat 4 (`3.6–6.0s`)**: Dropdown smoothly dismisses → crisp `Export complete · 2 files` toast slides into a guaranteed **zero-occlusion** margin corner showing both exported filenames with check icons.

---

## Archetype 5 — Export → External App Layered Editing (`7.5–8.5s`)
**Best for**: Proving editable vector/layered deliverables in PowerPoint, Keynote, Figma, or Illustrator.  
**Reference example**: `examples/render_pptx_edit.swift`

- **Beat 1 (`0.0–2.1s`)**: Clean adaptive product toolbar (`Export ▾` → click `PPTX`).
- **Beat 2 (`2.1–2.8s`)**: Unified offscreen cross-transition into a **clean, simplified** target app window (e.g., macOS PowerPoint with minimal Ribbon + live slide thumbnail rail — omit noisy unused buttons!).
- **Beat 3 (`2.8–5.0s`)**: Click & drag an isolated graphic cutout layer with authentic 8 white square handles + rotate handle `↻` + contextual `Shape Format` tab highlight.
- **Beat 4 (`5.0–7.8s`)**: Click & drag an isolated text cutout layer with dashed box, orange smart alignment guides snapping into place, and a live `Left / Top` coordinate HUD.

---

## Archetype 6 — Pure Seamless Infinite Showcase Wall (`10.0–16.0s` Loop)
**Best for**: Pure visual showcases (Style Library, Template Gallery, Theme Catalog) on documentation or landing pages where NO fake UI chrome or cursor should distract from the artworks.  
**Reference example**: `examples/render_style_library.swift`

- **Layout**: Zero fake window chrome, zero cursor, zero extra badges—pure supersampled floating white cards (`510×442`) with centered minimal labels on an airy `#F4F6FA` canvas.
- **Motion**: Two rows gliding in opposite directions at calm gallery tempo (`~200 px/s`, `16.0s` exact cycle) with half-stride brick stagger and subtle `110px` left/right edge feather fade.
- **Looping**: `frame 0` to `TOTAL_FRAMES - 1` maps `u = frame / TOTAL_FRAMES` across exact `cycleW = N * strideX` for mathematically zero-seam infinite `autoplay loop` playback.
