# My Antigravity Skills (`my-agy-skills`)

个人可复用 Antigravity Agent Skills 仓库，用于在多台设备（Windows / macOS / Linux）之间统一管理、同步和迭代 AI 自动化工作流。

---

## 📦 技能目录（Skill 清单）

| Skill 名称 | 目录路径 | 适用场景 | 依赖 / 备注 |
| :--- | :--- | :--- | :--- |
| **`blender-3d-pipeline`** | [`skills/blender-3d-pipeline/`](./skills/blender-3d-pipeline/SKILL.md) | ① 从参考图/文字零成本用 Blender 无头脚本生成 3D 模型（`.blend`/`.glb`/`.obj`）+ Cycles 棚拍渲染 + 浏览器 360° 交互预览；<br>② 角色立绘 → ChatGPT 四视图拆切 → Tripo 3D → Blender VRM 角色管线 | 本地 Blender（未安装时自动下载便携版）；含 Windows (`slice_4view.ps1`) 与跨平台 Python (`slice_4view.py`) 自动裁图脚本 |

*(后续新增 Skill 时，按同样格式在 `skills/<skill-name>/` 下新建目录并更新本表格即可。)*

---

## 🚀 在新设备上安装 / 同步

### 方式 1：全局生效（推荐，该设备所有项目通用）

将本仓库克隆或同步到 Antigravity 全局配置目录下的 `skills/`：

**Windows (PowerShell)：**
```powershell
git clone https://github.com/mzl543456693/my-agy-skills.git "$env:USERPROFILE\my-agy-skills"
New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.gemini\config\skills" | Out-Null
Copy-Item -Recurse -Force "$env:USERPROFILE\my-agy-skills\skills\*" "$env:USERPROFILE\.gemini\config\skills\"
```

**macOS / Linux：**
```bash
git clone https://github.com/mzl543456693/my-agy-skills.git ~/my-agy-skills
mkdir -p ~/.gemini/config/skills
cp -r ~/my-agy-skills/skills/* ~/.gemini/config/skills/
```

> **提示（进阶）**：如果希望 `git pull` 后自动生效而不用手动复制，也可以把每个 skill 目录软链接（symlink）到 `~/.gemini/config/skills/<skill-name>`。

### 方式 2：仅单个项目生效

将 `skills/<skill-name>` 复制到目标项目的 `<项目根目录>/.agents/skills/<skill-name>`。

---

## 🛠️ 后续维护规范（如何新增 / 更新 Skill）

1. **目录结构规范**：
   ```text
   skills/<skill-name>/
   ├── SKILL.md        # 必需：包含 YAML frontmatter（name + description）与步骤说明
   ├── scripts/        # 可选：辅助脚本（优先写相对路径，避免写死本机绝对路径）
   ├── references/     # 可选：详细参考文档
   └── examples/       # 可选：参考示例
   ```
2. **编写原则**：
   - **不写死绝对路径**：路径统一使用相对路径或运行时自动探测（如 `PATH` / 常见安装目录）。
   - **不提交密钥**：API Key、`.env`、本地生成的模型大文件（`.glb`/`.blend`）和临时产物严禁提交到仓库。
   - **保持清单同步**：每新增或大幅修改一个 Skill，同步更新本 `README.md` 顶部表格。
3. **推送更新**：
   ```bash
   git add .
   git commit -m "feat(skill): add or update <skill-name>"
   git push
   ```
