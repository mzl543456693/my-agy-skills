---
name: unity-2d-creek-water
description: >-
  Unity 2D / 2.5D 高性能溪流水面原理与工程落地指南（参考 8 步单像素着色器思路，含弯曲河道坐标、弧长流速加权、控制图与几何解析岸距、256×256 天空倒影、512×512 两层噪声折射、峰值波光、Voronoi 焦散、石头迎水面淡化、URP 2D 接入契约与低分辨率缓存选型），并附带零依赖 WebGL 交互演示页。在 Unity 2D/2.5D 项目中制作溪流、河流、池塘水面或排查水纹穿岸、泡沫粗细不均、移动端水面掉帧时务必读取本技能。
---

# Unity 2D 溪流水面：原理与工程落地

本技能封装了俯视 / 斜俯视 2D 溪流水面的完整原理、Unity 管线落地规范与 WebGL 交互参考原型。

## 核心资产与参考文档

- **完整原理与工程方案**：[`references/Unity-2D水面原理与制作.md`](./references/Unity-2D水面原理与制作.md)
  - 涵盖 8 步单像素着色器视觉构成、带状网格 `(s, v)` 河道坐标、居中对称横向 UV、弧长流速加权（单档采样零重影）、控制图 vs 几何解析岸距替代方案、Stage 1（Premultiplied Alpha 无抓屏）与 Stage 2（抓屏背景折射）完整 HLSL 合成公式、URP 2D 最小接入检查项、移动端缓存选型对比（原分贴合网格 / 256×256 共享动态纹理 / 屏幕空间低清 RT）、参数起点与排错表。
- **零依赖 WebGL 交互演示页**：[`assets/index.html`](./assets/index.html)
  - 可直接在任意现代浏览器打开（无需联网或依赖），逐层开关水色深度、256² 天空倒影、两层波纹折射、峰值波光、Voronoi 焦散、岸线/石头泡沫、迎水面淡化，并支持 0.35×/30 Hz 性能档切换、4 种控制图调试视图与点击涟漪。

## 快速执行步骤（落地 Unity 项目时）

1. **先查项目管线与版本**：检查 `ProjectSettings/ProjectVersion.txt` 与 `Packages/manifest.json`，明确是 Built-in、URP 2D 还是 URP Forward，切勿混用 Shader 模板。
2. **明确两阶段边界**：
   - 先落地 **Stage 1（无抓屏 Premultiplied Alpha：`Blend One OneMinusSrcAlpha`）** 跑通水色、沿河流动、岸线白边、迎水面淡化、峰值波光、近似焦散与 256² 天空倒影；
   - 核心视觉验收后再按需升级 **Stage 2（抓屏背景折射）**，URP 2D 优先通过 `Camera Sorting Layer Texture` 获取水下层。
3. **优先选择易迭代的轻量架构**：
   - 频繁调整关卡的河道优先用**带状网格 + `min(v, 1 - v) * width` 解析外岸岸距 + 顶点色 + 石头 Prefab 自带泡沫贴片**，以及**网格生成阶段弧长流速加权**；
   - 镜头持续跟随移动的 2D 游戏，慎用屏幕空间低清 RT 隔帧复用（移动时强制刷新会失效），优先实测“原分辨率贴合网格”或“256×256 共享平铺动态纹理（30 Hz）”。
4. **阅读完整规范**：编写 Shader、网格工具或调参前，请完整读取 [`references/Unity-2D水面原理与制作.md`](./references/Unity-2D水面原理与制作.md)。
