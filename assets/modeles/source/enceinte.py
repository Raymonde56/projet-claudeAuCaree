"""Fabrique l'enceinte de l'usine et les feux des habitants, montrés par la cinématique d'un nouveau chapitre
(visuels/cinematique/), dans assets/modeles/ :

    pip install bpy==5.3.1
    python assets/modeles/source/enceinte.py [nom ...]

La clôture court le long de X, sa face extérieure vers +Z. Tout tient au-dessus du sol : la cinématique l'y enfonce.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from forme import CONCRETE, COPPER, ORE, PAINT, RUBBER, SHADOW, SIGNAL, SODIUM, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 2500
FENCE_HEIGHT = 1.12
# Mêmes mesures que visuels/cinematique/perimeter.gd.
LEAF_WIDTH = 1.84
RAIL_LENGTH = 7.6


def fence_panel():
    """Un mètre de grille : muret, deux lisses, barreaux pointus. Deux panneaux voisins partagent leur poteau."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.07, 0), (1.0, 0.14, 0.15), 0.0)
    for x in (-0.5, 0.5):
        s.box(STEEL, (x, 0.6, 0), (0.055, 1.2, 0.055), 0.006)
        s.box(STEEL, (x, 1.21, 0), (0.08, 0.025, 0.08), 0.006)
    for y in (0.24, 1.0):
        s.box(STEEL, (0, y, 0), (0.95, 0.035, 0.026), 0.0)
    for i in range(1, 8):
        x = -0.5 + i / 8
        s.rod(PAINT, (x, 0.13, 0), (x, FENCE_HEIGHT - 0.06, 0), 0.011, sides=6)
        s.rod(PAINT, (x, FENCE_HEIGHT - 0.06, 0), (x, FENCE_HEIGHT, 0), 0.017, 0.001, sides=6)
    return [(s, None)]


def gate_leaf():
    """Vantail coulissant : cadre d'acier, bas en tôle peinte, haut à barreaux, écharpe, deux galets sur le rail."""
    s = Shape("Body")
    half, low, high = LEAF_WIDTH / 2, 0.1, 1.16
    for x in (-half + 0.03, half - 0.03):
        s.box(STEEL, (x, (low + high) / 2, 0), (0.06, high - low, 0.05), 0.006)
    for y in (low + 0.025, 0.5, high - 0.025):
        s.box(STEEL, (0, y, 0), (LEAF_WIDTH - 0.12, 0.05, 0.042), 0.0)
    s.box(PAINT, (0, 0.312, 0), (LEAF_WIDTH - 0.12, 0.33, 0.014), 0.0)
    for i in range(1, 9):  # nervures de la tôle
        s.box(PAINT, (-half + 0.06 + i * (LEAF_WIDTH - 0.12) / 9, 0.312, 0), (0.022, 0.32, 0.03), 0.0)
    for i in range(1, 14):
        x = -half + 0.06 + i * (LEAF_WIDTH - 0.12) / 14
        s.rod(PAINT, (x, 0.52, 0), (x, high - 0.045, 0), 0.010, sides=6)
    for z in (-0.031, 0.031):  # écharpe, plaquée de chaque côté des barreaux
        s.box(STEEL, (0, 0.812, z), (1.78, 0.03, 0.012), 0.0, tilt=math.degrees(math.atan2(0.55, 1.68)))
    for x in (-half + 0.3, half - 0.3):
        s.rod(STEEL, (x, 0.075, -0.018), (x, 0.075, 0.018), 0.055, sides=14)
        s.rod(RUBBER, (x, 0.075, -0.03), (x, 0.075, 0.03), 0.02, sides=8)
        for z in (-0.036, 0.036):
            s.box(STEEL, (x, 0.1, z), (0.07, 0.1, 0.008), 0.0)
    return [(s, None)]


def gate_pillar():
    """Pilier du portail : béton, chapeau d'acier et lampe, sodium tant que l'IA ne le tient pas."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.06, 0), (0.32, 0.12, 0.32), 0.015)
    s.box(CONCRETE, (0, 0.72, 0), (0.25, 1.24, 0.25), 0.02)
    s.box(STEEL, (0, 1.355, 0), (0.29, 0.035, 0.29), 0.008)
    s.rod(STEEL, (0, 1.37, 0), (0, 1.41, 0), 0.07, 0.06, sides=12)
    s.rod(SIGNAL, (0, 1.41, 0), (0, 1.52, 0), 0.05, sides=12)
    s.rod(STEEL, (0, 1.52, 0), (0, 1.555, 0), 0.075, 0.03, sides=12)
    for a in range(4):
        x, z = math.cos(math.pi * (a + 0.5) / 2) * 0.062, math.sin(math.pi * (a + 0.5) / 2) * 0.062
        s.rod(STEEL, (x, 1.4, z), (x, 1.53, z), 0.006, sides=6)
    s.box(SIGNAL, (0, 0.95, 0.128), (0.03, 0.36, 0.012), 0.0)
    s.box(PAINT, (0, 0.55, 0.13), (0.13, 0.17, 0.02), 0.004)  # coffret de commande
    s.box(SHADOW, (0, 0.58, 0.141), (0.07, 0.04, 0.004), 0.0)
    s.pipe(COPPER, [(0.045, 0.47, 0.135), (0.045, 0.2, 0.135), (0.045, 0.02, 0.17)], 0.010, sides=6)
    return [(s, None)]


def gate_rail():
    """Seuil de béton et rail où roulent les vantaux, d'un refoulement à l'autre."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.006, 0), (RAIL_LENGTH, 0.012, 0.16), 0.0)
    s.box(STEEL, (0, 0.016, 0), (RAIL_LENGTH, 0.012, 0.022), 0.0)
    for x in (-RAIL_LENGTH / 2 + 0.03, RAIL_LENGTH / 2 - 0.03):
        s.box(STEEL, (x, 0.05, 0), (0.05, 0.1, 0.06), 0.004)
    return [(s, None)]


def brazier():
    """Feu de camp des habitants : un bidon percé, plein de bois."""
    s = Shape("Body")
    s.rod(ORE, (0, 0.03, 0), (0, 0.38, 0), 0.13, sides=16, caps=False)
    s.rod(SHADOW, (0, 0.03, 0), (0, 0.33, 0), 0.122, sides=16)
    s.rod(SODIUM, (0, 0.33, 0), (0, 0.335, 0), 0.115, sides=16)
    for y in (0.03, 0.2, 0.38):
        s.ring(STEEL, (0, y, 0), 0.13, 0.008, sides=16, tube_sides=5)
    for i in range(8):
        a = 2 * math.pi * i / 8
        s.rod(SODIUM, (math.cos(a) * 0.122, 0.11, math.sin(a) * 0.122), (math.cos(a) * 0.1335, 0.11, math.sin(a) * 0.1335), 0.018, sides=6)
    for i, (x, z) in enumerate(((0.05, 0.02), (-0.04, 0.05), (0.0, -0.06), (-0.05, -0.02))):
        s.rod(COPPER, (x, 0.3, z), (x * 2.6, 0.46 + 0.02 * i, z * 2.4), 0.018, 0.015, sides=6)
    return [(s, None)]


MODELS = [fence_panel, gate_leaf, gate_pillar, gate_rail, brazier]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    triangles = sum(len(shape.to_object(False).data.polygons) for shape, _ in build())
    assert triangles <= BUDGET, f"{build.__name__} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{build.__name__}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{build.__name__:16} {triangles:5} triangles")


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
