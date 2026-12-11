# My Antigravity Skills (`my-agy-skills`)

个人可复用 Antigravity Agent **Skills & Plugins** 仓库，用于在多台设备（Windows / macOS / Linux）之间统一管理、一键默认下载并同步 AI 工作流与插件。

---

## 📦 默认包含内容（清单）

### 1. 独立技能（`skills/`）

| Skill 名称 | 目录路径 | 适用场景 | 依赖 / 备注 |
| :--- | :--- | :--- | :--- |
| **`blender-3d-pipeline`** | [`skills/blender-3d-pipeline/`](./skills/blender-3d-pipeline/SKILL.md) | ① 从参考图/文字零成本用 Blender 无头脚本生成 3D 模型（`.blend`/`.glb`/`.obj`）+ Cycles 棚拍渲染 + 浏览器 360° 交互预览；<br>② 角色立绘 → ChatGPT 四视图拆切 → Tripo 3D → Blender VRM 角色管线 | 本地 Blender（未安装时自动下载便携版）；含 Windows (`slice_4view.ps1`) 与跨平台 Python (`slice_4view.py`) 自动裁图脚本 |
| **`unity-2d-creek-water`** | [`skills/unity-2d-creek-water/`](./skills/unity-2d-creek-water/SKILL.md) | Unity 2D / 2.5D 高性能溪流水面原理与工程落地（弯道河道坐标、弧长流速加权、控制图/几何解析岸距、256² 天空倒影、两层波纹折射、峰值波光、Voronoi 焦散、石头迎水面淡化、URP 2D 接入与低清缓存选型） | 含完整工程文档 [`references/Unity-2D水面原理与制作.md`](./skills/unity-2d-creek-water/references/Unity-2D水面原理与制作.md) 与零依赖 WebGL 交互演示页 [`assets/index.html`](./skills/unity-2d-creek-water/assets/index.html) |
| **`qwen-offload`** | [`skills/qwen-offload/`](./skills/qwen-offload/SKILL.md) | 将耗 Token 工作卸载到本地 Qwen 网关（如 `qwen4-35b-a3b`）以节省云端 Token 并保护主上下文：<br>① **`digest` 上下文防火墙**：磁盘直读大日志/长文档/大 Diff（>12KB）输出紧凑摘要、多文件语义初筛、批量翻译/结构化提取；<br>② **`build` 大脑规划+本地施工**：按云端 `spec.md` 写白名单目标代码 → 自动跑验证命令并本地自愈重试 → 拼装含真实 diff 与测试结果的客观 `done.md` | 零第三方依赖 Python 标准库 CLI [`scripts/qwen_offload.py`](./skills/qwen-offload/scripts/qwen_offload.py)；首次使用在全局目录复制 [`config.example.json`](./skills/qwen-offload/config.example.json) 为 `config.json` 填入网关地址/API Key/模型 ID（已 `.gitignore`，不入库） |

### 2. 完整插件包（`plugins/`）

| Plugin 名称 | 目录路径 | 包含技能与子代理 | 来源 / 协议 |
| :--- | :--- | :--- | :--- |
| **`egm`（Elephant-Goldfish Model）** | [`plugins/egm/`](./plugins/egm/README.md) | 用「有上下文的大象 + 零上下文的金鱼评审团」打磨方案、设计文档与代码一致性。<br>• **7 个技能**：`egm-bootstrap`、`egm-brainstorm`、`egm-draft`、`egm-drift-report`、`egm-resolve`、`egm-review`、`egm-review-loop`<br>• **10 个独立评审子代理**：`design_critic`、`codebase_details`、`comprehension`、`implementation_readiness`、`inventive_catalyst`、`structural`、`style`、`zoom_out`、`synthesizer`、`bootstrap_orchestrator` | [google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model) (`v0.1.1`, Apache-2.0) |

*(后续新增 Skill 或 Plugin 时，放入 `skills/` 或 `plugins/` 并同步更新上方表格即可。)*

---

## 🚀 新设备一键默认下载与安装

克隆仓库后运行自带安装脚本，会自动把 **`skills/*`** 安装到 `~/.gemini/config/skills/`，把 **`plugins/*`**（含 `elephant-goldfish-model`）安装到 `~/.gemini/config/plugins/`，全局所有项目立即生效。

### Windows (PowerShell)
```powershell
git clone https://github.com/mzl543456693/my-agy-skills.git "$env:USERPROFILE\my-agy-skills"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\my-agy-skills\install.ps1"
```

### macOS / Linux
```bash
git clone https://github.com/mzl543456693/my-agy-skills.git ~/my-agy-skills
bash ~/my-agy-skills/install.sh
```

### 后续更新（已有仓库时）
```bash
cd ~/my-agy-skills && git pull
# Windows 执行: powershell -ExecutionPolicy Bypass -File .\install.ps1
# macOS/Linux 执行: bash ./install.sh
```

---

## 🛠️ 后续维护规范

1. **目录分工**：
   - 单个工作流技能放 `skills/<skill-name>/SKILL.md`
   - 包含多个技能 + 自定义子代理 + `plugin.json` 的整套插件放 `plugins/<plugin-name>/`
2. **编写原则**：
   - **不写死绝对路径**：路径统一使用相对路径或运行时自动探测。
   - **不提交密钥或大文件**：API Key、`.env`、`.glb`/`.blend` 等已被 `.gitignore` 屏蔽。
   - **保持清单同步**：每次增删 Skill / Plugin 同步更新本 `README.md` 顶部表格。
3. **推送更新**：
   ```bash
   git add .
   git commit -m "feat: add or update <name>"
   git push
   ```
