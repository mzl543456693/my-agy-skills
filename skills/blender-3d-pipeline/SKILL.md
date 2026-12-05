---
name: blender-3d-pipeline
description: >-
  End-to-end 3D modeling, rendering, and AI-assisted 3D/VRM character asset pipeline
  using local Blender (headless Python + VRM Add-on), ChatGPT 4-view sheet generation,
  and Tripo Studio. Use whenever the user asks to generate a 3D model or product render
  from a photo/concept, turn an illustration into 4-view turnaround sheets, slice
  turnaround sheets for 3D generation, or export .blend/.glb/.obj/.vrm assets.
---

# Blender 3D Modeling & AI Asset Pipeline

Portable, cross-device workflow for procedural 3D modeling, studio Cycles rendering, interactive web 3D preview, and AI-assisted 3D/VRM character generation.

## 1. Environment Discovery & Setup (Cross-Device)

Before running Blender scripts on a new machine, locate Blender in this order:
1. System `PATH`: `blender --version`
2. Common install paths:
   - Windows: `C:\Program Files\Blender Foundation\Blender *\blender.exe` or `<workspace>\blender_app\blender-*-windows-x64\blender.exe`
   - macOS: `/Applications/Blender.app/Contents/MacOS/Blender`
   - Linux: `/usr/bin/blender` or `/snap/bin/blender`
3. **If not installed**: Download the latest official portable archive from `https://download.blender.org/release/` (no admin/UAC required) and extract it to `<workspace>/blender_app/`.
4. **VRM Add-on (only needed for `.vrm` characters)**:
   - Install `VRM_Addon_for_Blender-Extension-*.zip` from `saturday06/VRM-Addon-for-Blender` GitHub Releases via:
     ```bash
     blender --command extension install-file -r user_default -e VRM_Addon_for_Blender-Extension-*.zip
     ```

Headless invocation:
```bash
<blender_executable> --background --python "<script.py>"
```

---

## 2. Workflow A: Photo / Concept -> Procedural 3D Model + Render (Zero Cost)

Best for furniture, props, game assets, architecture, and hard-surface objects.

1. **Analyze Reference**: Break down proportions, silhouette, joinery/components, and PBR materials (metal, wood, fabric, glass, emission).
2. **Author Blender Python Script**:
   - Reset scene cleanly: `bpy.ops.wm.read_factory_settings(use_empty=True)`.
   - Group all mesh parts under a parent Empty (`obj.parent = root`) using `bmesh` + smooth shading (`poly.use_smooth = True`).
   - **Blender 5.x Compatibility**: Do not set `mat.use_nodes = True` (enabled by default and deprecated in 5.x).
   - **glTF/GLB Material Rule**: Blender's glTF 2.0 exporter cannot export procedural shader node graphs (e.g., `Noise -> ColorRamp -> Base Color`) and falls back to solid white. For `.glb` export, either use direct constant `Base Color` / `Metallic` / `Roughness` / `Emission` values on `Principled BSDF`, or bake textures to `ShaderNodeTexImage`.
   - Set up 3-point `AREA` studio lighting + camera (`to_track_quat('-Z', 'Y')`) + `CYCLES` on `CPU` (`samples=32–48`, `use_denoising=True`) for reliable headless rendering.
   - Select only the model hierarchy and export:
     - `.glb`: `bpy.ops.export_scene.gltf(filepath=..., export_format='GLB', use_selection=True, export_apply=True)`
     - `.obj`: `bpy.ops.wm.obj_export(filepath=..., export_selected_objects=True, apply_modifiers=True)`
     - `.blend`: `bpy.ops.wm.save_as_mainfile(filepath=...)`
   - Render preview PNG: `bpy.ops.render.render(write_still=True)`.
3. **Visual Verification**: Inspect the rendered `.png` with `read_file` to check silhouette, joints, floor contact, and materials. Iterate if anything clips or looks off.
4. **Interactive 3D Preview (Optional)**: Serve a local `<model-viewer>` HTML page with Python (`python -m http.server`) and open it in the browser so the user can orbit/zoom the `.glb` in 360°.

---

## 3. Workflow B: Illustration -> 4-View Sheets -> Tripo 3D -> Blender VRM

Best for anime/stylized 3D characters targeting `.glb` or `.vrm`.

1. **Generate Orthographic 4-View Sheets (ChatGPT / Image Gen)**:
   - When uploading via browser automation, stage the reference image in `<Artifact Directory Path>/browser_sandbox/uploads/<filename>` and stay on a single domain during the upload turn.
   - Generate a horizontal **Full-Body 4-View Sheet** (Front / Left / Right / Back, symmetrical A-pose, neutral expression, pure `#FFFFFF` background, flat cel shading, aligned head/shoulders/waist/feet).
   - In the **same conversation** (to lock face/hair consistency), generate a **Hood-off / Hatless Head 4-View Sheet** (bust close-up exposing crown, ears, bangs, and back hair).
2. **Auto-Slice into Individual Square Views**:
   - Windows (zero dependencies): run [scripts/slice_4view.ps1](./scripts/slice_4view.ps1):
     ```powershell
     powershell -ExecutionPolicy Bypass -File "./scripts/slice_4view.ps1" -InputPath "<sheet.png>" -OutDir "<out_dir>" -Prefix "body"
     ```
   - Cross-platform (Windows / macOS / Linux, requires Pillow): run [scripts/slice_4view.py](./scripts/slice_4view.py):
     ```bash
     python "./scripts/slice_4view.py" "<sheet.png>" "<out_dir>" --prefix body
     ```
3. **Generate Base 3D Mesh (Tripo Studio / Alternative)**:
   - **Tripo OpenAPI**: On Windows with a system proxy, use PowerShell `Invoke-RestMethod` (not `curl.exe`) against `https://api.tripo3d.ai/v2/openapi/...`. Check `/user/balance` first.
   - **Tripo Studio Web**: Note that Free accounts lock Multi-View and all file exports behind a paid plan, and `分部件生成` cannot be enabled simultaneously with `纹理生成`. For Pro accounts, use `H3.5` + `4K` + `去光处理` + `PBR` + `面数控制: 100000`.
4. **Blender VRM Finishing**:
   - Import `.glb`/`.fbx` into Blender with VRM Add-on.
   - Assemble head/body, transfer or build humanoid rig weights, configure MToon materials, SpringBone chains (hair/skirt/cape), facial BlendShapes, and export `.vrm`.

---

## 4. Validation Checklist

- [ ] Blender script exits with code `0` and zero Python tracebacks.
- [ ] Output `.blend`, `.glb`, `.obj` files exist and are non-empty.
- [ ] Rendered preview `.png` visually verified via `read_file`.
- [ ] If `.glb` is viewed in browser/engine, materials render with intended PBR colors (not white fallback).
