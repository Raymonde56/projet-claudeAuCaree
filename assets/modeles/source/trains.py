"""Fabrique la locomotive, le wagon, leur essieu et la gare dans assets/modeles/ (demande de Delixima, Issue 105) :

    pip install bpy==5.3.1
    python assets/modeles/source/trains.py [nom ...]

Mêmes règles que transport.py. Le train regarde vers +X ; ses essieux sont à part, visuels/transport/ les fait tourner.
La gare est dessinée voie derrière elle (-X), puis retournée à l'export, comme le quai.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
from batiments import bolts, extrude, hazard, slab
from forme import CONCRETE, ENAMEL, GLASS, PAINT, RUBBER, SCARF, SHADOW, SIGNAL, SODIUM, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 3600
REACH = 0.53
WHEEL_RADIUS = 0.1
GAUGE = 0.42


def _bogie(s, x):
    for z in (-0.262, 0.262):
        s.box(SHADOW, (x, 0.13, z), (0.44, 0.07, 0.03), 0.008)
        for dx in (-0.13, 0.13):
            s.box(STEEL, (x + dx, 0.105, z * 1.04), (0.06, 0.06, 0.03), 0.004)
        s.rod(STEEL, (x, 0.13, z), (x, 0.2, z), 0.022, sides=8)
    s.box(SHADOW, (x, 0.16, 0), (0.12, 0.05, 0.5), 0.0)


def _coupler(s, x):
    way = 1 if x > 0 else -1
    s.box(STEEL, (x - way * 0.03, 0.2, 0), (0.12, 0.05, 0.07), 0.006)
    for z in (-0.19, 0.19):
        s.rod(STEEL, (x - way * 0.07, 0.215, z), (x, 0.215, z), 0.018, sides=8)
        s.rod(STEEL, (x, 0.215, z), (x + way * 0.012, 0.215, z), 0.04, sides=12)


def train_loco():
    """Locomotive de manœuvre remise en service par l'IA : long capot nervuré, cabine vide, bande de lampes."""
    s = Shape("Body")
    s.box(STEEL, (0, 0.235, 0), (1.66, 0.07, 0.6), 0.01)
    s.box(SHADOW, (0, 0.17, 0), (0.42, 0.11, 0.42), 0.012)
    for x in (-0.52, 0.52):
        _bogie(s, x)
    for x in (-0.86, 0.86):
        _coupler(s, x)
    # Passerelles et garde-corps, de chaque côté du capot.
    for z in (-0.292, 0.292):
        s.box(STEEL, (0.18, 0.285, z), (1.28, 0.02, 0.05), 0.0)
        for i in range(6):
            s.rod(STEEL, (-0.38 + i * 0.235, 0.29, z), (-0.38 + i * 0.235, 0.46, z), 0.007, sides=5)
        s.rod(STEEL, (-0.38, 0.46, z), (0.795, 0.46, z), 0.008, sides=5)
    # Long capot, pans coupés, grilles et trappes.
    extrude(s, PAINT, [(-0.2, 0.27), (0.2, 0.27), (0.2, 0.55), (0.14, 0.61), (-0.14, 0.61), (-0.2, 0.55)], -0.24, 0.72, "x")
    for z in (-0.204, 0.204):
        for i in range(5):
            s.box(STEEL, (-0.14 + i * 0.19, 0.41, z), (0.15, 0.2, 0.012), 0.0)
            for y in (0.35, 0.39, 0.43, 0.47):
                s.box(SHADOW, (-0.14 + i * 0.19, y, z * 1.035), (0.125, 0.014, 0.006), 0.0)
    for x in (0.02, 0.44):
        s.rod(STEEL, (x, 0.6, 0), (x, 0.635, 0), 0.095, sides=16)
        s.rod(SHADOW, (x, 0.635, 0), (x, 0.64, 0), 0.075, sides=16)
        for turn in (0, 60, 120):
            s.box(STEEL, (x, 0.643, 0), (0.15, 0.006, 0.014), 0.0, turn=turn)
    s.rod(STEEL, (0.23, 0.6, 0.06), (0.23, 0.72, 0.06), 0.024, sides=10)
    # Nez : bandes de danger, phares, chasse-pierres.
    hazard(s, (0.728, -0.19), (0.0, 0.0475), 9, 0.34, (0.012, 0.09, 0.0475))
    s.box(STEEL, (0.725, 0.5, 0), (0.02, 0.1, 0.34), 0.006)
    s.box(SIGNAL, (0.737, 0.5, 0), (0.012, 0.045, 0.28), 0.0)
    for x, way in ((0.84, 1), (-0.84, -1)):
        s.box(SCARF, (x, 0.235, 0), (0.02, 0.075, 0.58), 0.0)
        s.box(STEEL, (x - way * 0.01, 0.12, 0), (0.03, 0.08, 0.5), 0.006, tilt=way * 14)
    # Cabine : personne derrière les vitres.
    s.box(PAINT, (-0.51, 0.5, 0), (0.5, 0.48, 0.57), 0.02)
    extrude(s, STEEL, [(-0.31, 0.735), (0.31, 0.735), (0.2, 0.795), (-0.2, 0.795)], -0.79, -0.23, "x")
    for z in (-0.287, 0.287):
        for x in (-0.62, -0.4):
            s.box(SHADOW, (x, 0.6, z), (0.17, 0.17, 0.01), 0.004)
            s.box(GLASS, (x, 0.6, z * 1.018), (0.14, 0.14, 0.006), 0.0)
        s.box(ENAMEL, (-0.51, 0.4, z * 1.01), (0.26, 0.075, 0.005), 0.0)
        s.box(STEEL, (-0.51, 0.31, z), (0.5, 0.014, 0.014), 0.0)
    for x in (-0.763, -0.257):
        s.box(SHADOW, (x, 0.62, 0), (0.012, 0.16, 0.45), 0.003)
        for z in (-0.115, 0.115):
            s.box(GLASS, (x, 0.62, z), (0.02, 0.13, 0.19), 0.0)
    s.box(SIGNAL, (-0.768, 0.44, 0), (0.012, 0.04, 0.3), 0.0)
    # Le liseré de l'IA court sur le toit, comme sur les camions.
    s.box(SIGNAL, (-0.51, 0.803, 0), (0.42, 0.014, 0.05), 0.0)
    s.rod(STEEL, (-0.65, 0.79, 0.14), (-0.65, 0.98, 0.14), 0.008, sides=5)
    return s


def train_wagon():
    """Wagon tombereau : la cargaison se compte depuis la caméra haute."""
    s = Shape("Body")
    s.box(STEEL, (0, 0.225, 0), (1.44, 0.05, 0.56), 0.008)
    for x in (-0.45, 0.45):
        _bogie(s, x)
    for x in (-0.75, 0.75):
        _coupler(s, x)
    s.box(STEEL, (0, 0.262, 0), (1.42, 0.026, 0.58), 0.0)
    for z in (-0.29, 0.29):
        s.box(PAINT, (0, 0.375, z), (1.42, 0.21, 0.022), 0.004)
        s.box(STEEL, (0, 0.485, z), (1.46, 0.024, 0.042), 0.005)
        for i in range(7):
            s.box(STEEL, (-0.69 + i * 0.23, 0.37, z * 1.05), (0.032, 0.21, 0.02), 0.0)
        s.box(ENAMEL, (0.345, 0.385, z * 1.044), (0.15, 0.08, 0.004), 0.0)
    for x in (-0.71, 0.71):
        s.box(PAINT, (x, 0.375, 0), (0.022, 0.21, 0.58), 0.004)
        s.box(STEEL, (x, 0.485, 0), (0.042, 0.024, 0.6), 0.005)
        for z in (-0.14, 0.14):
            s.box(STEEL, (x * 1.02, 0.37, z), (0.02, 0.21, 0.03), 0.0)
    # Échelle d'un bout, volant de frein de l'autre.
    for y in (0.29, 0.35, 0.41):
        s.box(STEEL, (-0.63, y, 0.322), (0.1, 0.01, 0.01), 0.0)
    s.ring(STEEL, (0.75, 0.42, 0.2), 0.045, 0.007, axis="X", sides=12, tube_sides=5)
    return s


def train_axle():
    """Essieu, axe le long de Z, centré : deux roues à boudin."""
    s = Shape("Body")
    s.rod(SHADOW, (0, 0, -0.24), (0, 0, 0.24), 0.02, sides=8)
    for way in (-1, 1):
        z = way * GAUGE / 2
        s.rod(STEEL, (0, 0, z - 0.018), (0, 0, z + 0.018), WHEEL_RADIUS, sides=18)
        s.rod(STEEL, (0, 0, z - way * 0.03), (0, 0, z - way * 0.018), WHEEL_RADIUS + 0.014, sides=18)
        for turn in (0, pi / 2):
            s.rod(SHADOW, (0.075 * cos(turn), 0.075 * sin(turn), z + way * 0.02), (-0.075 * cos(turn), -0.075 * sin(turn), z + way * 0.02), 0.009, sides=4)
    return s


def station():
    """Gare de marchandises : plateau à rouleaux sous un auvent, sémaphore, et l'horloge arrêtée d'avant."""
    s = Shape("Body")
    slab(s)
    s.box(CONCRETE, (-0.03, 0.13, 0), (0.88, 0.12, 0.9), 0.015)
    s.box(ENAMEL, (-0.44, 0.192, 0), (0.035, 0.006, 0.88), 0.0)
    for i in range(8):
        s.rod(STEEL, (-0.36 + i * 0.105, 0.18, -0.27), (-0.36 + i * 0.105, 0.18, 0.27), 0.024, sides=8)
    for z in (-0.3, 0.3):
        s.box(STEEL, (0.0, 0.195, z), (0.82, 0.05, 0.035), 0.005)
    # Auvent : quatre poteaux, toit de tôle à un pan qui penche vers l'usine, lampe côté voie.
    for z in (-0.4, 0.4):
        for x, high in ((-0.3, 0.78), (0.3, 0.68)):
            s.box(STEEL, (x, 0.19 + (high - 0.19) / 2, z), (0.045, high - 0.19, 0.045), 0.004)
            s.box(STEEL, (x, 0.2, z), (0.1, 0.02, 0.09), 0.003)
        s.box(STEEL, (0, 0.725, z), (0.78, 0.04, 0.035), 0.0, tilt=-9.5)
        s.rod(STEEL, (-0.3, 0.6, z), (-0.13, 0.735, z), 0.012, sides=5)
    # Toit ouvert au milieu : on voit la marchandise passer dessous.
    for z in (-0.33, 0.33):
        s.box(PAINT, (0, 0.765, z), (0.94, 0.022, 0.3), 0.004, tilt=-9.5)
        for i in range(4):
            s.box(STEEL, (-0.36 + i * 0.24, 0.783 - (-0.0 + (-0.36 + i * 0.24) * 0.167), z), (0.018, 0.018, 0.3), 0.0, tilt=-9.5)
    s.box(STEEL, (-0.45, 0.84, 0), (0.035, 0.05, 0.96), 0.005)
    s.box(SIGNAL, (-0.473, 0.84, 0), (0.014, 0.03, 0.7), 0.0)
    # L'horloge de l'ancienne gare, arrêtée.
    s.rod(STEEL, (-0.47, 0.67, 0.0), (-0.43, 0.67, 0.0), 0.095, sides=20)
    s.rod(ENAMEL, (-0.476, 0.67, 0.0), (-0.47, 0.67, 0.0), 0.08, sides=20)
    s.box(SHADOW, (-0.479, 0.69, 0.0), (0.004, 0.055, 0.01), 0.0)
    s.box(SHADOW, (-0.479, 0.67, 0.018), (0.004, 0.01, 0.042), 0.0)
    s.rod(STEEL, (-0.45, 0.76, 0), (-0.45, 0.82, 0), 0.012, sides=6)
    # Coffret de l'ancien chef de gare.
    s.box(PAINT, (0.34, 0.3, 0.4), (0.12, 0.2, 0.08), 0.008)
    s.box(SODIUM, (0.34, 0.41, 0.4), (0.05, 0.014, 0.04), 0.0)
    bolts(s, [(-0.34, 0.215, -0.44), (0.34, 0.215, -0.44)])
    return s


MODELS = [train_loco, train_wagon, train_axle, station]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name = build.__name__
    obj = build().to_object()
    if name == "station":
        # Repère de Blender : un demi-tour autour de la verticale.
        obj.data.transform(Matrix.Rotation(pi, 4, "Z"))
    triangles = len(obj.data.polygons)
    reach = max(max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices)
    print(f"{name:12} {triangles:5} triangles, déborde de {reach:.3f} m")
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    assert name != "station" or reach <= REACH, f"{name} dépasse de sa cellule : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
