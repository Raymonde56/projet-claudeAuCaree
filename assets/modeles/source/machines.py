"""Fabrique les machines du premier chapitre, le gisement de fer et ce qui roule sur les tapis, dans assets/modeles/ :

    pip install bpy==5.3.1
    python assets/modeles/source/machines.py [nom ...]

Mêmes règles que construire.py : « Body », plus « Moving » dont l'origine est l'axe du mouvement. Les bornes des câbles
(CableRoutes), les goulottes et les bras gardent leur place : le jeu s'appuie dessus.
"""
import math
import random
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from batiments import auger, bolts, extrude, outlet, slab, strip
from forme import (CONCRETE, COPPER, EMBER, ENAMEL, GLASS, NEW_STEEL, ORE, PAINT, RUBBER, SCARF, SHADOW, SIGNAL, SODIUM, STEEL,
                   Shape)

OUT = Path(__file__).resolve().parent.parent
BUDGET = 2500  # triangles par bâtiment
CARGO_BUDGET = 250  # ce qui roule sur les tapis se compte par centaines


def rock(s, center, radius, squash=(1, 1, 1), seed=0, cuts=9, detail=2, vein=None):
    """Bloc taillé : une boule rabotée par des plans au hasard. `vein` : matière des deux dernières cassures."""
    dice = random.Random(seed)
    before = set(s.bm.faces)
    made = bmesh.ops.create_icosphere(s.bm, subdivisions=detail, radius=1.0)["verts"]
    planes = []
    for i in range(cuts):
        a, h = 2 * math.pi * (i * 0.618 + dice.random() * 0.25), dice.uniform(-0.35, 0.95)
        w = math.sqrt(max(0.0, 1 - h * h))
        planes.append((Vector((math.cos(a) * w, h, math.sin(a) * w)), dice.uniform(0.62, 0.86)))
    flat = {}
    for v in made:
        for k, (n, d) in enumerate(planes):
            over = v.co.dot(n) - d
            if over > 0:
                v.co -= n * over
                flat[v] = k
    faces = [f for f in s.bm.faces if f not in before]
    fresh = [f for f in faces if vein is not None and all(flat.get(v, -1) >= cuts - 2 for v in f.verts)]
    for v in made:
        v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) * radius
    place = Matrix.Translation(center)
    s._finish(faces, ORE, place)
    for f in fresh:
        for loop in f.loops:
            s._write(loop, vein, None, None, 0.0)


def lathe(s, material, rings, center=(0.0, 0.0), sides=18):
    """Corps de révolution : (hauteur, rayon) de bas en haut."""
    s.loft(material, [(y, center[0], center[1], r, r) for y, r in rings], sides=sides)


def lattice(s, center, low, high, y0, y1, bays, leg, brace, top=None):
    """Pylône en treillis : quatre membrures, traverses et croisillons. `low`, `high` : demi-largeurs (x, z)."""
    cx, cz = center
    at = lambda sx, sz, t: (cx + sx * (low[0] + (high[0] - low[0]) * t), y0 + (y1 - y0) * t, cz + sz * (low[1] + (high[1] - low[1]) * t))
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for sx, sz in corners:
        s.rod(STEEL, at(sx, sz, 0), at(sx, sz, 1), leg, leg * 0.85, sides=6, caps=False)
    for i in range(bays):
        # Travées de plus en plus courtes vers le haut.
        t0, t1 = 1 - (1 - i / bays) ** 1.15, 1 - (1 - (i + 1) / bays) ** 1.15
        for k in range(4):
            a, b = corners[k], corners[(k + 1) % 4]
            s.rod(STEEL, at(*a, t1), at(*b, t1), brace, sides=4, caps=False)
            low_end, high_end = (a, b) if (i + k) % 2 else (b, a)
            s.rod(STEEL, at(*low_end, t0), at(*high_end, t1), brace * 0.8, sides=4, caps=False)


def feet(s, spots, y=0.094, size=0.1):
    for x, z in spots:
        s.box(STEEL, (x, y + 0.012, z), (size, 0.024, size), 0.0, top=(0.86, 0.86))


def ladder(s, a, b, width, rungs, way):
    """Échelle entre deux points ; `way` : axe (x, z) des barreaux."""
    a, b, w = Vector(a), Vector(b), Vector((way[0], 0, way[1])) * width / 2
    for side in (-1, 1):
        s.rod(SODIUM, a + w * side, b + w * side, 0.0075, sides=4)
    for i in range(rungs):
        p = a.lerp(b, (i + 0.6) / rungs)
        s.rod(SODIUM, p - w, p + w, 0.0055, sides=4, caps=False)


def louvers(s, center, count, step, size, axis="x"):
    """Ouïes d'aération sur une paroi ; `axis` : axe de la normale."""
    for i in range(count):
        y = center[1] + (i - (count - 1) / 2) * step
        dims = (0.012, step * 0.5, size) if axis == "x" else (size, step * 0.5, 0.012)
        s.box(SHADOW, (center[0], y, center[2]), dims, 0.0)


def extractor():
    """Extracteur : derrick en treillis, moufle à deux poulies visible d'en haut, moteur à ailettes, crible chargé."""
    s = Shape("Body")
    slab(s, (0.92, 0.9))
    cx, top = -0.12, 0.98
    legs = [(cx + x * 0.26, z * 0.29) for x in (-1, 1) for z in (-1, 1)]
    feet(s, legs, size=0.105)
    lattice(s, (cx, 0), (0.26, 0.29), (0.1, 0.12), 0.1, top, 3, 0.022, 0.011)
    # Table de forage : collier peint, mâchoires, déblais.
    s.rod(SHADOW, (cx, 0.094, 0), (cx, 0.101, 0), 0.165, sides=16)
    s.ring(PAINT, (cx, 0.115, 0), 0.165, 0.032, sides=14, tube_sides=5)
    for i in range(3):
        a = 2 * math.pi * i / 3 + 0.5
        s.box(STEEL, (cx + math.cos(a) * 0.125, 0.15, math.sin(a) * 0.125), (0.09, 0.045, 0.055), 0.0, turn=-math.degrees(a))
    for i, (x, z, r) in enumerate(((-0.33, 0.12, 0.045), (-0.3, -0.13, 0.038), (0.03, 0.2, 0.034), (-0.36, -0.04, 0.026))):
        rock(s, (x, 0.105, z), r, (1.1, 0.75, 1), seed=i + 3, cuts=6, detail=1)
    # Tête : cadre ouvert, deux poulies et leur câble. C'est ce que la caméra voit en premier.
    for z in (-1, 1):
        s.box(PAINT, (cx, top + 0.03, z * 0.135), (0.36, 0.075, 0.055), 0.01)
    for x in (-1, 1):
        s.box(PAINT, (cx + x * 0.155, top + 0.03, 0), (0.05, 0.075, 0.22), 0.0)
    s.rod(STEEL, (cx, top + 0.075, -0.14), (cx, top + 0.075, 0.14), 0.018, sides=8)
    for z in (-0.05, 0.05):
        s.ring(STEEL, (cx, top + 0.075, z), 0.088, 0.017, "Z", sides=12, tube_sides=4)
        s.rod(COPPER, (cx, top + 0.075, z - 0.011), (cx, top + 0.075, z + 0.011), 0.05, sides=10)
        for k in range(3):
            a = math.pi * k / 3
            d = Vector((math.cos(a), math.sin(a), 0)) * 0.082
            c = Vector((cx, top + 0.075, z))
            s.rod(STEEL, c - d, c + d, 0.008, sides=4, caps=False)
    for z in (-1, 1):
        strip(s, (cx, top + 0.082, z * 0.135), 0.26)
    # Moufle fixe pendue aux poulies, et son fourreau : la tige du foret y coulisse, son bout n'en sort jamais.
    s.box(PAINT, (cx, 0.93, 0), (0.1, 0.034, 0.3), 0.0)
    for z in (-1, 1):
        s.box(STEEL, (cx, 0.96, z * 0.135), (0.06, 0.06, 0.02), 0.0)
        for x in (-1, 1):
            s.rod(STEEL, (cx + x * 0.04, 0.94, z * 0.05), (cx + x * 0.084, top + 0.075, z * 0.05), 0.006, sides=3, caps=False)
    s.rod(STEEL, (cx, 0.745, 0), (cx, 0.935, 0), 0.047, sides=8)
    s.rod(COPPER, (cx, 0.745, 0), (cx, 0.765, 0), 0.056, sides=8)
    # Treuil et moteur, à l'arrière, au pied de l'échelle.
    s.box(STEEL, (-0.385, 0.112, 0), (0.09, 0.036, 0.3), 0.0)
    s.rod(PAINT, (-0.385, 0.195, -0.13), (-0.385, 0.195, 0.03), 0.062, sides=12)
    for z in (-0.1, -0.055, -0.01):
        s.rod(STEEL, (-0.385, 0.195, z - 0.006), (-0.385, 0.195, z + 0.006), 0.072, sides=12)
    s.rod(COPPER, (-0.385, 0.195, 0.05), (-0.385, 0.195, 0.12), 0.044, sides=12)
    s.rod(STEEL, (-0.385, 0.195, 0.12), (-0.385, 0.195, 0.134), 0.066, sides=12)
    s.rod(STEEL, (-0.385, 0.24, 0.085), (cx - 0.09, top + 0.07, 0.05), 0.006, sides=4)
    # Trémie : tôle évasée, bord épais, crible et minerai.
    s.box(PAINT, (0.285, 0.21, 0), (0.17, 0.23, 0.4), 0.018, top=(1.28, 1.16))
    for z in (-0.13, 0.0, 0.13):
        s.box(STEEL, (0.39, 0.225, z), (0.016, 0.19, 0.022), 0.0, tilt=-6)
    for x in (-1, 1):
        s.box(STEEL, (0.285 + x * 0.112, 0.335, 0), (0.026, 0.035, 0.5), 0.0)
    for z in (-1, 1):
        s.box(STEEL, (0.285, 0.335, z * 0.238), (0.2, 0.035, 0.026), 0.0)
    s.box(SHADOW, (0.285, 0.328, 0), (0.2, 0.012, 0.45), 0.0)
    for i, (x, z, r) in enumerate(((0.26, -0.15, 0.062), (0.32, -0.06, 0.07), (0.25, 0.03, 0.074), (0.325, 0.11, 0.058), (0.26, 0.165, 0.052))):
        rock(s, (x, 0.35, z), r, (1.1, 0.8, 1), seed=20 + i, cuts=7, detail=1)
    outlet(s)
    # Pompe à boue et flexible.
    s.rod(STEEL, (0.06, 0.09, -0.37), (0.06, 0.24, -0.37), 0.05, sides=12)
    s.rod(COPPER, (0.06, 0.24, -0.37), (0.06, 0.262, -0.37), 0.032, sides=8)
    s.tube(RUBBER, [(0.06, 0.25, -0.37), (0.06, 0.38, -0.37), (0.03, 0.62, -0.31), (-0.01, 0.86, -0.2), (-0.06, 0.93, -0.12)], [0.016] * 5, sides=6)
    m = Shape("Moving")  # foret : tourne et plonge
    m.rod(STEEL, (0, 0.2, 0), (0, 0.86, 0), 0.034, sides=8)
    m.rod(STEEL, (0, 0.085, 0), (0, 0.2, 0), 0.004, 0.034, sides=8)
    auger(m, STEEL, 0.13, 0.5, 0.034, 0.105, 3, steps=9, tip=0.4)
    m.rod(PAINT, (0, 0.575, 0), (0, 0.68, 0), 0.075, 0.06, sides=10)
    m.rod(COPPER, (0, 0.55, 0), (0, 0.575, 0), 0.062, sides=10)
    m.box(STEEL, (0, 0.63, 0), (0.05, 0.04, 0.17), 0.0)
    return [(s, None), (m, (cx, 0, 0))]


def smelter():
    """Fonderie : haut fourneau rond et cerclé, gueulard incandescent sous une cloche qui se lève, couronne de vent."""
    s = Shape("Body")
    slab(s, (0.92, 0.9))
    cx = -0.03
    s.rod(STEEL, (cx, 0.09, 0), (cx, 0.135, 0), 0.345, sides=18)
    lathe(s, CONCRETE, [(0.13, 0.31), (0.34, 0.325), (0.5, 0.315), (0.62, 0.27)], (cx, 0))
    lathe(s, PAINT, [(0.6, 0.29), (0.63, 0.285), (0.78, 0.2), (0.86, 0.185)], (cx, 0))
    for y, r in ((0.215, 0.32), (0.5, 0.318), (0.61, 0.29)):
        s.ring(STEEL, (cx, y, 0), r, 0.016, sides=18, tube_sides=3)
    # Gueulard : la braise se voit d'en haut.
    s.ring(STEEL, (cx, 0.868, 0), 0.178, 0.026, sides=18, tube_sides=4)
    s.rod(EMBER, (cx, 0.855, 0), (cx, 0.872, 0), 0.158, sides=14)
    # Portique de la cloche.
    for z in (-1, 1):
        s.box(PAINT, (cx, 0.95, z * 0.2), (0.055, 0.32, 0.03), 0.0)
        s.rod(STEEL, (cx + 0.12, 0.76, z * 0.2), (cx, 1.0, z * 0.2), 0.01, sides=4)
    s.box(PAINT, (cx, 1.115, 0), (0.07, 0.045, 0.45), 0.0)
    # Vérin de la cloche : fourreau sous la traverse, corps au-dessus. La tige coulisse dedans sans jamais en sortir.
    s.rod(COPPER, (cx, 1.065, 0), (cx, 1.1, 0), 0.028, sides=8)
    s.rod(COPPER, (cx, 1.13, 0), (cx, 1.205, 0), 0.034, sides=8)
    s.rod(STEEL, (cx, 1.205, 0), (cx, 1.22, 0), 0.04, sides=8)
    # Couronne de vent et ses quatre busières.
    s.ring(COPPER, (cx, 0.4, 0), 0.345, 0.021, sides=18, tube_sides=4)
    for a in (55, 125, 235, 305):
        c, d = math.cos(math.radians(a)), math.sin(math.radians(a))
        s.rod(COPPER, (cx + c * 0.35, 0.4, d * 0.35), (cx + c * 0.335, 0.285, d * 0.335), 0.015, sides=6)
        s.rod(STEEL, (cx + c * 0.35, 0.285, d * 0.35), (cx + c * 0.29, 0.255, d * 0.29), 0.024, sides=8)
    # Regards sur les côtés.
    for z in (-1, 1):
        s.box(STEEL, (cx, 0.29, z * 0.322), (0.2, 0.13, 0.05), 0.0, top=(0.9, 1))
        s.box(EMBER, (cx, 0.29, z * 0.349), (0.14, 0.07, 0.006), 0.0)
        for x in (-0.035, 0.035):
            s.box(STEEL, (cx + x, 0.29, z * 0.353), (0.012, 0.08, 0.01), 0.0)
    # Bouche de coulée, sous un auvent qui porte le liseré.
    for z in (-1, 1):
        s.box(STEEL, (0.3, 0.3, z * 0.185), (0.13, 0.36, 0.05), 0.0)
    s.box(STEEL, (0.29, 0.5, 0), (0.19, 0.055, 0.46), 0.0)
    s.box(PAINT, (0.27, 0.545, 0), (0.15, 0.05, 0.4), 0.0, top=(0.8, 0.94))
    strip(s, (0.29, 0.575, 0), 0.3, "z")
    s.box(SHADOW, (0.27, 0.33, 0), (0.05, 0.3, 0.32), 0.0)
    s.box(EMBER, (0.298, 0.325, 0), (0.012, 0.15, 0.27), 0.0)
    for z in (-0.09, 0.0, 0.09):
        s.box(STEEL, (0.309, 0.325, z), (0.014, 0.19, 0.016), 0.0)
    s.box(EMBER, (0.37, 0.263, 0), (0.12, 0.012, 0.11), 0.0, tilt=-14)
    outlet(s)
    # Cheminée : conduit coudé, cerclages, chapeau et haubans.
    x, z = -0.29, -0.27
    s.rod(CONCRETE, (x, 0.09, z), (x, 0.26, z), 0.1, 0.09, sides=12)
    s.rod(STEEL, (x, 0.26, z), (x, 1.27, z), 0.076, 0.062, sides=12)
    for y in (0.27, 0.62, 0.95):
        s.ring(STEEL, (x, y, z), 0.076 - (y - 0.27) * 0.012, 0.012, sides=10, tube_sides=3)
    s.rod(SCARF, (x, 1.07, z), (x, 1.15, z), 0.0685, 0.0675, sides=12)
    s.rod(SHADOW, (x, 1.265, z), (x, 1.272, z), 0.055, sides=12)
    for a in (30, 150, 270):
        c, d = math.cos(math.radians(a)) * 0.055, math.sin(math.radians(a)) * 0.055
        s.rod(STEEL, (x + c, 1.26, z + d), (x + c, 1.31, z + d), 0.006, sides=4)
    s.rod(STEEL, (x, 1.305, z), (x, 1.345, z), 0.1, 0.025, sides=12)
    s.rod(PAINT, (cx - 0.1, 0.7, -0.09), (x, 0.8, z), 0.058, sides=10)
    ladder(s, (-0.39, 0.1, 0.1), (-0.27, 0.74, 0.07), 0.1, 6, (0, 1))
    m = Shape("Moving")  # cloche : monte et découvre la braise
    m.rod(STEEL, (0, 0.0, 0), (0, 0.075, 0), 0.128, 0.03, sides=14)
    m.rod(STEEL, (0, -0.012, 0), (0, 0.0, 0), 0.128, sides=14)
    m.rod(STEEL, (0, 0.07, 0), (0, 0.2, 0), 0.014, sides=8)
    return [(s, None), (m, (cx, 0.935, 0))]


def insulated_arms(s):
    """Quatre bras, bouts au même endroit qu'aujourd'hui (CableRoutes.HEIGHT et ARMS)."""
    for x, z in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        s.rod(STEEL, (0, 0.75, 0), (x * 0.19, 0.75, z * 0.19), 0.014, sides=6)
        s.rod(STEEL, (x * 0.04, 0.655, z * 0.04), (x * 0.1, 0.74, z * 0.1), 0.008, sides=4)
        for k, r in ((0.1, 0.05), (0.13, 0.045), (0.16, 0.04)):
            s.rod(ENAMEL, (x * k, 0.75, z * k), (x * (k + 0.022), 0.75, z * (k + 0.022)), r, r * 0.6, sides=10)
        s.rod(COPPER, (x * 0.186, 0.75, z * 0.186), (x * 0.212, 0.75, z * 0.212), 0.042, sides=10)


def relay():
    """Relais : pylône en treillis, isolateurs d'émail à chaque bras, lanterne de verre sous son chapeau."""
    s = Shape("Body")
    extrude(s, CONCRETE, [(-0.17, -0.23), (0.17, -0.23), (0.23, -0.17), (0.23, 0.17), (0.17, 0.23), (-0.17, 0.23), (-0.23, 0.17), (-0.23, -0.17)], 0, 0.075, "y")
    s.box(CONCRETE, (0, 0.095, 0), (0.36, 0.05, 0.36), 0.012, top=(0.92, 0.92))
    feet(s, [(x * 0.125, z * 0.125) for x in (-1, 1) for z in (-1, 1)], 0.118, 0.07)
    lattice(s, (0, 0), (0.125, 0.125), (0.04, 0.04), 0.13, 0.84, 4, 0.0135, 0.0075)
    s.rod(STEEL, (0, 0.715, 0), (0, 0.785, 0), 0.05, sides=10)
    insulated_arms(s)
    # Lanterne.
    s.rod(PAINT, (0, 0.835, 0), (0, 0.875, 0), 0.075, 0.062, sides=12)
    s.rod(SIGNAL, (0, 0.875, 0), (0, 0.945, 0), 0.042, sides=12)
    for i in range(4):
        a = math.pi * (i + 0.5) / 2
        c, d = math.cos(a) * 0.055, math.sin(a) * 0.055
        s.rod(STEEL, (c, 0.87, d), (c, 0.95, d), 0.006, sides=4)
    s.rod(SIGNAL, (0, 0.945, 0), (0, 0.953, 0), 0.068, sides=14)
    s.rod(PAINT, (0, 0.95, 0), (0, 0.985, 0), 0.062, 0.03, sides=12)
    s.rod(COPPER, (0, 0.985, 0), (0, 1.0, 0), 0.014, sides=6)
    # Coffret de jonction et descente de cuivre.
    s.box(PAINT, (0, 0.27, 0.125), (0.13, 0.19, 0.075), 0.01)
    s.box(STEEL, (0, 0.372, 0.128), (0.15, 0.014, 0.095), 0.004)
    louvers(s, (0, 0.25, 0.163), 3, 0.026, 0.07, "z")
    s.box(ENAMEL, (0, 0.325, 0.164), (0.05, 0.026, 0.006), 0.0)
    s.tube(COPPER, [(0.03, 0.375, 0.12), (0.03, 0.46, 0.1), (0.02, 0.6, 0.06), (0.0, 0.72, 0.03)], [0.009] * 4, sides=6)
    s.tube(COPPER, [(-0.03, 0.18, 0.13), (-0.04, 0.13, 0.17), (-0.05, 0.085, 0.2), (-0.05, 0.02, 0.232)], [0.009] * 4, sides=6)
    return [(s, None)]


def floodlight():
    """Projecteur : deux gros phares ronds sur étrier, ailettes de refroidissement, visière, mât haubané."""
    s = Shape("Body")
    extrude(s, CONCRETE, [(-0.16, -0.21), (0.16, -0.21), (0.21, -0.16), (0.21, 0.16), (0.16, 0.21), (-0.16, 0.21), (-0.21, 0.16), (-0.21, -0.16)], 0, 0.1, "y")
    s.rod(STEEL, (0, 0.1, 0), (0, 0.125, 0), 0.1, sides=12)
    bolts(s, [(math.cos(a) * 0.078, 0.122, math.sin(a) * 0.078) for a in (0.4, 1.97, 3.54, 5.11)], 0.012, 0.014)
    s.rod(PAINT, (0, 0.12, 0), (0, 0.7, 0), 0.052, 0.044, sides=12)
    s.rod(STEEL, (0, 0.7, 0), (0, 1.32, 0), 0.036, 0.03, sides=10)
    s.rod(STEEL, (0, 0.69, 0), (0, 0.79, 0), 0.058, sides=12)
    insulated_arms(s)
    for y in range(6):
        s.rod(SODIUM, (-0.05, 0.86 + y * 0.075, 0), (0.05, 0.86 + y * 0.075, 0), 0.006, sides=4)
    s.box(PAINT, (0, 0.31, 0.075), (0.13, 0.22, 0.08), 0.01)
    louvers(s, (0, 0.28, 0.116), 3, 0.028, 0.07, "z")
    s.tube(COPPER, [(0.03, 0.42, 0.075), (0.045, 0.5, 0.06), (0.05, 0.7, 0.045), (0.04, 1.25, 0.03)], [0.009] * 4, sides=6)
    s.box(STEEL, (0, 1.32, 0), (0.07, 0.05, 0.4), 0.01)
    for side in (-1, 1):
        lean = math.radians(38)
        way = Vector((0, -math.sin(lean), side * math.cos(lean)))
        c = Vector((0, 1.33, side * 0.215))
        s.rod(PAINT, c - way * 0.07, c + way * 0.05, 0.085, 0.128, sides=16)
        s.rod(STEEL, c + way * 0.05, c + way * 0.075, 0.136, sides=16)
        s.rod(SIGNAL, c + way * 0.07, c + way * 0.08, 0.115, sides=16)
        for k in range(3):
            s.rod(STEEL, c - way * (0.085 + k * 0.026), c - way * (0.075 + k * 0.026), 0.078 - k * 0.01, sides=12)
        up = Vector((0, math.cos(lean), side * math.sin(lean)))
        s.box(SIGNAL, c + up * 0.112 - way * 0.02, (0.09, 0.02, 0.03), 0.0, roll=side * 38)
        for x in (-1, 1):
            s.box(STEEL, (x * 0.135, 1.325, side * 0.2), (0.014, 0.05, 0.1), 0.0)
        s.box(STEEL, (0, 1.32, side * 0.13), (0.28, 0.035, 0.03), 0.004)
    return [(s, None)]


def cabinet(s):
    """Armoire commune : socle à coins coupés, coffre, porte à charnières, ouïes, poignée et conduits."""
    slab(s, (0.64, 0.64), 0.045, 0.06)
    s.box(STEEL, (0, 0.075, 0), (0.47, 0.04, 0.47), 0.006)
    s.box(PAINT, (0, 0.235, 0), (0.49, 0.3, 0.49), 0.022)
    s.box(STEEL, (0, 0.392, 0), (0.53, 0.028, 0.53), 0.009)
    s.box(PAINT, (-0.248, 0.235, 0), (0.016, 0.24, 0.36), 0.005)  # porte arrière
    s.rod(STEEL, (-0.262, 0.2, 0.13), (-0.262, 0.27, 0.13), 0.008, sides=6)
    for y in (0.16, 0.31):
        s.rod(STEEL, (-0.256, y - 0.02, -0.185), (-0.256, y + 0.02, -0.185), 0.011, sides=6)
    louvers(s, (-0.258, 0.29, -0.02), 3, 0.024, 0.2)
    for z in (-1, 1):
        louvers(s, (-0.1, 0.24, z * 0.248), 5, 0.03, 0.17, "z")
        s.tube(COPPER, [(0.14, 0.055, z * 0.265), (0.14, 0.14, z * 0.268), (0.14, 0.2, z * 0.262), (0.14, 0.22, z * 0.23)], [0.012] * 4, sides=6)


def counter():
    """Compteur : œil de verre à iris tourné vers le tapis, rouleaux de chiffres derrière une visière."""
    s = Shape("Body")
    cabinet(s)
    s.rod(PAINT, (0.22, 0.255, 0), (0.3, 0.255, 0), 0.142, 0.13, sides=18)
    s.rod(STEEL, (0.3, 0.255, 0), (0.352, 0.255, 0), 0.118, 0.13, sides=18)
    s.rod(SHADOW, (0.35, 0.255, 0), (0.356, 0.255, 0), 0.112, sides=18)
    s.rod(GLASS, (0.354, 0.255, 0), (0.366, 0.255, 0), 0.098, 0.08, sides=18)
    s.rod(SIGNAL, (0.364, 0.255, 0), (0.374, 0.255, 0), 0.04, sides=12)
    for i in range(6):
        a = math.pi * (i + 0.5) / 3
        s.rod(COPPER, (0.35, 0.255 + math.sin(a) * 0.121, math.cos(a) * 0.121), (0.36, 0.255 + math.sin(a) * 0.121, math.cos(a) * 0.121), 0.008, sides=5)
    # Compteur mécanique, incliné pour se lire d'en haut.
    s.box(PAINT, (-0.06, 0.435, 0), (0.25, 0.065, 0.42), 0.014)
    s.box(SHADOW, (-0.06, 0.469, 0), (0.16, 0.006, 0.36), 0.0)
    for k in range(4):
        z = -0.129 + k * 0.086
        s.rod(ENAMEL, (-0.06, 0.462, z - 0.036), (-0.06, 0.462, z + 0.036), 0.06, sides=14)
        s.box(SHADOW, (-0.06, 0.5215, z), (0.05, 0.004, 0.012 + 0.012 * (k % 2)), 0.0)
    for z in (-0.19, 0.19):
        s.rod(STEEL, (-0.06, 0.465, z - 0.012), (-0.06, 0.465, z + 0.012), 0.068, sides=12)
    s.rod(COPPER, (-0.06, 0.465, 0.2), (-0.06, 0.465, 0.225), 0.03, sides=8)
    strip(s, (0.16, 0.415, 0), 0.36, "z")
    return [(s, None)]


def timer():
    """Minuterie : grand cadran sous une lunette, graduations nettes, deux cames et un poussoir."""
    s = Shape("Body")
    cabinet(s)
    s.rod(PAINT, (0, 0.4, 0), (0, 0.455, 0), 0.235, 0.225, sides=24)
    s.ring(STEEL, (0, 0.462, 0), 0.212, 0.017, sides=24, tube_sides=5)
    s.rod(ENAMEL, (0, 0.45, 0), (0, 0.468, 0), 0.2, sides=24)
    for i in range(24):
        a = math.pi * i / 12
        big = i % 6 == 0
        if big or i % 2 == 0:
            s.box(SCARF if big else SHADOW, (math.cos(a) * 0.162, 0.47, math.sin(a) * 0.162), (0.054 if big else 0.026, 0.006, 0.02 if big else 0.009),
                  0.0, turn=-math.degrees(a))
    for x, z in ((0.215, 0.215), (-0.215, 0.215), (0.215, -0.215)):
        s.rod(COPPER, (x, 0.404, z), (x, 0.43, z), 0.024, 0.02, sides=8)
    s.rod(SODIUM, (-0.215, 0.404, -0.215), (-0.215, 0.44, -0.215), 0.026, 0.022, sides=10)
    s.box(STEEL, (0.0, 0.3, 0.255), (0.34, 0.075, 0.024), 0.006)
    s.box(SIGNAL, (0.0, 0.3, 0.266), (0.29, 0.04, 0.012), 0.0)
    m = Shape("Moving")  # aiguille
    m.box(SHADOW, (0.055, 0, 0), (0.17, 0.01, 0.024), 0.0, top=(1, 1))
    m.box(SCARF, (0.15, 0.0, 0), (0.04, 0.012, 0.04), 0.0, turn=45)
    m.box(SHADOW, (-0.05, 0, 0), (0.05, 0.01, 0.042), 0.0)
    m.rod(COPPER, (0, -0.02, 0), (0, 0.014, 0), 0.026, 0.02, sides=12)
    return [(s, None), (m, (0, 0.492, 0))]


def deposit():
    """Gisement de fer : blocs taillés, cassures rouges, éclats autour."""
    s = Shape("Body")
    for i, (x, z, r, h) in enumerate(((-0.2, -0.17, 0.25, 0.72), (0.2, -0.23, 0.2, 0.62), (0.23, 0.17, 0.23, 0.6), (-0.16, 0.25, 0.2, 0.66),
                                      (0.02, 0.0, 0.17, 0.95))):
        rock(s, (x, 0.02, z), r, (1.12, h, 1.0), seed=40 + i, cuts=10, detail=3, vein=SCARF if i in (0, 2) else None)
    for i, (x, z, r) in enumerate(((-0.41, 0.07, 0.075), (0.42, -0.04, 0.07), (0.05, 0.42, 0.075), (-0.02, -0.42, 0.06), (-0.4, 0.38, 0.05), (0.4, 0.4, 0.045),
                                   (-0.42, -0.36, 0.045), (0.42, -0.38, 0.05))):
        rock(s, (x, 0.01, z), r, (1.1, 0.8, 1.0), seed=60 + i, cuts=6, detail=2, vein=SCARF if i % 2 else None)
    return [(s, None)]


def metal():
    """Minerai sur le tapis : un bloc taillé et deux éclats."""
    s = Shape("Body")
    rock(s, (-0.01, 0.082, -0.01), 0.125, (1.1, 0.8, 0.95), seed=7, cuts=7, detail=2, vein=SCARF)
    rock(s, (0.085, 0.036, 0.07), 0.055, (1, 0.85, 1.1), seed=9, cuts=5, detail=1)
    return [(s, None)]


def sheet_metal(s, bottom, size, turn=0.0, shift=(0.0, 0.0), corner=0.024, thickness=0.02, bevel=0.005):
    """Tôle à coins coupés et arête du dessus abattue."""
    a, b = size[0] / 2, size[1] / 2
    corners = [(-a + corner, -b), (a - corner, -b), (a, -b + corner), (a, b - corner), (a - corner, b), (-a + corner, b),
               (-a, b - corner), (-a, -b + corner)]
    turned = Matrix.Rotation(math.radians(turn), 2)
    rings = [(bottom, 1.0), (bottom + thickness - bevel, 1.0), (bottom + thickness, 1.0 - bevel / b)]
    loops = [[s.bm.verts.new((v.x + shift[0], y, v.y + shift[1])) for v in (turned @ Vector(c) * k for c in corners)] for y, k in rings]
    made = [s.bm.faces.new(loops[0]), s.bm.faces.new(loops[-1])]
    for low, high in zip(loops, loops[1:]):
        made += [s.bm.faces.new((low[i - 1], low[i], high[i], high[i - 1])) for i in range(len(corners))]
    s._finish(made, NEW_STEEL, Matrix.Identity(4))


def tread(s, center, length, width, turn):
    """Larme de tôle larmée : une pointe de diamant couchée."""
    x, y, z = center
    along = Vector((math.cos(turn), 0, math.sin(turn))) * length / 2
    across = Vector((-math.sin(turn), 0, math.cos(turn))) * width / 2
    c = Vector((x, y, z))
    rim = [s.bm.verts.new(c + v) for v in (along, across, -along, -across)]
    peak = s.bm.verts.new(c + Vector((0, 0.007, 0)))
    s._finish([s.bm.faces.new((rim[i - 1], rim[i], peak)) for i in range(4)], NEW_STEEL, Matrix.Identity(4))


def plate():
    """Paquet de tôles larmées, neuves : acier clair, trois épaisseurs décalées, deux feuillards sombres et leur agrafe."""
    s = Shape("Body")
    sheet_metal(s, 0.0, (0.3, 0.24))
    sheet_metal(s, 0.024, (0.29, 0.232), turn=2.5, shift=(0.003, -0.002))
    top = 0.068
    sheet_metal(s, top - 0.02, (0.294, 0.236), turn=-1.0, shift=(-0.002, 0.002))
    for i, x in enumerate((-0.12, -0.04, 0.04, 0.12)):
        for k, z in enumerate((-0.075, -0.025, 0.025, 0.075)):
            tread(s, (x * 0.96, top - 0.0005, z), 0.044, 0.015, math.pi / 4 if (i + k) % 2 else -math.pi / 4)
    for x in (-0.077, 0.077):
        s.box(SHADOW, (x, 0.036, 0), (0.018, 0.074, 0.25), 0.0)
        s.box(COPPER, (x, 0.074, 0.05), (0.028, 0.007, 0.026), 0.0)
    return [(s, None)]


FACETED = {"deposit", "metal"}
CARGO = {"metal", "plate"}
MODELS = [extractor, smelter, relay, floodlight, counter, timer, deposit, metal, plate]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name, triangles = build.__name__, 0
    for shape, pivot in build():
        obj = shape.to_object(name in FACETED)
        if pivot:
            obj.location = (pivot[0], -pivot[2], pivot[1])
        triangles += len(obj.data.polygons)
    assert triangles <= (CARGO_BUDGET if name in CARGO else BUDGET), f"{name} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{name:12} {triangles:5} triangles")


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
