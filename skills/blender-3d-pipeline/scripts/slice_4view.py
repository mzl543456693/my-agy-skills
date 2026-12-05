#!/usr/bin/env python3
"""Cross-platform auto-slicer for horizontal 4-view character turnaround sheets.
Detects 4 non-white silhouettes and saves centered pure-white square PNGs (front/left/right/back).
Requires Pillow: pip install pillow
"""
import argparse
import os
from PIL import Image


def slice_four_view(input_path: str, out_dir: str, prefix: str = "view", threshold: int = 245):
    os.makedirs(out_dir, exist_ok=True)
    img = Image.open(input_path).convert("RGB")
    w, h = img.size
    pixels = img.load()

    # Detect columns containing non-white pixels
    col_has_ink = [False] * w
    for x in range(w):
        for y in range(0, h, 4):
            r, g, b = pixels[x, y]
            if r < threshold or g < threshold or b < threshold:
                col_has_ink[x] = True
                break

    # Group contiguous regions (merge gaps <= 20px)
    regions = []
    in_region = False
    start = 0
    gap = 0
    for x in range(w):
        if col_has_ink[x]:
            if not in_region:
                in_region = True
                start = x
            gap = 0
        elif in_region:
            gap += 1
            if gap > 20:
                regions.append((start, x - gap))
                in_region = False
    if in_region:
        regions.append((start, w - 1 - gap))

    regions = [r for r in regions if (r[1] - r[0]) > 50]
    print(f"{prefix}: detected {len(regions)} regions in {w}x{h}")

    names = ["front", "left", "right", "back"]
    for i, (rx0, rx1) in enumerate(regions[:4]):
        x0 = max(0, rx0 - 12)
        x1 = min(w - 1, rx1 + 12)
        y_min, y_max = h, 0
        for y in range(h):
            for x in range(x0, x1 + 1, 3):
                r, g, b = pixels[x, y]
                if r < threshold or g < threshold or b < threshold:
                    if y < y_min:
                        y_min = y
                    if y > y_max:
                        y_max = y
                    break
        y0 = max(0, y_min - 12)
        y1 = min(h - 1, y_max + 12)

        crop = img.crop((x0, y0, x1 + 1, y1 + 1))
        cw, ch = crop.size
        side = int(max(cw, ch) * 1.12 + 0.999)
        canvas = Image.new("RGB", (side, side), (255, 255, 255))
        canvas.paste(crop, ((side - cw) // 2, (side - ch) // 2))

        out_path = os.path.join(out_dir, f"{prefix}_{names[i]}.png")
        canvas.save(out_path, "PNG")
        print(f"  Saved {out_path} ({side}x{side}, crop={cw}x{ch})")


def main():
    parser = argparse.ArgumentParser(description="Auto-slice a 4-view turnaround sheet into 4 centered square PNGs.")
    parser.add_argument("input_path", help="Path to the 4-view turnaround image")
    parser.add_argument("out_dir", help="Output directory")
    parser.add_argument("--prefix", default="view", help="Filename prefix (default: view)")
    args = parser.parse_args()
    slice_four_view(args.input_path, args.out_dir, args.prefix)


if __name__ == "__main__":
    main()
