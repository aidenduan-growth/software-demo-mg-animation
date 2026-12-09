# 软件演示 MG 动画技能

<p align="center"><a href="./README.md">English</a></p>

用原生 macOS Swift 制作 60fps 软件产品演示 MG 动画的 Agent Skills。每个技能是 [`skills/`](./skills) 下的一个文件夹，里面的 `SKILL.md` 可以被 AI 编程助手（Codex、Claude Code、Cursor 等）读取并按步骤执行。

## 技能列表

| 技能 | 功能 | 运行要求 |
| --- | --- | --- |
| [`software-demo-mg-animation`](./skills/software-demo-mg-animation) | 用原生 macOS Swift 制作 60fps 的软件产品演示 MG 动画：横屏 UI 演示、竖屏 9:16 文字生成视频展示广告、带立体声音效的多场景品牌和产品宣传片 | macOS，并安装 Xcode Command Line Tools（`swiftc`） |

## 安装

```bash
npx skills add aidenduan-growth/software-demo-mg-animation --skill software-demo-mg-animation
```

也可以把 [`skills/software-demo-mg-animation/`](./skills/software-demo-mg-animation) 文件夹复制到你的助手的技能目录里。各助手对应的路径见[技能说明](./skills/software-demo-mg-animation/README.md)。

## 使用

可以直接指定技能，例如：

```text
用 $software-demo-mg-animation 给这个产品做一条 1920×1080 的 UI 演示动画。
```

## 目录结构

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
