"""Fabrique les grands chantiers dans assets/modeles/ : le château d'eau du village et l'école de la cité, la halle du barrage, l'hôpital de la ville, le refuge.

    pip install bpy==5.3.1
    python assets/modeles/source/chantiers.py [nom ...]

« Body » est le terrain, visible dès le début. Chaque étape apporte ses morceaux, « S<étape>_<rang> », que
visuels/machines/works_view.gd pose un à un au fil des livraisons. « Scaffold » disparaît une fois l'ouvrage fini.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from batiments import BUDGET, OUT, REACH, extrude, sheet, slab
from forme import CONCRETE, COPPER, GLASS, ORE, PAINT, SHADOW, SIGNAL, STEEL, Shape

CORNERS = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
FOOT, KNEE, HEAD = 0.36, 0.33, 0.3  # écart des pieds : au sol, à mi-hauteur, sous la cuve
LOW, MIDDLE, HIGH = 0.17, 0.66, 1.16
TANK = 0.4


def leg(height):
    """Écart d'un pied à cette hauteur : ils se resserrent en montant."""
    if height <= MIDDLE:
        return FOOT + (KNEE - FOOT) * (height - LOW) / (MIDDLE - LOW)
    return KNEE + (HEAD - KNEE) * (height - MIDDLE) / (HIGH - MIDDLE)


def girdle(s, height, radius=0.014):
    """Ceinture de quatre traverses à une hauteur donnée."""
    r = leg(height)
    for i in range(4):
        (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
        s.rod(STEEL, (a * r, height, b * r), (c * r, height, d * r), radius, sides=6, caps=False)


def braces(s, low, high):
    """Croix de tirants sur les quatre faces."""
    p, q = leg(low), leg(high)
    for i in range(4):
        (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
        s.rod(STEEL, (a * p, low, b * p), (c * q, high, d * q), 0.008, sides=4, caps=False)
        s.rod(STEEL, (c * p, low, d * p), (a * q, high, b * q), 0.008, sides=4, caps=False)


def water_tower():
    """Château d'eau : quatre pieds treillis, une cuve de tôle rivetée sous un toit conique, une pompe à son pied."""
    body = Shape("Body")
    slab(body, height=0.05)
    body.box(SHADOW, (0, 0.066, 0), (0.42, 0.006, 0.42), 0.0)
    for a, b in CORNERS:
        body.box(ORE, (a * FOOT, 0.067, b * FOOT), (0.19, 0.008, 0.19), 0.0)

    scaffold = Shape("Scaffold")
    for a, b in CORNERS:
        scaffold.rod(STEEL, (a * 0.47, 0.06, b * 0.47), (a * 0.47, 1.98, b * 0.47), 0.011, sides=5, caps=False)
    for height in (0.6, 1.12, 1.62):
        for i in range(4):
            (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
            scaffold.rod(STEEL, (a * 0.47, height, b * 0.47), (c * 0.47, height, d * 0.47), 0.008, sides=4, caps=False)
    for side in (-1, 1):
        scaffold.box(ORE, (0, 1.135, side * 0.463), (0.96, 0.018, 0.09), 0.0)
        scaffold.box(ORE, (side * 0.463, 1.635, 0), (0.09, 0.018, 0.96), 0.0)
    scaffold.rod(STEEL, (-0.47, 0.1, 0.47), (0.47, 1.1, 0.47), 0.007, sides=4)
    scaffold.rod(STEEL, (0.47, 0.1, -0.47), (-0.47, 1.1, -0.47), 0.007, sides=4)

    # Fondations : dés de béton, plaques d'ancrage, pieds bas, pieds hauts.
    pads = Shape("S1_0")
    for a, b in CORNERS:
        pads.box(CONCRETE, (a * FOOT, 0.11, b * FOOT), (0.2, 0.1, 0.2), 0.0, top=(0.8, 0.8))
    anchors = Shape("S1_1")
    for a, b in CORNERS:
        anchors.box(STEEL, (a * FOOT, 0.166, b * FOOT), (0.13, 0.016, 0.13), 0.0)
        for d in (-0.045, 0.045):
            anchors.rod(STEEL, (a * FOOT + d, 0.17, b * FOOT - d), (a * FOOT + d, 0.2, b * FOOT - d), 0.013, sides=4)
    lower = Shape("S1_2")
    upper = Shape("S1_3")
    for a, b in CORNERS:
        lower.rod(STEEL, (a * FOOT, LOW, b * FOOT), (a * KNEE, MIDDLE, b * KNEE), 0.028, sides=7, caps=False)
        lower.rod(PAINT, (a * KNEE, MIDDLE - 0.03, b * KNEE), (a * KNEE, MIDDLE + 0.03, b * KNEE), 0.038, sides=7)
        upper.rod(STEEL, (a * KNEE, MIDDLE, b * KNEE), (a * HEAD, HIGH, b * HEAD), 0.026, sides=7, caps=False)
    girdle(lower, MIDDLE)
    braces(lower, LOW + 0.05, MIDDLE - 0.02)
    girdle(upper, HIGH - 0.02, 0.018)
    braces(upper, MIDDLE + 0.02, HIGH - 0.04)

    # Cuve : plancher, fond bombé, viroles rivetées, toit.
    floor = Shape("S2_0")
    for d in (-0.2, 0.0, 0.2):
        floor.box(STEEL, (d, HIGH + 0.014, 0), (0.035, 0.036, 0.78), 0.0)
    floor.rod(STEEL, (0, HIGH + 0.032, 0), (0, HIGH + 0.05, 0), 0.45, sides=16)
    for i in range(9):
        a = 2 * math.pi * i / 9
        x, z = math.cos(a) * 0.44, math.sin(a) * 0.44
        floor.rod(STEEL, (x, HIGH + 0.05, z), (x, HIGH + 0.15, z), 0.006, sides=4, caps=False)
    floor.ring(STEEL, (0, HIGH + 0.15, 0), 0.44, 0.007, sides=12, tube_sides=3)
    first = Shape("S2_1")
    first.rod(PAINT, (0, HIGH + 0.05, 0), (0, HIGH + 0.29, 0), TANK, sides=16)
    second = Shape("S2_2")
    second.rod(PAINT, (0, HIGH + 0.29, 0), (0, HIGH + 0.56, 0), TANK, sides=16)
    for shape, heights in ((first, (0.07, 0.29)), (second, (0.43, 0.55))):
        for h in heights:
            shape.rod(STEEL, (0, HIGH + h - 0.012, 0), (0, HIGH + h + 0.012, 0), TANK + 0.01, sides=16, caps=False)
    roof = Shape("S2_3")
    roof.rod(STEEL, (0, HIGH + 0.56, 0), (0, HIGH + 0.76, 0), TANK + 0.035, 0.05, sides=16)
    roof.rod(STEEL, (0, HIGH + 0.76, 0), (0, HIGH + 0.82, 0), 0.045, sides=10)
    roof.rod(SHADOW, (0, HIGH + 0.82, 0), (0, HIGH + 0.85, 0), 0.07, 0.02, sides=10)
    roof.box(PAINT, (0.2, HIGH + 0.685, 0), (0.13, 0.02, 0.13), 0.005, tilt=-27)

    # Pompes : colonne montante, local de pompage, échelle et robinets, lampes et jauge.
    riser = Shape("S3_0")
    riser.rod(COPPER, (0, 0.06, 0), (0, HIGH + 0.03, 0), 0.045, sides=10, caps=False)
    for h in (0.3, MIDDLE, 1.0):
        riser.rod(STEEL, (0, h, 0), (0, h + 0.03, 0), 0.062, sides=8)
    for a, b in CORNERS:
        riser.rod(STEEL, (0, MIDDLE + 0.015, 0), (a * KNEE, MIDDLE, b * KNEE), 0.007, sides=4, caps=False)
    pump = Shape("S3_1")
    pump.box(CONCRETE, (0.0, 0.08, 0), (0.38, 0.04, 0.3), 0.006)
    pump.rod(PAINT, (-0.17, 0.2, 0.0), (-0.055, 0.2, 0.0), 0.082, sides=10)
    pump.rod(STEEL, (-0.185, 0.2, 0.0), (-0.17, 0.2, 0.0), 0.06, sides=8)
    pump.ball(PAINT, (0.0, 0.2, 0.0), 0.1)
    pump.rod(STEEL, (0.0, 0.2, 0.09), (0.0, 0.2, 0.115), 0.06, sides=8)
    pump.rod(COPPER, (0.08, 0.2, 0.0), (0.225, 0.2, 0.0), 0.028, sides=8)
    pump.rod(COPPER, (0.2, 0.2, 0.0), (0.2, 0.09, 0.0), 0.028, sides=8, caps=False)
    pump.box(PAINT, (-0.16, 0.3, -0.13), (0.1, 0.2, 0.06), 0.008)
    taps = Shape("S3_2")
    for z in (-0.045, 0.045):
        taps.rod(STEEL, (-0.45, 0.06, z), (-0.45, HIGH + 0.6, z), 0.008, sides=4)
    for i in range(8):
        taps.rod(STEEL, (-0.45, 0.22 + i * 0.2, -0.045), (-0.45, 0.22 + i * 0.2, 0.045), 0.005, sides=4, caps=False)
    taps.rod(COPPER, (0.2, 0.1, 0.0), (0.41, 0.1, 0.0), 0.02, sides=6, caps=False)
    taps.rod(COPPER, (0.41, 0.1, 0.0), (0.41, 0.3, 0.0), 0.02, sides=6, caps=False)
    taps.rod(COPPER, (0.41, 0.29, -0.17), (0.41, 0.29, 0.17), 0.02, sides=8)
    for z in (-0.15, -0.05, 0.05, 0.15):
        taps.rod(COPPER, (0.41, 0.29, z), (0.46, 0.25, z), 0.011, sides=5)
        taps.rod(STEEL, (0.41, 0.305, z), (0.41, 0.335, z), 0.016, sides=5)
    taps.box(CONCRETE, (0.43, 0.09, 0), (0.12, 0.05, 0.4), 0.008)
    lights = Shape("S3_3")
    for turn in range(4):
        a = math.pi / 4 + turn * math.pi / 2
        x, z = math.cos(a) * (TANK + 0.02), math.sin(a) * (TANK + 0.02)
        lights.box(STEEL, (x, HIGH + 0.36, z), (0.05, 0.12, 0.05), 0.0, turn=-math.degrees(a))
        lights.box(SIGNAL, (x * 1.03, HIGH + 0.36, z * 1.03), (0.05, 0.08, 0.034), 0.0, turn=-math.degrees(a))
    # Jauge verticale, face aux robinets : l'eau se lit de loin.
    lights.box(STEEL, (TANK + 0.004, HIGH + 0.31, 0), (0.03, 0.42, 0.07), 0.0)
    lights.box(SIGNAL, (TANK + 0.014, HIGH + 0.27, 0), (0.024, 0.3, 0.034), 0.0)
    lights.box(SIGNAL, (-0.16, 0.33, -0.162), (0.05, 0.03, 0.01), 0.0)
    return [body, scaffold, pads, anchors, lower, upper, floor, first, second, roof, riser, pump, taps, lights]


WALL_TOP = 0.56
HALL_X, HALL_Z = 0.12, -0.06  # centre de l'atelier ; la tour occupe le coin avant gauche
HALL = (0.74, 0.76)
TEETH = 3
TOWER = (-0.36, 0.3)


def tooth(rank):
    """Une dent du toit : bord bas, bord haut."""
    wide = HALL[0] / TEETH
    low = HALL_X - HALL[0] / 2 + rank * wide
    return low, low + wide


def school():
    """École d'apprentissage : un atelier sous trois sheds vitrés, une tour d'horloge, des établis dans la cour."""
    body = Shape("Body")
    slab(body, (1.02, 0.98), 0.05, 0.05)
    body.box(ORE, (HALL_X, 0.066, HALL_Z), (HALL[0] + 0.04, 0.008, HALL[1] + 0.04), 0.0)
    body.box(SHADOW, (TOWER[0], 0.067, TOWER[1]), (0.24, 0.008, 0.24), 0.0)

    scaffold = Shape("Scaffold")
    x, z = 0.49, 0.47
    for a, b in CORNERS:
        scaffold.rod(STEEL, (a * x, 0.05, b * z), (a * x, 1.0, b * z), 0.01, sides=5, caps=False)
    for height in (0.5, 0.94):
        for i in range(4):
            (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
            scaffold.rod(STEEL, (a * x, height, b * z), (c * x, height, d * z), 0.007, sides=4, caps=False)
    for side in (-1, 1):
        scaffold.box(ORE, (0, 0.512, side * z), (0.96, 0.016, 0.07), 0.0)
    for a, b in ((-0.49, 0.16), (-0.49, 0.44), (-0.22, 0.44)):
        scaffold.rod(STEEL, (a, 0.9, b), (a, 1.62, b), 0.009, sides=5, caps=False)

    # Murs : soubassement, murs percés de fenêtres, piliers, tour.
    base = Shape("S1_0")
    front, back = HALL_Z + HALL[1] / 2, HALL_Z - HALL[1] / 2
    left, right = HALL_X - HALL[0] / 2, HALL_X + HALL[0] / 2
    base.box(CONCRETE, (HALL_X, 0.13, HALL_Z), (HALL[0], 0.14, HALL[1]), 0.006)
    walls = Shape("S1_1")
    walls.box(ORE, (HALL_X, 0.38, HALL_Z), (HALL[0] - 0.02, WALL_TOP - 0.2, HALL[1] - 0.02), 0.0)
    for side, at in ((1, front), (-1, back)):
        for rank in range(TEETH):
            low, high = tooth(rank)
            walls.box(SHADOW, ((low + high) / 2, 0.36, at - side * 0.008), (0.14, 0.22, 0.012), 0.0)
    for at in (-0.26, 0.0, 0.2):
        walls.box(SHADOW, (right - 0.008, 0.36, HALL_Z + at), (0.012, 0.22, 0.14), 0.0)
    pillars = Shape("S1_2")
    for rank in range(TEETH + 1):
        at = left + rank * HALL[0] / TEETH
        for edge in (front, back):
            pillars.box(CONCRETE, (at, 0.33, edge), (0.05, 0.52, 0.05), 0.0)
    pillars.box(CONCRETE, (HALL_X, WALL_TOP + 0.012, front), (HALL[0] + 0.04, 0.034, 0.05), 0.0)
    pillars.box(CONCRETE, (HALL_X, WALL_TOP + 0.012, back), (HALL[0] + 0.04, 0.034, 0.05), 0.0)
    tower = Shape("S1_3")
    tower.box(CONCRETE, (TOWER[0], 0.16, TOWER[1]), (0.26, 0.2, 0.26), 0.008)
    tower.box(ORE, (TOWER[0], 0.7, TOWER[1]), (0.22, 0.9, 0.22), 0.0)
    for a, b in CORNERS:
        tower.box(CONCRETE, (TOWER[0] + a * 0.1, 0.7, TOWER[1] + b * 0.1), (0.04, 0.9, 0.04), 0.0)
    for h in (0.5, 0.78):
        tower.box(SHADOW, (TOWER[0], h, TOWER[1] + 0.111), (0.045, 0.14, 0.006), 0.0)
        tower.box(SHADOW, (TOWER[0] - 0.111, h, TOWER[1]), (0.006, 0.14, 0.045), 0.0)

    # Verrière : pignons et charpente, pentes de tôle, vitres au nord, coiffe de la tour.
    frame = Shape("S2_0")
    peak = WALL_TOP + 0.24
    for rank in range(TEETH):
        low, high = tooth(rank)
        for edge in (front - 0.02, back):
            extrude(frame, ORE, [(low, WALL_TOP + 0.02), (high, WALL_TOP + 0.02), (low + 0.03, peak - 0.02)], edge, edge + 0.02)
        frame.rod(STEEL, (low + 0.02, peak, back), (low + 0.02, peak, front), 0.012, sides=5)
    slopes = Shape("S2_1")
    for rank in range(TEETH):
        low, high = tooth(rank)
        sheet(slopes, PAINT, [(low + 0.01, peak + 0.012, back - 0.02), (low + 0.01, peak + 0.012, front + 0.02),
                              (high, WALL_TOP + 0.04, front + 0.02), (high, WALL_TOP + 0.04, back - 0.02)], 6, 0.009)
    panes = Shape("S2_2")
    for rank in range(TEETH):
        low, high = tooth(rank)
        panes.box(GLASS, (low + 0.012, WALL_TOP + 0.13, HALL_Z), (0.01, 0.19, HALL[1] - 0.06), 0.0)
        for k in range(5):
            panes.box(STEEL, (low + 0.006, WALL_TOP + 0.13, back + 0.03 + k * (HALL[1] - 0.06) / 4), (0.014, 0.2, 0.012), 0.0)
        for side, at in ((1, front), (-1, back)):
            panes.box(GLASS, ((low + high) / 2, 0.36, at), (0.12, 0.2, 0.008), 0.0)
            panes.box(STEEL, ((low + high) / 2, 0.36, at + side * 0.005), (0.01, 0.2, 0.008), 0.0)
    for at in (-0.26, 0.0, 0.2):
        panes.box(GLASS, (right, 0.36, HALL_Z + at), (0.008, 0.2, 0.12), 0.0)
    cap = Shape("S2_3")
    cap.box(CONCRETE, (TOWER[0], 1.17, TOWER[1]), (0.29, 0.04, 0.29), 0.0)
    cap.box(PAINT, (TOWER[0], 1.31, TOWER[1]), (0.25, 0.24, 0.25), 0.006)
    cap.box(STEEL, (TOWER[0], 1.44, TOWER[1]), (0.3, 0.024, 0.3), 0.0)
    cap.box(STEEL, (TOWER[0], 1.53, TOWER[1]), (0.27, 0.16, 0.27), 0.0, top=(0.1, 0.1))
    cap.rod(COPPER, (TOWER[0], 1.6, TOWER[1]), (TOWER[0], 1.7, TOWER[1]), 0.01, 0.004, sides=5)

    # Établis : porte et auvent, tour d'établi, bobines de cuivre, horloge et lampes.
    door = Shape("S3_0")
    door.box(STEEL, (HALL_X, 0.27, front + 0.012), (0.24, 0.34, 0.02), 0.0)
    for side in (-1, 1):
        door.box(PAINT, (HALL_X + side * 0.053, 0.26, front + 0.024), (0.1, 0.31, 0.012), 0.0)
    door.box(PAINT, (HALL_X, 0.47, front + 0.06), (0.32, 0.018, 0.13), 0.0, roll=12)
    lathe = Shape("S3_1")
    lathe.box(STEEL, (0.36, 0.13, 0.4), (0.22, 0.13, 0.09), 0.006)
    lathe.box(PAINT, (0.29, 0.23, 0.4), (0.07, 0.09, 0.08), 0.0)
    lathe.rod(STEEL, (0.32, 0.235, 0.4), (0.44, 0.235, 0.4), 0.016, sides=8)
    lathe.box(PAINT, (0.445, 0.22, 0.4), (0.03, 0.06, 0.06), 0.0)
    stock = Shape("S3_2")
    for at in (-0.12, 0.0):
        stock.rod(STEEL, (at - 0.12, 0.13, 0.42), (at - 0.05, 0.13, 0.42), 0.07, sides=10)
        stock.rod(COPPER, (at - 0.112, 0.13, 0.42), (at - 0.058, 0.13, 0.42), 0.074, sides=10)
    clock = Shape("S3_3")
    faces = (((0, 0, 1), 0.126), ((0, 0, -1), 0.126), ((1, 0, 0), 0.126), ((-1, 0, 0), 0.126))
    for (a, _, b), out in faces:
        cx, cz = TOWER[0] + a * out, TOWER[1] + b * out
        clock.rod(STEEL, (cx, 1.31, cz), (cx + a * 0.012, 1.31, cz + b * 0.012), 0.1, sides=12)
        clock.rod(SIGNAL, (cx + a * 0.01, 1.31, cz + b * 0.01), (cx + a * 0.018, 1.31, cz + b * 0.018), 0.084, sides=12)
        for turn, long in ((60, 0.045), (-20, 0.065)):  # dix heures dix, vue de loin
            t = math.radians(turn)
            dx, dy = math.sin(t) * long, math.cos(t) * long
            start = Vector((cx + a * 0.021, 1.31, cz + b * 0.021))
            clock.rod(SHADOW, start, start + Vector((dx * abs(b), dy, dx * abs(a))), 0.007, sides=4)
    for rank in range(TEETH):
        low, high = tooth(rank)
        clock.box(SIGNAL, ((low + high) / 2, 0.5, front + 0.008), (0.09, 0.02, 0.016), 0.0)
    return [body, scaffold, base, walls, pillars, tower, frame, slopes, panes, cap, door, lathe, stock, clock]


VAULT = 0.44  # rayon de la voûte
SPRING = 0.36  # hauteur où elle commence
SEGMENTS = 8


def arc(rank, radius=VAULT):
    """Point de la voûte, d'un bord (0) à l'autre (SEGMENTS)."""
    a = math.pi * rank / SEGMENTS
    return -math.cos(a) * radius, SPRING + math.sin(a) * radius


def vault_panel(s, material, rank, start, end, inset=0.0):
    """Pan de voûte entre deux points de l'arc, étiré le long de X."""
    (z0, y0), (z1, y1) = arc(rank), arc(rank + 1)
    (z2, y2), (z3, y3) = arc(rank + 1, VAULT - 0.015), arc(rank, VAULT - 0.015)
    extrude(s, material, [(z0, y0), (z1, y1), (z2, y2), (z3, y3)], start + inset, end - inset, "x")


def turbine_hall():
    """Halle des turbines : une voûte de verre et de tôle sur un radier, deux rotors dehors, une conduite de cuivre."""
    body = Shape("Body")
    slab(body, (1.04, 0.98), 0.05, 0.05)
    body.box(SHADOW, (-0.1, 0.067, 0), (0.76, 0.008, 0.86), 0.0)
    for z in (-0.24, 0.24):
        body.rod(SHADOW, (0.4, 0.06, z), (0.4, 0.072, z), 0.11, sides=12)

    scaffold = Shape("Scaffold")
    for a, b in CORNERS:
        scaffold.rod(STEEL, (a * 0.49, 0.05, b * 0.47), (a * 0.49, 0.98, b * 0.47), 0.01, sides=5, caps=False)
    for height in (0.46, 0.94):
        for i in range(4):
            (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
            scaffold.rod(STEEL, (a * 0.49, height, b * 0.47), (c * 0.49, height, d * 0.47), 0.007, sides=4, caps=False)
    for side in (-1, 1):
        scaffold.box(ORE, (0, 0.95, side * 0.45), (0.98, 0.016, 0.08), 0.0)
        scaffold.rod(STEEL, (-0.49, 0.06, side * 0.47), (0.49, 0.94, side * 0.47), 0.006, sides=4)

    # Radier : dalle, longs murs, piliers, pignons.
    left, right = -0.47, 0.26
    middle, long = (left + right) / 2, right - left
    raft = Shape("S1_0")
    raft.box(CONCRETE, (middle, 0.1, 0), (long, 0.08, 0.9), 0.008)
    walls = Shape("S1_1")
    for side in (-1, 1):
        walls.box(CONCRETE, (middle, 0.25, side * 0.43), (long, 0.22, 0.05), 0.0)
        for k in range(4):
            walls.box(SHADOW, (left + 0.1 + k * long / 4, 0.25, side * 0.457), (0.09, 0.12, 0.006), 0.0)
    pillars = Shape("S1_2")
    for side in (-1, 1):
        for k in range(5):
            pillars.box(CONCRETE, (left + 0.01 + k * (long - 0.02) / 4, 0.23, side * 0.455), (0.045, 0.3, 0.05), 0.0, top=(1.0, 0.7))
        pillars.box(STEEL, (middle, SPRING, side * 0.44), (long, 0.03, 0.05), 0.0)
    wells = Shape("S1_3")
    for z in (-0.24, 0.24):
        wells.rod(CONCRETE, (0.4, 0.06, z), (0.4, 0.16, z), 0.115, 0.105, sides=14)
        wells.rod(SHADOW, (0.4, 0.158, z), (0.4, 0.164, z), 0.085, sides=14)

    # Voûte : arcs d'acier, tôle en bas, verre au sommet, pignons.
    ribs = Shape("S2_0")
    for x in (left + 0.015, middle, right - 0.015):
        for rank in range(SEGMENTS):
            (z0, y0), (z1, y1) = arc(rank, VAULT + 0.01), arc(rank + 1, VAULT + 0.01)
            ribs.rod(STEEL, (x, y0, z0), (x, y1, z1), 0.016, sides=5, caps=False)
    shell = Shape("S2_1")
    for rank in (0, 1, 6, 7):
        vault_panel(shell, PAINT, rank, left, right)
    glazing = Shape("S2_2")
    for rank in (2, 3, 4, 5):
        vault_panel(glazing, GLASS, rank, left, right)
        z, y = arc(rank, VAULT + 0.008)
        glazing.rod(STEEL, (left, y, z), (right, y, z), 0.007, sides=4)
    gables = Shape("S2_3")
    outline = [arc(rank, VAULT - 0.012) for rank in range(SEGMENTS + 1)]
    for x in (left + 0.01, right - 0.03):
        extrude(gables, ORE, outline, x, x + 0.02, "x")
    gables.box(STEEL, (right - 0.004, 0.27, 0), (0.014, 0.3, 0.3), 0.0)
    for z in (-0.2, 0.2):
        gables.box(GLASS, (right - 0.004, 0.5, z * 0.8), (0.012, 0.16, 0.2), 0.0)

    # Rotors : deux turbines debout, conduite forcée, pont roulant, lampes.
    rotors = Shape("S3_0")
    for z in (-0.24, 0.24):
        rotors.rod(PAINT, (0.4, 0.16, z), (0.4, 0.27, z), 0.1, 0.085, sides=14)
        rotors.rod(STEEL, (0.4, 0.27, z), (0.4, 0.36, z), 0.03, sides=8)
        for i in range(6):
            a = 2 * math.pi * i / 6
            rotors.box(STEEL, (0.4 + math.cos(a) * 0.055, 0.295, z + math.sin(a) * 0.055), (0.07, 0.045, 0.012), 0.0,
                       turn=-math.degrees(a))
    pipes = Shape("S3_1")
    for z in (-0.24, 0.24):
        pipes.rod(COPPER, (0.26, 0.19, z), (0.33, 0.19, z), 0.045, sides=10)
    pipes.rod(COPPER, (0.4, 0.13, -0.15), (0.4, 0.13, 0.15), 0.04, sides=10)
    pipes.ring(STEEL, (0.4, 0.13, 0.0), 0.045, 0.012, axis="Z", sides=10, tube_sides=4)
    crane = Shape("S3_2")
    for z in (-0.44, 0.44):
        crane.rod(STEEL, (0.4, 0.05, z), (0.4, 0.62, z), 0.018, sides=6)
    crane.box(PAINT, (0.4, 0.64, 0), (0.06, 0.05, 0.96), 0.0)
    crane.box(STEEL, (0.4, 0.6, 0.1), (0.09, 0.05, 0.1), 0.0)
    crane.rod(STEEL, (0.4, 0.44, 0.1), (0.4, 0.58, 0.1), 0.005, sides=4)
    crane.rod(STEEL, (0.4, 0.42, 0.1), (0.4, 0.45, 0.1), 0.02, sides=6)
    lights = Shape("S3_3")
    lights.box(STEEL, (middle, SPRING + VAULT + 0.03, 0), (long - 0.06, 0.04, 0.1), 0.0)
    lights.box(SIGNAL, (middle, SPRING + VAULT + 0.054, 0), (long - 0.12, 0.012, 0.05), 0.0)
    for z in (-0.24, 0.24):
        lights.ball(SIGNAL, (0.4, 0.375, z), 0.028)
    lights.box(SIGNAL, (right + 0.006, 0.44, 0), (0.012, 0.02, 0.24), 0.0)
    return [body, scaffold, raft, walls, pillars, wells, ribs, shell, glazing, gables, rotors, pipes, crane, lights]


WARD = (0.92, 0.46)  # corps principal de l'hôpital, le long de X
WARD_Z = -0.2
WARD_TOP = 0.76


def hospital():
    """Hôpital : deux étages de salles, une aile d'entrée, un bloc vitré sur le toit, deux bras à la porte."""
    body = Shape("Body")
    slab(body, (1.04, 0.98), 0.05, 0.05)
    body.box(SHADOW, (0, 0.067, WARD_Z), (WARD[0] + 0.03, 0.008, WARD[1] + 0.03), 0.0)
    body.box(SHADOW, (0, 0.067, 0.17), (0.4, 0.008, 0.3), 0.0)

    scaffold = Shape("Scaffold")
    x, z = 0.5, 0.46
    for a, b in CORNERS:
        scaffold.rod(STEEL, (a * x, 0.05, b * z), (a * x, 1.14, b * z), 0.01, sides=5, caps=False)
    for height in (0.42, 0.78, 1.1):
        for i in range(4):
            (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
            scaffold.rod(STEEL, (a * x, height, b * z), (c * x, height, d * z), 0.007, sides=4, caps=False)
    for side in (-1, 1):
        scaffold.box(ORE, (0, 0.43, side * z), (0.98, 0.016, 0.07), 0.0)

    # Murs : soubassement, deux étages percés de fenêtres, aile d'entrée, planchers.
    front, back = WARD_Z + WARD[1] / 2, WARD_Z - WARD[1] / 2
    windows = [(-0.38 + k * 0.152) for k in range(6)]
    base = Shape("S1_0")
    base.box(CONCRETE, (0, 0.12, WARD_Z), (WARD[0], 0.12, WARD[1]), 0.006)
    base.box(CONCRETE, (0, 0.11, 0.17), (0.38, 0.1, 0.28), 0.006)
    walls = Shape("S1_1")
    walls.box(ORE, (0, 0.46, WARD_Z), (WARD[0] - 0.02, 0.56, WARD[1] - 0.02), 0.0)
    for at in windows:
        for height in (0.31, 0.59):
            walls.box(SHADOW, (at, height, back + 0.008), (0.09, 0.15, 0.012), 0.0)
            if abs(at) > 0.17 or height > 0.5:
                walls.box(SHADOW, (at, height, front - 0.008), (0.09, 0.15, 0.012), 0.0)
    wing = Shape("S1_2")
    wing.box(ORE, (0, 0.28, 0.165), (0.34, 0.26, 0.27), 0.0)
    wing.box(SHADOW, (0, 0.26, 0.302), (0.18, 0.22, 0.008), 0.0)
    floors = Shape("S1_3")
    for height in (0.45, WARD_TOP - 0.01):
        floors.box(CONCRETE, (0, height, WARD_Z), (WARD[0] + 0.02, 0.034, WARD[1] + 0.02), 0.0)
    for side in (-1, 1):
        for edge in (front, back):
            floors.box(CONCRETE, (side * (WARD[0] / 2 - 0.02), 0.45, edge), (0.05, 0.62, 0.03), 0.0)

    # Salles : vitres et montants, toits, verrière du bloc, conduites.
    panes = Shape("S2_0")
    for at in windows:
        for height in (0.31, 0.59):
            panes.box(GLASS, (at, height, back), (0.08, 0.14, 0.008), 0.0)
            if abs(at) > 0.17 or height > 0.5:
                panes.box(GLASS, (at, height, front), (0.08, 0.14, 0.008), 0.0)
                panes.box(STEEL, (at, height, front + 0.005), (0.008, 0.14, 0.008), 0.0)
    roof = Shape("S2_1")
    roof.box(PAINT, (0, WARD_TOP + 0.024, WARD_Z), (WARD[0] - 0.03, 0.036, WARD[1] - 0.03), 0.0)
    roof.box(PAINT, (0, 0.428, 0.165), (0.37, 0.036, 0.3), 0.0)
    theatre = Shape("S2_2")
    theatre.box(CONCRETE, (0.12, WARD_TOP + 0.06, WARD_Z), (0.44, 0.05, 0.34), 0.0)
    theatre.box(GLASS, (0.12, WARD_TOP + 0.19, WARD_Z), (0.4, 0.22, 0.3), 0.0, top=(0.8, 0.72))
    for a, b in CORNERS:
        theatre.rod(STEEL, (0.12 + a * 0.2, WARD_TOP + 0.08, WARD_Z + b * 0.15), (0.12 + a * 0.16, WARD_TOP + 0.3, WARD_Z + b * 0.108), 0.011, sides=4)
    theatre.box(STEEL, (0.12, WARD_TOP + 0.305, WARD_Z), (0.34, 0.02, 0.234), 0.0)
    pipes = Shape("S2_3")
    for at in (-0.36, -0.28):
        pipes.rod(STEEL, (at, WARD_TOP + 0.04, WARD_Z - 0.08), (at, WARD_TOP + 0.24, WARD_Z - 0.08), 0.026, sides=8)
        pipes.rod(PAINT, (at, WARD_TOP + 0.24, WARD_Z - 0.08), (at, WARD_TOP + 0.27, WARD_Z - 0.08), 0.038, sides=8)
    pipes.rod(COPPER, (-0.32, WARD_TOP + 0.07, WARD_Z + 0.08), (-0.08, WARD_TOP + 0.07, WARD_Z + 0.08), 0.018, sides=6)

    # Bloc : porte et auvent, deux bras de part et d'autre, une civière, lampes.
    porch = Shape("S3_0")
    porch.box(STEEL, (0, 0.25, 0.305), (0.17, 0.2, 0.012), 0.0)
    for side in (-1, 1):
        porch.box(GLASS, (side * 0.04, 0.25, 0.313), (0.066, 0.17, 0.008), 0.0)
        porch.rod(STEEL, (side * 0.13, 0.06, 0.43), (side * 0.13, 0.4, 0.43), 0.012, sides=6)
    porch.box(PAINT, (0, 0.405, 0.38), (0.32, 0.024, 0.16), 0.0)
    arms = Shape("S3_1")
    for side in (-1, 1):
        foot, elbow, wrist = (side * 0.33, 0.12, 0.2), (side * 0.36, 0.33, 0.2), (side * 0.3, 0.36, 0.34)
        arms.rod(CONCRETE, (side * 0.33, 0.06, 0.2), foot, 0.075, 0.062, sides=10)
        arms.rod(PAINT, foot, elbow, 0.034, 0.028, sides=8)
        arms.ball(STEEL, elbow, 0.036)
        arms.rod(PAINT, elbow, wrist, 0.025, 0.02, sides=8)
        arms.ball(STEEL, wrist, 0.026)
        arms.rod(STEEL, wrist, (side * 0.3, 0.26, 0.36), 0.013, sides=6)
    stretcher = Shape("S3_2")
    stretcher.box(STEEL, (0.3, 0.17, 0.4), (0.26, 0.014, 0.1), 0.0)
    stretcher.box(GLASS, (0.3, 0.187, 0.4), (0.22, 0.02, 0.085), 0.0)
    for a, b in CORNERS:
        stretcher.rod(STEEL, (0.3 + a * 0.11, 0.06, 0.4 + b * 0.04), (0.3 + a * 0.11, 0.17, 0.4 + b * 0.04), 0.007, sides=4)
    lights = Shape("S3_3")
    lights.box(SIGNAL, (0, 0.406, 0.463), (0.26, 0.016, 0.01), 0.0)
    lights.box(SIGNAL, (0.12, WARD_TOP + 0.32, WARD_Z), (0.26, 0.012, 0.05), 0.0)
    for at in windows:
        lights.box(SIGNAL, (at, 0.677, front + 0.006), (0.07, 0.014, 0.012), 0.0)
    return [body, scaffold, base, walls, wing, floors, panes, roof, theatre, pipes, porch, arms, stretcher, lights]


LONGHOUSES = (-0.27, 0.13)  # axe de chaque dortoir, le long de X
SPAN = 0.3  # largeur d'un dortoir
EAVES = 0.36
RIDGE = 0.58
HOUSE_LEFT, HOUSE_RIGHT = -0.46, 0.3


def refuge():
    """Refuge : deux dortoirs aux toits à lucarnes, un passage entre eux, une cour avec une balançoire."""
    body = Shape("Body")
    slab(body, (1.04, 0.98), 0.05, 0.05)
    middle, long = (HOUSE_LEFT + HOUSE_RIGHT) / 2, HOUSE_RIGHT - HOUSE_LEFT
    for axis in LONGHOUSES:
        body.box(SHADOW, (middle, 0.067, axis), (long + 0.03, 0.008, SPAN + 0.03), 0.0)

    scaffold = Shape("Scaffold")
    x, z = 0.5, 0.46
    for a, b in CORNERS:
        scaffold.rod(STEEL, (a * x, 0.05, b * z), (a * x, 0.84, b * z), 0.01, sides=5, caps=False)
    for height in (0.42, 0.8):
        for i in range(4):
            (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
            scaffold.rod(STEEL, (a * x, height, b * z), (c * x, height, d * z), 0.007, sides=4, caps=False)
    for side in (-1, 1):
        scaffold.box(ORE, (0, 0.812, side * z), (0.98, 0.016, 0.07), 0.0)

    # Murs : soubassements, longs murs percés, pignons, passage couvert.
    base, walls, gables = Shape("S1_0"), Shape("S1_1"), Shape("S1_2")
    openings = [HOUSE_LEFT + 0.1 + k * (long - 0.2) / 4 for k in range(5)]
    for axis in LONGHOUSES:
        base.box(CONCRETE, (middle, 0.1, axis), (long, 0.08, SPAN), 0.006)
        walls.box(ORE, (middle, 0.25, axis), (long - 0.02, EAVES - 0.14, SPAN - 0.02), 0.0)
        for side in (-1, 1):
            for at in openings:
                walls.box(SHADOW, (at, 0.255, axis + side * (SPAN / 2 - 0.008)), (0.08, 0.1, 0.01), 0.0)
        for at in (HOUSE_LEFT + 0.005, HOUSE_RIGHT - 0.03):
            extrude(gables, CONCRETE, [(axis - SPAN / 2, 0.14), (axis + SPAN / 2, 0.14), (axis + SPAN / 2, EAVES), (axis, RIDGE), (axis - SPAN / 2, EAVES)],
                    at, at + 0.025, "x")
    passage = Shape("S1_3")
    passage.box(ORE, (middle, 0.22, sum(LONGHOUSES) / 2), (0.16, 0.24, 0.1), 0.0)
    passage.box(CONCRETE, (middle, 0.35, sum(LONGHOUSES) / 2), (0.18, 0.024, 0.11), 0.0)

    # Toits : charpente, tôle, lucarnes, vitres.
    frame, roof, skylights, panes = Shape("S2_0"), Shape("S2_1"), Shape("S2_2"), Shape("S2_3")
    half = SPAN / 2 + 0.03
    drop = (RIDGE - EAVES) / (SPAN / 2)
    for axis in LONGHOUSES:
        frame.rod(STEEL, (HOUSE_LEFT, RIDGE + 0.012, axis), (HOUSE_RIGHT, RIDGE + 0.012, axis), 0.014, sides=5)
        for side in (-1, 1):
            low = RIDGE - drop * half
            extrude(roof, PAINT, [(axis, RIDGE), (axis, RIDGE + 0.016), (axis + side * half, low + 0.016), (axis + side * half, low)],
                    HOUSE_LEFT - 0.02, HOUSE_RIGHT + 0.02, "x")
            for at in openings[1:4]:
                near, far = axis + side * 0.045, axis + side * 0.115
                extrude(skylights, STEEL, [(near, RIDGE - drop * 0.045 + 0.014), (near, RIDGE - drop * 0.045 + 0.026),
                                           (far, RIDGE - drop * 0.115 + 0.026), (far, RIDGE - drop * 0.115 + 0.014)], at - 0.05, at + 0.05, "x")
                near, far = axis + side * 0.052, axis + side * 0.108
                extrude(skylights, GLASS, [(near, RIDGE - drop * 0.052 + 0.024), (near, RIDGE - drop * 0.052 + 0.031),
                                           (far, RIDGE - drop * 0.108 + 0.031), (far, RIDGE - drop * 0.108 + 0.024)], at - 0.042, at + 0.042, "x")
            for at in openings:
                panes.box(GLASS, (at, 0.255, axis + side * (SPAN / 2)), (0.07, 0.09, 0.008), 0.0)
        frame.rod(STEEL, (HOUSE_LEFT + 0.07, RIDGE - 0.06, axis + 0.05), (HOUSE_LEFT + 0.07, RIDGE + 0.17, axis + 0.05), 0.022, sides=8)
        frame.rod(PAINT, (HOUSE_LEFT + 0.07, RIDGE + 0.17, axis + 0.05), (HOUSE_LEFT + 0.07, RIDGE + 0.195, axis + 0.05), 0.034, sides=8)

    # Lits : portes, balançoire, banc et citerne, lampes.
    doors = Shape("S3_0")
    for axis in LONGHOUSES:
        doors.box(STEEL, (HOUSE_RIGHT, 0.23, axis), (0.014, 0.2, 0.12), 0.0)
        doors.box(PAINT, (HOUSE_RIGHT + 0.05, 0.345, axis), (0.1, 0.014, 0.16), 0.0)
    swing = Shape("S3_1")
    for at in (0.12, 0.44):
        for side in (-1, 1):
            swing.rod(STEEL, (at, 0.06, 0.4 + side * 0.055), (at, 0.3, 0.4), 0.009, sides=5)
    swing.rod(STEEL, (0.1, 0.3, 0.4), (0.46, 0.3, 0.4), 0.011, sides=6)
    for at in (0.21, 0.35):
        swing.box(PAINT, (at, 0.13, 0.4), (0.07, 0.01, 0.035), 0.0)
        for side in (-1, 1):
            swing.rod(COPPER, (at + side * 0.03, 0.13, 0.4), (at + side * 0.03, 0.3, 0.4), 0.003, sides=4)
    yard = Shape("S3_2")
    yard.rod(PAINT, (0.42, 0.06, -0.34), (0.42, 0.24, -0.34), 0.075, sides=12)
    yard.rod(COPPER, (0.42, 0.1, -0.265), (0.42, 0.1, -0.24), 0.01, sides=6)
    yard.box(ORE, (0.43, 0.11, -0.07), (0.05, 0.012, 0.22), 0.0)
    for side in (-1, 1):
        yard.box(CONCRETE, (0.43, 0.082, -0.07 + side * 0.08), (0.04, 0.045, 0.02), 0.0)
    lights = Shape("S3_3")
    for axis in LONGHOUSES:
        lights.box(SIGNAL, (HOUSE_RIGHT + 0.095, 0.335, axis), (0.012, 0.012, 0.12), 0.0)
        for at in openings:
            lights.box(SIGNAL, (at, 0.318, axis + SPAN / 2 + 0.004), (0.06, 0.01, 0.01), 0.0)
    lights.rod(STEEL, (0.45, 0.06, 0.12), (0.45, 0.42, 0.12), 0.01, sides=6)
    lights.ball(SIGNAL, (0.45, 0.44, 0.12), 0.026)
    return [body, scaffold, base, walls, gables, passage, frame, roof, skylights, panes, doors, swing, yard, lights]


MODELS = [water_tower, school, turbine_hall, hospital, refuge]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    triangles, reach = 0, 0.0
    for shape in build():
        obj = shape.to_object()
        triangles += len(obj.data.polygons)
        reach = max([reach] + [max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices])
    name = build.__name__
    print(f"{name:12} {triangles:5} triangles, portée {reach:.3f}")
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    assert reach <= REACH, f"{name} dépasse de sa cellule : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
