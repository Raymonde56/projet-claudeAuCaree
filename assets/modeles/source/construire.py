"""Fabrique tous les modèles du jeu (assets/modeles/*.glb).

    pip install bpy==5.3.1
    python assets/modeles/source/construire.py [nom ...]

Chaque fichier contient « Body » et, si le bâtiment bouge, « Moving », dont l'origine est l'axe du mouvement.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from forme import (CLOTH, CONCRETE, COPPER, COVERALL, EMBER, ENAMEL, GLASS, HOOD, ORE, PAINT, RUBBER, SCARF, SHADOW,
                   SIGNAL, SKIN, SMOOTH_ANGLE, SODIUM, STEEL, Shape)
from humain import Human, shade, swing

OUT = Path(__file__).parent.parent
BUDGET = 2500  # triangles par bâtiment
FIGURE_BUDGET = 12500  # une silhouette humaine


def signal_strip(s, center, length, axis="x"):
    """Liseré de l'IA dans son cadre d'acier : le même sur toutes les machines."""
    along = (length, 0.03, 0.045) if axis == "x" else (0.045, 0.03, length)
    frame = (along[0] + 0.03, 0.06, along[2] + 0.03)
    s.box(STEEL, center, frame, 0.006)
    raised = (center[0], center[1] + 0.024, center[2])
    s.box(SIGNAL, raised, along, 0.004)


def chute(s, height=0.27):
    """Goulotte de sortie : montre de loin par où sortent les items."""
    s.box(STEEL, (0.42, height - 0.02, 0), (0.18, 0.025, 0.34), 0.005, tilt=-14)
    for z in (-0.17, 0.17):
        s.box(STEEL, (0.42, height + 0.015, z), (0.18, 0.09, 0.025), 0.005, tilt=-14)


def extractor():
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.04, 0), (0.88, 0.08, 0.86), 0.02)
    # Quatre jambes inclinées et leurs traverses : la silhouette du derrick.
    top = 1.02
    for x in (-1, 1):
        for z in (-1, 1):
            s.rod(STEEL, (-0.1 + x * 0.29, 0.08, z * 0.31), (-0.1 + x * 0.12, top, z * 0.12), 0.03, sides=6)
    for h, k in ((0.42, 0.24), (0.72, 0.18)):
        for z in (-1, 1):
            s.box(STEEL, (-0.1, h, z * k), (2 * k, 0.035, 0.03), 0.005)
        for x in (-1, 1):
            s.box(STEEL, (-0.1 + x * k * 0.96, h, 0), (0.03, 0.035, 2 * k), 0.005)
    s.box(PAINT, (-0.1, top + 0.05, 0), (0.36, 0.13, 0.34), 0.03)
    s.rod(STEEL, (-0.1, top + 0.1, 0), (-0.1, top + 0.17, 0), 0.09, sides=12)
    # Bac de tri peint, d'où part la goulotte.
    s.box(PAINT, (0.27, 0.22, 0), (0.26, 0.28, 0.5), 0.025)
    s.box(SHADOW, (0.27, 0.365, 0), (0.18, 0.012, 0.36), 0.0)
    s.ball(ORE, (0.24, 0.37, -0.06), 0.09, (1, 0.5, 1), rough=0.12)
    s.ball(ORE, (0.29, 0.37, 0.09), 0.08, (1, 0.5, 1), rough=0.12, seed=3)
    chute(s)
    s.ring(CONCRETE, (-0.1, 0.09, 0), 0.17, 0.035, sides=14)
    s.rod(SHADOW, (-0.1, 0.081, 0), (-0.1, 0.09, 0), 0.15, sides=14)
    s.pipe(COPPER, [(0.2, 0.3, -0.27), (0.02, 0.3, -0.27), (0.02, 1.05, -0.16)], 0.016, sides=6)
    signal_strip(s, (-0.1, top + 0.115, 0.14), 0.24)
    m = Shape("Moving")  # foret : tourne et plonge
    m.rod(STEEL, (0, 0.12, 0), (0, 0.98, 0), 0.045, sides=8)
    for i in range(7):
        a = i * 1.1
        m.box(STEEL, (math.cos(a) * 0.05, 0.2 + i * 0.075, math.sin(a) * 0.05), (0.14, 0.022, 0.07), 0.004,
              turn=-math.degrees(a), roll=18)
    m.box(PAINT, (0, 0.8, 0), (0.17, 0.14, 0.17), 0.02)
    return [(s, None), (m, (-0.1, 0, 0))]


def smelter():
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.04, 0), (0.88, 0.08, 0.86), 0.02)
    s.box(PAINT, (-0.03, 0.34, 0), (0.68, 0.52, 0.66), 0.045)
    s.box(STEEL, (-0.03, 0.62, 0), (0.74, 0.07, 0.72), 0.02)
    s.box(PAINT, (-0.03, 0.72, 0), (0.6, 0.15, 0.58), 0.03, top=(0.66, 0.66))
    for z in (-1, 1):  # cerclages
        s.box(STEEL, (-0.03, 0.34, z * 0.335), (0.72, 0.05, 0.03), 0.008)
        for x in (-0.3, 0.24):
            s.box(STEEL, (x, 0.34, z * 0.335), (0.05, 0.54, 0.035), 0.008)
        # Regards sur la braise : le four se lit de tous les côtés.
        s.box(STEEL, (-0.03, 0.27, z * 0.34), (0.3, 0.2, 0.05), 0.012)
        s.box(EMBER, (-0.03, 0.27, z * 0.362), (0.21, 0.11, 0.012), 0.0)
        for x in (-0.09, -0.03, 0.03):
            s.box(STEEL, (x, 0.27, z * 0.37), (0.014, 0.12, 0.014), 0.0)
    # Bouche de coulée vers la sortie.
    s.box(STEEL, (0.32, 0.31, 0), (0.07, 0.28, 0.42), 0.015)
    s.box(EMBER, (0.352, 0.31, 0), (0.012, 0.14, 0.3), 0.0)
    chute(s)
    # Cheminée, colliers et chapeau.
    s.rod(STEEL, (-0.2, 0.7, -0.14), (-0.2, 1.3, -0.14), 0.095, 0.08, sides=14)
    for h in (0.84, 1.08):
        s.ring(STEEL, (-0.2, h, -0.14), 0.092, 0.016, sides=14, tube_sides=5)
    s.rod(STEEL, (-0.2, 1.28, -0.14), (-0.2, 1.34, -0.14), 0.115, sides=14)
    s.rod(SHADOW, (-0.2, 1.335, -0.14), (-0.2, 1.342, -0.14), 0.08, sides=14)
    s.pipe(COPPER, [(0.12, 0.72, -0.2), (0.12, 0.92, -0.2), (-0.14, 0.92, -0.16)], 0.022, sides=6)
    signal_strip(s, (0.29, 0.655, 0), 0.42, "z")
    m = Shape("Moving")  # soufflet : monte et descend
    m.rod(STEEL, (0, -0.1, 0), (0, 0.12, 0), 0.03, sides=8)
    m.rod(PAINT, (0, 0.08, 0), (0, 0.15, 0), 0.11, 0.095, sides=14)
    m.rod(STEEL, (0, 0.145, 0), (0, 0.17, 0), 0.05, sides=8)
    return [(s, None), (m, (0.0, 0.78, 0.12))]


def generator():
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.04, 0), (0.9, 0.08, 0.72), 0.02)
    for x in (-0.24, 0.12):
        s.box(STEEL, (x, 0.13, 0), (0.07, 0.12, 0.5), 0.012)
    # Dynamo : bobinage de cuivre entre deux flasques.
    s.rod(COPPER, (-0.24, 0.38, 0), (0.12, 0.38, 0), 0.22, sides=18)
    for i in range(5):
        s.ring(COPPER, (-0.18 + i * 0.06, 0.38, 0), 0.22, 0.02, "X", sides=18, tube_sides=5)
    for x in (-0.26, 0.14):
        s.rod(PAINT, (x - 0.035, 0.38, 0), (x + 0.035, 0.38, 0), 0.275, sides=18)
    s.box(PAINT, (0.3, 0.3, 0), (0.24, 0.42, 0.5), 0.03)
    s.box(STEEL, (0.3, 0.52, 0), (0.27, 0.04, 0.53), 0.01)
    for z in (-0.15, -0.05, 0.05, 0.15):
        s.box(SHADOW, (0.42, 0.33, z), (0.012, 0.22, 0.05), 0.0)
    s.pipe(STEEL, [(0.3, 0.52, -0.16), (0.3, 0.86, -0.16), (0.38, 0.92, -0.16)], 0.04, sides=8)
    s.box(STEEL, (-0.06, 0.63, 0), (0.42, 0.05, 0.16), 0.012)
    signal_strip(s, (-0.06, 0.66, 0), 0.32)
    m = Shape("Moving")  # volant, sur l'axe X
    m.rod(STEEL, (-0.05, 0, 0), (0.1, 0, 0), 0.04, sides=8)
    m.ring(STEEL, (0, 0, 0), 0.21, 0.03, "X", sides=18)
    for i in range(3):
        a = math.pi * i / 3
        dy, dz = math.sin(a) * 0.2, math.cos(a) * 0.2
        m.rod(STEEL, (0, -dy, -dz), (0, dy, dz), 0.018, sides=6)
    return [(s, None), (m, (-0.37, 0.38, 0))]


def relay():
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.06, 0), (0.46, 0.12, 0.46), 0.03, top=(0.86, 0.86))
    for x in (-1, 1):
        for z in (-1, 1):
            s.rod(STEEL, (x * 0.13, 0.1, z * 0.13), (x * 0.045, 0.86, z * 0.045), 0.018, sides=5)
    for h, k in ((0.32, 0.105), (0.55, 0.08)):
        for side in (-1, 1):
            s.box(STEEL, (0, h, side * k), (2 * k, 0.022, 0.018), 0.0)
            s.box(STEEL, (side * k, h, 0), (0.018, 0.022, 2 * k), 0.0)
    # Isolateurs à la hauteur des câbles (0,75 m).
    for x, z in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        s.rod(STEEL, (0, 0.75, 0), (x * 0.2, 0.75, z * 0.2), 0.014, sides=6)
        for k in (0.11, 0.15, 0.19):
            s.rod(COPPER, (x * k, 0.75, z * k), (x * (k + 0.022), 0.75, z * (k + 0.022)), 0.045, sides=8)
    s.box(PAINT, (0, 0.89, 0), (0.17, 0.08, 0.17), 0.015)
    s.rod(SIGNAL, (0, 0.93, 0), (0, 0.985, 0), 0.05, 0.04, sides=10)
    s.rod(STEEL, (0, 0.985, 0), (0, 1.0, 0), 0.065, sides=10)
    s.box(PAINT, (0.0, 0.24, 0.14), (0.16, 0.2, 0.09), 0.012)
    return [(s, None)]


def floodlight():
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.06, 0), (0.42, 0.12, 0.42), 0.03, top=(0.86, 0.86))
    s.rod(STEEL, (0, 0.1, 0), (0, 1.36, 0), 0.05, 0.035, sides=10)
    s.box(PAINT, (0, 0.3, 0.06), (0.15, 0.24, 0.1), 0.012)
    s.box(STEEL, (0, 1.33, 0), (0.08, 0.06, 0.62), 0.012)
    for side in (-1, 1):
        s.box(PAINT, (0, 1.36, side * 0.24), (0.34, 0.16, 0.2), 0.03, roll=side * 32)
        s.box(SIGNAL, (0, 1.29, side * 0.283), (0.27, 0.02, 0.13), 0.0, roll=side * 32)
        s.box(SIGNAL, (0, 1.452, side * 0.19), (0.2, 0.012, 0.03), 0.0, roll=side * 32)
    s.pipe(COPPER, [(0.05, 0.4, 0.05), (0.06, 1.28, 0.03)], 0.012, sides=5)
    return [(s, None)]


def cabinet(s):
    """Armoire commune au compteur et à la minuterie."""
    s.box(CONCRETE, (0, 0.03, 0), (0.62, 0.06, 0.62), 0.015)
    s.box(PAINT, (0, 0.23, 0), (0.5, 0.36, 0.5), 0.03)
    s.box(STEEL, (0, 0.42, 0), (0.54, 0.04, 0.54), 0.012)


def counter():
    s = Shape("Body")
    cabinet(s)
    # Œil tourné vers le convoyeur surveillé.
    s.rod(STEEL, (0.22, 0.27, 0), (0.36, 0.27, 0), 0.12, 0.14, sides=14)
    s.rod(GLASS, (0.355, 0.27, 0), (0.368, 0.27, 0), 0.115, sides=14)
    s.rod(SIGNAL, (0.366, 0.27, 0), (0.374, 0.27, 0), 0.045, sides=10)
    s.box(STEEL, (-0.03, 0.47, 0), (0.24, 0.08, 0.4), 0.015)
    for z in (-0.12, 0.0, 0.12):  # rouleaux de chiffres
        s.rod(ENAMEL, (-0.03, 0.49, z - 0.045), (-0.03, 0.49, z + 0.045), 0.05, sides=10)
    signal_strip(s, (0.16, 0.44, 0), 0.36, "z")
    return [(s, None)]


def timer():
    s = Shape("Body")
    cabinet(s)
    s.rod(STEEL, (0, 0.43, 0), (0, 0.48, 0), 0.23, 0.215, sides=20)
    s.rod(ENAMEL, (0, 0.475, 0), (0, 0.486, 0), 0.19, sides=20)
    for i in range(12):
        a = math.pi * i / 6
        s.box(SHADOW, (math.cos(a) * 0.155, 0.488, math.sin(a) * 0.155), (0.05 if i % 3 == 0 else 0.028, 0.006, 0.014),
              0.0, turn=-math.degrees(a))
    signal_strip(s, (0.0, 0.3, 0.255), 0.3)
    m = Shape("Moving")  # aiguille
    m.box(SHADOW, (0.06, 0, 0), (0.18, 0.012, 0.022), 0.0)
    m.rod(COPPER, (0, -0.01, 0), (0, 0.014, 0), 0.03, sides=10)
    return [(s, None), (m, (0, 0.5, 0))]


def gate():
    """Portique au-dessus du tapis, que dessine la vue des convoyeurs. Pieds aux coins : les quatre côtés restent
    libres, puisqu'une porte peut dévier vers sa droite."""
    s = Shape("Body")
    for x in (-1, 1):
        for z in (-1, 1):
            s.box(CONCRETE, (x * 0.45, 0.04, z * 0.45), (0.1, 0.08, 0.1), 0.012)
            s.box(STEEL, (x * 0.45, 0.24, z * 0.45), (0.05, 0.36, 0.05), 0.008)
    for z in (-1, 1):
        s.box(PAINT, (0, 0.44, z * 0.45), (0.96, 0.07, 0.08), 0.012)
        s.box(SIGNAL, (0, 0.478, z * 0.45), (0.4, 0.014, 0.03), 0.0)
    return [(s, None)]


def delivery():
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.05, 0), (0.98, 0.1, 0.98), 0.02)
    s.box(STEEL, (0, 0.11, 0), (0.9, 0.03, 0.9), 0.008)
    # Caisse ouverte, déjà à moitié pleine de plaques.
    for x in (-1, 1):
        s.box(PAINT, (x * 0.29, 0.27, 0), (0.05, 0.3, 0.62), 0.012)
    for z in (-1, 1):
        s.box(PAINT, (0, 0.27, z * 0.29), (0.62, 0.3, 0.05), 0.012)
    s.box(SHADOW, (0, 0.2, 0), (0.54, 0.12, 0.54), 0.0)
    for i, (x, z, t) in enumerate(((-0.12, -0.1, 8), (0.13, -0.12, -12), (-0.1, 0.13, -5), (0.12, 0.12, 14), (0, 0, 40))):
        s.box(STEEL, (x, 0.285 + 0.012 * i, z), (0.26, 0.035, 0.21), 0.008, turn=t)
    # Montants de levage.
    for x in (-1, 1):
        for z in (-1, 1):
            s.box(STEEL, (x * 0.42, 0.42, z * 0.42), (0.06, 0.62, 0.06), 0.01)
    for z in (-1, 1):
        s.box(STEEL, (0, 0.74, z * 0.42), (0.92, 0.06, 0.07), 0.01)
        signal_strip(s, (0, 0.775, z * 0.42), 0.6)
    m = Shape("Moving")  # palan, le long de X
    m.box(PAINT, (0, 0.03, 0), (0.18, 0.09, 0.2), 0.02)
    m.box(STEEL, (0, 0.0, 0), (0.08, 0.05, 0.86), 0.01)
    m.rod(COPPER, (0, 0.0, 0), (0, -0.22, 0), 0.012, sides=6)
    m.rod(STEEL, (0, -0.2, 0), (0, -0.24, 0), 0.06, sides=10)
    return [(s, None), (m, (0, 0.79, 0))]


def core():
    """Le noyau : la seule forme blanche et nette de l'usine morte."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.05, 0), (0.98, 0.1, 0.98), 0.02)
    s.box(STEEL, (0, 0.15, 0), (0.8, 0.1, 0.8), 0.03, top=(0.86, 0.86))
    for h in (0.24, 0.3, 0.36):
        s.ring(COPPER, (0, h, 0), 0.31, 0.026, sides=20)
    for x in (-1, 1):  # quatre blocs d'émail séparés par des fentes de lumière
        for z in (-1, 1):
            s.box(ENAMEL, (x * 0.125, 0.85, z * 0.125), (0.21, 1.2, 0.21), 0.022, top=(0.86, 0.86))
            s.box(STEEL, (x * 0.36, 0.34, z * 0.36), (0.09, 0.34, 0.09), 0.015)
    s.box(SIGNAL, (0, 0.82, 0), (0.17, 1.14, 0.17), 0.0)
    s.box(STEEL, (0, 0.62, 0), (0.5, 0.035, 0.5), 0.008)
    s.box(STEEL, (0, 1.12, 0), (0.465, 0.03, 0.465), 0.008)
    s.pipe(COPPER, [(0.31, 0.3, 0), (0.42, 0.3, 0), (0.42, 0.1, 0)], 0.03, sides=6)
    s.pipe(COPPER, [(-0.31, 0.3, 0), (-0.42, 0.3, 0), (-0.42, 0.1, 0)], 0.03, sides=6)
    m = Shape("Moving")  # anneau : tourne lentement autour du noyau
    m.ring(STEEL, (0, 0, 0), 0.36, 0.022, sides=28)
    for i in range(3):
        a = 2 * math.pi * i / 3
        m.box(ENAMEL, (math.cos(a) * 0.36, 0, math.sin(a) * 0.36), (0.07, 0.09, 0.16), 0.012, turn=-math.degrees(a))
        m.box(SIGNAL, (math.cos(a) * 0.36, 0.047, math.sin(a) * 0.36), (0.02, 0.008, 0.1), 0.0, turn=-math.degrees(a))
    return [(s, None), (m, (0, 0.87, 0))]


# --- Personnages : le corps est animé par visuels/personnages/ ---

# Même ordre que FigureRig.Part. Le personnage regarde vers +X, sa droite est vers +Z.
(PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TOOL_A,
 TOOL_B, TOOL_C) = range(16)
SIDES = ((-1, ARM_L, FOREARM_L, THIGH_L, SHIN_L, FOOT_L), (1, ARM_R, FOREARM_R, THIGH_R, SHIN_R, FOOT_R))
# Écarts des membres, comme dans FigureRig.JOINTS.
SHOULDER, HIP = 0.072, 0.036
# Articulations des outils : levier et pupitre dans FigureRig.JOINTS, le reste est tenu en main.
# Mains, mêmes mesures que FigureRig : poignet, base des doigts, première phalange, pouce (vers le pouce, les doigts, la paume).
HANDS = {-1: range(16, 21), 1: range(21, 26)}
KNUCKLE, KNUCKLE_N, FINGER = 0.034, 0.002, 0.028
THUMB_AT, THUMB_WAY, THUMB = (0.013, 0.0078, 0.004), Vector((0.62, 0.75, 0.2)).normalized(), 0.024
TOOL_A_AT = (0.22, 0.16)
TOOL_B_AT = (0.22, 0.0)
# Rayon de tout ce qu'une main tient.
GRIP = 0.009
SKIN_ANGLE = math.radians(48)


def dressed(suit="suit"):
    """Ce qu'il faut pour habiller un personnage : le corps libre posé sur notre squelette."""
    global _human
    if _human is None:
        _human = Human()
    return _human


_human = None
BOOT_TOP = 0.092
LEGS = {THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R}


def body(s, jacket, trousers, boots, hand, hair, waist=0.332, stripes=None):
    """Tête, mains, combinaison et chaussures montantes. `stripes(centre, membre)` : matière d'une bande, ou None."""
    human = dressed()
    is_hand = lambda k: k in HANDS[-1] or k in HANDS[1]

    def cloth(c, k):
        if stripes and (band := stripes(c, k)) is not None:
            return band
        return trousers if c[1] < waist and (k in LEGS or k == PELVIS or k == TORSO) else jacket

    def collar(point):  # le col tient aux épaules : la tête tourne dedans sans le tirer
        return TORSO if point[1] > 0.478 and abs(point[2]) < 0.036 else None

    trunk = {PELVIS, TORSO, *LEGS}
    cuts = [((0, waist, 0), (0, 1, 0), trunk), ((0, BOOT_TOP - 0.004, 0), (0, 1, 0), LEGS)]
    if stripes:
        cuts += [((0, y, 0), (0, 1, 0), CHEST) for y in BAND]
        cuts += [((0, 0, side * z), (0, 0, 1), CHEST) for side in (-1, 1) for z in (*STRAP, VEST_SIDE)]
    human.wear(s, "suit", 5600, lambda c, k: None if k in LEGS and c[1] < BOOT_TOP - 0.004 else cloth(c, k), cuts=cuts, stiff=collar)
    human.wear(s, "shoes", 900, lambda c, k: boots, grow=0.0035)
    for side, _, _, _, shin, foot in SIDES:  # tige de la chaussure, le pantalon rentré dedans
        z = side * HIP
        s.part = shin
        s.loft(boots, [(BOOT_TOP - 0.006, 0.000, z, 0.024, 0.022), (BOOT_TOP, 0.000, z, 0.0275, 0.0255), (BOOT_TOP - 0.004, 0.000, z, 0.0295, 0.0275),
                       (0.076, 0.000, z, 0.0265, 0.0245), (0.055, 0.001, z, 0.0245, 0.0225, 0.1), (0.040, 0.004, z, 0.0265, 0.0225, 0.5),
                       (0.026, 0.006, z, 0.0265, 0.0205, 1)], foot, sides=14)
    human.wear(s, "body", 1500, lambda c, k: hands_and_head(c, hair), keep=lambda c, k: k == HEAD or (k == TORSO and c[1] > 0.462 and abs(c[2]) < NECK_WIDTH + max(0.0, c[1] - 0.485) and (c[0] > 0.012 or c[1] > 0.495)),
               cuts=[((HAIR_BACK, 0, 0), (1, 0, 0), {HEAD}), ((0, HAIR_LOW, 0), (0, 1, 0), {HEAD})])
    human.wear(s, "body", 1500, lambda c, k: hand, keep=lambda c, k: is_hand(k) or (k in (FOREARM_L, FOREARM_R) and abs(c[2]) > 0.17))
    human.wear(s, "eyes", 80, lambda c, k: SHADOW)
    brows(s, HOOD)


HAIR_BACK, HAIR_LOW = 0.004, 0.545
NECK_WIDTH = 0.016  # au-delà, la peau est sous le vêtement et le traverserait dans les gestes
CHEST = {TORSO, ARM_L, ARM_R}
BAND, STRAP = (0.398, 0.420), (0.046, 0.059)
VEST_SIDE = 0.074


def hands_and_head(c, hair):
    return hair if hair is not None and c[0] < HAIR_BACK and c[1] > HAIR_LOW else SKIN


def gauntlets(s, material):
    """Manchettes des gants, par-dessus la manche."""
    for side, _, forearm, *_ in SIDES:
        z = side * SHOULDER
        s.part = forearm
        s.loft(material, [(0.303, 0, z, 0.0215, 0.0195), (0.302, 0, z, 0.0250, 0.0230), (0.288, 0, z, 0.0225, 0.0205),
                          (0.276, 0, z, 0.0180, 0.0155, 0.4), (0.268, 0, z, 0.0165, 0.0125, 0.9)], HANDS[side][0], sides=16, matrix=swing(side))


def helmet(s, shell, band):
    """Casque de chantier : calotte, nervure, visière à l'avant."""
    s.part = HEAD
    seat = Matrix.Translation((0.020, -0.013, 0)) @ Matrix.Diagonal((1.0, 1.0, 0.93, 1.0))
    s.loft(shell, [(0.592, 0.004, 0, 0.055, 0.051), (0.595, 0.004, 0, 0.059, 0.055), (0.5985, 0.003, 0, 0.058, 0.054),
                   (0.602, -0.002, 0, 0.051, 0.049), (0.617, -0.002, 0, 0.0495, 0.0475), (0.634, -0.003, 0, 0.042, 0.040),
                   (0.646, -0.004, 0, 0.028, 0.026), (0.650, -0.004, 0, 0.012, 0.011)], sides=22, matrix=seat)
    s.loft(shell, [(0.5905, 0.044, 0, 0.034, 0.036), (0.5965, 0.042, 0, 0.034, 0.038), (0.601, 0.036, 0, 0.022, 0.032)], sides=18, matrix=seat)
    s.box(shell, (0.016, 0.6345, 0), (0.066, 0.010, 0.014), 0.004)
    s.loft(band, [(0.6035, -0.002, 0, 0.0520, 0.0500), (0.6095, -0.002, 0, 0.0520, 0.0500)], sides=22, matrix=seat)


def brows(s, material):
    """Sourcils, posés sur l'arcade du visage."""
    face = dressed().surface("body")
    s.part = HEAD
    for side in (-1, 1):
        way = []
        for z, y in ((0.0055, 0.5755), (0.012, 0.5785), (0.019, 0.5785), (0.0245, 0.5755)):
            hit = face.ray_cast(Vector((0.2, y, side * z)), Vector((-1, 0, 0)))[0]
            way.append(hit + Vector((0.0004, 0, 0)))
        s.tube(material, way, [0.0014, 0.0021, 0.0019, 0.0009], sides=6)


def worker():
    """Ouvrier : casque et bandes jaune sodium, veste de toile, gants de cuir."""
    s = Shape("Body", skinned=True)

    def stripes(c, k):
        if k not in CHEST or abs(c[2]) > VEST_SIDE:
            return None
        belt = BAND[0] < c[1] < BAND[1]
        strap = STRAP[0] < abs(c[2]) < STRAP[1] and c[1] > BAND[1]
        return SODIUM if belt or strap else None

    body(s, CLOTH, HOOD, RUBBER, SCARF, HOOD, stripes=stripes)
    gauntlets(s, SCARF)
    helmet(s, SODIUM, SHADOW)
    return [(s, None)]


def console():
    """Pupitre de commande d'une machine : l'ouvrier, puis le robot, actionne le même levier."""
    s = Shape("Body", skinned=True)
    s.part = TOOL_B
    x = TOOL_B_AT[0]
    s.box(CONCRETE, (x, 0.012, 0), (0.105, 0.024, 0.15), 0.004)
    s.box(PAINT, (x, 0.085, 0), (0.078, 0.13, 0.122), 0.010)
    s.box(STEEL, (x, 0.153, 0), (0.090, 0.012, 0.134), 0.004)
    s.box(SHADOW, (x, 0.1595, 0), (0.072, 0.003, 0.018), 0.0)  # rainure du levier
    s.box(STEEL, (x - 0.040, 0.095, 0), (0.006, 0.070, 0.086), 0.003)
    for z in (-0.026, 0.026):
        s.rod(ENAMEL, (x - 0.041, 0.108, z), (x - 0.046, 0.108, z), 0.016, sides=12)
        s.box(SHADOW, (x - 0.0465, 0.112, z), (0.002, 0.012, 0.003), 0.0, roll=30)
    s.box(COPPER, (x + 0.043, 0.05, 0.035), (0.012, 0.09, 0.012), 0.003)
    for z in (-0.045, 0.045):
        s.rod(COPPER, (x + 0.012, 0.156, z), (x + 0.012, 0.168, z), 0.010, sides=8)
    s.part = TOOL_A
    x, y = TOOL_A_AT
    s.rod(STEEL, (x, y - 0.012, 0), (x, y + 0.2, 0), 0.0095, 0.0075, sides=8)
    s.rod(RUBBER, (x, y + 0.2, -0.066), (x, y + 0.2, 0.066), GRIP, sides=10)
    for z in (-0.068, 0.068):
        s.rod(SODIUM, (x, y + 0.2, z - 0.004), (x, y + 0.2, z + 0.004), 0.0135, sides=8)
    s.rod(STEEL, (x, y, -0.014), (x, y, 0.014), 0.018, sides=10)
    return [(s, None)]


def technician():
    """Technicien : combinaison claire, casque blanc, badge, sacoche à outils. Un visiteur officiel."""
    s = Shape("Body", skinned=True)
    body(s, COVERALL, COVERALL, RUBBER, SKIN, CLOTH)
    s.part = TORSO
    s.box(CLOTH, (0.0585, 0.43, -0.034), (0.008, 0.030, 0.028), 0.003)
    s.box(SCARF, (0.0590, 0.434, 0.036), (0.006, 0.026, 0.020), 0.002)
    s.box(ENAMEL, (0.0618, 0.431, 0.036), (0.003, 0.010, 0.014), 0.0)
    s.part = PELVIS
    s.box(STEEL, (0.0555, 0.344, 0), (0.006, 0.014, 0.018), 0.002)
    s.box(RUBBER, (0.004, 0.316, -0.080), (0.046, 0.044, 0.018), 0.005)
    s.rod(SODIUM, (0.012, 0.330, -0.082), (0.012, 0.352, -0.082), 0.006, sides=6)
    helmet(s, ENAMEL, RUBBER)
    s.part = TOOL_A  # sacoche, tenue par la poignée
    x, y = TOOL_A_AT
    s.box(RUBBER, (x, y - 0.078, 0), (0.140, 0.086, 0.052), 0.012, top=(0.9, 0.8))
    s.box(COPPER, (x, y - 0.052, 0), (0.136, 0.008, 0.050), 0.002)
    for side in (-1, 1):
        s.box(COPPER, (x + side * 0.036, y - 0.06, 0.0255), (0.012, 0.022, 0.006), 0.002)
        s.rod(RUBBER, (x + side * 0.034, y - 0.036, 0), (x + side * 0.026, y - 0.002, 0), 0.0045, sides=6)
    s.rod(RUBBER, (x - 0.028, y, 0), (x + 0.028, y, 0), GRIP, sides=8)
    s.part = TOOL_B  # tournevis
    x, y = TOOL_B_AT
    s.rod(SODIUM, (x, y - 0.026, 0), (x, y + 0.028, 0), GRIP, sides=8)
    s.rod(STEEL, (x, y + 0.028, 0), (x, y + 0.105, 0), 0.0042, sides=6)
    return [(s, None)]


# Lame de la pince, fermée, depuis le pivot : dos puis tranchant, en (vers l'avant, vers le côté).
JAW_BACK = [(-0.020, 0.002), (-0.012, 0.019), (0.004, 0.030), (0.022, 0.0405), (0.041, 0.0450), (0.060, 0.0410), (0.075, 0.0300), (0.085, 0.0150), (0.089, -0.001)]
JAW_EDGE = [(-0.012, -0.004), (-0.002, -0.004), (0.010, 0.000), (0.022, 0.0100), (0.036, 0.0165), (0.050, 0.0160), (0.062, 0.0105), (0.072, 0.002), (0.080, -0.005)]
# Manche, depuis le pivot : du côté opposé à sa lame.
HANDLE = [(0.004, -0.004), (-0.022, -0.014), (-0.045, -0.0215), (-0.075, -0.0265), (-0.110, -0.0290), (-0.200, -0.0320)]


def cutter(s):
    """Coupe-câble : deux longs manches croisés sur un pivot, deux lames courbes. Chaque moitié est d'un seul membre."""
    x, y, _ = 0.22, 0.32, 0.0
    for part, side in ((TOOL_A, 1), (TOOL_C, -1)):
        s.part = part
        layer = x + side * 0.0045  # les lames glissent l'une contre l'autre
        s.blade(STEEL, ENAMEL, [(v, side * w) for v, w in JAW_BACK], [(v, side * w) for v, w in JAW_EDGE], 0.0088, (layer, y, 0))
        way = [(layer if i < 2 else x, y + v, side * w) for i, (v, w) in enumerate(HANDLE)]
        s.tube(STEEL, way, [0.0100, 0.0088, 0.0074, 0.0068, 0.0066, 0.0066], sides=10)
        spot = lambda t: tuple(Vector(way[4]).lerp(Vector(way[5]), t))
        s.tube(SCARF, [spot(t) for t in (0.0, 0.03, 0.10, 0.90, 0.97, 1.04)], [0.0085, 0.0112, GRIP, GRIP, 0.0112, 0.0075], sides=10)
        s.rod(STEEL, (x + side * 0.008, y, 0), (x + side * 0.0115, y, 0), 0.0135, sides=16)
        s.rod(SHADOW, (x + side * 0.0115, y, 0), (x + side * 0.0155, y, 0), 0.0075, sides=6)


def saboteur():
    """Habitant en colère : capuche sombre et foulard rouille. Pince à long manche ou masse selon sa cible."""
    s = Shape("Body", skinned=True)
    body(s, HOOD, CLOTH, RUBBER, SKIN, None)
    # Capuche : coque épaisse, ouverte sur le visage.
    s.part = HEAD
    rings = [(0.490, 0.010, 0, 0.042, 0.046), (0.507, 0.010, 0, 0.051, 0.052), (0.530, 0.012, 0, 0.056, 0.054),
             (0.557, 0.014, 0, 0.058, 0.054), (0.582, 0.014, 0, 0.057, 0.052), (0.604, 0.010, 0, 0.050, 0.045),
             (0.622, 0.002, 0, 0.035, 0.030), (0.630, -0.008, 0, 0.014, 0.012)]
    s.shell(HOOD, rings, 0.007, lambda i, k: 1 <= i <= 3 and k in (0, 1, 2, 3, 20, 21, 22, 23), sides=24)
    # Foulard remonté sur le nez, noué dans la nuque.
    s.loft(SCARF, [(0.498, 0.022, 0, 0.034, 0.034), (0.510, 0.0245, 0, 0.0445, 0.0375), (0.528, 0.0275, 0, 0.0440, 0.0370),
                   (0.544, 0.0290, 0, 0.0475, 0.0385), (0.5505, 0.0290, 0, 0.0465, 0.0380)], sides=20)
    s.part = TORSO
    s.loft(SCARF, [(0.480, 0.006, 0, 0.042, 0.050), (0.485, 0.006, 0, 0.050, 0.057), (0.494, 0.007, 0, 0.051, 0.054),
                   (0.503, 0.009, 0, 0.046, 0.046), (0.507, 0.010, 0, 0.040, 0.040)], sides=20)
    # Pointe du foulard, à plat dans le dos.
    back = dressed().surface("suit")
    fall = []
    for y, wide in ((0.432, 0.002), (0.440, 0.010), (0.455, 0.024), (0.470, 0.037), (0.486, 0.046)):
        hit = back.ray_cast(Vector((-0.2, y, 0.004)), Vector((1, 0, 0)))[0]
        fall.append((y, hit.x + 0.001, 0, 0.0045, wide))
    s.loft(SCARF, fall, sides=12)
    cutter(s)
    s.part = TOOL_B  # masse, tenue par le manche
    x, y = TOOL_B_AT
    s.rod(COPPER, (x, y - 0.115, 0), (x, y + 0.2, 0), GRIP, sides=8)
    s.rod(SCARF, (x, y - 0.123, 0), (x, y - 0.115, 0), 0.0115, sides=8)
    s.box(STEEL, (x, y + 0.2, 0), (0.120, 0.052, 0.052), 0.010)
    for end in (-1, 1):
        s.box(STEEL, (x + end * 0.056, y + 0.2, 0), (0.016, 0.060, 0.060), 0.006)
    return [(s, None)]


# Membres du robot, comme FigureRig.RobotPart.
BASE, TURRET, UPPER, FORE, CLAW = range(5)


def robot():
    """Le remplaçant : un bras d'émail blanc, sans visage. Il prend la place et le levier de l'ouvrier."""
    s = Shape("Body", skinned=True)
    s.part = BASE
    s.rod(STEEL, (0, 0, 0), (0, 0.022, 0), 0.082, 0.080, sides=20)
    s.rod(ENAMEL, (0, 0.022, 0), (0, 0.055, 0), 0.074, 0.064, sides=20)
    for i in range(6):
        a = math.pi * (i + 0.5) / 3
        s.rod(SHADOW, (math.cos(a) * 0.072, 0.02, math.sin(a) * 0.072), (math.cos(a) * 0.072, 0.027, math.sin(a) * 0.072),
              0.006, sides=6)
    s.part = TURRET
    s.rod(SHADOW, (0, 0.055, 0), (0, 0.062, 0), 0.056, sides=20)
    s.rod(ENAMEL, (0, 0.062, 0), (0, 0.128, 0), 0.062, 0.052, sides=20)
    s.rod(SIGNAL, (0, 0.092, 0), (0, 0.102, 0), 0.0592, 0.0578, sides=20)
    for z in (-1, 1):
        s.box(ENAMEL, (0, 0.158, z * 0.042), (0.066, 0.094, 0.016), 0.012, top=(0.8, 1))
        s.rod(STEEL, (0, 0.18, z * 0.048), (0, 0.18, z * 0.056), 0.020, sides=14)
    s.part = UPPER  # de (0, 0.18) à (-0.05, 0.4)
    s.rod(STEEL, (0, 0.18, -0.034), (0, 0.18, 0.034), 0.031, sides=16)
    along = Matrix.Translation((0, 0.18, 0)) @ Matrix.Rotation(math.atan2(0.05, 0.22), 4, "Z")
    s.loft(ENAMEL, [(0.012, 0, 0, 0.022, 0.024), (0.022, 0, 0, 0.031, 0.029), (0.07, 0, 0, 0.032, 0.029),
                    (0.16, 0, 0, 0.026, 0.024), (0.205, 0, 0, 0.026, 0.024), (0.214, 0, 0, 0.018, 0.018)], sides=14, square=3.2, matrix=along)
    s.box(SIGNAL, (-0.0555, 0.292, 0), (0.005, 0.10, 0.010), 0.0, tilt=14.5)
    s.pipe(RUBBER, [(-0.026, 0.215, 0.027), (-0.058, 0.30, 0.031), (-0.066, 0.37, 0.026)], 0.0065, sides=6)
    s.part = FORE  # de (-0.05, 0.4) à (0.16, 0.42)
    s.rod(STEEL, (-0.05, 0.4, -0.036), (-0.05, 0.4, 0.036), 0.033, sides=16)
    s.rod(SIGNAL, (-0.05, 0.4, -0.039), (-0.05, 0.4, 0.039), 0.013, sides=12)
    along = Matrix.Translation((-0.05, 0.4, 0)) @ Matrix.Rotation(math.atan2(0.02, 0.21) - math.pi / 2, 4, "Z")
    s.loft(ENAMEL, [(-0.03, 0, 0, 0.022, 0.022), (-0.022, 0, 0, 0.030, 0.027), (0.04, 0, 0, 0.029, 0.026),
                    (0.13, 0, 0, 0.021, 0.020), (0.186, 0, 0, 0.019, 0.019), (0.192, 0, 0, 0.012, 0.012)], sides=14, square=3.0, matrix=along)
    s.part = CLAW
    s.rod(STEEL, (0.16, 0.42, -0.026), (0.16, 0.42, 0.026), 0.021, sides=14)
    s.rod(ENAMEL, (0.16, 0.41, 0), (0.16, 0.385, 0), 0.017, 0.022, sides=12)
    s.box(STEEL, (0.16, 0.378, 0), (0.030, 0.014, 0.084), 0.004)
    for x in (-1, 1):  # deux mors, de part et d'autre de la barre du levier
        for z in (-0.030, 0.030):
            s.box(RUBBER, (0.16 + x * 0.0165, 0.352, z), (0.009, 0.048, 0.016), 0.003)
    return [(s, None)]


def deposit():
    s = Shape("Body")
    for i, (x, z, r) in enumerate(((-0.24, -0.2, 0.2), (0.2, -0.27, 0.16), (0.28, 0.16, 0.19), (-0.12, 0.27, 0.17),
                                   (-0.38, 0.12, 0.1), (0.04, 0.02, 0.13), (0.4, -0.08, 0.08), (0.12, 0.4, 0.07))):
        s.ball(ORE, (x, 0.0, z), r, (1.15, 0.5, 1.0), detail=2 if r > 0.12 else 1, rough=0.09, seed=i)
    return [(s, None)]


def metal():
    s = Shape("Body")
    s.ball(ORE, (0, 0.085, 0), 0.115, (1.15, 0.8, 0.95), detail=1, rough=0.1)
    s.ball(ORE, (0.06, 0.05, 0.05), 0.07, (1, 0.8, 1), detail=1, rough=0.12, seed=2)
    return [(s, None)]


def plate():
    s = Shape("Body")
    s.box(STEEL, (0, 0.025, 0), (0.3, 0.05, 0.24), 0.012)
    s.box(STEEL, (0, 0.054, 0), (0.2, 0.012, 0.14), 0.005)
    return [(s, None)]


FIGURES = {"worker", "technician", "saboteur"}
FACETED = {"deposit", "metal"}
MODELS = [extractor, smelter, generator, relay, floodlight, counter, timer, gate, delivery, core, worker, technician,
          saboteur, robot, console, deposit, metal, plate]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    triangles = 0
    for shape, pivot in build():
        if build.__name__ in FIGURES:
            shade(shape)
        obj = shape.to_object(build.__name__ in FACETED, SKIN_ANGLE if build.__name__ in FIGURES else SMOOTH_ANGLE)
        if pivot:
            obj.location = (pivot[0], -pivot[2], pivot[1])
        triangles += len(obj.data.polygons)
    budget = FIGURE_BUDGET if build.__name__ in FIGURES else BUDGET
    assert triangles <= budget, f"{build.__name__} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{build.__name__}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{build.__name__:12} {triangles:5} triangles")


for model in MODELS:
    if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
        export(model)
