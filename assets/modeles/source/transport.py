"""Fabrique le transport routier dans assets/modeles/ : quai de chargement, camion à plateau et son chargement :

    pip install bpy==5.3.1
    python assets/modeles/source/transport.py [nom ...]

Mêmes règles que batiments.py. L'avant regarde +X : la route pour le quai, le sens de marche pour le camion.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import BUDGET, OUT, REACH, bolts, slab, strip
from forme import COPPER, ENAMEL, GLASS, ORE, PAINT, RUBBER, SHADOW, SODIUM, STEEL, Shape

TRUCK_REACH = 0.62  # un camion n'est pas tenu à une cellule : il roule sur la route
BED = (-0.21, 0.235)  # milieu du plateau (x) et hauteur de son plancher


def dock():
    """Quai : une plateforme à hauteur de camion, un portique, une passerelle d'acier qui s'avance vers la route."""
    s = Shape("Body")
    slab(s)
    s.box(PAINT, (-0.06, 0.16, 0), (0.76, 0.14, 0.8), 0.02)
    s.box(STEEL, (-0.06, 0.238, 0), (0.8, 0.02, 0.84), 0.006)
    # Butoirs de caoutchouc et passerelle, côté route.
    for z in (-0.3, 0.3):
        s.box(RUBBER, (0.36, 0.17, z), (0.07, 0.11, 0.12), 0.012)
    s.box(STEEL, (0.4, 0.236, 0), (0.18, 0.018, 0.36), 0.004, tilt=-5)
    for z in (-0.1, 0.0, 0.1):
        s.box(SHADOW, (0.4, 0.248, z), (0.14, 0.008, 0.02), 0.0, tilt=-5)
    # Rouleaux qui mènent du tapis à la passerelle.
    for i in range(7):
        x = -0.38 + 0.105 * i
        s.rod(STEEL, (x, 0.275, -0.17), (x, 0.275, 0.17), 0.024, sides=8)
    for z in (-0.19, 0.19):
        s.box(PAINT, (-0.06, 0.275, z), (0.74, 0.06, 0.025), 0.004)
    # Portique et auvent, ouvert vers la route.
    for z in (-1, 1):
        for x in (-0.36, 0.2):
            s.box(STEEL, (x, 0.5, z * 0.36), (0.05, 0.52, 0.05), 0.006)
        s.rod(STEEL, (-0.34, 0.32, z * 0.36), (0.18, 0.7, z * 0.36), 0.012, sides=6)
        s.box(PAINT, (-0.08, 0.77, z * 0.36), (0.68, 0.05, 0.06), 0.008)
    s.box(PAINT, (-0.06, 0.81, 0), (0.76, 0.03, 0.84), 0.008, tilt=3)
    for i in range(5):
        s.box(STEEL, (-0.36 + 0.15 * i, 0.832 + 0.008 * i, 0), (0.02, 0.018, 0.82), 0.0, tilt=3)
    s.box(ENAMEL, (0.322, 0.76, 0), (0.02, 0.1, 0.5), 0.006)  # panneau du quai, face à la route
    for z in (-0.15, 0, 0.15):
        s.box(SHADOW, (0.334, 0.76, z), (0.006, 0.05, 0.05), 0.0, roll=45)
    strip(s, (0.27, 0.85, 0), 0.4, "z")
    # Coffret, deux caisses en attente.
    s.box(PAINT, (-0.34, 0.36, 0.3), (0.1, 0.2, 0.1), 0.01)
    s.rod(GLASS, (-0.34, 0.4, 0.35), (-0.34, 0.4, 0.36), 0.026, sides=10)
    s.box(COPPER, (0.08, 0.31, -0.31), (0.16, 0.12, 0.13), 0.008, turn=6)
    s.box(COPPER, (-0.12, 0.3, -0.31), (0.14, 0.1, 0.13), 0.008, turn=-4)
    bolts(s, [(x, 0.25, z) for x in (-0.42, 0.3) for z in (-0.38, 0.38)])
    return [(s, None)]


def wheel(s, x, z, side):
    s.rod(RUBBER, (x, 0.075, z - side * 0.03), (x, 0.075, z + side * 0.03), 0.075, sides=14)
    s.rod(STEEL, (x, 0.075, z + side * 0.03), (x, 0.075, z + side * 0.036), 0.042, sides=10)


def truck():
    """Vieux camion à plateau : cabine avancée, calandre d'acier, ridelles de tôle, phares au sodium."""
    s = Shape("Body")
    for z in (-0.09, 0.09):  # longerons
        s.box(STEEL, (-0.03, 0.14, z), (1.06, 0.05, 0.035), 0.004)
    for x in (0.34, -0.22, -0.4):
        s.rod(SHADOW, (x, 0.075, -0.16), (x, 0.075, 0.16), 0.016, sides=6)
        for side in (-1, 1):
            wheel(s, x, side * 0.17, side)
    # Cabine : caisse basse, vitrage en retrait, toit débordant.
    s.box(PAINT, (0.36, 0.235, 0), (0.32, 0.17, 0.4), 0.025)
    s.box(GLASS, (0.35, 0.375, 0), (0.255, 0.13, 0.345), 0.015, top=(0.84, 0.94))
    s.box(PAINT, (0.335, 0.452, 0), (0.27, 0.035, 0.38), 0.014)
    for z in (-0.168, 0.168):
        s.box(PAINT, (0.27, 0.375, z), (0.05, 0.14, 0.025), 0.004)
        s.box(PAINT, (0.455, 0.375, z), (0.022, 0.14, 0.022), 0.004, tilt=9)
        s.box(STEEL, (0.5, 0.36, z * 1.35), (0.02, 0.07, 0.035), 0.004)  # rétroviseurs
        s.rod(STEEL, (0.48, 0.33, z), (0.5, 0.35, z * 1.3), 0.006, sides=5)
        s.rod(SODIUM, (0.52, 0.22, z * 0.82), (0.532, 0.22, z * 0.82), 0.03, sides=10)
        s.box(STEEL, (0.34, 0.155, z * 1.06), (0.2, 0.02, 0.06), 0.004)  # marchepieds
    s.box(STEEL, (0.524, 0.22, 0), (0.014, 0.1, 0.18), 0.003)
    for i in range(4):
        s.box(SHADOW, (0.532, 0.19 + 0.02 * i, 0), (0.006, 0.008, 0.16), 0.0)
    s.box(STEEL, (0.53, 0.14, 0), (0.04, 0.05, 0.4), 0.008)
    s.rod(STEEL, (0.17, 0.2, -0.16), (0.17, 0.52, -0.16), 0.016, sides=8)  # échappement
    s.rod(SHADOW, (0.17, 0.52, -0.16), (0.17, 0.535, -0.16), 0.011, sides=8)
    s.rod(COPPER, (0.0, 0.15, 0.15), (0.14, 0.15, 0.15), 0.04, sides=10)  # réservoir
    # Plateau et ridelles à montants.
    x, floor = BED
    s.box(STEEL, (x, floor - 0.03, 0), (0.7, 0.04, 0.42), 0.006)
    for z in (-1, 1):
        s.box(PAINT, (x, floor + 0.045, z * 0.2), (0.7, 0.1, 0.018), 0.004)
        for i in range(4):
            s.box(STEEL, (x - 0.32 + 0.213 * i, floor + 0.045, z * 0.212), (0.022, 0.12, 0.012), 0.0)
        s.box(SODIUM, (x - 0.352, floor - 0.03, z * 0.16), (0.008, 0.025, 0.045), 0.0)
    s.box(PAINT, (x - 0.345, floor + 0.045, 0), (0.018, 0.1, 0.4), 0.004)
    s.box(PAINT, (x + 0.345, floor + 0.08, 0), (0.018, 0.17, 0.4), 0.004)
    return [(s, None)]


def truck_load():
    """Chargement du plateau : caisses serrées et sangles. L'origine est au plancher : la vue l'étire selon la charge."""
    s = Shape("Body")
    for i, (x, z, w, h, turn) in enumerate(((-0.23, -0.09, 0.18, 0.15, 2), (-0.23, 0.095, 0.18, 0.12, -3), (-0.02, -0.095, 0.2, 0.13, -2),
                                            (-0.02, 0.09, 0.2, 0.16, 3), (0.21, -0.09, 0.2, 0.16, 1), (0.21, 0.095, 0.2, 0.13, -2))):
        s.box(COPPER if i % 2 else ORE, (x, h / 2, z), (w, h, 0.17), 0.008, turn=turn)
        s.box(STEEL, (x, h + 0.002, z), (0.024, 0.006, 0.172), 0.0, turn=turn)
    return [(s, None)]


MODELS = [dock, truck, truck_load]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name = build.__name__
    shape = build()[0][0]
    obj = shape.to_object()
    triangles = len(obj.data.polygons)
    reach = max(max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices)
    print(f"{name:12} {triangles:5} triangles")
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    assert reach <= (REACH if build is dock else TRUCK_REACH), f"{name} déborde : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
