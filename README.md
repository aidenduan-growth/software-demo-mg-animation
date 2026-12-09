# Software Demo MG Animation Skills

<p align="center"><a href="./README.zh-CN.md">简体中文</a></p>

Agent Skills for making software product demo motion-graphics (MG) videos in native macOS Swift at 60fps. Each skill is a folder under [`skills/`](./skills) with a `SKILL.md` that an AI coding agent (Codex, Claude Code, Cursor, and others) can read and follow.

## Skills

| Skill | What it does | Requirements |
| --- | --- | --- |
| [`software-demo-mg-animation`](./skills/software-demo-mg-animation) | Makes software product demo MG videos in native macOS Swift at 60fps: landscape UI demos, 9:16 text-to-video showcase ads, and multi-scene brand/product promo films with stereo sound effects | macOS with Xcode Command Line Tools (`swiftc`) |

## Install

```bash
npx skills add aidenduan-growth/software-demo-mg-animation --skill software-demo-mg-animation
```

Or copy the [`skills/software-demo-mg-animation/`](./skills/software-demo-mg-animation) folder into your agent's skills directory. See the [skill README](./skills/software-demo-mg-animation/README.md) for paths per agent.

## Use

Ask your agent explicitly, for example:

```text
Use $software-demo-mg-animation to make a 1920×1080 UI demo of this product.
```

## Repository layout

```text
.
├── README.md
├── README.zh-CN.md
└── skills/
    └── software-demo-mg-animation/
        ├── SKILL.md
        ├── README.md
        ├── references/
        ├── scripts/
        ├── examples/
        ├── t2v-showcase/
        └── brand-promo/
```
