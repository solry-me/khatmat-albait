#!/usr/bin/env python3
"""Lines up one gpt-image edit with the frame it was edited from, so the app can show one through
the other without doubled edges (the Last Ten roof: the dark frame under the lit one).

    ~/.venvs/cv/bin/python -I scripts/align_pair.py BASE FRAME OUT [--affine]

Same method as align_house_frames.py (global affine on lighting-independent structure, then a
heavily smoothed local flow), over the whole picture. `--affine` skips the local flow: on the
v26 courtyard's flat shaded gallery bays the flow bent the column capitals and tower edges, while
the frames already matched to about a pixel once lined up globally.
"""
import os, sys
import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from align_house_frames import structure, drift  # noqa: E402


def main(base_path, frame_path, out_path, affine_only=False):
    base = cv2.imread(base_path)
    h, w = base.shape[:2]
    img = cv2.imread(frame_path)
    if img.shape[:2] != (h, w):
        img = cv2.resize(img, (w, h), interpolation=cv2.INTER_LANCZOS4)
    sb, si = structure(base), structure(img)
    everywhere = np.ones((h, w), bool)
    edges = sb > 40
    before = drift(sb, si, edges)
    warp = np.eye(2, 3, dtype=np.float32)
    try:
        _, warp = cv2.findTransformECC(sb.astype(np.float32), si.astype(np.float32), warp, cv2.MOTION_AFFINE,
                                       (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6),
                                       everywhere.astype(np.uint8) * 255, 5)
    except cv2.error as e:
        print("ECC failed:", e)
    img_g = cv2.warpAffine(img, warp, (w, h), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP,
                           borderMode=cv2.BORDER_REFLECT)
    if affine_only:
        after = drift(sb, structure(img_g), edges)
        cv2.imwrite(out_path, img_g)
        print(f"drift median/p90 {before[0]:.1f}/{before[1]:.1f}px -> {after[0]:.1f}/{after[1]:.1f}px (affine only)")
        return
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM).calc(sb, structure(img_g), None)
    flow[..., 0] = cv2.GaussianBlur(flow[..., 0], (0, 0), 6)
    flow[..., 1] = cv2.GaussianBlur(flow[..., 1], (0, 0), 6)
    gx, gy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    aligned = cv2.remap(img_g, gx + flow[..., 0], gy + flow[..., 1], cv2.INTER_LANCZOS4,
                        borderMode=cv2.BORDER_REFLECT)
    after = drift(sb, structure(aligned), edges)
    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    cv2.imwrite(out_path, aligned)
    print(f"drift median/p90 {before[0]:.1f}/{before[1]:.1f}px -> {after[0]:.1f}/{after[1]:.1f}px"
          f"  (global shift {warp[0, 2]:.1f},{warp[1, 2]:.1f}px)")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--affine"]
    if len(args) != 3:
        sys.exit(__doc__)
    main(*args, affine_only="--affine" in sys.argv)
