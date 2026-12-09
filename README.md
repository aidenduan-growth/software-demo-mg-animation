# Software Demo Motion Graphics

**Turn software product workflows into demo videos, vertical ads, and brand promos with AI agents.**

Designed for product marketers and growth teams who need to explain a feature, demonstrate a workflow, or adapt a product story to different placements.

[简体中文](./README.zh-CN.md) · [Aiden Duan's growth portfolio](https://github.com/aidenduan-growth)

## See the output

![Rendered UI animation from the included FigureLabs example](./docs/demo-preview.gif)

*Short UI animation rendered from the included FigureLabs example. This lightweight GIF is a preview; the Swift renderer exports 1920 × 1080 H.264 video at 60fps.*

## Choose a format

| Marketing task | Format | Included material |
| --- | --- | --- |
| Explain a feature or show a product workflow | 1920 × 1080 landscape | UI renderers, storyboard patterns, and FigureLabs sample assets |
| Showcase a generated video in an ad | 1080 × 1920 vertical | Layout template with a hero clip, prompt text, reference frames, and multilingual support |
| Tell a brand or product launch story | 1920 × 1080 landscape with stereo audio | Multi-scene renderers, stitching tools, and promo architecture notes |

**Runtime:** macOS with Xcode Command Line Tools (`swiftc`). The renderer uses native Swift frameworks.

## Use with an AI agent

Install with the Skills CLI; this installation route requires Node.js/`npx`:

```bash
npx skills add aidenduan-growth/software-demo-mg-animation --skill software-demo-mg-animation
```

Or copy [the skill folder](./skills/software-demo-mg-animation/) into your agent's skills directory. See [agent-specific paths](./skills/software-demo-mg-animation/README.md#installation).

Give the agent a concrete brief:

```text
Use $software-demo-mg-animation to make a 1920×1080 product demo.

Audience: researchers evaluating the product.
Goal: show one workflow from a prompt to an editable scientific figure.
Inputs: the supplied logo, screenshots, and example result.
Deliverables: a storyboard, preview frames, and a 60fps MP4.
Use the supplied product claims and flag any missing assets before rendering.
```

## Run the included UI demo

After cloning the repository, run these commands from its root on macOS:

```bash
mkdir -p .build
swiftc -O "$PWD/skills/software-demo-mg-animation/examples/render.swift" -o .build/render-demo
DEMO_OUTPUT_DIR="$PWD/.build/demo" .build/render-demo --preview
DEMO_OUTPUT_DIR="$PWD/.build/demo" .build/render-demo --mp4
```

Preview images are written to `.build/demo/preview/`; the video is written to `.build/demo/output/FigureLabs-MG-Optimized-v3.mp4`. The source locates its bundled assets beside the renderer. Set `DEMO_ASSETS_DIR` to use another asset directory.

## Prepare your own project

Supply the product logo, UI references, approved copy, target audience, aspect ratio, and the workflow to demonstrate. The examples use FigureLabs; adapt the interface, assets, and brand colors for another product.

The vertical showcase needs your source video and reference images. The brand-promo examples also reference partner icons and layered figures that are not bundled; supply those assets for your project.

[Read the full skill guide →](./skills/software-demo-mg-animation/README.md) · [Browse the skill instructions →](./skills/software-demo-mg-animation/SKILL.md)

## Repository layout

```text
docs/                              Preview for this README
skills/software-demo-mg-animation/
├── SKILL.md                       Agent instructions
├── README.md                      Detailed guide
├── examples/                      UI renderers and sample assets
├── references/                    Rendering and storyboard patterns
├── scripts/                       Supporting utilities
├── t2v-showcase/                   Vertical showcase template
└── brand-promo/                    Multi-scene promo renderers
```
