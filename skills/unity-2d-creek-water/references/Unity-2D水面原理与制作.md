# Unity 2D 溪流水面：原理与制作

## 1. 目标与适用范围

目标是制作俯视或斜俯视 2D 溪流：能看到河床，水纹沿弯曲河道流动，具备水面波纹折射、细碎波光、水底焦散、天空倒影、沿岸白边及石头迎水面淡化/绕石泡沫，同时控制移动端的 GPU 开销。

参考视频为迷有事的抖音作品：[如何制作2d水面，并保持高性能](https://www.douyin.com/video/7717165714976959218)（时长 02:49，作者在评论区确认“任何引擎都可以”，未下载或使用作者素材）。

本文严格区分两类信息：

- **参考视频中明确确认的思路**（按视频 02:26「1 个像素着色器」总结卡片与画面讲解核实）：
  - **程序画水而非序列帧**：底图是静态干河床与两岸（对比“画死的水不会流 / 序列帧 4506×1894”），整套水效在 **1 个像素着色器**中实时计算。
  - **两张控制图**：标出水域范围（抠除河中垫脚石）以及“浅 → 深”渐变（越深河床越看不清）。
  - **完整 8 步视觉构成**：① 水色 → ② 天空倒影（叠加一张 **256×256 静态天空贴图**）→ ③ 沿河坐标（沿河/横向网格）与 **9 档流速**（同一档整体平移不变形）→ ④ **石头淡化**（垫脚石、桥/台阶迎水面将流水花纹慢慢淡掉）→ ⑤ **波纹与折射**（一张 **512×512 噪声图**做两层噪声得到水面倾斜，按倾斜把取样点推开几个像素）→ ⑥ **波光**（只留最高峰值发亮）→ ⑦ **焦散**（Voronoi“离两个点一样远 = 网格”，种子点游动带动光网扭动）→ ⑧ **岸线**（沿岸边与石头交界描白边）。
  - **手机端性能优化**：水面按 **0.35 倍线性分辨率**计算（像素数剩约 12%），60 帧下**每隔一帧直接复用上一帧的结果**。
- **本文建议的 Unity 工程实现**：下文的通道契约、带状网格与几何简化替代方案、HLSL 合成公式、RenderTexture（RT）缓存实现、URP 2D 接入清单、质量档位和验收流程，均为面向 Unity 项目的可落地工程设计（非作者源码，视频中亦未出现 RT 等具体引擎术语）。

面向 Unity 项目，尚未在具体 Unity 工程中编译实测。示例公式为 HLSL 核心逻辑，需接入项目实际的 Built-in、URP 2D 或 URP Forward 管线，不要混用不同管线的 Shader 模板。落地前先通过 `ProjectSettings/ProjectVersion.txt` 和 `Packages/manifest.json` 确认版本。

## 2. 视觉分层与全局数据流

| 层 | 作用 | 视频对应项 | 是否需要持续更新 |
| --- | --- | --- | --- |
| 河床美术 | 干河床、沙砾、浅滩、深槽、水下石头 | 静态干河床底图 | 静态场景可缓存 |
| 水色和透明度 | 按水深渐变的蓝绿色调与河床透出程度 | 1. 水色 | 参数变化时更新 |
| 天空倒影 | 叠加 256×256 蓝天白云贴图增强通透感 | 2. 天空倒影 | 随波纹轻微扭动 |
| 流动波纹与折射 | 沿河流动、两层噪声斜率、背景像素偏移 | 3. 流动 / 4. 波纹·折射 | 需要 |
| 石头迎水面淡化与泡沫 | 撞石迎水面花纹淡出、沿岸白边与尾流 | 3. 石头淡化 / 岸线 | 需要 |
| 波光 | 水面最高峰值处的细碎亮点 | 5. 波光 | 需要 |
| 焦散 | 水底随水面变化的柔和亮色光网 | 6. 焦散（Voronoi） | 需要，可降频或预烘焙 |
| 岸边前景 | 岩石露水上部、草丛、桥、树冠、角色 | 岸边与垫脚石前景 | 由游戏场景正常渲染 |

波光和焦散要分开：波光属于水面，面积极小、只留最高峰值；焦散属于水下，柔和连续，在浅水更明显。把两者画成同亮度白色噪声，画面会变成一层闪烁雪花。

### 全局数据流与两阶段边界

为避免“不抓屏透明叠加”与“抓屏折射”混在一起导致公式矛盾，建议显式拆成两个阶段：

- **Stage 1（核心可用版，无背景抓屏）**：河床正常绘制 → 水面用 Premultiplied Alpha 叠在水体层，实现水色、静态天空倒影、沿河流动、波光、近似焦散、石头淡化与岸边白边。
- **Stage 2（完整进阶版，接入背景抓屏折射）**：采集水下背景纹理，按两层噪声斜率偏移采样 `bedColor`，再在 Shader 内把水底焦散直接叠加到 `bedColor` 上并输出完整合成结果。

```mermaid
flowchart LR
  subgraph Assets["静态资产与控制数据"]
    A1[河床与水下石头]
    A2[控制图或几何顶点属性]
    A3[512² 噪声 / 256² 天空 / 焦散贴图]
  end

  subgraph WaterPass["水面计算（贴合网格或低清动态缓存）"]
    B1[河道坐标与流速]
    B2[两层噪声斜率与波光峰值]
    B3[焦散与岸线泡沫]
  end

  subgraph Composite["场景合成（从后到前）"]
    C1[河床层] --> C2[水体层（Stage 1 透明叠加 / Stage 2 折射合成）]
    C2 --> C3[露水石头 / 桥 / 前景植被 / 角色]
  end

  A2 --> B1
  A3 --> B2
  A3 --> B3
  B1 --> B2 --> C2
  B3 --> C2
  A1 --> C1
```

制作顺序建议：河床与静态层级 → 河道坐标与顺流运动 → 岸线白边与石头淡化 → 焦散与波光 → 天空倒影与折射（Stage 2）→ 实机测量与性能优化。

## 3. 河道坐标：让水纹顺着弯道走

### 3.1 为什么不能只滚动世界坐标纹理

直接用 `worldPosition.xy + time * direction` 只能得到统一方向平移，河道转弯后波纹会直接冲上岸，也无法表达河道内外侧与河宽变化。

为河面建立独立的河道坐标（对应视频中“沿河：第几个像素；横向：第几列”的网格思路）：

- `s`：沿河道中心线的累计弧长，单位约定为世界米。
- `v`：横跨河道的归一化坐标，左岸为 0，右岸为 1，中心线为 0.5。
- `width`：该截面处的世界河宽，用于保持横向纹理比例一致。

### 3.2 建议用带状网格承载

1. 用样条线或手工路径点描述河道中心线。
2. 按弧长重采样；急弯处加密截面，直道稀疏。
3. 每个点计算切线 `T`，在河面平面内计算垂直法向 `N`。
4. 左右岸顶点分别为 `P - N * width * 0.5` 与 `P + N * width * 0.5`。
5. 相邻截面组成两个三角形。
6. UV 约定：
   - **UV0**：控制图采样坐标（按当前河段 Chunk 的世界矩形包围盒归一化映射；若采用后文 4.2 节的“零控制图几何方案”，则可省略）。
   - **UV1**：`(s, v)` 河道坐标。
   - **UV2 / 顶点色**：`riverWidth`、局部水深微调、石头迎水面淡化权重等。

沿河长度必须累计真实线段距离，不要用顶点编号，否则加密某段网格会导致纹理缩放与流速突变。窄弯、急弯需检查内侧顶点是否自交；**河道分叉**若拆成多块半透明网格直接重叠，会产生明显的双倍叠加变暗（Double-blending），建议要么用 **Stencil 缓冲**避免重复写入水体像素，要么在分叉口制作单块非重叠拓扑网格并用顶点色过渡流向。

居中对称的河道采样公式（以中心线 `v = 0.5` 为锚点，避免河宽变化时所有拉伸堆向单侧）：

```hlsl
// riverS: 累计世界弧长；riverV: 0..1；riverWidth: 当前截面世界宽度；
// tileLength、tileWidth: 噪声平铺一次对应的世界长度与宽度。
float2 flowUV = float2(riverS / tileLength,
                       (riverV - 0.5) * riverWidth / tileWidth);
float2 animatedUV = flowUV - float2(customTime * flowSpeed / tileLength, 0.0);
```

静态岸距、水深和迎水面遮罩始终用固定空间坐标或几何属性读取，不能跟随滚动的 `animatedUV` 移动。

### 3.3 流速变化：分档混合 vs 弧长流速加权

窄处快、宽处慢是有效的视觉规则，但不等于真实水动力模拟。直接按像素流速计算 `uv - time * speed(x)` 会使邻近像素相位差随时间无限累积，最终出现拉丝与剪切。

#### 方案 A：分档整体平移（对应视频“9 档流速”思路）

同一档内所有像素用相同速度整体平移，彻底消除相位拉丝。视频使用了 9 档流速；在 Unity 移动端实际落地时，为了避免单像素同时采样过多档位，建议：

- 先设 **慢 / 中 / 快 3 档**（`WaterControl.G` 对应 `0 / 0.5 / 1.0`），或将 9 档编码为离散区间；
- Shader 中按**分段两档混合**，每像素最多只采样相邻 2 档（而非同时采 3 档或 9 档）：

```hlsl
// speedTier: 0..1（0=慢, 0.5=中, 1=快）
float s0, s1, blendW;
if (speedTier < 0.5) {
    s0 = slowSpeed; s1 = midSpeed; blendW = speedTier * 2.0;
} else {
    s0 = midSpeed;  s1 = fastSpeed; blendW = (speedTier - 0.5) * 2.0;
}
float nA = SampleNoise(flowUV - float2(customTime * s0 / tileLength, 0.0));
float nB = SampleNoise(flowUV - float2(customTime * s1 / tileLength, 0.0));
float pattern = lerp(nA, nB, blendW);
```

注意：档位过渡区是两张图案的淡入淡出，过渡带过宽会出现重影，速度分区应以较长河段为单位布置。若局部需要更细腻的转向，可改用循环相位的双重采样流图（即 Flowmap 双相位交替淡入淡出）。

#### 方案 B（推荐轻量简化）：网格生成阶段弧长流速加权

如果河道已用带状网格生成，可以在 CPU 累计沿河坐标 `s` 时直接按局部期望流速做倒数加权：

```csharp
// 窄处 localSpeed 更大 -> dsFlow 更小 -> Shader 用统一速度推进时，窄处纹理自然流得更快并顺势拉长
dsFlow = dsWorld / Mathf.Max(localSpeed, 0.1f);
```

**收益**：Shader 退化为**单档统一采样**（采样数比三档混合直降 1/2～2/3），既实现“窄快宽慢”，又彻底消除相位拉丝与过渡重影。

## 4. 控制图、几何替代与素材约定

### 4.1 控制图方案（贴近参考视频“两张控制图”思路）

适合固定版面、手绘岸线复杂或需要精细美术绘制水深的场景。为避免长河道像素精度崩塌，长河必须按河段（Chunk）分块映射 UV0，并保证相邻 Chunk 边缘对齐。

| 资源 | 通道 | 含义 |
| --- | --- | --- |
| WaterControl | R | 相对水深：0 浅、1 深 |
| WaterControl | G | 流速等级：0 慢、0.5 中、1 快（使用方案 B 时可空出） |
| WaterControl | B | 石头迎水面淡化 / 局部泡沫增强（0 正常，1 强淡化或强泡沫，按需拆分） |
| WaterControl | A | 水域遮罩：0 无水、1 有水（抠除露水石头） |
| ShoreData | R | 水域内到最近岸边或石头的世界距离，按统一最大距离（如 1 米）归一化 |
| ShoreData | G | 石头迎水面流水淡化权重（0 不淡化、1 完全淡出） |
| ShoreData | BA | 预留 |
| Noise | RGB | 一张 512×512 可平铺多通道噪声（用于两层波纹斜率与波光峰值） |
| SkyReflection | RGB | 一张 256×256 静态蓝天白云贴图（用于天空倒影） |
| Caustics | R 或序列帧 | 柔和焦散光网（预烘焙 Voronoi 动画或双层滚动近似） |
| RiverBed | RGBA | 静态干河床与水下石头颜色贴图 |

**岸距图与扩边（Alpha Padding）制作工具链**：不要让美术手工绘制精确距离渐变。建议美术只输出包含石头孔洞的二值水域遮罩，在 Unity Editor 中用脚本对 `Texture2D` 执行一次 2D 距离变换（如 8SSEDT 或双遍扫描），按固定世界最大距离归一化写入 `ShoreData.R`，并自动对水域外 `Alpha = 0` 区域的 RGB 像素做外扩填充（即 Alpha Padding，防止双线性过滤把透明区黑色卷进岸线边界），导出为线性 PNG。

### 4.2 轻量工业化替代方案（推荐用于频繁迭代的关卡）

若游戏关卡经常调整河道走向和石头摆放，反复重绘控制图与重烤距离图成本极高。可改用几何化方案大幅减负：

1. **外岸岸距零贴图解析计算**：利用带状网格已有属性直接计算像素到最近外岸的世界距离：
   ```hlsl
   float outerShoreDist = min(riverV, 1.0 - riverV) * riverWidth;
   ```
   零显存占用、任意缩放下岸线无限锐利、拖动样条实时生效。
2. **水深与局部修饰进顶点色**：默认水深由 `outerShoreDist` 平滑映射，仅在局部深槽/浅滩用顶点色刷权重微调。
3. **河中石头动态化**：不把石头烤死在全局控制图里，而是让石头 Prefab 自带**水下接触泡沫、迎水面淡化与下游尾流贴片**，或在 Shader 中传入少量可见石头圆心数组 `float4 _Rocks[N]` 实时计算局部距离场。策划拖拽石头时泡沫与尾流自动跟随。

### 4.3 贴图导入原则

- 控制图、距离图、噪声图作为数值数据使用，**关闭 sRGB**；河床颜色与 256×256 天空贴图开启 sRGB。
- 控制图与距离图用 `Clamp`；512×512 噪声图与天空贴图用 `Repeat`。独立控制图不要打入 Sprite Atlas，避免被重排、旋转或边缘挤出破坏 UV。
- 初版控制图与距离图关闭有损压缩，避免岸距或速度出现块状伪影；定型后再在目标设备上评估 ASTC 等压缩格式。
- 不要盲目关闭所有 Mipmap：远景或缩放镜头下的噪声图需要 Mipmap 抑制波光闪烁；遮罩和距离图则需检查 Mipmap 是否导致边界收缩。

非颜色数据不应经过线性与 sRGB 转换，Unity 官方说明见 [RenderTextureReadWrite](https://docs.unity.cn/2023.3/Documentation/ScriptReference/RenderTextureReadWrite.html)。

## 5. Shader 各部分设计与最终合成

### 5.1 水色、深度与天空倒影

```hlsl
float depth = control.r; // 或由 outerShoreDist + 顶点色映射
float3 waterTint = lerp(shallowColor, deepColor, depth);
float opacity = lerp(shallowOpacity, deepOpacity, depth);

// 256x256 静态天空贴图倒影：随两层波纹斜率轻微扭曲，深水区更明显
float2 skyUV = screenUV * skyTiling + waveSlope * skyDistort;
float3 skyColor = SampleSky(skyUV) * skyStrength * lerp(0.35, 1.0, depth);
```

浅水透明偏浅绿，深水偏蓝偏暗、河床越来越看不清；天空倒影用 256×256 静态天空贴图即可大幅提升水感，不要对 2D 斜俯视场景做全屏垂直镜像（否则岸边、树木和角色倒影位置会错位）。

### 5.2 两层噪声波纹与波光峰值

用一张 512×512 可平铺噪声图，以不同尺度、相位和微小横向扰动采样两到三层噪声：

- **两层噪声求水面倾斜（`waveSlope`）**：用于驱动天空倒影扭曲与 Stage 2 折射偏移（可用两层噪声的差分或法线贴图 XY 近似）。
- **波光只留最高峰值**：用高阈值 `smoothstep` 仅截取极小面积的最高亮点：

```hlsl
// 两层/三层噪声合成（不同 UV 仍会产生对应次数的纹理采样）
float n = n0 * 0.50 + n1 * 0.32 + n2 * 0.18;
float sparkle = smoothstep(sparkleThreshold, sparkleThreshold + sparkleSoftness, n);
float3 surfaceLight = sparkle * sparkleColor * sparkleStrength * rockFade;
```

低分辨率下必须适当放宽 `sparkleSoftness` 并依赖噪声 Mipmap 过滤，避免极细阈值产生雪花闪烁。`rockFade` 用于在石头/台阶迎水面将流动波纹与波光平滑淡出（对应视频 01:34「迎水面：淡掉」）。

### 5.3 水底焦散

Voronoi 的“离两个最近种子点距离相等”边界会形成自然光网，种子点随时间游动时网纹随之扭动。实时计算 3×3 邻域 Voronoi 在移动端大面积覆盖时开销较高，正式项目优先使用**预烘焙可平铺、首尾衔接的焦散贴图/序列帧**，或两层静态焦散贴图反向滚动近似。

焦散随水深衰减（浅水更明显）：

```hlsl
float shallowWeight = 1.0 - smoothstep(causticDepthStart, causticDepthEnd, depth);
float3 causticTerm = caustic * causticColor * causticStrength * shallowWeight;
```

- **Stage 1（无背景抓屏）**：`causticTerm` 作为低强度加色近似直接合入水面最终输出（无法精确表达水下物体遮挡，但省去抓屏 Pass）。
- **Stage 2（有背景抓屏折射）**：先采样折射后的 `bedColor`，再将 `causticTerm` 直接加到 `bedColor` 上：`float3 litBed = bedColor + causticTerm;`。

### 5.4 岸边白边、石头淡化与绕石泡沫

```hlsl
// shoreDistance 与 foamWidth 必须统一世界单位
float foamBand = 1.0 - smoothstep(0.0, foamWidth, shoreDistance);
float foam = foamBand * lerp(0.35, 1.0, movingNoise);
foam = saturate(foam + localFoamMask * wakeNoise);
```

岸距固定、噪声沿河移动，才能得到贴岸流动的白边。石头露出水面的部分放在水体层前方，水下部分放在河床层；绕石尾流初版可用顺水流淡出的独立贴片，无需实时障碍物流体模拟。

### 5.5 最终合成与混合模式（解决浅水稀释与双阶段衔接）

普通 `Blend SrcAlpha OneMinusSrcAlpha` 下，浅水低 `opacity`（0.2～0.4）会把波光亮点和岸边白边一起压暗变灰。

- **Stage 1（无背景抓屏，推荐 Premultiplied Alpha：`Blend One OneMinusSrcAlpha`）**：
  ```hlsl
  // 泡沫提高有效不透明度，确保岸边白边在浅水区依然清晰
  float waterMask = control.a;
  float finalAlpha = saturate(lerp(opacity, 1.0, foam)) * waterMask;

  // 基色与泡沫混合后预乘 Alpha；波光、天空倒影与近似焦散作为加色层不受浅水低 Alpha 稀释
  float3 baseRGB = lerp(waterTint, foamColor, foam);
  float3 finalRGB = baseRGB * finalAlpha
                  + (skyColor + surfaceLight + causticTerm * 0.6) * waterMask;

  return float4(finalRGB, finalAlpha);
  ```

- **Stage 2（有背景抓屏折射，Shader 内完成水底与水体完整合成，输出 `Blend SrcAlpha OneMinusSrcAlpha` 且 Alpha 仅由 `waterMask` 控制，避免重复混合）**：
  ```hlsl
  // 接近岸边减弱折射并限制在有效水域，防止岸上草地被拉入河中
  float shoreDamp = smoothstep(0.0, foamWidth * 2.0, shoreDistance);
  float2 distortedUV = screenUV + waveSlope * refractionStrength * shoreDamp * waterMask;
  float3 bedColor = SampleBackground(distortedUV);

  float3 litBed = bedColor + causticTerm;
  float3 waterRGB = lerp(litBed, waterTint, opacity);
  waterRGB = lerp(waterRGB, foamColor, foam);
  waterRGB += skyColor + surfaceLight;

  return float4(waterRGB, waterMask);
  ```

URP 2D 与 URP Forward 的水下背景获取机制不同，不要假设开启通用 Opaque Texture 就能包含全部 2D Sprite；URP 2D 应使用 `Camera Sorting Layer Texture`（在 Renderer2D 资源中指定在“水体层之前”的 Sorting Layer 抓取）或在自定义 `ScriptableRenderFeature` 中采集。

## 6. 在 Unity 中的制作顺序与管线接入

### 第一步：建立小型测试场景与最小 URP 2D 接入契约

创建独立场景 `Assets/Water2D/Scenes/WaterStudy.unity`，正交相机，放一段直道、一段急弯、一处宽窄过渡和若干河中石头，固定镜头与分辨率便于对照。

建议目录结构：

```text
Assets/Water2D/
  Scenes/WaterStudy.unity
  Art/RiverBed/           干河床与岸边
  Textures/Control/       水域、深度、岸距（或留空改用几何方案）
  Textures/Noise/         512² 噪声、256² 天空、焦散
  Materials/              水面、泡沫、河床材质
  Shaders/                匹配项目管线的 Shader
  Scripts/                河道带状网格、动态缓存调度、交互涟漪、Editor 距离图生成
  Prefabs/                河段、带接触泡沫的石头
```

**URP 2D 最小接入检查项**（Built-in / URP Forward 按对应管线替换）：

- **Shader Tag**：水体 Unlit/Lit Pass 使用 `"LightMode" = "Universal2D"`（避免误用 Forward 模板导致 2D 渲染器跳过绘制）。
- **时间源统一**：不要在 Shader 中直接裸用 `_Time.y`；由 C# 管理受游戏暂停控制的 `_WaterTime` 全局变量传入，确保暂停恢复时波纹与交互涟漪同步定格且不跳变。
- **多河段调参与批处理**：若多个水面共享 Shader 需要独立参数，**不要在 URP 中使用 `MaterialPropertyBlock`**（会打断 SRP Batcher）；优先使用独立材质实例，或把差异参数写入顶点色 / 河道网格属性。

### 第二步：静态层级与排序

从后到前约定：`河床 → 水下石头 → 水体 → 露出水面的石头和岸边 → 桥与前景植被 → 角色/UI`（2.5D 透视穿插场景按 Y 轴自定义排序轴配合 SortingGroup 处理）。

`GameObject Layer` 用于相机剔除，`Sorting Layer / Order in Layer` 用于绘制顺序，两者不是同一概念；自定义 `MeshRenderer` 需同步设置 `sortingLayerID` 与 `sortingOrder`。先用纯色半透明水验证石头不被整体盖蓝、岸线无漏水。

### 第三步：河道网格与调试视图

实现第 3 节带状网格（及第 4 节控制图或几何解析岸距）。给 Shader 增加调试模式：可视化 `s/v` 棋盘格、水深、流速档位、岸距、迎水面淡化与遮罩，确认急弯无自交拉伸后再接噪声。

### 第四步：逐层开启水效

按第 5 节顺序逐层开启并保留独立开关：水色 → 单档流动 → 流速分档/弧长加权 → 岸线白边与石头淡化 → 焦散 → 波光 → 天空倒影 →（Stage 2）折射。

### 第五步：交互涟漪

将世界交互点转换到河面平面坐标，记录 `(worldX, worldY, startWaterTime, strength)`。Shader 用扩散圆环乘时间衰减，初版限制 4～8 个事件、固定数组循环覆盖。斜视场景必须在河面世界平面计算距离再投影，不能在屏幕像素空间画等半径圆。

### 第六步：低分辨率缓存与隔帧复用（按场景类型择优）

参考视频采用 **0.35 倍分辨率 + 每隔一帧复用上一帧结果**。在 Unity 中落地时，**不要把这当成所有 2D 游戏的必选步骤**，先判断镜头特性与画面复杂度：

| 方案 | 适用场景 | 优点 | 缺点 / 边界 |
| --- | --- | --- | --- |
| **A. 原分辨率直接画贴合网格** | 小面积溪流、已用贴图焦散与简单噪声的常规 2D 游戏 | 零 RT 切换带宽、无二次合成、岸线最锐利、镜头任意移动无拖影 | 水面覆盖全屏且含重度程序计算（如实时 Voronoi）时片段开销高 |
| **B. 共享 256×256 平铺动态纹理（30 Hz）** | 需要程序演变焦散/波光，且**镜头持续跟随移动**的 RPG/动作游戏 | 像素更新量比 1080p×0.35（672×378）还小 **4 倍**；镜头高速移动**零拖影**；岸线永远原分辨率锐利；多条河流共享 | 仅缓存可平铺的周期性波纹/焦散/波光，局部交互涟漪仍在主水面 Shader 叠加 |
| **C. 屏幕空间低清 RT（0.35～0.65×，30 Hz）** | **固定镜头 / 慢速镜头**、大屏占比重度程序水面（最贴近视频思路） | 显著削减复杂片段着色器像素量 | **相机每帧移动时必须强制刷新**，会导致隔帧复用彻底失效，反增 RT Load/Store 与合成开销 |

若选用 **方案 C（屏幕空间低清 RT）**，推荐优先缓存“动态特效数据”并在原分辨率下叠加岸线遮罩与岸距，以保住清晰岸边：

```mermaid
flowchart LR
  A[河道 UV 与动态水效] --> B[低分辨率动态 Pass]
  B --> C[持久 RenderTexture（线性 R8G8B8A8_UNorm）]
  C --> D[原分辨率水面合成]
  E[原分辨率河床] --> D
  F[原分辨率遮罩与岸距] --> D
  D --> G[岸边前景与角色]
```

低清 RT 实现要点：
- **通道与格式示例**：使用 `RenderTextureFormat.ARGB32`（`R8G8B8A8_UNorm` 线性，`RenderTextureReadWrite.Linear`），例如 `RG` 存水面斜率偏移、`B` 存焦散强度、`A` 存波光峰值。
- **生命周期**：复用同一张持久 RT，仅在分辨率或质量档位变更时重建，离开场景时 `Release()`；**严禁每帧 `ReadPixels` 读回 CPU**（参考 Unity 文档 [RenderTexture](https://docs.unity.cn/2023.3/Documentation/ScriptReference/RenderTexture.html)）。
- **相机调度**：Built-in 可用独立相机配合 [Camera.targetTexture](https://docs.unity.cn/2023.3/Documentation/ScriptReference/Camera-targetTexture.html)；URP 应使用 `ScriptableRenderFeature` / `RenderGraph` 执行全屏或贴合网格的 Offscreen Pass，不要照搬 Built-in 手动额外相机。

## 7. 性能预算与质量档位

`0.35` 指宽高各乘 0.35，像素量约为 `0.35² = 12.25%`（1920×1080 对应约 672×378）；更新频率从 60 Hz 降为 30 Hz 后，该动态 Pass 的理论像素更新量约为原来的 6.125%。

该比例**仅对应被降采样的动态 Pass**。原分辨率合成、场景绘制、RT 读写带宽、纹理采样与 CPU 开销仍存在，不能据此宣称整帧快 16 倍。

| 档位（起点，非保证） | 动态缓存线性分辨率 | 更新频率 | 建议功能 |
| --- | --- | --- | --- |
| 节能 | 0.35（或 256² 共享动态纹理） | 30 Hz | 贴图焦散、两层波光、简化泡沫、无折射 |
| 均衡 | 0.5～0.65（或原分贴合网格） | 30～60 Hz | 两层波纹、波光峰值、天空倒影、石头尾流 |
| 精细 | 1.0 | 60 Hz | 完整 Stage 2 背景折射、更多细节 |

更新频率必须**按时间间隔调度**（例如累计 `dt >= 1/30f`），不要用 `Time.frameCount % 2`：主游戏降到 30 FPS 时，隔帧会掉到 15 Hz 导致波光明显卡顿。

优化优先级：
1. 在目标真机上测量水面关闭与开启的 GPU/CPU 帧时间差。
2. 把实时 Voronoi 改为预烘焙贴图，减少采样次数（如用弧长流速加权替代多档采样）。
3. 让水体网格贴合河道形状，消除整屏透明四边形过绘（Overdraw）。
4. 实测“原分辨率贴合网格”与“低清缓存（方案 B / 方案 C）”的真实耗时，验证 RT 带宽是否划算。
5. 再调整更新频率、噪声层数、折射与天空倒影开关。

## 8. 参数调节起点

以下起点以统一世界单位为前提，属于工程调试初始值，非视频作者原参数：

| 参数含义 | 对应第 5 节变量 | 初始建议 | 判断方式 |
| --- | --- | --- | --- |
| 浅水不透明度 | `shallowOpacity` | 0.2～0.4 | 浅滩河床与鹅卵石清晰可见 |
| 深水不透明度 | `deepOpacity` | 0.5～0.75 | 深槽变暗但不完全盖死河床 |
| 天空倒影强度 | `skyStrength` | 0.15～0.35 | 增加水体通透感，不抢河床主体 |
| 波光峰值阈值/柔和度 | `sparkleThreshold` / `sparkleSoftness` | `0.72～0.82` / `0.08～0.15` | 仅极小面积最高峰值发亮，无雪花感 |
| 焦散强度 | `causticStrength` | 0.15～0.35（先弱后强） | 浅水可见柔和光网，与水面波光明显区分 |
| 岸边泡沫宽度 | `foamWidth` | 河宽的 1%～3% | 远景可见，近景不过粗 |
| 折射像素偏移 | `refractionStrength` | 1080p 下约 1～3 像素 | 水下石头轻微软扭，岸边草地不被拉入水中 |
| 动态更新频率 | 调度间隔 `1 / updateHz` | 30 Hz 起调 | 波光流动连贯，无明显跳帧 |

## 9. 常见问题排查

| 问题 | 常见原因 | 修正方向 |
| --- | --- | --- |
| 水像蓝色塑料 | 河床缺少深浅、透明度过高、缺天空倒影 | 先调河床与水深，再补轻微天空倒影与波光 |
| 波纹穿岸 | 使用全局平移 UV | 改用河道 `(s, v)` 坐标 |
| 急弯纹理扭结或单侧漂移 | 带状网格自交、横向 UV 未以 `v=0.5` 居中 | 加密弯道截面、改用 `(riverV - 0.5) * riverWidth` |
| 运行越久纹理越拉长 | 像素级连续变流速导致相位发散 | 改分档整体平移或弧长流速加权 |
| 分叉口明显变暗 | 两块半透明水网格重叠双倍混合 | 用 Stencil 去重或单块非重叠分叉网格 |
| 白边忽粗忽细 | 直接用 Alpha 阈值，无世界距离尺度 | 使用世界单位距离图或 `min(v, 1-v)*width` 解析岸距 |
| 石头看着像漂浮 | 无水下部分、缺少迎水面淡化与接触泡沫 | 拆分水上/水下层，补迎水面淡化与绕石泡沫贴片 |
| 波光像雪花 | 阈值过窄、缺 Mipmap、低清下更新过慢 | 放宽 `sparkleSoftness`、开启噪声 Mipmap、提频 |
| 相机移动时岸线拖影 | 屏幕空间低清 RT 在移动时复用旧帧 | 相机变化时强制刷新，或改用方案 B（共享平铺动态纹理） |
| 水域外有黑边 | 透明区未做 RGB 扩边、混合模式或 sRGB 不匹配 | 生成距离/控制图时加 Alpha Padding，统一 Premultiplied Alpha |
| 移动端比预期慢 | 全屏透明过绘、实时 Voronoi、RT 带宽超预算 | 逐项开关定位，优先贴合网格与预烘焙焦散 |

## 10. 实机验收与测试记录模板

美术验收需覆盖：直道、急弯、宽窄过渡、河道分叉、河中石头（含迎水面与尾流）与岸边交接；并验证静止镜头、平移、缩放、**暂停恢复**以及持续运行数分钟后的图案稳定性。

性能必须在目标移动设备的真机构建上测量，固定分辨率、镜头与质量设置，对照“关闭水面”“原分辨率贴合网格”“256² 共享动态纹理（30 Hz）”“屏幕空间低清 RT（0.35× / 30 Hz）”四组。记录 CPU/GPU 帧时间、透明过绘、Draw Call、RT 尺寸与显存（60 FPS 整帧预算 16.67 ms，30 FPS 为 33.33 ms）。

| 设备/构建 | 管线与分辨率 | 方案与档位 | 水面关闭 GPU ms | 水面开启 GPU ms | CPU ms | 相机移动观感 |
| --- | --- | --- | --- | --- | --- | --- |
| *待填（真机实测）* | *如 URP 2D / 1080p* | *如 方案A / 均衡* | *待测* | *待测* | *待测* | *待测* |

本文尚未包含 Unity 实机编译与真机性能数据。

## 11. 当前浏览器原型与 Unity 完整方案的差距

当前同目录的 [index.html](index.html) 是可独立打开的 WebGL 交互式视觉原型，已同步对齐本文与参考视频的核心 8 步单像素着色器链路：

- **已实现**：干河床 / 水体 / 露水垫脚石与前景树冠三层分离；CPU 预烘焙的弧长流速加权河道坐标（窄快宽慢 + 居中对称横向坐标）、欧氏岸边与河心石头距离场、石头迎水面淡化区；512×512 无缝噪声两层波纹与**真实河床背景折射**；256×256 静态天空云影倒影；浅水强/深水弱的 Voronoi 焦散；峰值波光；外岸与河心石头接触白边；6 个点击涟漪；以及 0.35×/30 Hz 节能档与各图层/调试视图实时开关。
- **与 Unity 完整工程的差距**：原型使用程序绘制的场景与实时片元 Voronoi，未包含 Unity 管线（如 URP 2D）的带状网格工具、预烘焙焦散序列帧、原分辨率独立岸线合成、复杂河道分叉拓扑，以及目标移动设备上的真实 GPU 耗时测试。浏览器显示的“水面更新次数/秒”不代表真实 GPU 耗时。

Unity 下一步最小交付应包括：独立测试场景 `WaterStudy.unity`、与项目管线匹配的 Stage 1/Stage 2 水面 Shader 与材质、带状河道网格脚本（支持解析岸距与弧长流速加权）、一组控制/噪声测试贴图、质量档位开关，以及目标真机上的对照测试记录。
