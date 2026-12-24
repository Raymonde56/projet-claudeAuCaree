"""Fabrique les bâtiments du village, les machines des chapitres 2 à 5, le noyau, le générateur, la livraison,
et le gisement de silicium dans assets/modeles/ :

    pip install bpy==5.3.1
    python assets/modeles/source/batiments.py [nom ...]

Mêmes règles que construire.py. « Body », plus « Moving » quand une pièce suit la marche de la machine. Le drapeau du
syndicat est à part (« Flag ») : visuels/machines/village_view.gd le hisse, l'abaisse et le teinte.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from forme import (CLOTH, CONCRETE, COPPER, COVERALL, ENAMEL, GLASS, ORE, PAINT, RUBBER, SCARF, SHADOW,
                   SIGNAL, SODIUM, STEEL, Shape)

OUT = Path(__file__).resolve().parent.parent
BUDGET = 2500  # triangles par bâtiment
REACH = 0.53


# --- Formes ajoutées à la boîte à outils ---

def _add(s, material, points, faces, matrix=None):
    verts = [s.bm.verts.new(p) for p in points]
    made = [s.bm.faces.new([verts[i] for i in face]) for face in faces]
    s._finish(made, material, matrix or Matrix.Identity(4))


def extrude(s, material, outline, start, end, axis="z"):
    """Profil convexe (a, b) étiré le long d'un axe : pignons, talus, coques.
    axis z : profil (x, y) ; axis x : profil (z, y) ; axis y : profil (x, z)."""
    place = {"z": lambda a, b, c: (a, b, c), "x": lambda a, b, c: (c, b, a), "y": lambda a, b, c: (a, c, b)}[axis]
    n = len(outline)
    points = [place(a, b, c) for c in (start, end) for a, b in outline]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    _add(s, material, points, faces)


def sheet(s, material, corners, waves, depth=0.012, thickness=0.012):
    """Tôle ondulée tendue entre quatre coins (haut gauche, haut droit, bas droit, bas gauche), ondes de haut en bas."""
    a, b, c, d = (Vector(p) for p in corners)
    normal = (b - a).cross(d - a).normalized()
    if normal.y < 0:
        normal = -normal
    count = waves * 2
    rows = []
    for lift in (0.0, -thickness):
        for top, side in ((a, b), (d, c)):
            rows.append([top.lerp(side, i / count) + normal * (lift + (depth if i % 2 else 0.0)) for i in range(count + 1)])
    points = [p for row in rows for p in row]
    w = count + 1
    faces = []
    for i in range(count):
        faces.append((i, i + 1, w + i + 1, w + i))
        faces.append((2 * w + i, 3 * w + i, 3 * w + i + 1, 2 * w + i + 1))
        faces.append((i, 2 * w + i, 2 * w + i + 1, i + 1))
        faces.append((w + i, w + i + 1, 3 * w + i + 1, 3 * w + i))
    faces += [(0, w, 3 * w, 2 * w), (count, 2 * w + count, 3 * w + count, w + count)]
    _add(s, material, points, faces)


def auger(s, material, bottom, top, inner, outer, turns, steps=14, thickness=0.018, tip=1.0):
    """Vis hélicoïdale autour de l'axe Y. `tip` : part du rayon gardée en bas."""
    total = int(turns * steps)
    points = []
    for i in range(total + 1):
        k = i / total
        a, y = 2 * math.pi * turns * k, bottom + (top - bottom) * k
        r = inner + (outer - inner) * min(1.0, tip + (1 - tip) * k * 2.2)
        for radius, lift in ((inner * 0.6, 0), (r, 0), (r, thickness), (inner * 0.6, thickness * 1.6)):
            points.append((math.cos(a) * radius, y + lift, math.sin(a) * radius))
    faces = [(0, 1, 2, 3), tuple(4 * total + k for k in (3, 2, 1, 0))]
    for i in range(total):
        for k in range(4):
            p, q = 4 * i + k, 4 * i + (k + 1) % 4
            faces.append((p, q, q + 4, p + 4))
    _add(s, material, points, faces)


def crystal(s, base, radius, length, lean, turn, material=GLASS, sides=6):
    """Cristal prismatique à pointe décalée."""
    points = []
    for y, r in ((-0.04, radius * 0.82), (length * 0.68, radius), (length, 0.0)):
        if r == 0.0:
            points.append((radius * 0.25, y, 0.0))
        else:
            points += [(math.cos(2 * math.pi * i / sides) * r, y, math.sin(2 * math.pi * i / sides) * r) for i in range(sides)]
    faces = [tuple(range(sides))]
    faces += [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
    faces += [(sides + i, sides + (i + 1) % sides, 2 * sides) for i in range(sides)]
    matrix = (Matrix.Translation(base) @ Matrix.Rotation(math.radians(turn), 4, "Y")
              @ Matrix.Rotation(math.radians(-lean), 4, "Z"))
    _add(s, material, points, faces, matrix)


# --- Pièces communes : la même famille d'un bâtiment à l'autre ---

def slab(s, size=(0.94, 0.94), height=0.08, cut=0.07):
    """Socle de béton à coins coupés et cornières d'acier : l'assise de toutes les machines."""
    x, z = size[0] / 2, size[1] / 2
    corners = [(-x + cut, -z), (x - cut, -z), (x, -z + cut), (x, z - cut), (x - cut, z), (-x + cut, z), (-x, z - cut), (-x, -z + cut)]
    extrude(s, CONCRETE, corners, 0.0, height, "y")
    inner = [(a * 0.94, b * 0.94) for a, b in corners]
    extrude(s, CONCRETE, inner, height, height + 0.014, "y")


def strip(s, center, length, axis="x"):
    along = (length, 0.03, 0.045) if axis == "x" else (0.045, 0.03, length)
    s.box(STEEL, center, (along[0] + 0.03, 0.05, along[2] + 0.03), 0.006)
    s.box(SIGNAL, (center[0], center[1] + 0.02, center[2]), along, 0.0)


def outlet(s, height=0.27):
    """Goulotte de sortie à rebords, avec sa bavette de caoutchouc."""
    s.box(STEEL, (0.42, height - 0.02, 0), (0.19, 0.025, 0.36), 0.005, tilt=-14)
    for z in (-0.18, 0.18):
        s.box(PAINT, (0.42, height + 0.018, z), (0.19, 0.1, 0.03), 0.006, tilt=-14)
    s.box(RUBBER, (0.5, height - 0.075, 0), (0.014, 0.07, 0.32), 0.0)


def face_exit(s):
    """Tourne vers +X, l'avant d'un bâtiment dans les cartes, une façade modelée vers +Z."""
    s.bm.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))


def bolts(s, points, radius=0.013, height=0.014, material=STEEL):
    for x, y, z in points:
        s.rod(material, (x, y, z), (x, y + height, z), radius, radius * 0.8, sides=6)


def crate(s, center, size, turn=0.0, material=ORE):
    """Caisse à lattes."""
    x, y, z = center
    s.box(material, center, size, 0.008, turn=turn)
    for k in (-0.34, 0.34):
        a = math.radians(turn)
        dx, dz = math.cos(a) * size[0] * k, -math.sin(a) * size[0] * k
        s.box(STEEL, (x + dx, y, z + dz), (size[0] * 0.1, size[1] * 1.05, size[2] * 1.05), 0.0, turn=turn)


def window(s, center, size, facing, bars=1):
    """Fenêtre éclairée : l'ambre des vieilles lampes, puis le blanc de l'IA (matière SIGNAL, déjà gérée par le shader).
    facing : 'x', '-x', 'z' ou '-z'."""
    out = -1 if facing[0] == "-" else 1
    x, y, z = center
    wide, tall = size
    flat = facing[-1] == "z"

    def plate(material, along, up, w, h, depth, push):
        c = (x + along, y + up, z + out * push) if flat else (x + out * push, y + up, z + along)
        s.box(material, c, (w, h, depth) if flat else (depth, h, w), 0.0)

    plate(STEEL, 0, 0, wide + 0.036, tall + 0.036, 0.02, 0.0)
    plate(SIGNAL, 0, 0, wide, tall, 0.02, 0.006)
    for i in range(bars):
        plate(STEEL, wide * ((i + 1) / (bars + 1) - 0.5), 0, 0.012, tall, 0.012, 0.016)
    plate(STEEL, 0, 0.0, wide, 0.01, 0.012, 0.016)
    plate(CONCRETE, 0, -tall / 2 - 0.026, wide + 0.06, 0.022, 0.05, 0.012)


def hazard(s, start, step, count, y, size):
    """Bandes de danger en biais, peintes au sol."""
    for i in range(count):
        s.box(SODIUM if i % 2 == 0 else SHADOW, (start[0] + step[0] * i, y, start[1] + step[1] * i), size, 0.0)


# --- Village ---

def house():
    """Maison ouvrière : pignon de tôle ondulée rapiécée, appentis, cheminée, fenêtres qui changent de lumière."""
    s = Shape("Body")
    extrude(s, CONCRETE, [(-0.47, -0.42), (0.47, -0.42), (0.47, 0.42), (-0.47, 0.42)], 0.0, 0.05, "y")
    # Corps à pignon, faîtage le long de X.
    extrude(s, CONCRETE, [(-0.33, 0.05), (0.2, 0.05), (0.2, 0.46), (-0.065, 0.68), (-0.33, 0.46)], -0.34, 0.34, "x")
    s.box(ORE, (0, 0.085, -0.065), (0.7, 0.07, 0.55), 0.0)  # soubassement sali
    ridge, low = 0.715, 0.435
    sheet(s, STEEL, [(-0.41, ridge, -0.065), (0.41, ridge, -0.065), (0.41, low, 0.265), (-0.41, low, 0.265)], 13)
    sheet(s, STEEL, [(-0.41, ridge, -0.065), (0.41, ridge, -0.065), (0.41, low, -0.395), (-0.41, low, -0.395)], 13)
    s.rod(STEEL, (-0.42, ridge + 0.008, -0.065), (0.42, ridge + 0.008, -0.065), 0.024, sides=8)
    # Rapiéçage : une tôle peinte et une bâche lestée.
    sheet(s, PAINT, [(-0.3, 0.665, 0.01), (-0.02, 0.665, 0.01), (-0.02, 0.5, 0.206), (-0.3, 0.5, 0.206)], 5, 0.012)
    # Appentis de l'entrée.
    s.box(CONCRETE, (-0.17, 0.2, 0.28), (0.3, 0.3, 0.18), 0.008)
    sheet(s, PAINT, [(-0.36, 0.415, 0.19), (0.02, 0.415, 0.19), (0.02, 0.34, 0.41), (-0.36, 0.34, 0.41)], 6, 0.01)
    s.box(STEEL, (-0.17, 0.18, 0.372), (0.15, 0.27, 0.014), 0.0)
    s.box(ORE, (-0.17, 0.175, 0.38), (0.125, 0.25, 0.016), 0.0)
    s.ball(COPPER, (-0.125, 0.18, 0.392), 0.011)
    s.box(CONCRETE, (-0.17, 0.065, 0.42), (0.2, 0.03, 0.09), 0.006)
    # Fenêtres sur les quatre côtés : on lit l'état du foyer d'où que l'on regarde.
    window(s, (0.17, 0.285, 0.2), (0.17, 0.16), "z")
    window(s, (0.34, 0.285, -0.065), (0.22, 0.16), "x", 2)
    window(s, (-0.34, 0.285, -0.065), (0.17, 0.16), "-x")
    window(s, (-0.15, 0.285, -0.33), (0.16, 0.16), "-z")
    window(s, (0.15, 0.285, -0.33), (0.16, 0.16), "-z")
    # Cheminée, gouttière, citerne d'eau.
    s.box(CONCRETE, (0.2, 0.7, -0.2), (0.12, 0.32, 0.12), 0.01)
    s.box(CONCRETE, (0.2, 0.865, -0.2), (0.155, 0.03, 0.155), 0.006)
    s.rod(SHADOW, (0.2, 0.87, -0.2), (0.2, 0.93, -0.2), 0.034, sides=8)
    s.rod(STEEL, (0.2, 0.93, -0.2), (0.2, 0.945, -0.2), 0.055, 0.02, sides=8)
    s.pipe(STEEL, [(-0.0, 0.415, 0.285), (0.4, 0.405, 0.285), (0.4, 0.24, 0.3)], 0.014, sides=6)
    s.rod(STEEL, (0.385, 0.05, 0.325), (0.385, 0.24, 0.325), 0.075, sides=12)
    for h in (0.09, 0.2):
        s.ring(STEEL, (0.385, h, 0.325), 0.075, 0.008, sides=12, tube_sides=4)
    s.rod(SHADOW, (0.385, 0.241, 0.325), (0.385, 0.244, 0.325), 0.062, sides=12)
    crate(s, (0.16, 0.105, 0.33), (0.13, 0.11, 0.11), 12)
    face_exit(s)
    return [(s, None)]


def market():
    """Marché couvert : deux étals sous des toiles rayées, marchandises visibles, quai de dépose vers l'entrée."""
    s = Shape("Body")
    slab(s, (1.0, 1.0), 0.07, 0.05)
    for z, out in ((-0.27, -1), (0.27, 1)):
        for x in (-0.43, 0.43):
            s.rod(STEEL, (x, 0.08, out * 0.46), (x, 0.56, out * 0.46), 0.016, sides=6)
            s.rod(STEEL, (x, 0.08, out * 0.14), (x, 0.76, out * 0.14), 0.018, sides=6)
        s.rod(STEEL, (-0.45, 0.76, out * 0.14), (0.45, 0.76, out * 0.14), 0.014, sides=6)
        # Toile rayée qui creuse un peu entre les poteaux.
        bands = 8
        for i in range(bands):
            a, b = -0.47 + 0.94 * i / bands, -0.47 + 0.94 * (i + 1) / bands
            sag = lambda x: -0.035 * (1 - (x / 0.47) ** 2)
            top, low = [(x, 0.775 + sag(x), out * 0.12) for x in (a, b)], [(x, 0.565 + sag(x), out * 0.5) for x in (a, b)]
            hem = [(x, 0.49 + sag(x), out * 0.505) for x in (a, b)]
            points = [*top, *low, *hem]
            points += [(p[0], p[1] - 0.012, p[2] - out * 0.008) for p in points]
            _add(s, SCARF if i % 2 else COVERALL, points,
                 [(0, 1, 3, 2), (2, 3, 5, 4), (7, 6, 8, 9), (9, 8, 10, 11), (0, 6, 7, 1), (4, 5, 11, 10),
                  (0, 2, 8, 6), (2, 4, 10, 8), (1, 7, 9, 3), (3, 9, 11, 5)])
        # Comptoir et marchandises inclinées vers l'allée.
        s.box(ORE, (0, 0.17, out * 0.3), (0.82, 0.2, 0.22), 0.01)
        s.box(STEEL, (0, 0.28, out * 0.29), (0.86, 0.025, 0.27), 0.006)
    # Côté gauche : pièces détachées. Côté droit : lampes et tissus.
    for i, x in enumerate((-0.31, -0.1, 0.11, 0.32)):
        s.box(ORE, (x, 0.32, -0.24), (0.18, 0.06, 0.16), 0.006)
        s.box((COPPER, STEEL, GLASS, SODIUM)[i], (x, 0.345, -0.24), (0.15, 0.03, 0.13), 0.01)
    for i, x in enumerate((-0.32, -0.21, -0.1)):
        s.rod((SCARF, COVERALL, PAINT)[i], (x, 0.325, 0.2), (x, 0.325, 0.36), 0.042, sides=8)
    for x in (0.1, 0.22, 0.34):
        s.rod(STEEL, (x, 0.29, 0.25), (x, 0.32, 0.25), 0.034, sides=8)
        s.ball(SODIUM, (x, 0.35, 0.25), 0.036)
        s.rod(STEEL, (x, 0.378, 0.25), (x, 0.4, 0.25), 0.02, 0.008, sides=6)
    # Allée centrale : ampoules sur un fil, caisses, balance.
    s.rod(SHADOW, (-0.44, 0.745, 0.0), (0.44, 0.745, 0.0), 0.006, sides=4)
    for x in (-0.44, 0.44):
        s.rod(STEEL, (x, 0.76, -0.14), (x, 0.76, 0.14), 0.012, sides=5)
    for x in (-0.3, -0.1, 0.1, 0.3):
        s.rod(SHADOW, (x, 0.745, 0), (x, 0.705, 0), 0.01, sides=5)
        s.ball(SIGNAL, (x, 0.685, 0), 0.028)
    crate(s, (0.3, 0.155, 0.02), (0.19, 0.15, 0.16), 8)
    crate(s, (0.31, 0.27, 0.01), (0.13, 0.09, 0.12), -14)
    crate(s, (-0.36, 0.14, -0.03), (0.14, 0.12, 0.13), -6)
    return [(s, None)]


def hall():
    """Maison du syndicat : façade à redents, grande porte, banderole, haut-parleurs et drapeau."""
    s = Shape("Body")
    slab(s, (1.02, 0.98), 0.06, 0.05)
    s.box(CONCRETE, (0, 0.32, -0.06), (0.88, 0.52, 0.72), 0.012)
    s.box(ORE, (0, 0.105, -0.06), (0.9, 0.07, 0.74), 0.006)
    # Façade à redents, plus haute que le toit.
    for wide, low, high in ((0.96, 0.06, 0.62), (0.68, 0.62, 0.74), (0.36, 0.74, 0.86)):
        s.box(CONCRETE, (0, (low + high) / 2, 0.33), (wide, high - low, 0.07), 0.006)
        s.box(STEEL, (0, high + 0.008, 0.33), (wide + 0.03, 0.022, 0.1), 0.004)
    # Contreforts : le rythme des murs latéraux.
    for x in (-0.45, 0.45):
        for z in (-0.34, -0.1, 0.14):
            s.box(CONCRETE, (x, 0.3, z), (0.05, 0.48, 0.07), 0.008, top=(0.6, 1.0))
    # Toit à deux pentes et lanterneau vitré.
    for side in (-1, 1):
        sheet(s, STEEL, [(side * 0.02, 0.73, -0.44), (side * 0.02, 0.73, 0.3), (side * 0.47, 0.57, 0.3), (side * 0.47, 0.57, -0.44)], 12, 0.01)
    extrude(s, CONCRETE, [(-0.42, 0.56), (0.42, 0.56), (0.02, 0.715), (-0.02, 0.715)], -0.415, -0.38)
    s.box(STEEL, (0, 0.75, -0.08), (0.16, 0.07, 0.46), 0.006)
    s.box(SIGNAL, (0, 0.788, -0.08), (0.12, 0.012, 0.41), 0.0)
    for z in (-0.22, -0.08, 0.06):
        s.box(STEEL, (0, 0.795, z), (0.14, 0.014, 0.014), 0.0)
    # Porte à double battant sous une marquise.
    s.box(STEEL, (0, 0.24, 0.366), (0.33, 0.37, 0.02), 0.0)
    for x in (-1, 1):
        s.box(ORE, (x * 0.073, 0.23, 0.377), (0.137, 0.34, 0.016), 0.0)
        s.box(COPPER, (x * 0.02, 0.23, 0.39), (0.012, 0.09, 0.014), 0.0)
        s.box(SIGNAL, (x * 0.073, 0.345, 0.386), (0.085, 0.055, 0.006), 0.0)
        window(s, (x * 0.33, 0.3, 0.367), (0.15, 0.22), "z")
    s.box(PAINT, (0, 0.455, 0.42), (0.42, 0.024, 0.13), 0.006, roll=10)
    s.box(CONCRETE, (0, 0.075, 0.43), (0.4, 0.04, 0.12), 0.008)
    # Banderole, tendue par deux cordes.
    s.box(SCARF, (0, 0.56, 0.376), (0.72, 0.11, 0.012), 0.0)
    for x in (-0.22, 0.0, 0.22):  # trois poings stylisés : un signe, pas un texte
        s.box(COVERALL, (x, 0.568, 0.384), (0.055, 0.04, 0.006), 0.0)
        s.box(COVERALL, (x, 0.533, 0.384), (0.03, 0.035, 0.006), 0.0)
    for x in (-1, 1):
        for z in (-0.22, 0.02):
            window(s, (x * 0.44, 0.34, z), (0.12, 0.2), "x" if x > 0 else "-x", 0)
    # Haut-parleurs sur le faîte.
    s.rod(STEEL, (0.3, 0.62, 0.2), (0.3, 0.92, 0.2), 0.014, sides=6)
    for turn in (20, 200):
        a = math.radians(turn)
        c = Vector((0.3, 0.89, 0.2))
        d = Vector((math.cos(a), 0.08, math.sin(a)))
        s.rod(PAINT, c + d * 0.02, c + d * 0.13, 0.018, 0.06, sides=10)
        s.rod(SHADOW, c + d * 0.129, c + d * 0.132, 0.05, sides=10)
    s.rod(STEEL, (-0.3, 0.58, 0.1), (-0.3, 1.42, 0.1), 0.014, 0.01, sides=6)
    s.ball(COPPER, (-0.3, 1.43, 0.1), 0.024)
    m = Shape("Flag")  # son origine est sur le mât
    columns = 6
    points = []
    for i in range(columns + 1):
        k = i / columns
        wave = 0.03 * math.sin(k * 5.0) * k
        for y in (0.11, -0.11):
            for side in (0.004, -0.004):
                points.append((0.012 + 0.36 * k, y - 0.03 * k, wave + side))
    faces = [(0, 1, 3, 2), tuple(4 * columns + k for k in (0, 2, 3, 1))]
    for i in range(columns):
        p = 4 * i
        faces += [(p, p + 2, p + 6, p + 4), (p + 1, p + 5, p + 7, p + 3), (p, p + 4, p + 5, p + 1), (p + 2, p + 3, p + 7, p + 6)]
    _add(m, SCARF, points, faces)
    return [(s, None), (m, (-0.3, 1.27, 0.1))]


def barracks():
    """Caserne de la milice : blockhaus à murs inclinés, mirador, sacs de sable, portail blindé."""
    s = Shape("Body")
    slab(s, (1.04, 1.02), 0.05, 0.1)
    profile = [(-0.44, 0.05), (0.42, 0.05), (0.36, 0.5), (-0.38, 0.5)]
    extrude(s, CONCRETE, profile, -0.42, 0.42, "x")
    s.box(STEEL, (0, 0.515, -0.01), (0.9, 0.04, 0.8), 0.012)
    s.box(SHADOW, (0, 0.538, -0.01), (0.8, 0.012, 0.7), 0.0)
    for x in (-0.42, 0.42):  # parapet
        s.box(CONCRETE, (x, 0.565, -0.01), (0.06, 0.07, 0.8), 0.01)
    s.box(CONCRETE, (0, 0.565, -0.38), (0.84, 0.07, 0.06), 0.01)
    # Meurtrières, sous un bandeau d'acier.
    for x in (-0.28, 0.28):
        s.box(STEEL, (x, 0.35, 0.385), (0.2, 0.09, 0.03), 0.006, roll=-8)
        s.box(SIGNAL, (x, 0.35, 0.402), (0.14, 0.028, 0.01), 0.0, roll=-8)
    for z in (-0.2, 0.12):
        s.box(STEEL, (0.422, 0.35, z), (0.03, 0.09, 0.2), 0.006)
        s.box(SIGNAL, (0.437, 0.35, z), (0.01, 0.028, 0.14), 0.0)
    # Portail blindé, nervures et bandes de danger.
    s.box(STEEL, (0, 0.24, 0.408), (0.32, 0.36, 0.05), 0.01, roll=-4)
    s.box(PAINT, (0, 0.22, 0.43), (0.25, 0.3, 0.03), 0.006, roll=-4)
    for y in (0.13, 0.22, 0.31):
        s.box(STEEL, (0, y, 0.449 - (y - 0.22) * 0.07), (0.25, 0.018, 0.012), 0.0, roll=-4)
    hazard(s, (-0.15, 0.485), (0.05, 0.0), 7, 0.068, (0.045, 0.008, 0.05))
    # Mirador au coin arrière.
    tx, tz = -0.24, -0.2
    for x in (-1, 1):
        for z in (-1, 1):
            s.rod(STEEL, (tx + x * 0.13, 0.53, tz + z * 0.13), (tx + x * 0.105, 1.0, tz + z * 0.105), 0.016, sides=5)
    for side in (-1, 1):
        s.rod(STEEL, (tx - 0.125, 0.58, tz + side * 0.125), (tx + 0.11, 0.9, tz + side * 0.11), 0.009, sides=4)
        s.rod(STEEL, (tx + side * 0.125, 0.58, tz + 0.125), (tx + side * 0.11, 0.9, tz - 0.11), 0.009, sides=4)
    s.box(STEEL, (tx, 0.9, tz), (0.34, 0.025, 0.34), 0.005)
    for x, z, w, d in ((0, 0.16, 0.34, 0.02), (0, -0.16, 0.34, 0.02), (0.16, 0, 0.02, 0.34), (-0.16, 0, 0.02, 0.34)):
        s.box(PAINT, (tx + x, 0.96, tz + z), (w, 0.11, d), 0.004)
    for x in (-1, 1):
        for z in (-1, 1):
            s.rod(STEEL, (tx + x * 0.145, 0.98, tz + z * 0.145), (tx + x * 0.145, 1.16, tz + z * 0.145), 0.011, sides=5)
    s.box(STEEL, (tx, 1.2, tz), (0.42, 0.1, 0.42), 0.012, top=(0.25, 0.25))
    # Projecteur du mirador.
    s.rod(STEEL, (tx + 0.11, 1.05, tz + 0.12), (tx + 0.17, 1.03, tz + 0.2), 0.04, 0.058, sides=10)
    s.rod(SIGNAL, (tx + 0.17, 1.03, tz + 0.2), (tx + 0.174, 1.029, tz + 0.206), 0.048, sides=10)
    # Sacs de sable des deux côtés du portail.
    for side in (-1, 1):
        for row, count in ((0, 3), (1, 2)):
            for i in range(count):
                x = side * (0.25 + 0.085 * i + 0.042 * row)
                s.ball(CLOTH, (x, 0.085 + 0.05 * row, 0.46 - 0.005 * row), 0.05, (0.98, 0.58, 0.72), detail=1)
    # Fanion et trappe de toit.
    s.box(STEEL, (0.2, 0.56, 0.08), (0.2, 0.04, 0.2), 0.01)
    s.box(PAINT, (0.2, 0.585, 0.08), (0.15, 0.02, 0.15), 0.006)
    s.rod(STEEL, (0.34, 0.55, -0.32), (0.34, 1.0, -0.32), 0.009, sides=5)
    face_exit(s)
    return [(s, None)]


def pylon():
    """Pylône de défense : colonne d'isolateurs et tore de cuivre, une bobine qui menace même au repos."""
    s = Shape("Body")
    slab(s, (0.78, 0.78), 0.08, 0.14)
    s.rod(STEEL, (0, 0.09, 0), (0, 0.16, 0), 0.27, 0.23, sides=16)
    bolts(s, [(math.cos(a) * 0.235, 0.12, math.sin(a) * 0.235) for a in (math.pi * (i + 0.5) / 4 for i in range(8))], 0.016, 0.05)
    # Bobine primaire, large et basse.
    s.rod(PAINT, (0, 0.16, 0), (0, 0.2, 0), 0.2, sides=16)
    for i in range(3):
        s.ring(COPPER, (0, 0.23 + i * 0.046, 0), 0.165 - i * 0.01, 0.024, sides=16, tube_sides=5)
    # Colonne : disques d'émail de plus en plus petits.
    s.rod(STEEL, (0, 0.2, 0), (0, 1.12, 0), 0.055, 0.04, sides=10)
    for i in range(6):
        y, r = 0.43 + i * 0.105, 0.145 - i * 0.012
        s.rod(ENAMEL, (0, y, 0), (0, y + 0.036, 0), r, r * 0.5, sides=14)
    # Trois haubans rigides et leurs conducteurs.
    for i in range(3):
        a = 2 * math.pi * i / 3 + 0.5
        c, d = math.cos(a), math.sin(a)
        s.box(STEEL, (c * 0.3, 0.14, d * 0.3), (0.09, 0.1, 0.07), 0.01, turn=-math.degrees(a))
        s.rod(STEEL, (c * 0.3, 0.16, d * 0.3), (c * 0.075, 0.96, d * 0.075), 0.014, sides=5)
    s.rod(STEEL, (0, 0.95, 0), (0, 0.99, 0), 0.09, sides=12)
    # Tête : tore de cuivre, cage et lampe de l'IA.
    s.ring(COPPER, (0, 1.17, 0), 0.19, 0.048, sides=20, tube_sides=7)
    for i in range(3):
        a = 2 * math.pi * i / 3 + 0.5
        s.box(STEEL, (math.cos(a) * 0.1, 1.17, math.sin(a) * 0.1), (0.15, 0.028, 0.022), 0.0, turn=-math.degrees(a))
    s.rod(STEEL, (0, 1.1, 0), (0, 1.23, 0), 0.05, sides=10)
    s.ball(SIGNAL, (0, 1.3, 0), 0.068, detail=2)
    s.ring(STEEL, (0, 1.245, 0), 0.05, 0.014, sides=10, tube_sides=4)
    s.rod(STEEL, (0, 1.36, 0), (0, 1.47, 0), 0.014, 0.003, sides=6)
    # Coffret d'alimentation.
    s.box(PAINT, (0.0, 0.22, 0.3), (0.16, 0.22, 0.1), 0.014)
    s.box(SHADOW, (0.0, 0.23, 0.352), (0.11, 0.13, 0.008), 0.0)
    s.pipe(COPPER, [(0.0, 0.31, 0.29), (0.0, 0.36, 0.25), (0.0, 0.3, 0.17)], 0.014, sides=6)
    return [(s, None)]


def mast():
    """Mât haute tension : treillis d'acier effilé, deux traverses et leurs isolateurs. Il dépasse tout le reste."""
    s = Shape("Body")
    slab(s, (0.72, 0.72), 0.08, 0.12)
    top, wide, thin = 1.72, 0.25, 0.05

    def side(y):
        return wide + (thin - wide) * (y - 0.08) / (top - 0.08)

    corners = ((1, 1), (-1, 1), (-1, -1), (1, -1))
    for a, b in corners:
        s.box(CONCRETE, (a * wide, 0.11, b * wide), (0.12, 0.09, 0.12), 0.01)
        s.rod(STEEL, (a * wide, 0.1, b * wide), (a * thin, top, b * thin), 0.02, 0.015, sides=5)
    levels = (0.16, 0.52, 0.84, 1.1, 1.32)
    for low, high in zip(levels, levels[1:]):
        for i in range(4):
            (a, b), (c, d) = corners[i], corners[(i + 1) % 4]
            p, q = side(low), side(high)
            s.rod(STEEL, (a * p, low, b * p), (c * q, high, d * q), 0.009, sides=4)
            s.rod(STEEL, (c * p, low, d * p), (a * q, high, b * q), 0.009, sides=4)
            s.rod(STEEL, (a * q, high, b * q), (c * q, high, d * q), 0.01, sides=4)
    # Traverses : une longue, une courte, haubanées par le haut.
    for y, reach in ((1.32, 0.47), (1.56, 0.32)):
        s.box(PAINT, (0, y, 0), (0.06, 0.05, 2 * reach), 0.006)
        for z in (-1, 1):
            s.rod(STEEL, (0, y + 0.02, z * reach * 0.92), (0, y + 0.17, z * 0.03), 0.009, sides=4)
            for i in range(3):  # chapelet d'isolateurs
                s.rod(ENAMEL, (0, y - 0.05 - i * 0.042, z * reach * 0.9), (0, y - 0.03 - i * 0.042, z * reach * 0.9), 0.042, 0.02, sides=8)
            s.ball(COPPER, (0, y - 0.18, z * reach * 0.9), 0.024)
    s.rod(STEEL, (0, top - 0.02, 0), (0, top + 0.03, 0), 0.07, 0.06, sides=8)
    s.ball(SIGNAL, (0, top + 0.07, 0), 0.05, detail=2)
    # Coffret et descente de câble.
    s.box(PAINT, (0.27, 0.27, 0), (0.1, 0.24, 0.17), 0.012)
    s.box(SIGNAL, (0.323, 0.33, 0), (0.006, 0.02, 0.1), 0.0)
    s.pipe(COPPER, [(0.24, 0.39, 0), (0.17, 0.62, 0.02), (0.1, 1.1, 0.03), (0.05, 1.32, 0.03)], 0.012, sides=5)
    return [(s, None)]


def dam():
    """Centrale du barrage : mur-poids à contreforts, deux vannes, conduites forcées et une turbine à ciel ouvert."""
    s = Shape("Body")
    slab(s, (1.04, 1.04), 0.06, 0.04)
    # Mur : profil de barrage-poids, vertical côté retenue, en pente côté usine.
    extrude(s, CONCRETE, [(-0.49, 0.06), (0.02, 0.06), (-0.26, 0.56), (-0.49, 0.56)], -0.5, 0.5, "z")
    for z in (-0.47, -0.16, 0.16, 0.47):
        extrude(s, CONCRETE, [(-0.3, 0.06), (0.12, 0.06), (-0.2, 0.6), (-0.3, 0.6)], z - 0.03, z + 0.03, "z")
    # Chemin de ronde, garde-corps, et la retenue qui affleure derrière.
    s.box(CONCRETE, (-0.37, 0.585, 0), (0.28, 0.05, 1.02), 0.008)
    s.box(GLASS, (-0.505, 0.45, 0), (0.02, 0.06, 0.96), 0.0)
    for z in (-0.48, -0.24, 0.0, 0.24, 0.48):
        s.rod(STEEL, (-0.25, 0.6, z), (-0.25, 0.68, z), 0.009, sides=4)
    s.rod(STEEL, (-0.25, 0.68, -0.48), (-0.25, 0.68, 0.48), 0.01, sides=5)
    # Treuils de vanne, coiffés d'une lampe.
    for z in (-0.31, 0.31):
        s.box(PAINT, (-0.38, 0.645, z), (0.15, 0.08, 0.17), 0.014)
        s.box(SIGNAL, (-0.303, 0.65, z), (0.008, 0.035, 0.1), 0.0)
        s.ring(SODIUM, (-0.38, 0.688, z), 0.05, 0.008, sides=10, tube_sides=4)
        # Conduite forcée : descend le parement jusqu'à la salle des machines.
        s.pipe(STEEL, [(-0.21, 0.5, z), (-0.1, 0.44, z), (0.1, 0.22, z), (0.2, 0.17, z * 0.75)], 0.062, sides=10)
        for x, y in ((-0.06, 0.4), (0.055, 0.27)):
            s.ring(COPPER, (x, y, z), 0.066, 0.012, sides=10, tube_sides=4)
    # Salle des machines, basse, avec ses fenêtres.
    s.box(CONCRETE, (0.33, 0.16, -0.32), (0.3, 0.2, 0.32), 0.01)
    s.box(PAINT, (0.33, 0.275, -0.32), (0.34, 0.03, 0.36), 0.006)
    window(s, (0.48, 0.17, -0.32), (0.22, 0.1), "x", 2)
    # Transformateur à l'autre bout, trois isolateurs.
    s.box(PAINT, (0.36, 0.17, 0.34), (0.2, 0.2, 0.24), 0.012)
    for i in range(4):
        s.box(STEEL, (0.468, 0.17, 0.25 + i * 0.06), (0.02, 0.17, 0.02), 0.0)
    for z in (0.27, 0.34, 0.41):
        for k in range(2):
            s.rod(ENAMEL, (0.36, 0.28 + k * 0.04, z), (0.36, 0.305 + k * 0.04, z), 0.027, 0.014, sides=8)
        s.ball(COPPER, (0.36, 0.375, z), 0.016)
    # Socle de la turbine.
    s.rod(STEEL, (0.34, 0.06, 0.02), (0.34, 0.16, 0.02), 0.155, 0.14, sides=16)
    s.ring(COPPER, (0.34, 0.165, 0.02), 0.14, 0.014, sides=18, tube_sides=5)
    m = Shape("Moving")  # rotor : tourne quand l'eau passe
    m.rod(PAINT, (0, 0, 0), (0, 0.05, 0), 0.12, 0.11, sides=16)
    for i in range(6):
        a = 2 * math.pi * i / 6
        m.box(STEEL, (math.cos(a) * 0.075, 0.07, math.sin(a) * 0.075), (0.1, 0.05, 0.016), 0.0, turn=-math.degrees(a))
    m.rod(STEEL, (0, 0.05, 0), (0, 0.16, 0), 0.028, sides=8)
    m.ball(SIGNAL, (0, 0.17, 0), 0.026)
    return [(s, None), (m, (0.34, 0.17, 0.02))]


def office():
    """Bureau d'études : long volume vitré sur pilotis, table à dessin sur le toit et mât de mesure."""
    s = Shape("Body")
    slab(s, (1.0, 0.96), 0.06, 0.05)
    # Rez-de-chaussée en retrait, étage vitré en surplomb.
    s.box(CONCRETE, (-0.06, 0.19, -0.04), (0.68, 0.26, 0.6), 0.01)
    s.box(ORE, (-0.06, 0.095, -0.04), (0.7, 0.07, 0.62), 0.004)
    s.box(CONCRETE, (0, 0.335, 0), (0.94, 0.04, 0.86), 0.006)
    s.box(CONCRETE, (0, 0.47, 0), (0.88, 0.24, 0.78), 0.006)
    s.box(STEEL, (0, 0.61, 0), (0.98, 0.045, 0.9), 0.008)
    for x in (-0.42, 0.42):
        s.rod(STEEL, (x, 0.06, 0.38), (x, 0.32, 0.38), 0.02, sides=6)
    # Bandeau de fenêtres continu : on y travaille tard.
    for x in (-0.29, 0.0, 0.29):
        window(s, (x, 0.475, 0.392), (0.25, 0.15), "z", 2)
        window(s, (x, 0.475, -0.392), (0.25, 0.15), "-z", 1)
    for z in (-0.18, 0.18):
        window(s, (0.442, 0.475, z), (0.28, 0.15), "x", 2)
        window(s, (-0.442, 0.475, z), (0.28, 0.15), "-x", 2)
    # Porte, marches et panneau d'affichage.
    s.box(PAINT, (0.08, 0.185, 0.268), (0.16, 0.24, 0.016), 0.0)
    s.box(SIGNAL, (0.08, 0.255, 0.278), (0.1, 0.045, 0.006), 0.0)
    s.box(CONCRETE, (0.08, 0.075, 0.33), (0.24, 0.03, 0.12), 0.006)
    s.box(ORE, (-0.2, 0.2, 0.268), (0.22, 0.15, 0.014), 0.0)
    for x, y, t in ((-0.255, 0.21, 3), (-0.19, 0.19, -4), (-0.14, 0.215, 2)):
        s.box(ENAMEL, (x, y, 0.279), (0.045, 0.065, 0.004), 0.0, roll=t)
    # Toit : verrière à redans, lunette de mesure, girouette.
    for x in (-0.28, -0.08, 0.12):
        extrude(s, STEEL, [(x - 0.08, 0.63), (x + 0.08, 0.63), (x - 0.07, 0.76)], -0.24, 0.24, "z")
        s.box(GLASS, (x + 0.012, 0.703, 0), (0.17, 0.008, 0.42), 0.0, tilt=-41)
    s.rod(STEEL, (0.36, 0.63, -0.26), (0.36, 1.12, -0.26), 0.013, 0.008, sides=6)
    for i in range(3):  # anémomètre
        a = 2 * math.pi * i / 3
        c, d = math.cos(a) * 0.075, math.sin(a) * 0.075
        s.rod(STEEL, (0.36, 1.1, -0.26), (0.36 + c, 1.1, -0.26 + d), 0.006, sides=4)
        s.ball(COPPER, (0.36 + c, 1.1, -0.26 + d), 0.024)
    for i in range(3):  # trépied et lunette
        a = 2 * math.pi * i / 3 + 0.4
        s.rod(COPPER, (0.35, 0.78, 0.22), (0.35 + math.cos(a) * 0.075, 0.63, 0.22 + math.sin(a) * 0.075), 0.008, sides=4)
    s.rod(PAINT, (0.27, 0.79, 0.22), (0.43, 0.82, 0.22), 0.024, 0.032, sides=8)
    return [(s, None)]


# --- Machines ---

def drill():
    """Foreuse à silicium : portique trapu à deux vérins et grosse vis, à l'opposé du derrick élancé de l'extracteur."""
    s = Shape("Body")
    slab(s)
    cx = -0.12
    # Cuve de forage ouverte : on voit la vis mordre.
    s.ring(STEEL, (cx, 0.115, 0), 0.235, 0.035, sides=18)
    s.rod(SHADOW, (cx, 0.094, 0), (cx, 0.1, 0), 0.22, sides=18)
    for i, (r, a) in enumerate(((0.17, 0.4), (0.18, 2.1), (0.16, 3.6), (0.18, 5.2))):
        crystal(s, (cx + math.cos(a) * r, 0.1, math.sin(a) * r), 0.028, 0.09, 28, -math.degrees(a))
    # Mât arrière et tête en porte-à-faux : la vis reste visible de trois côtés.
    for z in (-1, 1):
        s.box(PAINT, (-0.4, 0.53, z * 0.13), (0.12, 0.9, 0.1), 0.016)
        s.box(STEEL, (-0.337, 0.5, z * 0.13), (0.012, 0.74, 0.05), 0.0)  # glissière
        s.rod(STEEL, (-0.42, 0.1, z * 0.38), (-0.4, 0.66, z * 0.16), 0.024, sides=6)
        s.box(STEEL, (-0.42, 0.115, z * 0.38), (0.11, 0.05, 0.11), 0.008)
        # Corps du vérin de poussée ; sa tige est dans « Sliding ».
        s.rod(STEEL, (-0.3, 0.84, z * 0.17), (-0.3, 1.0, z * 0.17), 0.034, sides=10)
    for h in (0.2, 0.42, 0.64):
        s.box(STEEL, (-0.41, h, 0), (0.07, 0.04, 0.2), 0.0)
    s.box(PAINT, (-0.24, 1.0, 0), (0.44, 0.15, 0.4), 0.03, top=(0.9, 0.86))
    s.box(STEEL, (-0.24, 0.92, 0), (0.46, 0.03, 0.42), 0.008)
    s.rod(STEEL, (cx, 1.07, 0), (cx, 1.13, 0), 0.11, 0.095, sides=14)
    s.rod(COPPER, (cx, 1.13, 0), (cx, 1.155, 0), 0.05, sides=10)
    strip(s, (-0.36, 1.08, 0), 0.24, "z")
    # Trémie de cristaux et sortie.
    s.box(PAINT, (0.28, 0.21, 0), (0.24, 0.24, 0.46), 0.022)
    s.box(STEEL, (0.28, 0.335, 0), (0.26, 0.025, 0.48), 0.005)
    s.box(SHADOW, (0.28, 0.345, 0), (0.18, 0.014, 0.38), 0.0)
    for i, (x, z, r, h, lean, turn) in enumerate(((0.25, -0.11, 0.036, 0.12, 24, 40), (0.31, -0.03, 0.04, 0.1, 38, 200), (0.25, 0.06, 0.034, 0.13, 14, 120),
                                                  (0.32, 0.12, 0.034, 0.1, 42, 300), (0.23, -0.02, 0.028, 0.08, 40, 90))):
        crystal(s, (x, 0.35, z), r, h, lean, turn)
    outlet(s)
    # Pompe d'eau de forage et flexible.
    s.rod(STEEL, (0.02, 0.09, -0.38), (0.02, 0.25, -0.38), 0.06, sides=12)
    s.rod(COPPER, (0.02, 0.25, -0.38), (0.02, 0.28, -0.38), 0.034, sides=8)
    s.pipe(RUBBER, [(0.02, 0.27, -0.38), (-0.06, 0.6, -0.37), (-0.16, 0.92, -0.2)], 0.018, sides=6)
    m = Shape("Moving")  # vis : tourne et descend
    m.rod(STEEL, (0, 0.2, 0), (0, 0.95, 0), 0.05, sides=10)
    m.rod(STEEL, (0, 0.09, 0), (0, 0.2, 0), 0.004, 0.05, sides=10)
    auger(m, STEEL, 0.15, 0.68, 0.05, 0.165, 3.2, tip=0.35)
    m.rod(PAINT, (0, 0.71, 0), (0, 0.83, 0), 0.115, 0.095, sides=12)
    m.rod(COPPER, (0, 0.685, 0), (0, 0.71, 0), 0.09, sides=12)
    p = Shape("Sliding")  # joug : descend avec la vis sans tourner, poussé par les deux vérins
    p.box(STEEL, (-0.3, 0.77, 0), (0.05, 0.05, 0.4), 0.008)
    for z in (-1, 1):
        p.rod(ENAMEL, (-0.3, 0.78, z * 0.17), (-0.3, 0.95, z * 0.17), 0.018, sides=8)
        p.box(STEEL, (cx - 0.08, 0.77, z * 0.112), (0.2, 0.04, 0.03), 0.0)
    return [(s, None), (m, (cx, 0, 0)), (p, (0, 0, 0))]


def assembler():
    """Assembleur : plateau tournant à quatre postes sous un bras de pose, bobines de composants à l'arrière."""
    s = Shape("Body")
    slab(s)
    s.box(PAINT, (-0.02, 0.23, 0), (0.78, 0.29, 0.76), 0.035)
    s.box(STEEL, (-0.02, 0.385, 0), (0.82, 0.035, 0.8), 0.01)
    s.box(SHADOW, (-0.02, 0.13, 0), (0.79, 0.03, 0.77), 0.0)
    for z in (-1, 1):  # portes de visite et ouïes
        s.box(STEEL, (-0.18, 0.25, z * 0.382), (0.26, 0.2, 0.012), 0.004)
        for y in (0.2, 0.25, 0.3):
            s.box(SHADOW, (0.17, y, z * 0.383), (0.2, 0.022, 0.012), 0.0)
        s.box(SODIUM, (-0.08, 0.25, z * 0.391), (0.012, 0.05, 0.008), 0.0)
    s.ring(STEEL, (0.08, 0.408, 0), 0.292, 0.016, sides=22, tube_sides=4)
    outlet(s)
    # Colonne et bras de pose, vus de profil depuis la caméra.
    s.box(PAINT, (-0.3, 0.62, 0), (0.16, 0.46, 0.22), 0.022)
    s.box(STEEL, (-0.3, 0.86, 0), (0.18, 0.04, 0.24), 0.008)
    s.box(ENAMEL, (-0.1, 0.8, 0), (0.42, 0.075, 0.13), 0.018)
    s.box(STEEL, (0.08, 0.755, 0), (0.12, 0.05, 0.15), 0.01)
    s.rod(STEEL, (0.08, 0.6, 0), (0.08, 0.75, 0), 0.03, sides=10)
    s.rod(COPPER, (0.08, 0.53, 0), (0.08, 0.6, 0), 0.01, 0.026, sides=8)
    strip(s, (-0.1, 0.845, 0), 0.26)
    # Bobines de composants : deux roues émaillées qui signent la machine.
    for z in (-1, 1):
        s.rod(STEEL, (-0.3, 0.72, z * 0.1), (-0.3, 0.72, z * 0.25), 0.018, sides=6)
        s.rod(COPPER, (-0.3, 0.72, z * 0.17), (-0.3, 0.72, z * 0.205), 0.085, sides=14)
        for k in (0.162, 0.213):
            s.rod(ENAMEL, (-0.3, 0.72, z * (k - 0.005)), (-0.3, 0.72, z * (k + 0.005)), 0.125, sides=16)
        s.pipe(COPPER, [(-0.19, 0.68, z * 0.187), (-0.08, 0.72, z * 0.12), (0.03, 0.73, z * 0.05)], 0.009, sides=5)
    # Pupitre et cadran.
    s.box(PAINT, (-0.33, 0.44, 0.3), (0.17, 0.1, 0.15), 0.014, top=(0.7, 0.8))
    s.rod(GLASS, (-0.33, 0.488, 0.3), (-0.33, 0.497, 0.3), 0.035, sides=10)
    m = Shape("Moving")  # plateau à quatre circuits
    m.rod(STEEL, (0, 0, 0), (0, 0.035, 0), 0.272, 0.262, sides=24)
    m.rod(STEEL, (0, 0.035, 0), (0, 0.06, 0), 0.05, sides=10)
    for i in range(4):
        a = math.pi / 2 * i
        c, d = math.cos(a), math.sin(a)
        turn = -math.degrees(a)
        m.box(SHADOW, (c * 0.162, 0.038, d * 0.162), (0.15, 0.012, 0.15), 0.0, turn=turn)
        m.box(PAINT, (c * 0.162, 0.05, d * 0.162), (0.12, 0.014, 0.12), 0.0, turn=turn)
        m.box(GLASS, (c * 0.162, 0.062, d * 0.162), (0.05, 0.016, 0.05), 0.0, turn=turn)
        for k in (-0.042, 0.042):
            m.box(COPPER, (c * 0.162 - d * k, 0.06, d * 0.162 + c * k), (0.09, 0.01, 0.012), 0.0, turn=turn)
    return [(s, None), (m, (0.08, 0.4, 0))]


def workshop():
    """Atelier des humains : un abri de tôle ouvert, un établi usé, une lampe chaude. Le côté vivant de l'usine."""
    s = Shape("Body")
    slab(s, (0.96, 0.94), 0.06, 0.04)
    # Mur du fond en tôle, panneau d'outils.
    s.box(CONCRETE, (-0.02, 0.16, -0.4), (0.88, 0.2, 0.07), 0.008)
    for x in (-0.45, 0.41):
        s.box(STEEL, (x, 0.48, -0.4), (0.05, 0.84, 0.05), 0.008)
        s.box(STEEL, (x, 0.4, 0.06), (0.04, 0.68, 0.04), 0.006)
        s.rod(STEEL, (x, 0.72, 0.06), (x, 0.56, -0.1), 0.012, sides=5)
    s.box(PAINT, (-0.02, 0.54, -0.415), (0.84, 0.58, 0.02), 0.0)
    s.box(ORE, (-0.02, 0.57, -0.395), (0.66, 0.26, 0.02), 0.004)
    for i, x in enumerate((-0.28, -0.19, -0.1, 0.0, 0.1, 0.2)):  # outils rangés par taille
        long = 0.18 - 0.018 * i
        s.box(STEEL, (x, 0.65 - long / 2, -0.38), (0.018, long, 0.012), 0.0)
        s.box(SCARF if i % 2 else SODIUM, (x, 0.65 - long, -0.378), (0.028, 0.055, 0.016), 0.0)
    # Demi-toit : l'établi reste visible de haut.
    sheet(s, STEEL, [(-0.5, 0.92, -0.45), (0.46, 0.92, -0.45), (0.46, 0.75, 0.1), (-0.5, 0.75, 0.1)], 14, 0.012)
    s.box(SCARF, (-0.27, 0.875, -0.24), (0.3, 0.014, 0.26), 0.0, roll=17)
    for x, z in ((-0.38, -0.13), (-0.16, -0.13)):
        s.box(CONCRETE, (x, 0.857, z), (0.06, 0.04, 0.05), 0.006, roll=17)
    # Établi, étau, pièce en cours.
    s.box(ORE, (0.0, 0.34, 0.06), (0.8, 0.045, 0.34), 0.008)
    for x in (-0.36, 0.3):
        s.box(STEEL, (x, 0.19, 0.06), (0.05, 0.27, 0.28), 0.006)
    s.box(PAINT, (0.12, 0.2, 0.06), (0.27, 0.22, 0.26), 0.012)
    for y in (0.15, 0.24):
        s.box(STEEL, (0.12, y, 0.195), (0.22, 0.07, 0.014), 0.004)
        s.box(COPPER, (0.12, y, 0.206), (0.07, 0.012, 0.012), 0.0)
    s.box(STEEL, (-0.31, 0.385, 0.16), (0.07, 0.05, 0.09), 0.008)
    for z in (0.135, 0.19):
        s.box(STEEL, (-0.31, 0.425, z), (0.1, 0.045, 0.02), 0.004)
    s.rod(STEEL, (-0.31, 0.4, 0.2), (-0.31, 0.4, 0.27), 0.01, sides=6)
    s.box(PAINT, (0.02, 0.385, 0.08), (0.17, 0.045, 0.14), 0.01, turn=8)
    s.box(COPPER, (0.02, 0.413, 0.08), (0.1, 0.014, 0.08), 0.004, turn=8)
    for i, x in enumerate((0.2, 0.25, 0.3)):
        s.rod((COPPER, SODIUM, STEEL)[i], (x, 0.36, -0.02), (x, 0.42 - 0.012 * i, -0.02), 0.018, sides=7)
    outlet(s, 0.3)
    # Vieille lampe au bout de son bras : éclairée à l'ambre par les humains.
    s.pipe(STEEL, [(-0.12, 0.36, -0.07), (-0.14, 0.6, -0.04), (-0.05, 0.68, 0.12)], 0.01, sides=5)
    s.rod(SODIUM, (-0.05, 0.69, 0.12), (-0.03, 0.615, 0.135), 0.022, 0.075, sides=12)
    s.rod(SIGNAL, (-0.031, 0.619, 0.134), (-0.029, 0.611, 0.136), 0.062, sides=12)
    # Tabouret, bidon et caisse de modules.
    s.rod(ORE, (0.02, 0.2, 0.34), (0.02, 0.222, 0.34), 0.062, sides=10)
    for a in (0.5, 2.6, 4.7):
        s.rod(STEEL, (0.02 + math.cos(a) * 0.065, 0.06, 0.34 + math.sin(a) * 0.065), (0.02 + math.cos(a) * 0.03, 0.205, 0.34 + math.sin(a) * 0.03), 0.008, sides=5)
    s.rod(SCARF, (0.38, 0.07, 0.35), (0.38, 0.22, 0.35), 0.055, sides=10)
    s.rod(STEEL, (0.38, 0.22, 0.35), (0.38, 0.232, 0.35), 0.045, sides=10)
    m = Shape("Moving")  # meule : tourne sur l'axe X
    m.rod(CONCRETE, (-0.016, 0, 0), (0.016, 0, 0), 0.062, sides=14)
    m.rod(STEEL, (-0.045, 0, 0), (0.045, 0, 0), 0.016, sides=8)
    s.box(PAINT, (0.18, 0.385, 0.12), (0.1, 0.05, 0.07), 0.008)
    for x in (-1, 1):  # paliers de la meule
        s.box(STEEL, (0.18 + x * 0.036, 0.435, 0.12), (0.014, 0.08, 0.045), 0.0)
    return [(s, None), (m, (0.18, 0.46, 0.12))]


def generator():
    """Générateur : dynamo sous carter à ailettes, cuivre visible par un hublot, volant protégé, gros départ de câbles."""
    s = Shape("Body")
    slab(s, (0.96, 0.78))
    s.box(STEEL, (-0.02, 0.13, 0), (0.8, 0.07, 0.5), 0.014)
    y = 0.38
    # Berceaux et carter cylindrique.
    for x in (-0.16, 0.12):
        s.box(PAINT, (x, 0.23, 0), (0.07, 0.16, 0.44), 0.012, top=(1.0, 0.8))
    s.rod(COPPER, (-0.21, y, 0), (0.17, y, 0), 0.19, sides=20)
    for x, w in ((-0.2, 0.05), (0.15, 0.07)):
        s.rod(PAINT, (x - w / 2, y, 0), (x + w / 2, y, 0), 0.25, sides=18)
        s.rod(STEEL, (x - w / 2 - 0.008, y, 0), (x - w / 2, y, 0), 0.2, 0.235, sides=14)
    for i in range(4):  # spires bien rangées
        s.ring(COPPER, (-0.135 + i * 0.066, y, 0), 0.192, 0.028, "X", sides=13, tube_sides=4)
    for a in (35, 90, 145):  # ailettes qui relient les deux flasques
        c, d = math.cos(math.radians(a)), math.sin(math.radians(a))
        s.box(STEEL, (-0.03, y + d * 0.24, c * 0.24), (0.36, 0.05, 0.03), 0.006, roll=90 - a)
    strip(s, (-0.03, y + 0.275, 0), 0.26)
    # Armoire de départ : isolateurs et câbles vers le réseau.
    s.box(PAINT, (0.33, 0.33, 0), (0.22, 0.42, 0.48), 0.024)
    s.box(STEEL, (0.33, 0.55, 0), (0.25, 0.03, 0.51), 0.008)
    for z in (-0.15, 0.0, 0.15):
        s.rod(ENAMEL, (0.33, 0.56, z), (0.33, 0.6, z), 0.045, 0.028, sides=10)
        s.rod(ENAMEL, (0.33, 0.6, z), (0.33, 0.635, z), 0.036, 0.022, sides=10)
        s.rod(COPPER, (0.33, 0.63, z), (0.33, 0.675, z), 0.014, sides=6)
    s.rod(COPPER, (0.33, 0.665, -0.18), (0.33, 0.665, 0.18), 0.012, sides=6)
    s.box(STEEL, (0.442, 0.36, 0), (0.012, 0.26, 0.36), 0.004)
    for k in range(5):
        s.box(SHADOW, (0.45, 0.28 + 0.04 * k, 0), (0.01, 0.018, 0.3), 0.0)
    s.rod(GLASS, (0.33, 0.4, 0.236), (0.33, 0.4, 0.25), 0.05, sides=12)
    s.ring(STEEL, (0.33, 0.4, 0.246), 0.052, 0.01, "Z", sides=12, tube_sides=4)
    # Arceau de protection du volant.
    for x in (-0.44, -0.3):
        s.pipe(STEEL, [(x, 0.1, -0.29), (x, 0.52, -0.29), (x, 0.7, -0.13), (x, 0.7, 0.13), (x, 0.52, 0.29), (x, 0.1, 0.29)], 0.013, sides=4)
    for h, z in ((0.52, -0.29), (0.7, 0.0), (0.52, 0.29)):
        s.rod(STEEL, (-0.44, h, z), (-0.3, h, z), 0.011, sides=5)
    # Palier du bout de l'axe, posé sur le socle.
    s.box(STEEL, (-0.445, 0.24, 0), (0.03, 0.3, 0.09), 0.0, top=(1.0, 0.7))
    s.rod(COPPER, (-0.462, y, 0), (-0.428, y, 0), 0.055, sides=8)
    m = Shape("Moving")  # volant, sur l'axe X
    m.rod(STEEL, (-0.08, 0, 0), (0.16, 0, 0), 0.04, sides=10)
    m.ring(STEEL, (0, 0, 0), 0.215, 0.036, "X", sides=20, tube_sides=5)
    m.rod(PAINT, (-0.03, 0, 0), (0.03, 0, 0), 0.075, sides=12)
    for i in range(5):
        a = 2 * math.pi * i / 5
        m.rod(STEEL, (0, 0, 0), (0, math.sin(a) * 0.205, math.cos(a) * 0.205), 0.024, 0.016, sides=6)
    return [(s, None), (m, (-0.37, y, 0))]


def delivery():
    """Quai de livraison : conteneur nervuré plein de plaques, portique peint, butoirs et marquage au sol."""
    s = Shape("Body")
    slab(s, (1.02, 1.02), 0.08, 0.06)
    s.box(STEEL, (0, 0.1, 0), (0.78, 0.024, 0.78), 0.006)
    for side in (-1, 1):
        hazard(s, (-0.36, side * 0.455), (0.09, 0.0), 9, 0.098, (0.085, 0.008, 0.05))
        # Rails de guidage du conteneur.
        s.box(STEEL, (0, 0.125, side * 0.35), (0.84, 0.04, 0.03), 0.006)
        s.rod(RUBBER, (side * 0.46, 0.09, -0.2), (side * 0.46, 0.2, -0.2), 0.035, sides=8)
        s.rod(RUBBER, (side * 0.46, 0.09, 0.2), (side * 0.46, 0.2, 0.2), 0.035, sides=8)
    # Conteneur.
    for side in (-1, 1):
        s.box(PAINT, (side * 0.3, 0.27, 0), (0.035, 0.28, 0.58), 0.006)
        s.box(PAINT, (0, 0.27, side * 0.28), (0.6, 0.28, 0.035), 0.006)
        for k in (-0.2, -0.1, 0.0, 0.1, 0.2):
            s.box(PAINT, (side * 0.322, 0.26, k), (0.022, 0.22, 0.05), 0.0)
            s.box(PAINT, (k, 0.26, side * 0.302), (0.05, 0.22, 0.022), 0.0)
        s.box(STEEL, (side * 0.3, 0.415, 0), (0.06, 0.028, 0.62), 0.006)
        s.box(STEEL, (0, 0.415, side * 0.28), (0.62, 0.028, 0.06), 0.006)
        for other in (-1, 1):
            s.box(STEEL, (side * 0.305, 0.27, other * 0.285), (0.055, 0.32, 0.055), 0.006)
    s.box(SHADOW, (0, 0.2, 0), (0.56, 0.12, 0.53), 0.0)
    # Plaques rangées en piles, et une posée de travers.
    for x, z, count in ((-0.14, -0.12, 4), (0.14, -0.12, 3), (-0.14, 0.13, 2), (0.14, 0.13, 4)):
        for i in range(count):
            s.box(STEEL, (x, 0.275 + 0.028 * i, z), (0.24, 0.02, 0.2), 0.0, turn=(3, -4, 2, -2)[i])
    s.box(STEEL, (-0.12, 0.35, 0.12), (0.24, 0.02, 0.2), 0.004, turn=24, tilt=8)
    # Portique : pieds inclinés, poutres rivetées.
    for x in (-1, 1):
        for z in (-1, 1):
            s.box(PAINT, (x * 0.42, 0.44, z * 0.42), (0.055, 0.7, 0.055), 0.008)
            s.box(STEEL, (x * 0.42, 0.13, z * 0.42), (0.1, 0.05, 0.1), 0.0)
            s.rod(STEEL, (x * 0.41, 0.6, z * 0.42), (x * 0.27, 0.74, z * 0.42), 0.014, sides=5)
    for z in (-1, 1):
        s.box(PAINT, (0, 0.765, z * 0.42), (0.92, 0.055, 0.075), 0.01)
        s.box(STEEL, (0, 0.73, z * 0.42), (0.92, 0.014, 0.095), 0.0)
        strip(s, (0, 0.792, z * 0.42), 0.5)
    m = Shape("Moving")  # palan, le long de X
    for x in (-0.05, 0.05):
        m.box(STEEL, (x, 0.03, 0), (0.03, 0.05, 0.86), 0.006)
    m.box(SODIUM, (0, 0.06, 0), (0.17, 0.1, 0.19), 0.018)
    m.box(SHADOW, (0, 0.112, 0), (0.1, 0.008, 0.11), 0.0)
    m.rod(STEEL, (0, 0.03, -0.12), (0, 0.03, 0.12), 0.035, sides=10)
    for z in (-0.03, 0.03):
        m.rod(SHADOW, (0, 0.02, z), (0, -0.16, z), 0.006, sides=4)
    m.box(STEEL, (0, -0.17, 0), (0.06, 0.05, 0.1), 0.01)
    m.rod(STEEL, (0, -0.19, 0), (0, -0.215, 0), 0.075, sides=12)
    return [(s, None), (m, (0, 0.79, 0))]


def core():
    """Le noyau : un monolithe d'émail fendu de lumière, net et symétrique, planté dans une cuve de cuivre."""
    s = Shape("Body")
    slab(s, (1.02, 1.02), 0.08, 0.2)
    s.rod(STEEL, (0, 0.09, 0), (0, 0.17, 0), 0.42, 0.38, sides=8)
    s.rod(SHADOW, (0, 0.17, 0), (0, 0.176, 0), 0.33, sides=20)
    for i in range(3):
        s.ring(COPPER, (0, 0.2 + i * 0.05, 0), 0.31 - i * 0.022, 0.028, sides=22, tube_sides=5)
    # Lumière intérieure, puis quatre coques biseautées qui la laissent passer par les fentes.
    s.box(SIGNAL, (0, 0.78, 0), (0.3, 1.16, 0.3), 0.0, top=(0.56, 0.56))
    gap = 0.026
    for level, (y0, y1, r0, r1) in enumerate(((0.24, 0.6, 0.215, 0.205), (0.625, 1.02, 0.2, 0.175), (1.045, 1.42, 0.17, 0.118))):
        for sx in (-1, 1):
            for sz in (-1, 1):
                points = []
                for y, r in ((y0, r0), (y1, r1)):
                    cut = r * 0.42
                    points += [(sx * gap, y, sz * gap), (sx * r, y, sz * gap), (sx * r, y, sz * (r - cut)),
                               (sx * (r - cut), y, sz * r), (sx * gap, y, sz * r)]
                faces = [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)]
                _add(s, ENAMEL, points, faces)
    # Âmes d'acier au niveau des joints.
    for y, r in ((0.612, 0.196), (1.032, 0.166)):
        s.box(STEEL, (0, y, 0), (r * 1.5, 0.018, r * 1.5), 0.0)
    # Quatre ancrages : l'usine morte retient le noyau, ou l'inverse.
    for i in range(4):
        a = math.pi / 4 + math.pi / 2 * i
        c, d = math.cos(a), math.sin(a)
        turn = -math.degrees(a)
        s.box(STEEL, (c * 0.45, 0.17, d * 0.45), (0.13, 0.16, 0.11), 0.016, turn=turn, top=(0.7, 0.8))
        s.box(PAINT, (c * 0.45, 0.255, d * 0.45), (0.07, 0.025, 0.07), 0.006, turn=turn)
        s.pipe(COPPER, [(c * 0.44, 0.25, d * 0.44), (c * 0.39, 0.4, d * 0.39), (c * 0.2, 0.46, d * 0.2)], 0.02, sides=5)
        b = math.pi / 2 * i
        s.pipe(RUBBER, [(math.cos(b) * 0.3, 0.13, math.sin(b) * 0.3), (math.cos(b) * 0.46, 0.13, math.sin(b) * 0.46), (math.cos(b) * 0.5, 0.05, math.sin(b) * 0.5)], 0.026, sides=5)
    # Une trappe par côté, tenue par une grosse vis : c'est elle que dévissent les techniciens (WorkStance.CORE_SCREW).
    for i in range(4):
        b = math.pi / 2 * i
        spot = lambda r, y: (math.cos(b) * r, y, math.sin(b) * r)
        turn = -math.degrees(b)
        s.box(PAINT, spot(0.375, 0.255), (0.08, 0.19, 0.17), 0.0, turn=turn, top=(0.9, 0.9))
        s.box(STEEL, spot(0.414, 0.245), (0.012, 0.13, 0.13), 0.0, turn=turn)
        s.rod(COPPER, spot(0.416, 0.23), spot(0.428, 0.23), 0.026, 0.023, sides=6)
        s.box(SHADOW, spot(0.428, 0.23), (0.002, 0.007, 0.034), 0.0, turn=turn)
    m = Shape("Moving")  # anneau : tourne lentement autour du noyau
    m.ring(STEEL, (0, 0, 0), 0.34, 0.017, sides=28, tube_sides=5)
    for i in range(3):
        a = 2 * math.pi * i / 3
        c, d = math.cos(a), math.sin(a)
        m.box(ENAMEL, (c * 0.35, 0, d * 0.35), (0.06, 0.12, 0.2), 0.016, turn=-math.degrees(a), top=(0.7, 0.8))
        m.box(SIGNAL, (c * 0.381, 0.0, d * 0.381), (0.008, 0.02, 0.13), 0.0, turn=-math.degrees(a))
    return [(s, None), (m, (0, 0.82, 0))]


def silicon_deposit():
    """Gisement de silicium : gerbes de cristaux de verre qui sortent de la roche."""
    s = Shape("Body")
    for i, (x, z, r) in enumerate(((-0.17, -0.12, 0.2), (0.21, 0.08, 0.18), (-0.08, 0.27, 0.13), (0.14, -0.29, 0.11), (-0.38, 0.12, 0.07), (0.4, -0.14, 0.06))):
        s.ball(ORE, (x, -0.01, z), r, (1.15, 0.42, 1.0), detail=2 if r > 0.12 else 1, rough=0.1, seed=i)
    clusters = (((-0.17, 0.05, -0.12), 0.062, 0.36, 6), ((0.21, 0.04, 0.08), 0.052, 0.29, 5), ((-0.08, 0.02, 0.27), 0.036, 0.19, 4), ((0.14, 0.01, -0.29), 0.032, 0.17, 3))
    for k, ((x, y, z), r, h, count) in enumerate(clusters):
        crystal(s, (x, y, z), r, h, 7, 50 * k + 20)
        for i in range(count):
            a = 360 * i / count + 37 * k
            size = 0.62 + 0.2 * math.sin(i * 2.4 + k)
            c, d = math.cos(math.radians(a)), math.sin(math.radians(a))
            crystal(s, (x + c * r * 1.3, y - 0.01, z - d * r * 1.3), r * size, h * size * 0.85, 30 + 9 * math.sin(i * 1.7 + k), a)
    return [(s, None)]


# --- Milicien : mêmes membres que les autres personnages (FigureRig.Part) ---

(PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TOOL_A,
 TOOL_B) = range(15)


FACETED = {"silicon_deposit"}
MODELS = [house, market, hall, barracks, pylon, mast, dam, office, drill, assembler, workshop, generator, delivery, core, silicon_deposit]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name, triangles, reach = build.__name__, 0, 0.0
    for shape, pivot in build():
        obj = shape.to_object(name in FACETED)
        if pivot:
            obj.location = (pivot[0], -pivot[2], pivot[1])
        triangles += len(obj.data.polygons)
        if shape.name == "Body":
            reach = max(max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices)
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    assert reach <= REACH, f"{name} dépasse de sa cellule : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{name:16} {triangles:5} triangles")


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
