#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Patrick Quinn
# SPDX-License-Identifier: MIT
#
# Generates noise.png (Keel's own), the dither texture of the keyboard's glass
# material (CommonKeyboardMaterials.qml: `noiseTexture: "noise.png"`, 32 x 32,
# one repeat per 32 screen pixels, so 1:1 at 32 x 32, laid over at 3 %): opaque grey texels of
# uniform random brightness, from a fixed seed. Requires Pillow.
#   python3 keel/silica/background/make-noise.py [outdir]
import os
import random
import sys

from PIL import Image


def noise():
    rng = random.Random(6)
    tile = Image.new("RGBA", (32, 32))
    for y in range(32):
        for x in range(32):
            v = rng.randrange(256)
            tile.putpixel((x, y), (v, v, v, 255))
    return tile


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
    noise().save(os.path.join(out, "noise.png"), optimize=True)


if __name__ == "__main__":
    main()
