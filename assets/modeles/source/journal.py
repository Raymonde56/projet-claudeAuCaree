"""Fabrique l'endroit où un journal attend (visuels/journaux/), dans assets/modeles/ :

    pip install bpy==5.3.1
    python assets/modeles/source/journal.py

Une caisse, un cahier ouvert et une vieille lanterne pendue au-dessus. « Glass », le verre de la lanterne, est à part :
la vue lui donne sa propre lumière.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from forme import CONCRETE, COVERALL, ORE, PAINT, SCARF, SHADOW, SODIUM, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 1500
CRATE = (0.54, 0.24, 0.42)
TOP = 0.03 + CRATE[1]
POLE = (-0.2, -0.13)
# Même place que LAMP dans visuels/journaux/journal_stand.gd.
LAMP = (0.0, 0.8, -0.02)


def crate(s):
    w, h, d = CRATE
    s.box(PAINT, (0, 0.03 + h / 2, 0), (w - 0.03, h - 0.02, d - 0.03), 0.004)
    for x in (-w / 2 + 0.02, w / 2 - 0.02):
        for z in (-d / 2 + 0.02, d / 2 - 0.02):
            s.box(STEEL, (x, 0.03 + h / 2, z), (0.045, h, 0.045), 0.005)
            s.box(CONCRETE, (x, 0.015, z), (0.07, 0.03, 0.07), 0.004)
    for y in (0.03 + 0.018, TOP - 0.018):
        for z in (-d / 2 + 0.012, d / 2 - 0.012):
            s.box(ORE, (0, y, z), (w - 0.08, 0.034, 0.022), 0.003)
        for x in (-w / 2 + 0.012, w / 2 - 0.012):
            s.box(ORE, (x, y, 0), (0.022, 0.034, d - 0.08), 0.003)


def book(s):
    """Cahier ouvert, tourné de quelques degrés : deux pages qui montent vers la reliure, des lignes écrites à la main."""
    turn, cx, cz = 8.0, 0.045, 0.045
    a = math.radians(turn)

    def at(x, y, z):
        return (cx + x * math.cos(a) + z * math.sin(a), TOP + y, cz - x * math.sin(a) + z * math.cos(a))

    s.box(SCARF, at(0, 0.006, 0), (0.37, 0.012, 0.255), 0.003, turn=turn)
    for side in (-1, 1):
        lean = -side * 5.0
        s.box(COVERALL, at(side * 0.088, 0.026, 0), (0.17, 0.02, 0.235), 0.003, turn=turn, tilt=lean)
        for i in range(6):
            width = 0.125 if i not in (2, 5) else 0.08
            x = side * 0.088 - (0.125 - width) / 2
            lift = 0.0368 - (x - side * 0.088) * side * math.tan(math.radians(5.0))
            s.box(SHADOW, at(x, lift, -0.08 + i * 0.031), (width, 0.0016, 0.006), 0.0, turn=turn, tilt=lean)
    s.rod(SODIUM, at(0.1, 0.047, 0.09), at(0.16, 0.042, -0.03), 0.006, sides=6)


def lantern(s):
    x, z = POLE
    lx, ly, lz = LAMP
    s.tube(STEEL, [(x, 0.03, z), (x, 0.9, z), (x + 0.03, 0.98, z + 0.02), (x + 0.1, 1.01, z + 0.05), (lx, 1.0, lz)],
           [0.016, 0.016, 0.015, 0.014, 0.012], sides=8)
    s.box(STEEL, (x, TOP + 0.02, z), (0.06, 0.04, 0.06), 0.006)
    s.rod(STEEL, (lx, 1.0, lz), (lx, ly + 0.12, lz), 0.005, sides=6)
    s.rod(ORE, (lx, ly + 0.075, lz), (lx, ly + 0.125, lz), 0.075, 0.02, sides=12)
    s.rod(ORE, (lx, ly - 0.1, lz), (lx, ly - 0.07, lz), 0.07, 0.062, sides=12)
    for i in range(6):
        a = 2 * math.pi * (i + 0.5) / 6
        px, pz = lx + math.cos(a) * 0.06, lz + math.sin(a) * 0.06
        s.rod(STEEL, (px, ly - 0.075, pz), (px, ly + 0.08, pz), 0.005, sides=5)


def journal_stand():
    s = Shape("Body")
    crate(s)
    book(s)
    lantern(s)
    glass = Shape("Glass")
    x, y, z = LAMP
    glass.rod(SODIUM, (x, y - 0.07, z), (x, y + 0.076, z), 0.05, sides=12)
    return [(s, None), (glass, None)]


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    triangles = sum(len(shape.to_object(False).data.polygons) for shape, _ in journal_stand())
    assert triangles <= BUDGET, f"{triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / "journal_stand.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"journal_stand {triangles} triangles")
