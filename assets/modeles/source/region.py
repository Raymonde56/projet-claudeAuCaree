"""Fabrique les pièces de la maquette de la région dans assets/modeles/ (Issue 105) :

    pip install bpy==5.3.1
    python assets/modeles/source/region.py [nom ...]

Mêmes règles que construire.py. Une maquette grossit ce qui compte : l'usine tient sur son terrain de 24 cellules sur 16,
mais ses cheminées et ses toits se lisent de très loin. La caméra regarde depuis +Z.
"""
import math
import random
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import extrude
from forme import CONCRETE, COPPER, GLASS, ORE, PAINT, RUBBER, SHADOW, SIGNAL, SODIUM, STEEL, WOOD, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 6000


def region_factory():
    """L'usine fermée : halle à sheds, avancée des quais vers l'est, deux cheminées, silos, et le mât de l'IA."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.1, 0), (23.6, 0.2, 15.6), 0.04)
    # Halle : soubassement, bardage, bandeau vitré allumé, poteaux.
    left, right, back, front, wall = -10.5, 6.0, -6.4, 5.6, 3.1
    wide, deep = right - left, front - back
    mid_x, mid_z = (left + right) / 2, (front + back) / 2
    s.box(CONCRETE, (mid_x, 0.6, mid_z), (wide, 0.9, deep), 0.03)
    s.box(PAINT, (mid_x, (wall + 1.0) / 2, mid_z), (wide - 0.12, wall - 1.0, deep - 0.12), 0.0)
    for i in range(9):
        x = left + 0.1 + i * (wide - 0.2) / 8
        s.box(STEEL, (x, wall / 2 + 0.1, front - 0.02), (0.22, wall, 0.2), 0.0)
        if i < 8:
            c = x + (wide - 0.2) / 16
            s.box(SHADOW, (c, 1.85, front - 0.05), (1.62, 0.92, 0.06), 0.0)
            for k in range(3):
                s.box(SIGNAL if (i + k) % 5 else GLASS, (c - 0.52 + k * 0.52, 1.85, front - 0.01), (0.46, 0.8, 0.04), 0.0)
    for i in range(5):
        z = back + 0.1 + i * (deep - 0.2) / 4
        s.box(STEEL, (left + 0.02, wall / 2 + 0.1, z), (0.2, wall, 0.22), 0.0)
    # Sheds : pan plein vers le nord, vitrage raide vers le sud.
    teeth = 5
    pitch = deep / teeth
    for i in range(teeth):
        z0 = back + i * pitch
        z1 = z0 + pitch
        extrude(s, PAINT, [(z0, wall - 0.05), (z1, wall - 0.05), (z1 - 0.28, wall + 1.45)], left, right, "x")
        lean = math.degrees(math.atan2(0.28, 1.5))
        for k in range(8):
            x = left + (k + 0.5) * wide / 8
            s.box(SIGNAL if (i * 3 + k) % 7 else GLASS, (x, wall + 0.68, z1 - 0.1), (wide / 8 - 0.22, 1.0, 0.05), 0.0, roll=-lean)
        s.box(STEEL, (mid_x, wall + 1.47, z1 - 0.28), (wide + 0.1, 0.09, 0.16), 0.0)
        for k in range(1, 8):
            s.box(STEEL, (left + k * wide / 8, wall + 0.72, z0 + pitch * 0.5), (0.05, 0.05, pitch * 0.96), 0.0, roll=-math.degrees(math.atan2(1.5, pitch - 0.28)))
    # Ventilateurs et passerelle.
    for x, z in ((-8.6, -4.6), (-3.2, 0.2), (2.6, -2.2), (-6.0, 2.6)):
        s.rod(STEEL, (x, wall + 0.4, z), (x, wall + 1.75, z), 0.26, sides=10)
        s.rod(STEEL, (x, wall + 1.75, z), (x, wall + 1.95, z), 0.42, 0.1, sides=10)
    # Avancée des quais : portes, auvent, butoirs, lampes, place par place.
    s.box(CONCRETE, (7.6, 0.55, -0.4), (3.3, 0.8, 12.4), 0.03)
    s.box(PAINT, (7.6, 1.55, -0.4), (3.2, 1.3, 12.3), 0.0)
    s.box(STEEL, (7.7, 2.27, -0.4), (3.7, 0.14, 12.7), 0.02)
    s.box(STEEL, (9.75, 2.02, -0.4), (1.2, 0.08, 12.2), 0.0, tilt=-7)
    for i in range(8):
        z = -5.9 + i * 1.57
        s.box(RUBBER, (9.22, 1.25, z), (0.12, 1.3, 1.2), 0.0)
        s.box(STEEL, (9.28, 1.18, z), (0.08, 1.1, 0.96), 0.0)
        for y in (0.9, 1.18, 1.46):
            s.box(SHADOW, (9.325, y, z), (0.012, 0.03, 0.94), 0.0)
        for side in (-0.38, 0.38):
            s.box(RUBBER, (9.34, 0.52, z + side), (0.14, 0.24, 0.2), 0.0)
        s.box(SIGNAL, (9.32, 1.98, z), (0.1, 0.07, 0.5), 0.0)
        s.box(SIGNAL, (10.6, 0.215, z + 0.78), (1.8, 0.02, 0.07), 0.0)
    # Cheminées à anneaux.
    for x, z, high in ((-8.9, -7.0, 10.5), (-6.9, -7.0, 8.8)):
        s.box(CONCRETE, (x, 0.7, z), (1.5, 1.2, 1.3), 0.05)
        s.rod(CONCRETE, (x, 1.2, z), (x, high, z), 0.56, 0.36, sides=16)
        for y in (3.2, 5.6, high - 0.5):
            s.rod(STEEL, (x, y, z), (x, y + 0.14, z), 0.56 - 0.2 * y / high + 0.05, sides=16)
        s.rod(SHADOW, (x, high, z), (x, high + 0.02, z), 0.29, sides=14)
    # Silos et conduites à l'est, réservoir devant.
    for x in (2.2, 3.9, 5.6):
        s.rod(STEEL, (x, 0.2, -7.0), (x, 4.7, -7.0), 0.72, sides=16)
        s.rod(PAINT, (x, 4.7, -7.0), (x, 5.3, -7.0), 0.74, 0.12, sides=16)
        for y in (1.6, 3.1):
            s.rod(STEEL, (x, y, -7.0), (x, y + 0.09, -7.0), 0.76, sides=16)
    s.pipe(COPPER, [(2.2, 5.3, -7.0), (2.2, 5.9, -6.6), (2.2, 5.9, -4.4), (2.2, 4.2, -4.2)], 0.11)
    s.pipe(COPPER, [(5.6, 5.3, -7.0), (5.6, 6.1, -6.5), (5.6, 6.1, -2.6), (5.6, 4.0, -2.4)], 0.11)
    s.rod(PAINT, (-9.6, 0.95, 6.7), (-6.6, 0.95, 6.7), 0.62, sides=16)
    for x in (-9.2, -7.0):
        s.box(CONCRETE, (x, 0.4, 6.7), (0.3, 0.5, 1.2), 0.0)
    # Mât de l'IA : un treillis droit et propre au milieu des vieilles tôles.
    for x, z in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)):
        s.rod(STEEL, (-2.0 + x, wall, -1.0 + z), (-2.0 + x * 0.35, 9.0, -1.0 + z * 0.35), 0.06, sides=5)
    for i in range(7):
        y, k = wall + 0.8 + i * 0.85, 1.0 - 0.65 * (0.8 + i * 0.85) / 5.9
        for turn in (0, 90):
            s.box(STEEL, (-2.0, y, -1.0), (1.05 * k, 0.05, 1.05 * k), 0.0, turn=turn)
    s.box(SIGNAL, (-2.0, 9.35, -1.0), (0.62, 0.7, 0.62), 0.05)
    s.rod(STEEL, (-2.0, 9.7, -1.0), (-2.0, 11.2, -1.0), 0.04, 0.02, sides=5)
    # Porte d'usine et caisses devant la façade.
    dice = random.Random(3)
    for i in range(9):
        s.box((PAINT, STEEL, WOOD)[i % 3], (1.0 + (i % 5) * 0.95, 0.45 + 0.5 * (i // 5), 6.7 + dice.uniform(-0.1, 0.1)), (0.8, 0.5, 0.8), 0.02, turn=dice.uniform(-8, 8))
    return s


def region_headframe():
    """Chevalement de la mine : deux molettes, jambes de force, salle des machines, tapis vers la trémie."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.1, 0), (4.2, 0.3, 3.4), 0.04)
    top = 7.2
    legs = [(x, z) for x in (-0.8, 0.8) for z in (-0.8, 0.8)]
    for x, z in legs:
        s.rod(STEEL, (x, 0.2, z), (x * 0.7, top, z * 0.7), 0.1, sides=6)
    for z in (-0.8, 0.8):
        s.rod(STEEL, (4.4, 0.0, z * 1.3), (0.5, top, z * 0.7), 0.12, sides=6)
    for i in range(6):
        a, b = 0.4 + i * 1.12, 0.4 + (i + 1) * 1.12
        k, m = 0.8 - 0.24 * a / top, 0.8 - 0.24 * b / top
        for (x0, z0), (x1, z1) in (((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1)), ((-1, -1), (-1, 1))):
            s.rod(STEEL, (x0 * k, a, z0 * k), (x1 * m, b, z1 * m), 0.04, sides=4, caps=False)
    s.box(PAINT, (0, top + 0.1, 0), (2.4, 0.2, 1.9), 0.02)
    for z in (-0.45, 0.45):
        s.ring(STEEL, (0, top + 1.1, z), 0.95, 0.09, axis="Z", sides=20, tube_sides=5)
        for i in range(4):
            a = math.pi * i / 4
            s.rod(STEEL, (0.95 * math.cos(a), top + 1.1 + 0.95 * math.sin(a), z), (-0.95 * math.cos(a), top + 1.1 - 0.95 * math.sin(a), z), 0.035, sides=4)
        s.rod(SHADOW, (0.95, top + 1.1, z), (5.8, 1.6, z), 0.03, sides=4)
        s.rod(SHADOW, (-0.95, top + 1.1, z), (-0.3, 0.3, z), 0.03, sides=4)
    s.box(SODIUM, (0, top + 2.25, 0), (0.18, 0.18, 0.18), 0.0)
    # Salle des machines.
    s.box(CONCRETE, (6.7, 0.8, 0), (2.6, 1.6, 2.8), 0.03)
    extrude(s, STEEL, [(-1.6, 1.6), (1.6, 1.6), (0, 2.5)], 5.3, 8.1, "x")
    for x in (6.1, 7.3):
        s.box(SIGNAL, (x, 0.95, 1.41), (0.6, 0.6, 0.04), 0.0)
    # Tapis montant et trémie.
    s.box(STEEL, (-3.3, 2.5, 0), (5.2, 0.3, 0.8), 0.0, tilt=-32)
    s.box(RUBBER, (-3.35, 2.68, 0), (5.1, 0.06, 0.6), 0.0, tilt=-32)
    for x, y in ((-2.0, 1.6), (-4.2, 3.0)):
        for z in (-0.35, 0.35):
            s.rod(STEEL, (x, 0, z), (x, y, z), 0.06, sides=4)
    s.box(PAINT, (-6.2, 3.3, 0), (1.9, 1.9, 1.9), 0.04)
    s.rod(PAINT, (-6.2, 2.4, 0), (-6.2, 1.5, 0), 1.1, 0.35, sides=4)
    for x in (-7.0, -5.4):
        for z in (-0.8, 0.8):
            s.rod(STEEL, (x, 0, z), (x, 2.5, z), 0.08, sides=5)
    return s


def region_heap():
    """Tas de minerai."""
    s = Shape("Body")
    s.ball(ORE, (0, 0.1, 0), 1.0, (1.25, 0.85, 1.0), detail=3, rough=0.16, seed=6)
    return s


def region_wagon():
    """Wagon abandonné, porte entrouverte, sur ses deux bogies. Le long de X."""
    s = Shape("Body")
    s.box(STEEL, (0, 0.55, 0), (4.4, 0.16, 1.15), 0.02)
    s.box(PAINT, (0, 1.4, 0), (4.3, 1.55, 1.2), 0.03)
    extrude(s, STEEL, [(-0.68, 2.15), (0.68, 2.15), (0.4, 2.42), (-0.4, 2.42)], -2.2, 2.2, "x")
    for x in (-1.9, -1.25, 1.25, 1.9):
        for z in (-0.62, 0.62):
            s.box(STEEL, (x, 1.4, z), (0.08, 1.5, 0.05), 0.0)
    for z in (-1, 1):
        s.box(SHADOW, (0.35, 1.35, z * 0.605), (0.9, 1.3, 0.02), 0.0)
        s.box(STEEL, (-0.35, 1.35, z * 0.65), (1.0, 1.35, 0.05), 0.0)
    for x in (-1.5, 1.5):
        s.box(SHADOW, (x, 0.36, 0), (1.1, 0.2, 0.7), 0.0)
        for dx in (-0.36, 0.36):
            for z in (-0.4, 0.4):
                s.rod(STEEL, (x + dx, 0.26, z - 0.05), (x + dx, 0.26, z + 0.05), 0.26, sides=14)
    for x in (-2.3, 2.3):
        s.box(STEEL, (x, 0.55, 0), (0.3, 0.12, 0.16), 0.0)
    return s


MODELS = [region_factory, region_headframe, region_heap, region_wagon]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = build().to_object()
    triangles = len(obj.data.polygons)
    print(f"{build.__name__:16} {triangles:5} triangles")
    assert triangles <= BUDGET, f"{build.__name__} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{build.__name__}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
