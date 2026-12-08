#!/usr/bin/env python3
"""Lines up the house frames (design/illustrations/gpt/v10/house-*.png) with the midday frame, so
the app can blend them without doubled edges. gpt-image edits keep the composition but drift a few
pixels here and there; this measures that drift on the buildings' edges (which survive any change
of light) and warps each frame back onto the midday geometry.

Needs OpenCV: ~/.venvs/cv/bin/python -I scripts/align_house_frames.py
Writes design/illustrations/gpt/v10/aligned/house-*.png and prints the drift before and after.
"""
import os, sys
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "design", "illustrations", "gpt", "v10")
OUT = os.path.join(SRC, "aligned")
FRAMES = ["fajr", "asr", "maghrib", "isha"]


def structure(img):
    """Lighting-independent structure: local-contrast-normalised luminance, then gradient magnitude."""
    g = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY).astype(np.float32)
    mean = cv2.GaussianBlur(g, (0, 0), 12)
    sq = cv2.GaussianBlur(g * g, (0, 0), 12)
    norm = (g - mean) / np.sqrt(np.maximum(sq - mean * mean, 1e-3) + 25)
    gx = cv2.Sobel(norm, cv2.CV_32F, 1, 0, ksize=3)
    gy = cv2.Sobel(norm, cv2.CV_32F, 0, 1, ksize=3)
    mag = cv2.magnitude(gx, gy)
    mag = cv2.GaussianBlur(mag, (0, 0), 1.5)
    return cv2.normalize(mag, None, 0, 255, cv2.NORM_MINMAX).astype(np.uint8)


def drift(a, b, mask):
    """Median optical-flow length (px) inside the mask, between two structure images."""
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM).calc(a, b, None)
    mag = np.linalg.norm(flow, axis=2)
    return float(np.median(mag[mask])), float(np.percentile(mag[mask], 90))


def main():
    os.makedirs(OUT, exist_ok=True)
    base = cv2.imread(os.path.join(SRC, "house-dhuhr.png"))
    h, w = base.shape[:2]
    sb = structure(base)
    # Where the buildings are (only there does alignment matter): everything below the sky.
    b, g, r = cv2.split(base.astype(np.int16))
    sky = (b > r + 8)
    sky[int(h * 0.7):] = False
    buildings = ~sky
    edges = buildings & (sb > 40)
    cv2.imwrite(os.path.join(OUT, "house-dhuhr.png"), base)
    for f in FRAMES:
        p = os.path.join(SRC, f"house-{f}.png")
        if not os.path.exists(p):
            print(f, "missing"); continue
        img = cv2.imread(p)
        if img.shape[:2] != (h, w):
            img = cv2.resize(img, (w, h), interpolation=cv2.INTER_LANCZOS4)
        si = structure(img)
        before = drift(sb, si, edges)
        # 1) Global: affine ECC on the structure images.
        warp = np.eye(2, 3, dtype=np.float32)
        try:
            _, warp = cv2.findTransformECC(sb.astype(np.float32), si.astype(np.float32), warp,
                                           cv2.MOTION_AFFINE,
                                           (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6),
                                           buildings.astype(np.uint8) * 255, 5)
        except cv2.error as e:
            print(f, "ECC failed:", e)
        img_g = cv2.warpAffine(img, warp, (w, h), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP,
                               borderMode=cv2.BORDER_REFLECT)
        # 2) Local: dense flow on structure, smoothed hard so it only moves whole details.
        sg = structure(img_g)
        dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
        flow = dis.calc(sb, sg, None)
        flow[..., 0] = cv2.GaussianBlur(flow[..., 0], (0, 0), 6)
        flow[..., 1] = cv2.GaussianBlur(flow[..., 1], (0, 0), 6)
        # Leave the sky alone (it has no edges to match and is blended anyway).
        weight = cv2.GaussianBlur(buildings.astype(np.float32), (0, 0), 8)[..., None]
        flow *= weight
        gx, gy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
        aligned = cv2.remap(img_g, gx + flow[..., 0], gy + flow[..., 1], cv2.INTER_LANCZOS4,
                            borderMode=cv2.BORDER_REFLECT)
        after = drift(sb, structure(aligned), edges)
        cv2.imwrite(os.path.join(OUT, f"house-{f}.png"), aligned)
        print(f"{f}: drift median/p90 {before[0]:.1f}/{before[1]:.1f}px -> {after[0]:.1f}/{after[1]:.1f}px"
              f"  (global shift {warp[0, 2]:.1f},{warp[1, 2]:.1f}px)")


if __name__ == "__main__":
    sys.exit(main())
