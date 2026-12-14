"""Copies the PlayPals characters picture into the app.

The source is a square PNG of the three pals with confetti on a plain
white background (picture makers can't draw transparency, so ask for
plain white). The white around them is made see-through: it's filled in
from the picture's edge, so white inside the characters (shine, eyes)
is kept, and the soft edge is unmixed from the white so no pale fringe
shows on the sky.

Two files come out:

- assets/images/pals.webp: the pals with their confetti, for the splash.
- assets/branding/pals.png: the pals alone, without confetti, for the
  app icon and the Android launch splash
  (tool/render_brand_assets_test.dart draws them from it).

    py -3 tool/import_pals_picture.py "C:\\path\\to\\pals.png"

Needs Pillow, numpy and scipy.
"""

import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(__file__), "..")
SPLASH_OUT = os.path.join(ROOT, "assets", "images", "pals.webp")
BRAND_OUT = os.path.join(ROOT, "assets", "branding", "pals.png")
SPLASH_WIDTH = 960
# How close to white a pixel must be to count as background.
WHITE_TOLERANCE = 22


def cut_out(rgb):
    """The picture as RGBA, with the white connected to its edge see-through."""
    pale = rgb.min(axis=2) >= 255 - WHITE_TOLERANCE
    labels, _ = ndimage.label(pale)
    edge = np.unique(np.concatenate(
        [labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    background = np.isin(labels, edge[edge > 0])
    # A soft edge: grow the background a pixel into the anti-aliasing, then
    # blur, so the cut is smooth.
    background = ndimage.binary_dilation(background, iterations=1)
    alpha = 1 - ndimage.gaussian_filter(background.astype(float), 0.9)
    alpha = np.clip(alpha * 1.15 - 0.05, 0, 1)
    # Unmix the white from half-see-through pixels.
    a = np.maximum(alpha, 1e-3)[..., None]
    colour = np.clip((rgb - (1 - a) * 255) / a, 0, 255)
    colour = np.where(alpha[..., None] > 0.98, rgb, colour)
    return np.dstack([colour, alpha * 255]).astype(np.uint8)


def without_confetti(rgba):
    """Keeps only the big shapes: the pals, not the specks around them."""
    solid = rgba[..., 3] > 40
    labels, count = ndimage.label(solid)
    sizes = ndimage.sum(solid, labels, range(1, count + 1))
    keep = [i + 1 for i, size in enumerate(sizes) if size >= sizes.max() * 0.05]
    mask = ndimage.binary_dilation(np.isin(labels, keep), iterations=3)
    out = rgba.copy()
    out[..., 3] = np.where(mask, out[..., 3], 0)
    return out


def trimmed(rgba, margin=8):
    ys, xs = np.where(rgba[..., 3] > 8)
    top, bottom = max(ys.min() - margin, 0), ys.max() + margin + 1
    left, right = max(xs.min() - margin, 0), xs.max() + margin + 1
    return Image.fromarray(rgba[top:bottom, left:right], "RGBA")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    with Image.open(sys.argv[1]) as source:
        rgb = np.asarray(source.convert("RGB")).astype(float)
    rgba = cut_out(rgb)

    splash = trimmed(rgba)
    height = round(splash.height * SPLASH_WIDTH / splash.width)
    splash = splash.resize((SPLASH_WIDTH, height), Image.LANCZOS)
    splash.save(SPLASH_OUT, "WEBP", quality=90, method=6)
    print(f"pals.webp {splash.width}x{splash.height}, "
          f"{os.path.getsize(SPLASH_OUT) // 1024} KB")

    brand = trimmed(without_confetti(rgba))
    os.makedirs(os.path.dirname(BRAND_OUT), exist_ok=True)
    brand.save(BRAND_OUT, optimize=True)
    print(f"pals.png {brand.width}x{brand.height}, "
          f"{os.path.getsize(BRAND_OUT) // 1024} KB")


if __name__ == "__main__":
    main()
