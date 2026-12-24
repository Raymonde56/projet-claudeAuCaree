"""Fabrique la charpente de l'usine et la grue de la carrière dans assets/modeles/ (Issue 105, étape 2) :

    pip install bpy==5.3.1
    python assets/modeles/source/sites.py [nom ...]

Mêmes règles que construire.py. Les pièces de la charpente courent le long de X, l'intérieur de l'usine vers +Z.
Rien ne dépasse au-dessus des machines : la halle a perdu son toit, il n'en reste que le pourtour.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import bolts
from forme import CONCRETE, GLASS, PAINT, SHADOW, SIGNAL, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 1200
# Mêmes mesures que visuels/transport/hall_frame.gd.
COLUMN_HEIGHT = 2.3
BEAM_LENGTH = 3.0
BEAM_DEPTH = 0.26


def beam_profile(s, start, end, width, thick):
    """Profilé en H entre deux points, dans le plan de X et Y."""
    (x0, y0), (x1, y1) = start, end
    length = math.hypot(x1 - x0, y1 - y0)
    tilt = math.degrees(math.atan2(y1 - y0, x1 - x0))
    center = ((x0 + x1) / 2, (y0 + y1) / 2, 0)
    s.box(STEEL, center, (length, thick, 0.014), 0.0, tilt=tilt)
    nx, ny = -math.sin(math.radians(tilt)), math.cos(math.radians(tilt))
    for side in (-1, 1):
        s.box(STEEL, (center[0] + nx * side * thick / 2, center[1] + ny * side * thick / 2, 0), (length, 0.016, width), 0.0, tilt=tilt)


def hall_column():
    """Poteau en H sur son dé de béton, avec le gousset qui portait la toiture."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.2, 0), (0.24, 0.4, 0.24), 0.02, top=(0.84, 0.84))
    s.box(STEEL, (0, 0.41, 0), (0.2, 0.02, 0.2), 0.0)
    bolts(s, [(x, 0.42, z) for x in (-0.075, 0.075) for z in (-0.075, 0.075)])
    beam_profile(s, (0, 0.42), (0, COLUMN_HEIGHT), 0.11, 0.1)
    s.box(STEEL, (0, COLUMN_HEIGHT, 0), (0.17, 0.02, 0.17), 0.0)
    for x in (-0.09, 0.09):
        s.box(STEEL, (x, COLUMN_HEIGHT - 0.42, 0), (0.09, 0.012, 0.1), 0.0)
    # Descente d'eau rouillée, logée dans le creux du profilé.
    s.pipe(PAINT, [(0, COLUMN_HEIGHT - 0.03, -0.034), (0, 0.46, -0.034), (0, 0.41, -0.1)], 0.018, sides=6)
    return s


def hall_beam():
    """Poutre treillis d'un poteau au suivant."""
    s = Shape("Body")
    half, low, high = BEAM_LENGTH / 2, COLUMN_HEIGHT - BEAM_DEPTH, COLUMN_HEIGHT
    for y in (low, high):
        s.box(STEEL, (0, y, 0), (BEAM_LENGTH, 0.028, 0.07), 0.0)
    bays = 8
    for i in range(bays):
        x0, x1 = -half + BEAM_LENGTH * i / bays, -half + BEAM_LENGTH * (i + 1) / bays
        a, b = (low, high) if i % 2 == 0 else (high, low)
        s.rod(STEEL, (x0, a, 0), (x1, b, 0), 0.012, sides=5, caps=False)
    return s


def hall_rib():
    """Départ de toiture arraché : une demi-ferme qui s'arrête dans le vide, deux carreaux encore accrochés."""
    s = Shape("Body")
    low, high, reach = COLUMN_HEIGHT - 0.3, COLUMN_HEIGHT, 1.55
    rise = 0.24
    top = [(0, high, z * reach) for z in (0, 0.34, 0.68, 1.0)]
    for i, p in enumerate(top):
        top[i] = (0, high + rise * p[2], p[2])
    for a, b in zip(top, top[1:]):
        s.rod(STEEL, a, b, 0.024, sides=6)
    bent = [(0, low, 0), (0, low + 0.2 * 0.55, 0.55), (0.03, low + 0.2 * 1.02, 1.02), (0.1, low + 0.12, 1.28)]
    for a, b in zip(bent, bent[1:]):
        s.rod(STEEL, a, b, 0.019, sides=6)
    for a, b in ((bent[0], top[1]), (top[1], bent[1]), (bent[1], top[2]), (top[2], bent[2])):
        s.rod(STEEL, a, b, 0.011, sides=5)
    # Pannes et verrière : deux carreaux dépolis, un troisième brisé.
    for z, half in ((0.12, 0.62), (0.62, 0.62), (1.12, 0.34)):
        s.box(STEEL, (0.0 if half > 0.5 else 0.2, high + rise * z + 0.035, z), (half * 2, 0.022, 0.03), 0.0)
    slope = -math.degrees(math.atan(rise))
    for x, z, w, d in ((-0.3, 0.37, 0.54, 0.46), (0.3, 0.37, 0.54, 0.46), (0.36, 0.8, 0.36, 0.32)):
        s.box(GLASS, (x, high + rise * z + 0.045, z), (w, 0.01, d), 0.0, roll=slope)
    return s


def hall_wall():
    """Pan de mur resté debout, d'une cellule : soubassement, châssis vitré à moitié cassé, crête ébréchée."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.3, 0), (1.0, 0.6, 0.12), 0.01)
    s.box(CONCRETE, (0, 0.62, 0), (1.0, 0.04, 0.17), 0.008)
    for x in (-0.46, 0.46):
        s.box(CONCRETE, (x, 0.88, 0), (0.08, 0.5, 0.12), 0.01)
    s.box(CONCRETE, (-0.16, 1.17, 0), (0.68, 0.1, 0.12), 0.015, tilt=1.5)
    s.box(CONCRETE, (0.34, 1.14, 0), (0.3, 0.07, 0.11), 0.015, tilt=-6)
    for x in (-0.22, 0.0, 0.22):
        s.box(STEEL, (x, 0.88, 0), (0.018, 0.48, 0.03), 0.0)
    s.box(STEEL, (0, 0.88, 0), (0.84, 0.018, 0.03), 0.0)
    for x, y in ((-0.32, 0.76), (-0.11, 0.76), (-0.32, 1.0), (0.32, 0.76)):
        s.box(GLASS, (x, y, 0), (0.19, 0.21, 0.01), 0.0)
    s.box(GLASS, (0.11, 0.7, 0), (0.19, 0.09, 0.01), 0.0, tilt=14)
    return s


def quarry_crane():
    """Vieille grue à mât de la carrière : elle ne lève plus rien, sa lampe au sodium brûle encore."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.08, 0), (1.1, 0.16, 1.1), 0.03)
    legs = [(x, z) for x in (-1, 1) for z in (-1, 1)]
    top = 2.9
    corner = lambda x, z, y: (x * (0.2 - 0.1 * y / top), y, z * (0.2 - 0.1 * y / top))
    for x, z in legs:
        s.rod(STEEL, corner(x, z, 0.14), corner(x, z, top), 0.028, sides=6)
    levels = [0.16 + i * (top - 0.16) / 7 for i in range(8)]
    for i, (a, b) in enumerate(zip(levels, levels[1:])):
        for (x0, z0), (x1, z1) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            if i % 2:
                (x0, z0), (x1, z1) = (x1, z1), (x0, z0)
            s.rod(STEEL, corner(x0, z0, a), corner(x1, z1, b), 0.012, sides=4, caps=False)
    # Flèche tombante, contre-flèche lestée, cabine.
    s.box(PAINT, (-0.12, top + 0.06, 0), (0.42, 0.12, 0.34), 0.015)
    s.box(PAINT, (0.06, top - 0.2, 0.3), (0.36, 0.36, 0.28), 0.02)
    s.box(SHADOW, (0.245, top - 0.16, 0.3), (0.01, 0.2, 0.22), 0.0)
    s.box(GLASS, (0.25, top - 0.16, 0.3), (0.01, 0.17, 0.19), 0.0)
    tip = (2.7, top + 0.55, 0)
    for z in (-0.09, 0.09):
        s.rod(STEEL, (0.05, top + 0.06, z), (tip[0], tip[1], z * 0.3), 0.02, sides=5)
        s.rod(STEEL, (0.05, top + 0.12, z), (-1.0, top + 0.18, z), 0.02, sides=5)
    s.rod(STEEL, (0.02, top + 0.3, 0), (tip[0] - 0.2, tip[1] + 0.06, 0), 0.02, sides=5)
    for i in range(9):
        a, b = i / 9, (i + 1) / 9
        side = 0.08 if i % 2 else -0.08
        low = (0.05 + 2.65 * a, top + 0.06 + 0.49 * a, side * (1 - 0.7 * a))
        high = (0.02 + 2.48 * b, top + 0.3 + 0.31 * b, 0)
        s.rod(STEEL, low, high, 0.01, sides=4, caps=False)
    s.box(CONCRETE, (-0.98, top + 0.05, 0), (0.32, 0.3, 0.34), 0.02)
    s.rod(SHADOW, (tip[0] - 0.05, tip[1], 0), (tip[0] - 0.05, 1.5, 0), 0.008, sides=4)
    s.box(STEEL, (tip[0] - 0.05, 1.45, 0), (0.1, 0.14, 0.07), 0.015)
    s.ring(STEEL, (tip[0] - 0.05, 1.33, 0), 0.05, 0.012, axis="Z", sides=8, tube_sides=4)
    # Vieille lampe, sous la cabine.
    s.rod(STEEL, (0.2, top - 0.42, 0.3), (0.36, top - 0.46, 0.3), 0.014, sides=5)
    s.rod(PAINT, (0.36, top - 0.44, 0.3), (0.36, top - 0.52, 0.3), 0.03, 0.075, sides=10)
    s.rod(SIGNAL, (0.36, top - 0.515, 0.3), (0.36, top - 0.53, 0.3), 0.06, sides=10)
    return s


MODELS = [hall_column, hall_beam, hall_rib, hall_wall, quarry_crane]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = build().to_object()
    triangles = len(obj.data.polygons)
    print(f"{build.__name__:14} {triangles:5} triangles")
    assert triangles <= BUDGET, f"{build.__name__} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{build.__name__}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
