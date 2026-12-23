"""Fabrique assets/textures/bruit_usure.png : quatre bruits raccordables, un par canal.

    python assets/modeles/source/bruit.py   (numpy et pillow)

R : grandes taches. G : taches fines. B : distance aux fissures. A : grain.
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).parents[2] / "textures" / "bruit_usure.png"
rng = np.random.default_rng(27)


def value_noise(cells):
    grid = rng.random((cells, cells))
    t = np.arange(SIZE) * cells / SIZE
    i, f = t.astype(int), t % 1
    f = f * f * (3 - 2 * f)
    j = (i + 1) % cells
    rows = grid[i] * (1 - f)[:, None] + grid[j] * f[:, None]
    return rows[:, i] * (1 - f) + rows[:, j] * f


def fbm(cells, octaves):
    total = sum(value_noise(cells * 2 ** k) * 0.5 ** k for k in range(octaves))
    # Étalé sur toute la plage 0-1, pour que les seuils du shader restent simples.
    low, high = np.percentile(total, (0.5, 99.5))
    return np.clip((total - low) / (high - low), 0, 1)


def cracks(points, warp):
    seeds = rng.random((points, 2))
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    x = x + (warp[0] - 0.5) * 0.09
    y = y + (warp[1] - 0.5) * 0.09
    near = np.full((2, SIZE, SIZE), 9.0)
    for px, py in seeds:
        dx, dy = (x - px + 0.5) % 1 - 0.5, (y - py + 0.5) % 1 - 0.5
        d = np.hypot(dx, dy)
        near[1] = np.where(d < near[0], near[0], np.minimum(near[1], d))
        near[0] = np.minimum(near[0], d)
    return np.clip((near[1] - near[0]) * 12, 0, 1)


channels = [fbm(4, 6), fbm(16, 4), cracks(22, (fbm(8, 5), fbm(8, 5))), fbm(64, 2)]
Image.fromarray((np.dstack(channels) * 255).astype(np.uint8), "RGBA").save(OUT)
