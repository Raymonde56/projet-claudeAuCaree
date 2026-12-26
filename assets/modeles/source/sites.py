"""Fabrique la charpente de l'usine, la grue de la carrière et les abords des villages dans assets/modeles/ (Issue 105, étape 2) :

    pip install bpy==5.3.1
    python assets/modeles/source/sites.py [nom ...]

Mêmes règles que construire.py. Les pièces de la charpente courent le long de X, l'intérieur de l'usine vers +Z.
Rien ne dépasse au-dessus des machines : la halle a perdu son toit, il n'en reste que le pourtour.
"""
import math
import random
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import bolts, extrude
from forme import CONCRETE, GLASS, LEAF, ORE, PAINT, RUBBER, SHADOW, SIGNAL, SODIUM, STEEL, WOOD, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 1800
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


def dock_bay():
    """Porte de quai, d'une cellule : mur de tôle, porte sectionnelle, sas de caoutchouc, butoirs, lampe. Route vers -Z."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.1, 0), (1.0, 0.2, 0.16), 0.01)
    for x in (-0.44, 0.44):
        s.box(PAINT, (x, 0.65, 0), (0.12, 0.9, 0.1), 0.0)
        for i in range(2):
            s.box(STEEL, (x - 0.03 + i * 0.06, 0.65, -0.055), (0.018, 0.9, 0.014), 0.0)
    s.box(PAINT, (0, 1.02, 0), (0.78, 0.16, 0.1), 0.0)
    s.box(STEEL, (0, 1.115, 0), (1.0, 0.035, 0.14), 0.005)
    # Porte à cinq panneaux, avec deux hublots.
    for i in range(5):
        s.box(STEEL, (0, 0.26 + i * 0.135, 0.01), (0.68, 0.125, 0.03), 0.006)
    for x in (-0.16, 0.16):
        s.box(SHADOW, (x, 0.665, -0.008), (0.14, 0.05, 0.01), 0.0)
        s.box(GLASS, (x, 0.665, -0.014), (0.12, 0.035, 0.006), 0.0)
    # Sas qui serre l'arrière du camion.
    for x in (-0.365, 0.365):
        s.box(RUBBER, (x, 0.58, -0.09), (0.07, 0.74, 0.12), 0.012)
    s.box(RUBBER, (0, 0.91, -0.09), (0.8, 0.11, 0.12), 0.012)
    # Rampe, butoirs, auvent et sa lampe.
    s.box(STEEL, (0, 0.205, -0.1), (0.6, 0.02, 0.12), 0.0)
    for x in (-0.24, 0.24):
        s.box(RUBBER, (x, 0.12, -0.11), (0.11, 0.13, 0.07), 0.012)
    s.box(STEEL, (0, 1.1, -0.2), (0.94, 0.02, 0.3), 0.0, roll=0)
    for x in (-0.42, 0.42):
        s.rod(STEEL, (x, 0.95, -0.05), (x, 1.09, -0.32), 0.012, sides=4)
    s.rod(STEEL, (0.42, 0.78, -0.06), (0.42, 0.78, -0.12), 0.014, sides=5)
    s.box(SODIUM, (0.42, 0.78, -0.13), (0.05, 0.05, 0.03), 0.0)
    return s


def bare_tree():
    """Arbre mort : un tronc penché, trois charpentières, des rameaux nus."""
    s = Shape("Body")
    dice = random.Random(5)
    s.tube(WOOD, [(0, -0.05, 0), (0.02, 0.35, 0.01), (0.07, 0.8, -0.03), (0.05, 1.2, -0.02)], [0.085, 0.06, 0.048, 0.034], sides=7)
    for k in range(5):  # racines
        a = 2 * math.pi * k / 5
        s.rod(WOOD, (0.02 * math.cos(a), 0.09, 0.02 * math.sin(a)), (0.17 * math.cos(a), -0.02, 0.17 * math.sin(a)), 0.035, 0.012, sides=5)

    def grow(start, way, length, radius, depth):
        mid = [start[i] + way[i] * length * 0.55 + dice.uniform(-0.05, 0.05) * length for i in range(3)]
        end = [mid[i] + way[i] * length * 0.45 + (0.12 * length if i == 1 else dice.uniform(-0.1, 0.1) * length) for i in range(3)]
        s.tube(WOOD, [start, mid, end], [radius, radius * 0.72, radius * 0.4], sides=5 if depth > 1 else 4)
        if depth == 0:
            return
        for point, share in ((mid, 0.62), (end, 0.55), (end, 0.5)):
            turn = dice.uniform(0, 2 * math.pi)
            new = [way[0] * 0.55 + 0.75 * math.cos(turn), way[1] * 0.5 + dice.uniform(0.25, 0.6), way[2] * 0.55 + 0.75 * math.sin(turn)]
            size = math.sqrt(sum(c * c for c in new))
            grow(point, [c / size for c in new], length * share, radius * 0.45, depth - 1)

    for start, way, length in (((0.05, 1.18, -0.02), (0.1, 0.95, 0.2), 0.7), ((0.06, 0.95, -0.02), (0.75, 0.6, 0.15), 0.62),
                               ((0.06, 0.78, -0.03), (-0.62, 0.62, -0.42), 0.66)):
        grow(start, way, length, 0.034, 2)
    return s


def picket_fence():
    """Un mètre de clôture de piquets, un peu de travers, une planche tombée."""
    s = Shape("Body")
    dice = random.Random(2)
    for x in (-0.5, 0.5):
        s.box(WOOD, (x, 0.23, 0), (0.05, 0.5, 0.05), 0.006, tilt=dice.uniform(-3, 3))
    for y, tilt in ((0.14, 0.8), (0.33, -1.2)):
        s.box(WOOD, (0, y, 0.03), (1.0, 0.035, 0.018), 0.0, tilt=tilt)
    for i in range(7):
        if i == 4:
            continue
        x = -0.41 + i * 0.137
        high = dice.uniform(0.36, 0.46)
        s.box(WOOD, (x, high / 2 + 0.01, 0.048), (0.062, high, 0.014), 0.0, tilt=dice.uniform(-5, 5), top=(0.55, 1.0))
    s.box(WOOD, (0.13, 0.012, 0.17), (0.42, 0.014, 0.06), 0.0, turn=24)
    return s


def garden_plot():
    """Potager : quatre rangs buttés, des choux maigres, un tuteur. Assez bas pour qu'un câble ou un passant l'ignore."""
    s = Shape("Body")
    dice = random.Random(8)
    s.box(ORE, (0, 0.01, 0), (0.86, 0.03, 0.8), 0.008)
    for i in range(4):
        z = -0.28 + i * 0.187
        s.box(ORE, (0, 0.035, z), (0.8, 0.05, 0.11), 0.018, top=(0.97, 0.5))
        for k in range(6):
            if dice.random() < 0.22:
                continue
            x = -0.33 + k * 0.132 + dice.uniform(-0.015, 0.015)
            size = dice.uniform(0.03, 0.05)
            s.ball(LEAF, (x, 0.06 + size * 0.5, z), size, (1.15, 0.8, 1.15), detail=1, rough=0.16, seed=i * 7 + k)
    for x, z in ((-0.43, -0.4), (0.43, -0.4), (0.43, 0.4), (-0.43, 0.4)):
        s.rod(WOOD, (x, 0, z), (x, 0.17, z), 0.012, sides=5)
    for (x0, z0), (x1, z1) in (((-0.43, -0.4), (0.43, -0.4)), ((0.43, -0.4), (0.43, 0.4)), ((-0.43, 0.4), (-0.43, -0.4))):
        s.rod(WOOD, (x0, 0.13, z0), (x1, 0.13, z1), 0.006, sides=4)
    return s


def ruined_house():
    """Maison abandonnée : deux pignons ouverts, la cheminée debout, des chevrons nus et la toiture par terre."""
    s = Shape("Body")
    dice = random.Random(4)
    s.box(CONCRETE, (0, 0.03, 0), (1.5, 0.06, 1.2), 0.015)
    # Pans de mur d'un seul tenant, au sommet cassé en escalier irrégulier : profil (position, hauteur).
    walls = (
        ("x", -0.68, [(-0.52, 0.98), (-0.3, 1.06), (-0.06, 1.24), (0.12, 1.16), (0.2, 0.9), (0.38, 0.84), (0.52, 0.6)]),
        ("x", 0.68, [(-0.52, 0.72), (-0.4, 0.5), (-0.22, 0.44), (-0.08, 0.26), (0.18, 0.32), (0.34, 0.6), (0.52, 0.78)]),
        ("z", -0.52, [(-0.7, 0.98), (-0.52, 0.8), (-0.34, 0.76), (-0.3, 0.62)]),
        ("z", -0.52, [(0.28, 0.6), (0.46, 0.66), (0.58, 0.58), (0.7, 0.72)]),
        ("z", 0.52, [(-0.7, 0.62), (-0.55, 0.5), (-0.36, 0.44), (-0.3, 0.2)]),
        ("z", 0.52, [(0.02, 0.16), (0.2, 0.34), (0.42, 0.4), (0.58, 0.66), (0.7, 0.78)]),
    )
    for axis, at, top in walls:
        for (a, high), (b, next_high) in zip(top, top[1:]):
            extrude(s, CONCRETE, [(a, 0.04), (b, 0.04), (b, next_high), (a, high)], at - 0.05, at + 0.05, axis)
    s.box(WOOD, (0.02, 0.66, -0.52), (0.66, 0.06, 0.09), 0.0, tilt=-7)
    s.box(CONCRETE, (-0.6, 0.85, 0.05), (0.2, 1.6, 0.24), 0.015)
    s.box(CONCRETE, (-0.6, 1.67, 0.05), (0.26, 0.05, 0.3), 0.01)
    # Chevrons encore pris dans le pignon, d'autres au sol, et des tôles tombées.
    for z in (-0.36, -0.1, 0.34):
        s.rod(WOOD, (-0.66, 1.06, z), (0.25 + dice.uniform(-0.2, 0.25), 0.72 + dice.uniform(-0.1, 0.05), z + dice.uniform(-0.06, 0.06)), 0.022, sides=5)
    for x, z, turn in ((0.1, 0.1, 30), (0.3, -0.2, -48), (0.95, 0.35, 78)):
        s.box(WOOD, (x, 0.1, z), (0.75, 0.04, 0.05), 0.0, turn=turn, tilt=dice.uniform(-5, 5))
    s.box(STEEL, (0.22, 0.17, 0.12), (0.55, 0.014, 0.4), 0.0, turn=18, tilt=14, roll=6)
    s.box(STEEL, (0.98, 0.09, -0.25), (0.44, 0.014, 0.5), 0.0, turn=-25, tilt=-9)
    for i in range(9):
        a = dice.uniform(0, 2 * math.pi)
        r = dice.uniform(0.75, 1.1)
        s.box(CONCRETE, (r * math.cos(a), 0.035, r * 0.8 * math.sin(a)), (dice.uniform(0.08, 0.18), 0.08, dice.uniform(0.07, 0.13)), 0.01,
              turn=dice.uniform(0, 90), tilt=dice.uniform(-14, 14))
    return s


def grass_tuft():
    """Touffe d'herbe sèche : des brins en gerbe, assez bas pour passer sous un câble."""
    s = Shape("Body")
    dice = random.Random(11)
    for i in range(13):
        a = 2 * math.pi * i / 13 + dice.uniform(-0.3, 0.3)
        r, lean, high = dice.uniform(0.0, 0.07), dice.uniform(0.05, 0.15), dice.uniform(0.13, 0.27)
        x, z = r * math.cos(a), r * math.sin(a)
        s.rod(LEAF if i % 4 else WOOD, (x, -0.02, z), (x + lean * math.cos(a), high, z + lean * math.sin(a)), 0.014, 0.001, sides=3, caps=False)
    return s


def dry_bush():
    """Buisson sans feuilles, tout en rameaux fins."""
    s = Shape("Body")
    dice = random.Random(17)
    for i in range(9):
        a = 2 * math.pi * i / 9 + dice.uniform(-0.25, 0.25)
        reach, high = dice.uniform(0.14, 0.24), dice.uniform(0.2, 0.34)
        mid = (reach * 0.45 * math.cos(a), high * 0.5, reach * 0.45 * math.sin(a))
        s.rod(WOOD, (0.02 * math.cos(a), -0.02, 0.02 * math.sin(a)), mid, 0.013, 0.009, sides=4, caps=False)
        for turn in (-0.55, 0.05, 0.6):
            b = a + turn + dice.uniform(-0.15, 0.15)
            tip = (mid[0] + reach * 0.6 * math.cos(b), high * dice.uniform(0.75, 1.05), mid[2] + reach * 0.6 * math.sin(b))
            s.rod(WOOD, mid, tip, 0.008, 0.002, sides=3, caps=False)
    return s


def field_stone():
    """Pierre des champs, à demi enterrée, avec deux éclats."""
    s = Shape("Body")
    s.ball(WOOD, (0, 0.05, 0), 0.2, (1.25, 0.72, 0.95), detail=2, rough=0.22, seed=3)
    s.ball(WOOD, (0.27, 0.02, 0.1), 0.075, (1.2, 0.8, 1.0), detail=1, rough=0.25, seed=5)
    s.ball(WOOD, (-0.2, 0.015, 0.2), 0.055, (1.0, 0.8, 1.2), detail=1, rough=0.25, seed=9)
    return s


MODELS = [dock_bay, hall_column, hall_beam, hall_rib, hall_wall, quarry_crane, bare_tree, picket_fence, garden_plot, ruined_house,
          grass_tuft, dry_bush, field_stone]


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
