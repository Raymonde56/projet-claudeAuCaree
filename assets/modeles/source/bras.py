"""Fabrique la filière des bras robotisés dans assets/modeles/ : tréfileuse, bobineuse, chaîne de bras, et leurs trois
produits (fil, moteur, bras) :

    pip install bpy==5.3.1
    python assets/modeles/source/bras.py [nom ...]

Mêmes règles que batiments.py. L'avant, côté sortie, regarde +X.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import BUDGET, OUT, REACH, bolts, outlet, slab, strip
from forme import COPPER, ENAMEL, GLASS, PAINT, SHADOW, STEEL, Shape

CARGO_BUDGET = 250  # ce qui roule sur les tapis se compte par centaines


def spool(s, center, half, core, flange, axis, turns, wire=STEEL, sides=16):
    """Bobine : deux joues émaillées, et des tours de fil serrés entre elles."""
    way = {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis]
    at = lambda d: tuple(c + w * d for c, w in zip(center, way))
    for side in (-1, 1):
        s.rod(ENAMEL, at(side * half), at(side * (half + 0.014)), flange, sides=sides)
    pitch = 2 * half / turns
    for i in range(turns):
        d = -half + pitch * i
        middle = d + pitch / 2
        s.rod(wire, at(d), at(middle), core * 0.93, core, sides=sides, caps=False)
        s.rod(wire, at(middle), at(d + pitch), core, core * 0.93, sides=sides, caps=False)


def wire_mill():
    """Tréfileuse : un grand tambour tire le fil à travers trois filières, un dévidoir de métal attend derrière."""
    s = Shape("Body")
    slab(s)
    s.box(PAINT, (0.0, 0.17, 0), (0.8, 0.17, 0.66), 0.025)
    s.box(STEEL, (0.0, 0.262, 0), (0.83, 0.025, 0.69), 0.006)
    for z in (-1, 1):  # flasques du tambour, avec leurs paliers
        s.box(PAINT, (0.12, 0.42, z * 0.25), (0.2, 0.32, 0.05), 0.012, top=(0.55, 1.0))
        s.rod(COPPER, (0.12, 0.55, z * 0.22), (0.12, 0.55, z * 0.295), 0.05, sides=12)
        s.rod(STEEL, (0.12, 0.55, z * 0.295), (0.12, 0.55, z * 0.31), 0.03, sides=8)
        for y in (0.13, 0.18):
            s.box(SHADOW, (-0.12, y + 0.02, z * 0.331), (0.24, 0.022, 0.01), 0.0)
        s.box(STEEL, (0.22, 0.17, z * 0.331), (0.16, 0.11, 0.01), 0.004)
    # Trois filières en ligne, de plus en plus fines, et le fil qui les traverse.
    for i, x in enumerate((-0.33, -0.24, -0.15)):
        size = 0.17 - 0.025 * i
        s.box(STEEL, (x, 0.275 + size / 2 + 0.03, 0), (0.04, size + 0.06, 0.2), 0.006)
        s.rod(COPPER, (x - 0.026, 0.4, 0), (x + 0.026, 0.4, 0), 0.036 - 0.006 * i, sides=10)
    s.rod(STEEL, (-0.4, 0.4, 0), (-0.13, 0.4, 0), 0.012, sides=6)
    s.rod(STEEL, (-0.13, 0.4, 0), (0.06, 0.372, 0), 0.008, sides=6)
    s.box(PAINT, (-0.27, 0.62, 0), (0.24, 0.05, 0.24), 0.012)  # capot des filières, relevé sur deux montants
    for z in (-1, 1):
        s.box(STEEL, (-0.36, 0.45, z * 0.115), (0.03, 0.34, 0.02), 0.0)
    strip(s, (-0.27, 0.65, 0), 0.16, "z")
    # Moteur d'entraînement et son carter de courroie.
    s.rod(PAINT, (-0.2, 0.36, 0.23), (0.0, 0.36, 0.23), 0.075, sides=12)
    s.rod(STEEL, (-0.215, 0.36, 0.23), (-0.2, 0.36, 0.23), 0.06, sides=12)
    s.box(STEEL, (-0.33, 0.33, -0.24), (0.13, 0.12, 0.13), 0.012, top=(0.8, 0.9))
    s.rod(GLASS, (-0.33, 0.386, -0.24), (-0.33, 0.396, -0.24), 0.035, sides=10)
    bolts(s, [(x, 0.274, z) for x in (-0.38, 0.38) for z in (-0.31, 0.31)])
    outlet(s)
    m = Shape("Moving")  # tambour : tourne sur l'axe Z
    spool(m, (0, 0, 0), 0.165, 0.175, 0.225, "z", 7, sides=20)
    m.rod(STEEL, (0, 0, -0.24), (0, 0, 0.24), 0.026, sides=8)
    for z in (-1, 1):  # voiles des joues : la rotation se voit
        for k in range(4):
            a = math.pi / 2 * k
            m.rod(PAINT, (math.cos(a) * 0.05, math.sin(a) * 0.05, z * 0.182),
                  (math.cos(a) * 0.2, math.sin(a) * 0.2, z * 0.182), 0.016, sides=4)
    return [(s, None), (m, (0.12, 0.55, 0))]


def winder():
    """Bobineuse : un rotor de cuivre tourne entre deux poupées, un guide-fil court au-dessus."""
    s = Shape("Body")
    slab(s)
    s.box(PAINT, (0.0, 0.18, 0), (0.78, 0.19, 0.6), 0.025)
    s.box(STEEL, (0.0, 0.282, 0), (0.81, 0.025, 0.63), 0.006)
    for z in (-1, 1):
        s.box(STEEL, (-0.05, 0.18, z * 0.301), (0.34, 0.12, 0.01), 0.004)
        s.box(COPPER, (-0.05, 0.18, z * 0.309), (0.08, 0.014, 0.01), 0.0)
        s.box(STEEL, (0.0, 0.302, z * 0.1), (0.66, 0.02, 0.03), 0.0)  # glissières
    # Deux poupées qui tiennent l'axe.
    s.box(PAINT, (-0.29, 0.44, 0), (0.17, 0.3, 0.26), 0.022, top=(0.9, 0.75))
    s.rod(COPPER, (-0.215, 0.49, 0), (-0.185, 0.49, 0), 0.062, sides=12)
    s.box(PAINT, (0.26, 0.41, 0), (0.1, 0.24, 0.2), 0.018, top=(0.8, 0.7))
    s.rod(COPPER, (0.19, 0.49, 0), (0.33, 0.49, 0), 0.05, sides=12)
    strip(s, (-0.29, 0.61, 0), 0.12, "z")
    # Guide-fil sur sa barre, et la bobine de fil qui l'alimente.
    for x in (-0.3, 0.27):
        s.box(STEEL, (x, 0.57, -0.17), (0.035, 0.57, 0.035), 0.004)
    s.rod(STEEL, (-0.32, 0.8, -0.17), (0.29, 0.8, -0.17), 0.018, sides=8)
    s.box(ENAMEL, (-0.02, 0.8, -0.14), (0.1, 0.09, 0.13), 0.014)
    s.rod(COPPER, (-0.02, 0.76, -0.09), (-0.02, 0.7, -0.06), 0.02, 0.008, sides=8)
    s.rod(COPPER, (-0.02, 0.7, -0.06), (-0.02, 0.62, -0.02), 0.006, sides=5)
    spool(s, (-0.02, 0.44, -0.33), 0.075, 0.085, 0.12, "x", 4, COPPER, 14)
    for x in (-0.13, 0.09):
        s.box(STEEL, (x, 0.35, -0.32), (0.022, 0.25, 0.05), 0.0)
    s.rod(STEEL, (-0.13, 0.44, -0.33), (0.09, 0.44, -0.33), 0.016, sides=6)
    s.pipe(COPPER, [(-0.02, 0.52, -0.31), (-0.02, 0.7, -0.27), (-0.02, 0.8, -0.2)], 0.006, sides=5)
    # Plaques en attente et cadran.
    for i in range(3):
        s.box(STEEL, (-0.05 + 0.006 * i, 0.302 + 0.014 * i, 0.235), (0.18, 0.012, 0.09), 0.0, turn=3 * i - 3)
    s.rod(GLASS, (-0.29, 0.44, 0.125), (-0.29, 0.44, 0.137), 0.04, sides=12)
    outlet(s, 0.29)
    m = Shape("Moving")  # rotor : tourne sur l'axe X
    m.rod(STEEL, (-0.2, 0, 0), (0.24, 0, 0), 0.026, sides=8)
    m.rod(STEEL, (-0.12, 0, 0), (0.1, 0, 0), 0.075, sides=12)
    for k in range(6):  # six pôles bobinés
        a = math.pi / 3 * k
        c, d = math.cos(a), math.sin(a)
        for r, material, w in ((0.09, COPPER, 0.045), (0.128, STEEL, 0.05)):
            m.rod(material, (-0.1, c * r, d * r), (0.08, c * r, d * r), w * 0.72, sides=6)
    return [(s, None), (m, (-0.02, 0.49, 0))]


def jointed_arm(s, joints, width, foot, is_small=False):
    """Bras articulé : segments émaillés entre des rotules sombres. `joints` : du pied à la pince.
    `is_small` : version allégée, pour les tapis."""
    x, y, z = joints[0]
    s.rod(STEEL, (x, foot, z), (x, y, z), width * 1.15, width * 0.85, sides=7 if is_small else 12)
    for a, b in zip(joints, joints[1:]):
        s.rod(ENAMEL, a, b, width * 0.72, width * 0.55, sides=5 if is_small else 8)
    for jx, jy, jz in joints[:-1]:
        s.rod(SHADOW, (jx, jy, jz - width * 0.95), (jx, jy, jz + width * 0.95), width * 0.8, sides=7 if is_small else 10)
        if is_small:
            continue
        for side in (-1, 1):
            s.rod(COPPER, (jx, jy, jz + side * width * 0.95), (jx, jy, jz + side * width * 1.1), width * 0.4, sides=8)


def claw(s, tip, size):
    x, y, z = tip
    s.box(STEEL, (x, y, z), (size, size * 0.5, size * 1.5), 0.0)
    for side in (-1, 1):
        s.box(SHADOW, (x, y - size * 0.6, z + side * size * 0.55), (size * 0.5, size * 0.9, size * 0.3), 0.0)


def arm_line():
    """Chaîne de bras : sous un portique, une presse télescopique ferme un bras neuf ; deux bras finis la servent."""
    s = Shape("Body")
    slab(s)
    s.box(PAINT, (-0.02, 0.18, 0), (0.8, 0.19, 0.78), 0.025)
    s.box(STEEL, (-0.02, 0.287, 0), (0.84, 0.03, 0.82), 0.008)
    for z in (-1, 1):
        s.box(SHADOW, (-0.15, 0.18, z * 0.391), (0.3, 0.025, 0.01), 0.0)
        s.box(STEEL, (0.2, 0.18, z * 0.391), (0.16, 0.12, 0.01), 0.004)
        # Portique.
        s.box(PAINT, (-0.02, 0.62, z * 0.34), (0.12, 0.66, 0.07), 0.014, top=(0.75, 1.0))
        s.box(STEEL, (-0.02, 0.32, z * 0.34), (0.17, 0.05, 0.11), 0.006)
    s.box(PAINT, (-0.02, 0.95, 0), (0.14, 0.09, 0.78), 0.018)
    strip(s, (0.02, 1.0, 0.24), 0.18, "z")
    strip(s, (0.02, 1.0, -0.24), 0.18, "z")
    # Fourreau de la presse : la tige y coulisse sans jamais en sortir ni dépasser le chapeau.
    s.rod(COPPER, (-0.02, 0.83, 0), (-0.02, 0.92, 0), 0.05, sides=12)
    s.rod(ENAMEL, (-0.02, 0.98, 0), (-0.02, 1.1, 0), 0.06, sides=12)
    s.rod(STEEL, (-0.02, 1.1, 0), (-0.02, 1.12, 0), 0.068, sides=12)
    # Table de montage et la base du bras en cours.
    s.rod(STEEL, (-0.02, 0.3, 0), (-0.02, 0.34, 0), 0.17, sides=18)
    s.rod(SHADOW, (-0.02, 0.34, 0), (-0.02, 0.36, 0), 0.11, sides=14)
    s.rod(ENAMEL, (-0.02, 0.36, 0), (-0.02, 0.47, 0), 0.06, 0.05, sides=12)
    s.rod(SHADOW, (-0.02, 0.5, -0.06), (-0.02, 0.5, 0.06), 0.045, sides=10)
    # Deux bras au travail, un de chaque côté de la diagonale.
    for x, z, way in ((-0.32, 0.24, 1), (0.27, -0.24, -1)):
        joints = [(x, 0.4, z), (x - way * 0.06, 0.66, z), (x + way * 0.12, 0.58, z * 0.62), (x + way * 0.18, 0.47, z * 0.4)]
        jointed_arm(s, joints, 0.042, 0.3)
        claw(s, joints[-1], 0.04)
    s.box(PAINT, (-0.33, 0.35, -0.29), (0.14, 0.1, 0.16), 0.012, top=(0.7, 0.85))
    s.rod(GLASS, (-0.33, 0.398, -0.29), (-0.33, 0.408, -0.29), 0.033, sides=10)
    outlet(s, 0.29)
    m = Shape("Moving")  # presse : monte et descend
    m.rod(STEEL, (0, -0.06, 0), (0, 0.27, 0), 0.028, sides=10)
    m.rod(PAINT, (0, -0.09, 0), (0, -0.03, 0), 0.07, 0.05, sides=12)
    m.rod(COPPER, (0, -0.105, 0), (0, -0.09, 0), 0.055, sides=12)
    return [(s, None), (m, (-0.02, 0.72, 0))]


def wire():
    """Bobine de fil d'acier, posée sur sa joue."""
    s = Shape("Body")
    spool(s, (0, 0.069, 0), 0.055, 0.085, 0.112, "y", 2, sides=12)
    s.rod(PAINT, (0, 0.138, 0), (0, 0.141, 0), 0.04, sides=8)
    return [(s, None)]


def motor():
    """Moteur : carcasse à ailettes, axe d'acier, deux bobinages de cuivre visibles."""
    s = Shape("Body")
    y = 0.085
    s.rod(PAINT, (-0.075, y, 0), (0.06, y, 0), 0.07, sides=10)
    for x in (-0.045, 0.01):
        s.rod(PAINT, (x, y, 0), (x + 0.014, y, 0), 0.082, sides=10)
    s.rod(COPPER, (0.06, y, 0), (0.082, y, 0), 0.058, sides=10)
    s.rod(STEEL, (0.082, y, 0), (0.092, y, 0), 0.066, sides=10)
    s.rod(STEEL, (0.092, y, 0), (0.14, y, 0), 0.018, sides=6)
    s.box(STEEL, (-0.01, 0.012, 0), (0.14, 0.024, 0.15), 0.0)
    s.box(STEEL, (-0.01, 0.168, 0), (0.06, 0.03, 0.05), 0.0)
    return [(s, None)]


def arm():
    """Bras robotisé replié sur sa palette : émail blanc, rotules sombres."""
    s = Shape("Body")
    s.box(STEEL, (0, 0.012, 0), (0.28, 0.024, 0.18), 0.0)
    joints = [(-0.08, 0.07, 0), (-0.03, 0.19, 0), (0.09, 0.15, 0), (0.105, 0.08, 0)]
    jointed_arm(s, joints, 0.036, 0.024, True)
    claw(s, joints[-1], 0.034)
    return [(s, None)]


CARGO = {"wire", "motor", "arm"}
MODELS = [wire_mill, winder, arm_line, wire, motor, arm]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name, triangles, reach = build.__name__, 0, 0.0
    for shape, pivot in build():
        obj = shape.to_object()
        if pivot:
            obj.location = (pivot[0], -pivot[2], pivot[1])
        triangles += len(obj.data.polygons)
        if shape.name == "Body":
            reach = max(max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices)
    budget = CARGO_BUDGET if name in CARGO else BUDGET
    print(f"{name:12} {triangles:5} triangles")
    assert triangles <= budget, f"{name} : {triangles} triangles"
    assert reach <= REACH, f"{name} dépasse de sa cellule : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
