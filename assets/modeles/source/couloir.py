"""Fabrique le couloir de l'écran titre (assets/modeles/couloir.glb), en pièces qui se répètent toutes les 8 m :

    pip install bpy==5.3.1
    python assets/modeles/source/couloir.py

Unité : le mètre, et non la cellule. Le couloir suit Z, la caméra avance vers -Z, le sol est à y = 0. Une travée va de
z = -4 à z = 4. Les pièces d'un côté sont modelées à droite (x > 0) : le jeu les tourne d'un demi-tour pour la gauche.

Places réservées, pour que rien ne se traverse : allée |x| < 3,6 ; machines 4,2 à 6,82 ; passerelles 5,7 à 6,78 (y = 6,2) ;
poteaux 7,2 ± 0,21, et ± 0,36 une fois habillés ; conduites 7,9 et 8,4 ; mur 9,4.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from batiments import _add, extrude
from forme import CLOTH, CONCRETE, COPPER, ENAMEL, GLASS, ORE, PAINT, RUBBER, SCARF, SHADOW, SIGNAL, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 60000  # triangles pour toutes les pièces
HALF = 4.0
CURB = 0.16
COLUMN = 7.2
WALL = 9.4
EAVES, RIDGE = 8.6, 13.2
CHORD = 8.7
WALKWAY = 6.2
SHOULDER, ARM = 0.62, 1.05  # hauteur de l'épaule du bras, longueur de chaque moitié : comme dans corridor_arm.gd


def rail(s, start, end, posts, height=1.05, base=0.0):
    """Garde-corps : lisse, sous-lisse, plinthe et poteaux entre deux points au sol."""
    a, b = Vector(start), Vector(end)
    up = Vector((0, 1, 0))
    for y in (height, height * 0.55):
        s.rod(STEEL, a + up * y, b + up * y, 0.026, sides=8)
    for i in range(posts):
        p = a.lerp(b, i / (posts - 1))
        s.rod(STEEL, p - up * base, p + up * height, 0.024, sides=8)
        s.box(STEEL, p + up * 0.015, (0.12, 0.03, 0.12), 0.0)


def bolts(s, points, way, radius=0.028):
    for p in points:
        p = Vector(p)
        s.rod(STEEL, p, p + Vector(way) * 0.022, radius, sides=6)


# --- Le hall ---

def floor():
    s = Shape("Floor")
    s.box(CONCRETE, (0, -0.1, 0), (7.24, 0.2, 8.0), 0.0)
    return s


def frame():
    """Portique à z = 4 : deux poteaux, une ferme en treillis, ses jambes de force."""
    s = Shape("Frame")
    z = HALF
    for side in (-1, 1):
        x = side * COLUMN
        s.box(CONCRETE, (x, 0.34, z), (0.78, 0.68, 0.78), 0.04, top=(0.88, 0.88))
        s.box(STEEL, (x, 0.7, z), (0.6, 0.05, 0.6), 0.01)
        bolts(s, [(x + a * 0.24, 0.725, z + b * 0.24) for a in (-1, 1) for b in (-1, 1)], (0, 1, 0), 0.035)
        for d in (-1, 1):
            s.box(STEEL, (x + d * 0.19, 4.7, z), (0.04, 8.0, 0.42), 0.0)
        s.box(STEEL, (x, 4.7, z), (0.34, 8.0, 0.05), 0.0)
        for y in (2.4, 4.0, 5.6, 7.2):  # goussets et rivets
            s.box(STEEL, (x - side * 0.215, y, z), (0.014, 0.36, 0.4), 0.0)
            bolts(s, [(x - side * 0.222, y + a * 0.12, z + b * 0.14) for a in (-1, 1) for b in (-1, 1)], (-side, 0, 0))
        s.box(STEEL, (x, CHORD - 0.02, z), (0.56, 0.06, 0.56), 0.01)
        # Jambe de force courbe, du poteau à la ferme.
        way = [(side * (COLUMN - 0.2 - 1.75 * (1 - math.cos(t))), 6.95 + 1.68 * math.sin(t), z) for t in (math.pi / 2 * i / 7 for i in range(8))]
        for a, b in zip(way, way[1:]):
            mid = (Vector(a) + Vector(b)) / 2
            angle = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
            s.box(STEEL, mid, ((Vector(b) - Vector(a)).length + 0.03, 0.09, 0.16), 0.0, tilt=angle)
        s.box(STEEL, (side * WALL, 4.4, z), (0.2, 8.5, 0.3), 0.0)
        s.box(STEEL, (side * (COLUMN + WALL) / 2, CHORD - 0.12, z), (WALL - COLUMN, 0.16, 0.14), 0.0)
    slope = (RIDGE - EAVES) / (WALL + 0.2)
    top = lambda x: RIDGE - slope * abs(x) - 0.22
    s.box(STEEL, (0, CHORD, z), (2 * COLUMN, 0.2, 0.18), 0.0)
    angle = math.degrees(math.atan(slope))
    length = math.hypot(WALL + 0.2, RIDGE - EAVES)
    for side in (-1, 1):
        s.box(STEEL, (side * (WALL + 0.2) / 2, (RIDGE + EAVES) / 2 - 0.22, z), (length, 0.2, 0.18), 0.0, tilt=-side * angle)
        xs = [0.0, 1.8, 3.6, 5.4, COLUMN]
        for a, b in zip(xs, xs[1:]):
            s.rod(STEEL, (side * b, CHORD, z), (side * b, top(b), z), 0.045, sides=6)
            s.rod(STEEL, (side * b, CHORD, z), (side * a, top(a), z), 0.04, sides=6)
            s.box(STEEL, (side * b, CHORD + 0.14, z), (0.4, 0.26, 0.03), 0.0)
    s.rod(STEEL, (0, CHORD, z), (0, top(0), z), 0.05, sides=6)
    # Poutres le long du hall, d'un portique à l'autre.
    for side in (-1, 1):
        s.box(STEEL, (side * COLUMN, CHORD + 0.21, 0), (0.3, 0.3, 8.0), 0.0)
        s.box(STEEL, (side * (WALL + 0.05), EAVES - 0.1, 0), (0.26, 0.24, 8.0), 0.0)
    return s


def roof_bars():
    """Petits bois et pannes de la verrière. Les carreaux (« Panes ») passent juste dessous."""
    s = Shape("RoofBars")
    slope = (RIDGE - EAVES) / (WALL + 0.2)
    angle = math.degrees(math.atan(slope))
    length = math.hypot(WALL + 0.2, RIDGE - EAVES)
    for side in (-1, 1):
        for i in range(8):
            z = -3.5 + i
            s.box(STEEL, (side * (WALL + 0.2) / 2, (RIDGE + EAVES) / 2, z), (length, 0.07, 0.045), 0.0, tilt=-side * angle)
        for k in range(1, 6):
            x = k * 1.6
            s.box(STEEL, (side * x, RIDGE - slope * x - 0.04, 0), (0.07, 0.13, 8.0), 0.0, tilt=-side * angle)
    s.box(STEEL, (0, RIDGE, 0), (0.24, 0.14, 8.0), 0.0)
    return s


def panes():
    """Carreaux de la verrière et des murs : une seule matière, découpée en carreaux par le shader."""
    s = Shape("Panes")
    n = lambda *points: s._finish([s.bm.faces.new([s.bm.verts.new(p) for p in points])], GLASS, Matrix.Identity(4))
    for k in (-1, 1):
        e = k * (WALL + 0.2)
        n((0, RIDGE - 0.02, -4), (0, RIDGE - 0.02, 4), (e, EAVES - 0.02, 4), (e, EAVES - 0.02, -4))
        n((k * WALL, 3.3, -4), (k * WALL, 3.3, 4), (k * WALL, 8.45, 4), (k * WALL, 8.45, -4))
    return s


def side():
    """Un côté du hall : trottoir, mur bas, châssis des fenêtres, conduites le long du mur."""
    s = Shape("Side")
    s.box(CONCRETE, ((3.62 + 9.6) / 2, CURB / 2, 0), (9.6 - 3.62, CURB, 8.0), 0.0)
    s.box(STEEL, (3.64, CURB - 0.03, 0), (0.06, 0.07, 8.0), 0.0)
    s.box(CONCRETE, (WALL + 0.05, 1.7, 0), (0.24, 3.2, 8.0), 0.0)
    s.box(CONCRETE, (WALL - 0.06, 3.26, 0), (0.42, 0.14, 8.0), 0.0)
    for i in range(8):
        s.box(STEEL, (WALL - 0.02, 5.9, -3.5 + i), (0.06, 5.1, 0.05), 0.0)
    for k in range(1, 4):
        s.box(STEEL, (WALL - 0.02, 3.3 + k * 1.2875, 0), (0.07, 0.06, 8.0), 0.0)
    for x, y, r in ((7.9, 5.0, 0.17), (8.4, 5.55, 0.24), (8.0, 5.75, 0.08)):
        s.rod(STEEL, (x, y, -4), (x, y, 4), r, sides=14, caps=False)
        for z in (-2.0, 2.0):
            s.rod(STEEL, (x, y, z - 0.05), (x, y, z + 0.05), r * 1.28, sides=14)
    # Consoles des conduites, fixées à la lisse du mur.
    for z in (-3.2, 0.0, 3.2):
        s.box(STEEL, (8.5, 4.78, z), (1.8, 0.07, 0.09), 0.0)
        s.box(STEEL, (8.5, 5.28, z), (1.8, 0.05, 0.07), 0.0)
        s.box(STEEL, (7.64, 5.03, z), (0.05, 0.56, 0.08), 0.0)
    return s


def walkway(name, gap):
    """Passerelle le long des poteaux. `gap` : demi-largeur du passage vers un pont."""
    s = Shape(name)
    x0, x1 = 5.7, 6.78
    s.box(STEEL, ((x0 + x1) / 2, WALKWAY - 0.03, 0), (x1 - x0, 0.06, 8.0), 0.0)
    for x in (x0 + 0.03, x1 - 0.03):
        s.box(STEEL, (x, WALKWAY - 0.12, 0), (0.06, 0.24, 8.0), 0.0)
    for z in (-2.0, 0.0, 2.0):
        s.box(STEEL, ((x0 + x1) / 2, WALKWAY - 0.12, z), (x1 - x0 - 0.12, 0.12, 0.08), 0.0)
    # Console sur le poteau.
    s.box(STEEL, (6.38, WALKWAY - 0.3, 3.86), (1.24, 0.12, 0.1), 0.0)
    s.rod(STEEL, (6.98, WALKWAY - 1.1, 3.86), (5.95, WALKWAY - 0.34, 3.86), 0.045, sides=6)
    x = x0 + 0.05
    if gap:
        rail(s, (x, WALKWAY, -4), (x, WALKWAY, -gap), 3)
        rail(s, (x, WALKWAY, gap), (x, WALKWAY, 3.0), 3)
        for y in (1.05, 0.5775):
            s.rod(STEEL, (x, WALKWAY + y, 3.0), (x, WALKWAY + y, 4.0), 0.026, sides=8)
    else:
        rail(s, (x, WALKWAY, -4), (x, WALKWAY, 2.0), 4)
        for y in (1.05, 0.5775):
            s.rod(STEEL, (x, WALKWAY + y, 2.0), (x, WALKWAY + y, 4.0), 0.026, sides=8)
    return s


def bridge():
    """Pont au-dessus de l'allée, entre les deux passerelles."""
    s = Shape("Bridge")
    w = 0.62
    s.box(STEEL, (0, WALKWAY - 0.03, 0), (11.4, 0.06, 2 * w), 0.0)
    for z in (-w, w):
        s.box(STEEL, (0, WALKWAY - 0.2, z), (11.4, 0.42, 0.07), 0.0)
        s.box(STEEL, (0, WALKWAY - 0.42, z), (11.4, 0.05, 0.2), 0.0)
        for i in range(9):
            s.box(STEEL, (-5.0 + i * 1.25, WALKWAY - 0.2, z), (0.05, 0.4, 0.16), 0.0)
        rail(s, (-5.6, WALKWAY, z), (5.6, WALKWAY, z), 9)
    return s


# --- Côté humain ---

def lamp():
    """Vieille lampe d'usine sur col de cygne, fixée au poteau. L'ampoule est au point (5,75 ; 4,42 ; 4)."""
    s = Shape("Lamp")
    s.box(STEEL, (6.975, 4.3, 4), (0.05, 0.5, 0.2), 0.01)
    points = [(6.96, 4.2, 4), (6.75, 4.55, 4)] + [
        (6.35 + 0.4 * math.cos(a) * 0.9, 4.72 + 0.32 * math.sin(a), 4) for a in (math.pi * k / 8 for k in range(0, 7))] + [(5.85, 4.86, 4), (5.75, 4.72, 4)]
    s.tube(STEEL, points, [0.03] * len(points), sides=8)
    s.loft(PAINT, [(4.44, 5.75, 4, 0.36, 0.36), (4.47, 5.75, 4, 0.35, 0.35), (4.58, 5.75, 4, 0.2, 0.2), (4.66, 5.75, 4, 0.12, 0.12),
                   (4.74, 5.75, 4, 0.09, 0.09)], sides=20)
    s.ball(SIGNAL, (5.75, 4.42, 4), 0.13, (1, 0.75, 1), detail=2)
    s.rod(SHADOW, (5.75, 4.436, 4), (5.75, 4.43, 4), 0.33, sides=20)
    return s


def old_belt():
    """Vieux convoyeur en pente : il descend d'une trémie vers un bac, le long de l'allée."""
    s = Shape("OldBelt")
    x, w = 5.45, 0.52
    a, b = Vector((x, 3.1, -1.9)), Vector((x, 1.0, 2.1))
    way = (b - a).normalized()
    length = (b - a).length
    roll = math.degrees(math.atan2(a.y - b.y, b.z - a.z))
    mid = (a + b) / 2
    up = Vector((0, way.z, -way.y))
    if up.y < 0:
        up = -up
    s.box(RUBBER, mid, (2 * w - 0.08, 0.05, length), 0.0, roll=roll)
    s.box(STEEL, mid - up * 0.16, (2 * w - 0.1, 0.04, length), 0.0, roll=roll)
    for side_x in (-1, 1):
        s.box(STEEL, mid - up * 0.06 + Vector((side_x * w, 0, 0)), (0.07, 0.36, length + 0.1), 0.0, roll=roll)
        for t in (0.03, 0.97):
            p = a.lerp(b, t) - up * 0.06
            s.rod(STEEL, p + Vector((side_x * w, 0, 0)), p + Vector((side_x * (w + 0.12), 0, 0)), 0.1, sides=12)
    for t in (0.0, 1.0):
        p = a.lerp(b, t) - up * 0.055
        s.rod(STEEL, p - Vector((w - 0.04, 0, 0)), p + Vector((w - 0.04, 0, 0)), 0.1, sides=12)
    for t in (0.18, 0.5, 0.82):  # jambes
        p = a.lerp(b, t)
        for side_x in (-1, 1):
            foot = Vector((x + side_x * (w + 0.12), CURB, p.z))
            s.rod(STEEL, foot, (x + side_x * w, p.y - 0.12, p.z), 0.045, sides=6)
            s.box(STEEL, foot + Vector((0, 0.02, 0)), (0.2, 0.04, 0.2), 0.0)
        s.rod(STEEL, (x - w - 0.1, CURB + 0.5, p.z), (x + w + 0.1, CURB + 0.5, p.z), 0.03, sides=6)
    # Mêmes détails que les convoyeurs de l'usine (visuels/convoyeurs/conveyor_mesh.gd), agrandis : tapis nervuré aux bords
    # relevés, flancs peints, éclisses entre deux cellules, paliers à bague de cuivre.
    at = lambda t, side_x, height: a.lerp(b, t) + up * height + Vector((side_x, 0, 0))
    ribs = int(length / 0.24)
    for i in range(ribs):
        s.box(RUBBER, at((i + 0.5) / ribs, 0, 0.032), (2 * w - 0.32, 0.018, 0.07), 0.0, roll=roll)
    for side_x in (-1, 1):
        s.box(RUBBER, at(0.5, side_x * (w - 0.08), 0.035), (0.09, 0.03, length), 0.0, roll=roll)
        s.box(PAINT, at(0.5, side_x * (w + 0.045), -0.05), (0.03, 0.2, length - 0.1), 0.0, roll=roll)
        for cell in range(4):
            s.box(STEEL, at(min(max(cell / 3, 0.02), 0.98), side_x * w, 0.13), (0.1, 0.03, 0.12), 0.0, roll=roll)
        for i in range(9):
            t = (i // 3 + (i % 3 + 1) / 4) / 3
            s.box(STEEL, at(t, side_x * w, 0.135), (0.06, 0.035, 0.09), 0.0, roll=roll)
            s.rod(COPPER, at(t, side_x * w, 0.15), at(t, side_x * w, 0.168), 0.024, sides=6)
    # Trémie, sur ses quatre pieds, dont la bouche donne au-dessus du haut du tapis.
    hz = -2.75
    s.loft(PAINT, [(3.0, x, hz, 0.42, 0.42), (3.5, x, hz, 0.8, 0.72), (4.1, x, hz, 0.86, 0.78)], sides=4, square=2.0)
    s.box(STEEL, (x, 3.2, hz + 0.45), (0.7, 0.1, 0.7), 0.0, roll=roll)
    for px in (-1, 1):
        for pz in (-1, 1):
            s.rod(STEEL, (x + px * 0.62, CURB, hz + pz * 0.62), (x + px * 0.5, 3.45, hz + pz * 0.44), 0.05, sides=6)
            s.box(STEEL, (x + px * 0.62, CURB + 0.02, hz + pz * 0.62), (0.2, 0.04, 0.2), 0.0)
    for px in (-1, 1):
        s.rod(STEEL, (x + px * 0.6, 0.6, hz - 0.6), (x + px * 0.54, 2.6, hz + 0.5), 0.03, sides=6)
    # Bac en bas.
    s.box(STEEL, (x, CURB + 0.05, 2.75), (1.15, 0.06, 0.95), 0.0)
    for d in (-1, 1):
        s.box(PAINT, (x + d * 0.56, CURB + 0.36, 2.75), (0.05, 0.6, 0.95), 0.0)
        s.box(PAINT, (x, CURB + 0.36, 2.75 + d * 0.46), (1.15, 0.6, 0.05), 0.0)
    dice = random.Random(4)
    for i in range(9):
        s.ball(CONCRETE, (x + dice.uniform(-0.38, 0.38), CURB + 0.36 + dice.uniform(0, 0.1), 2.75 + dice.uniform(-0.28, 0.28)),
               dice.uniform(0.12, 0.17), detail=1, rough=0.15, seed=i)
    s.box(STEEL, (x - w - 0.25, 1.35, 0.4), (0.2, 0.5, 0.42), 0.03)
    s.rod(STEEL, (x - w - 0.25, CURB, 0.4), (x - w - 0.25, 1.12, 0.4), 0.04, sides=8)
    s.box(STEEL, (x - w - 0.25, CURB + 0.02, 0.4), (0.2, 0.04, 0.2), 0.0)
    s.box(SIGNAL, (x - w - 0.36, 1.46, 0.4), (0.03, 0.09, 0.09), 0.0)
    rail(s, (4.02, CURB, 0.9), (4.02, CURB, 3.2), 3)
    return s


def cables():
    """Câbles qui pendent sous la passerelle ; l'un est rompu."""
    s = Shape("Cables")

    def sag(start, end, drop, radius, material):
        a, b = Vector(start), Vector(end)
        points = [a.lerp(b, t) - Vector((0, drop * 4 * t * (1 - t), 0)) for t in (i / 14 for i in range(15))]
        s.tube(material, points, [radius] * 15, sides=7)

    sag((5.62, 6.12, -3.4), (5.62, 6.12, 0.2), 1.25, 0.032, RUBBER)
    sag((5.58, 6.12, -3.1), (5.58, 6.12, 1.7), 0.85, 0.026, COPPER)
    sag((5.66, 6.12, 0.4), (5.66, 6.12, 2.5), 0.6, 0.032, RUBBER)
    end = [(5.6, 6.12 - 0.31 * i, 2.75 + 0.05 * math.sin(i * 0.9)) for i in range(8)]
    s.tube(COPPER, end, [0.028] * 8, sides=7)
    for i, z in enumerate((-3.4, -3.1, 0.2, 0.4, 1.7, 2.5, 2.75)):
        s.box(STEEL, (5.63, 6.11, z), (0.16, 0.06, 0.07), 0.0)
    return s


def rubble():
    """Gravats au bord de l'allée, posés sur le sol : aucun ne flotte, aucun n'atteint le milieu."""
    s = Shape("Rubble")
    dice = random.Random(12)
    for i in range(26):
        size = dice.uniform(0.07, 0.34) * (1.0 if i % 4 else 1.3)
        z = dice.gauss(0.6, 1.3)
        z = max(-3.6, min(3.6, z))
        x = 3.42 - abs(dice.gauss(0, 0.4)) - size * 0.3
        s.box(CONCRETE, (max(2.3, x), size * 0.2, z), (size, size * 0.62, size * dice.uniform(0.7, 1.3)), size * 0.12,
              top=(dice.uniform(0.6, 0.95), dice.uniform(0.6, 0.95)), turn=dice.uniform(0, 180), tilt=dice.uniform(-14, 14), roll=dice.uniform(-14, 14))
    s.box(CONCRETE, (3.3, 0.16, 1.5), (1.0, 0.2, 0.8), 0.04, turn=24, tilt=14)
    for i in range(4):
        s.tube(STEEL, [(2.95 - 0.02 * i, 0.12, 1.3 + i * 0.13), (2.75, 0.2, 1.24 + i * 0.13), (2.6, 0.32 + 0.03 * i, 1.24 + i * 0.13)], [0.012] * 3, sides=5)
    return s


def base():
    """Assise de deux vraies machines du jeu (visuels/menu/corridor_machine.gd les pose dessus), et leurs départs vers la conduite du mur."""
    s = Shape("Base")
    s.box(CONCRETE, (5.43, CURB + 0.06, 0), (2.66, 0.12, 5.3), 0.02)
    for z in (-1.3, 1.3):
        s.box(PAINT, (6.9, 0.76, z), (0.24, 1.0, 0.5), 0.02)
        s.box(SHADOW, (6.775, 0.9, z), (0.02, 0.3, 0.32), 0.0)
        s.pipe(STEEL, [(6.9, 1.2, z), (6.9, 5.0, z), (7.9, 5.0, z)], 0.09, sides=10)
        for y in (2.2, 3.8):
            s.rod(STEEL, (6.9, y - 0.04, z), (6.9, y + 0.04, z), 0.125, sides=10)
    rail(s, (3.86, CURB, -2.6), (3.86, CURB, 2.6), 5, 0.95)
    return s


# --- Au bout du couloir ---

# Le lieu du chapitre, en perspective forcée : (profondeur, hauteur) de chaque gradin. Bâtiments posés par corridor_horizon.gd.
TIERS = ((0.0, 0.0), (-1.9, 0.85), (-3.7, 1.75), (-5.4, 2.75))


def hill(name, tiers):
    s = Shape(name)
    for i in range(tiers):
        z, y = TIERS[i]
        back = -7.2
        half = 3.25 - 0.18 * i
        s.box(ORE, (0, y / 2 + 0.03, (z + 1.0 + back) / 2), (2 * half, y + 0.06, z + 1.0 - back), 0.03)
        if i:
            s.box(CONCRETE, (0, y / 2 + 0.05, z + 1.0), (2 * half + 0.06, y + 0.12, 0.08), 0.01)
    return s


# Mâts du jeu : bouts des traverses, comme dans batiments.mast(), et leur place au bout du couloir.
MAST_X, MAST_Z, MAST_SCALE = 2.55, 0.35, 2.15
MAST_TIPS = ((0.423, 1.14), (0.288, 1.38))


def wires():
    """Lignes haute tension entre les deux mâts du barrage."""
    s = Shape("Wires")
    for reach, height in MAST_TIPS:
        for d in (-1, 1):
            points = []
            for i in range(13):
                t = i / 12
                points.append((MAST_X * (2 * t - 1), height * MAST_SCALE - 0.28 * 4 * t * (1 - t), MAST_Z + d * reach * MAST_SCALE))
            s.tube(COPPER, points, [0.013] * 13, sides=5)
    return s


def banner():
    """Banderole du syndicat, pendue au garde-corps d'un pont : toile rouille, ourlet et cordes."""
    s = Shape("Banner")
    width, top, low = 6.4, 5.62, 4.2
    n = 24
    points, faces = [], []
    for back in (0.0, -0.02):
        for y in (top, (top + low) / 2, low):
            for i in range(n + 1):
                x = -width / 2 + width * i / n
                droop = 0.06 * (1 - (2 * i / n - 1) ** 2) * (1 if y == top else 1.6)
                points.append((x, y - droop, 0.75 + back + 0.05 * math.sin(i * 1.1) * (top - y) / (top - low)))
    w = n + 1
    for k in (0, 3):
        for r in (0, 1):
            for i in range(n):
                p = (k + r) * w + i
                faces.append((p, p + 1, p + w + 1, p + w))
    _add(s, SCARF, points, faces)
    for i in range(5):
        x = -width / 2 + 0.05 + (width - 0.1) * i / 4
        s.rod(CLOTH, (x, top - 0.09, 0.75), (x, 6.22, 0.69), 0.012, sides=5)
    return s


# --- Côté de l'IA ---

def cabinet():
    """Armoire carénée sur socle, deux liserés de signal : la machine de droite de l'illustration."""
    s = Shape("Cabinet")
    s.box(CONCRETE, (5.51, CURB + 0.32, 0), (2.62, 0.64, 4.7), 0.03)
    outline = [(6.7, 0.8), (4.62, 0.8), (4.62, 2.72), (5.24, 3.46), (6.7, 3.46)]
    extrude(s, PAINT, outline, -1.95, 0.55)
    low = [(6.7, 0.8), (4.8, 0.8), (4.8, 2.02), (5.1, 2.36), (6.7, 2.36)]
    extrude(s, PAINT, low, 0.6, 2.1)
    for z in (-1.12, -0.28):  # joints entre les panneaux
        extrude(s, SHADOW, [(4.7, 0.86), (4.614, 0.86), (4.614, 2.72), (5.236, 3.466), (5.4, 3.466), (5.4, 2.9)], z - 0.012, z + 0.012)
    for y in (2.42, 1.12):
        s.box(SHADOW, (4.615, y, -0.7), (0.02, 0.13, 2.3), 0.0)
        s.box(SIGNAL, (4.6, y, -0.7), (0.035, 0.06, 2.2), 0.0)
    s.box(SIGNAL, (4.785, 1.86, 1.35), (0.035, 0.05, 1.2), 0.0)
    for i in range(6):
        s.box(SHADOW, (4.795, 1.05 + i * 0.09, 1.35), (0.02, 0.045, 0.9), 0.0)
    s.box(STEEL, (4.6, 1.72, 0.18), (0.05, 0.34, 0.3), 0.01)
    s.box(SHADOW, (4.57, 1.76, 0.18), (0.02, 0.16, 0.2), 0.0)
    s.pipe(STEEL, [(6.05, 3.4, -0.9), (6.05, 5.0, -0.9), (7.9, 5.0, -0.9)], 0.16, sides=14)
    s.rod(STEEL, (6.05, 3.44, -0.9), (6.05, 3.56, -0.9), 0.24, sides=14)
    s.pipe(STEEL, [(5.7, 2.3, 1.35), (5.7, 2.9, 1.35), (5.7, 2.9, 0.5)], 0.12, sides=12)
    rail(s, (4.3, 0.8, -2.25), (4.3, 0.8, 2.25), 5, 0.95)
    return s


def casing():
    """Coque d'émail autour d'un poteau, fendue d'une ligne de signal."""
    s = Shape("Casing")
    s.loft(ENAMEL, [(y, COLUMN, 4, h, h) for y, h in ((CURB, 0.42), (0.92, 0.42), (0.96, 0.36), (6.74, 0.36), (6.8, 0.33))], sides=28, square=7.0)
    s.box(SHADOW, (6.843, 3.4, 4), (0.012, 4.7, 0.11), 0.0)
    s.box(SIGNAL, (6.836, 3.4, 4), (0.014, 4.6, 0.045), 0.0)
    return s


LINE = 1.72  # hauteur de la ligne de signal, la même d'un module à l'autre


def module():
    """Module d'émail, sans vis ni poignée : bout à bout, ils ne forment qu'un mur et qu'une ligne de lumière."""
    s = Shape("Module")
    z = 3.985
    s.box(SHADOW, (5.62, CURB + 0.1, 0), (2.3, 0.2, 7.9), 0.0)
    s.box(SIGNAL, (4.462, CURB + 0.05, 0), (0.02, 0.04, 7.9), 0.0)
    profile = [(6.8, 0.34), (4.44, 0.34), (4.3, 0.46), (4.24, 1.5), (4.24, LINE - 0.07), (6.8, LINE - 0.07)]
    extrude(s, ENAMEL, profile, -z, z)
    extrude(s, ENAMEL, [(6.8, LINE + 0.07), (4.24, LINE + 0.07), (4.3, 2.1), (4.86, 3.14), (5.02, 3.22), (6.8, 3.22)], -z, z)
    s.box(SHADOW, (5.6, LINE, 0), (2.4, 0.14, 2 * z), 0.0)
    s.box(SIGNAL, (4.39, LINE, 0), (0.03, 0.06, 8.0), 0.0)
    for k in (-2.0, 0.0, 2.0):
        extrude(s, SHADOW, [(4.5, 0.4), (4.436, 0.344), (4.294, 0.462), (4.234, 1.5), (4.234, LINE - 0.08), (4.5, LINE - 0.08)], k - 0.006, k + 0.006)
    # Hublot long, barré de témoins.
    way = Vector((4.86 - 4.3, 3.14 - 2.1, 0))
    tilt = math.degrees(math.atan2(way.y, way.x))
    mid = Vector((4.58, 2.62, 0))
    out = Vector((-way.y, way.x, 0)).normalized()
    s.box(SHADOW, mid + out * 0.004, (0.62, 0.012, 3.2), 0.0, tilt=tilt)
    for k in (-1, 1):
        s.box(STEEL, mid + out * 0.012 + way.normalized() * k * 0.33, (0.04, 0.03, 3.28), 0.0, tilt=tilt)
        s.box(STEEL, mid + out * 0.012 + Vector((0, 0, k * 1.62)), (0.7, 0.03, 0.04), 0.0, tilt=tilt)
    for k in range(9):
        s.box(SIGNAL, mid + out * 0.014 + Vector((0, 0, -1.36 + 0.34 * k)), (0.36, 0.012, 0.05), 0.0, tilt=tilt)
    return s


def cell():
    """Poste du bras : le même mur, ouvert sur un plateau et deux pièces en cours."""
    s = Shape("Cell")
    z = 3.985
    s.box(SHADOW, (5.62, CURB + 0.1, 0), (2.3, 0.2, 7.9), 0.0)
    s.box(SIGNAL, (4.462, CURB + 0.05, 0), (0.02, 0.04, 7.9), 0.0)
    extrude(s, ENAMEL, [(6.8, 0.34), (4.44, 0.34), (4.3, 0.46), (4.26, 0.92), (4.34, 0.98), (6.8, 0.98)], -z, z)
    s.box(ENAMEL, (6.66, 2.1, 0), (0.28, 2.24, 2 * z), 0.0)
    s.box(ENAMEL, (5.9, 3.12, 0), (1.8, 0.2, 2 * z), 0.02)
    s.box(SIGNAL, (5.3, 3.012, 0), (0.05, 0.02, 7.4), 0.0)
    s.box(SHADOW, (6.516, LINE, 0), (0.012, 0.14, 2 * z), 0.0)
    s.box(SIGNAL, (6.506, LINE, 0), (0.014, 0.06, 8.0), 0.0)
    for k in (-1, 1):
        s.box(ENAMEL, (5.62, 2.0, k * 3.86), (2.2, 2.06, 0.25), 0.02)
        s.box(STEEL, (4.95, 1.0, k * 1.126), (0.66, 0.05, 0.66), 0.01)
        s.box(PAINT, (4.95, 1.085, k * 1.126), (0.46, 0.12, 0.46), 0.02)
        s.box(COPPER, (4.95, 1.155, k * 1.126), (0.3, 0.02, 0.3), 0.0)
    s.rod(STEEL, (5.6, 0.97, 0), (5.6, 1.03, 0), 0.42, sides=28)
    return s


def arm_turret():
    s = Shape("ArmTurret")
    s.rod(ENAMEL, (0, 0, 0), (0, 0.3, 0), 0.34, 0.27, sides=28)
    s.rod(SIGNAL, (0, 0.13, 0), (0, 0.16, 0), 0.323, 0.315, sides=28)
    for z in (-1, 1):
        s.box(ENAMEL, (0, 0.5, z * 0.2), (0.34, 0.5, 0.09), 0.03, top=(0.8, 1))
        s.rod(STEEL, (0, SHOULDER, z * 0.24), (0, SHOULDER, z * 0.28), 0.11, sides=18)
    return s


def arm_half(name, width, tip):
    """Moitié de bras le long de +Y, l'articulation à l'origine."""
    s = Shape(name)
    s.rod(STEEL, (0, 0, -width), (0, 0, width), 0.15, sides=18)
    s.loft(ENAMEL, [(0.06, 0, 0, 0.1, width * 0.75), (0.16, 0, 0, 0.15, width * 0.85), (0.5, 0, 0, 0.13, width * 0.8), (ARM - 0.13, 0, 0, tip, tip),
                    (ARM - 0.02, 0, 0, tip * 0.7, tip * 0.7)], sides=20, square=4.0)
    s.box(SIGNAL, (-0.139, 0.42, 0), (0.02, 0.4, 0.03), 0.0, tilt=-3)
    return s


def arm_tool():
    """Outil vertical, la pointe 0,46 m sous l'articulation."""
    s = Shape("ArmTool")
    s.rod(STEEL, (0, 0, -0.13), (0, 0, 0.13), 0.1, sides=16)
    s.rod(ENAMEL, (0, -0.02, 0), (0, -0.24, 0), 0.085, 0.11, sides=18)
    s.rod(SIGNAL, (0, -0.24, 0), (0, -0.26, 0), 0.105, sides=18)
    s.rod(STEEL, (0, -0.26, 0), (0, -0.46, 0), 0.05, 0.018, sides=12)
    return s


def floor_lines():
    s = Shape("FloorLines")
    for side in (-1, 1):
        s.box(SHADOW, (side * 3.36, 0.002, 0), (0.17, 0.008, 8.0), 0.0)
        s.box(SIGNAL, (side * 3.36, 0.006, 0), (0.07, 0.01, 8.0), 0.0)
    return s


def ribbons():
    """Rubans de lumière et rail des navettes, suspendus aux fermes."""
    s = Shape("Ribbons")
    for side in (-1, 1):
        x = side * 3.0
        s.box(ENAMEL, (x, 7.98, 0), (0.5, 0.16, 8.0), 0.0)
        s.box(SIGNAL, (x, 7.89, 0), (0.34, 0.03, 8.0), 0.0)
        for d in (-1, 1):
            s.rod(STEEL, (x + d * 0.16, 8.05, 4), (x + d * 0.16, 8.62, 4), 0.018, sides=6)
    s.box(ENAMEL, (0, 8.22, 0), (0.3, 0.2, 8.0), 0.0)
    s.box(SHADOW, (0, 8.115, 0), (0.1, 0.02, 8.0), 0.0)
    s.box(STEEL, (0, 8.46, 4), (0.12, 0.3, 0.12), 0.0)
    return s


def shuttle():
    """Navette suspendue au rail central ; l'origine est sous le rail."""
    s = Shape("Shuttle")
    for z in (-0.6, 0.6):
        s.box(STEEL, (0, -0.04, z), (0.07, 0.16, 0.26), 0.0)
    s.box(ENAMEL, (0, -0.32, 0), (0.62, 0.4, 2.0), 0.13)
    for x in (-1, 1):
        s.box(SIGNAL, (x * 0.311, -0.32, 0), (0.012, 0.04, 1.5), 0.0)
    s.box(SIGNAL, (0, -0.523, 0), (0.2, 0.012, 1.2), 0.0)
    return s


def pieces():
    yield from (floor(), frame(), roof_bars(), panes(), side(), walkway("Walkway", 0.0), walkway("WalkwayOpen", 0.62), bridge())
    yield from (lamp(), base(), old_belt(), cables(), rubble())
    yield from (hill("HillLow", 1), hill("HillVillage", 3), hill("HillCity", 4), wires(), banner())
    yield from (cabinet(), casing(), module(), cell(), floor_lines(), ribbons(), shuttle())
    yield from (arm_turret(), arm_half("ArmUpper", 0.17, 0.11), arm_half("ArmFore", 0.13, 0.08), arm_tool())


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    total = 0
    for piece in pieces():
        obj = piece.to_object()
        total += len(obj.data.polygons)
        print(f"{piece.name:12} {len(obj.data.polygons):5} triangles")
    assert total <= BUDGET, f"{total} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / "couloir.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{'total':12} {total:5} triangles")
