# 软件产品演示动画

**用 AI Agent 将产品操作流程制作成演示视频、竖屏广告与品牌宣传片。**

面向需要解释功能、展示使用流程，或为不同广告版位制作产品内容的营销与增长团队。

[English](./README.md) · [Aiden Duan 的增长作品集](https://github.com/aidenduan-growth)

## 先看效果

![使用仓库内 FigureLabs 示例渲染的界面演示动画](./docs/demo-preview.gif)

*这是用仓库内 FigureLabs 示例渲染的短动画。动图用于快速预览；Swift 脚本可导出 1920 × 1080、60fps 的 H.264 视频。*

## 可以做什么

| 营销任务 | 输出格式 | 仓库提供的内容 |
| --- | --- | --- |
| 解释功能、展示产品操作流程 | 1920 × 1080 横屏 | 界面渲染脚本、分镜模式与 FigureLabs 示例素材 |
| 在广告中展示生成的视频 | 1080 × 1920 竖屏 | 主视频、提示词、参考图与多语言排版模板 |
| 讲述品牌或产品发布故事 | 1920 × 1080 横屏，带立体声音效 | 多场景脚本、拼接工具与宣传片结构说明 |

**运行环境：**macOS，并安装 Xcode Command Line Tools（`swiftc`）。渲染使用原生 Swift 框架。

## 交给 AI Agent 使用

通过 Skills CLI 安装；这种安装方式需要 Node.js/`npx`：

```bash
npx skills add aidenduan-growth/software-demo-mg-animation --skill software-demo-mg-animation
```

也可以把[技能文件夹](./skills/software-demo-mg-animation/)复制到助手的技能目录。[各助手的安装路径](./skills/software-demo-mg-animation/README.md#installation)见详细说明。

给助手一份具体需求，例如：

```text
用 $software-demo-mg-animation 制作一条 1920×1080 产品演示动画。

受众：正在评估产品的研究者。
目标：展示从输入提示词到得到可编辑科研图的一个完整流程。
素材：提供的 logo、产品截图和示例结果。
交付：分镜、预览帧和 60fps MP4。
使用提供的产品卖点；渲染前指出缺少哪些素材。
```

## 直接运行仓库内的界面示例

克隆仓库后，在 macOS 上从仓库根目录运行：

```bash
mkdir -p .build
swiftc -O "$PWD/skills/software-demo-mg-animation/examples/render.swift" -o .build/render-demo
DEMO_OUTPUT_DIR="$PWD/.build/demo" .build/render-demo --preview
DEMO_OUTPUT_DIR="$PWD/.build/demo" .build/render-demo --mp4
```

预览图输出到 `.build/demo/preview/`；视频输出到 `.build/demo/output/FigureLabs-MG-Optimized-v3.mp4`。脚本会读取源文件旁的示例素材；可通过 `DEMO_ASSETS_DIR` 指定其他素材目录。

## 换成自己的产品

准备产品 logo、界面参考、已确认的文案、目标受众、画幅和要演示的操作流程。示例使用 FigureLabs；制作其他产品时，替换界面、素材与品牌色。

竖屏展示广告需要另行提供原视频和参考图；品牌宣传片示例还引用了未随仓库提供的合作方图标与分层图片，需要按项目补齐。

[查看完整说明 →](./skills/software-demo-mg-animation/README.md) · [查看 Agent 技能指令 →](./skills/software-demo-mg-animation/SKILL.md)

## 目录结构

```text
docs/                              README 效果预览
skills/software-demo-mg-animation/
├── SKILL.md                       Agent 技能指令
├── README.md                      详细说明
├── examples/                      界面渲染脚本与示例素材
├── references/                    渲染方法与分镜模式
├── scripts/                       辅助工具
├── t2v-showcase/                   竖屏展示模板
└── brand-promo/                    多场景宣传片脚本
```
