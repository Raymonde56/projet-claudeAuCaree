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

OUT = Path(__file__).parent.parent
BUDGET = 2500  # triangles par bâtiment
FIGURE_BUDGET = 6000  # une silhouette humaine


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
WRIST = 0.275
KNUCKLE, KNUCKLE_N, FINGER = 0.034, 0.002, 0.028
THUMB_AT, THUMB_WAY, THUMB = (0.013, 0.0078, 0.004), Vector((0.62, 0.75, 0.2)).normalized(), 0.024
TOOL_A_AT = (0.22, 0.16)
TOOL_B_AT = (0.22, 0.0)
# Rayon de tout ce qu'une main tient.
GRIP = 0.009
SKIN_ANGLE = math.radians(48)


def legs(s, trousers, boots, girth=1.0, sole=SHADOW):
    """Bassin, jambes et chaussures montantes."""
    s.part = PELVIS
    s.loft(trousers, [(0.258, 0, 0, 0.022, 0.034), (0.272, 0, 0, 0.040 * girth, 0.058 * girth),
                      (0.302, 0, 0, 0.050 * girth, 0.068 * girth), (0.335, 0, 0, 0.049 * girth, 0.066 * girth, 0.5),
                      (0.352, 0, 0, 0.044, 0.06, 1.0)], TORSO, square=2.5)
    for side, _, _, thigh, shin, foot in SIDES:
        z = side * HIP
        s.part = thigh
        s.loft(trousers, [(0.315, 0, z * 0.95, 0.032, 0.026), (0.29, 0, z, 0.041 * girth, 0.034 * girth),
                          (0.24, 0.001, z, 0.038 * girth, 0.033 * girth), (0.195, 0.002, z, 0.032, 0.029, 0.08),
                          (0.178, 0.003, z, 0.031, 0.028, 0.3), (0.165, 0.004, z, 0.031, 0.028, 0.5),
                          (0.152, 0.003, z, 0.030, 0.027, 0.7), (0.135, 0.0, z, 0.029, 0.027, 0.92),
                          (0.105, -0.003, z, 0.032, 0.030, 1), (0.086, -0.001, z, 0.0355, 0.0325, 1),
                          (0.072, 0, z, 0.030, 0.028, 1)], shin, sides=10)
        s.part = shin
        s.loft(boots, [(0.082, 0, z, 0.024, 0.022), (0.078, 0, z, 0.028, 0.026), (0.06, 0, z, 0.027, 0.025),
                       (0.042, 0.001, z, 0.028, 0.025, 0.4), (0.028, 0.002, z, 0.027, 0.024, 1),
                       (0.012, 0.002, z, 0.025, 0.022, 1)], foot, sides=10)
        s.part = foot
        along = Matrix.Translation((0, 0, z)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")  # Y du tronçon -> X du pied
        flip = lambda rings: [(x, -y, 0, h, w) for x, y, h, w in rings]
        s.loft(boots, flip([(-0.030, 0.022, 0.010, 0.014), (-0.026, 0.024, 0.017, 0.022), (0.0, 0.026, 0.020, 0.025),
                            (0.026, 0.023, 0.017, 0.026), (0.05, 0.020, 0.013, 0.027), (0.066, 0.017, 0.010, 0.022),
                            (0.072, 0.015, 0.006, 0.013)]), sides=10, square=2.4, matrix=along)
        s.loft(sole, [(0.0, 0.021, z, 0.053, 0.027), (0.009, 0.021, z, 0.054, 0.028)], sides=14, square=2.8)


def arms(s, sleeve, hand, cuff, wide=1.0, glove=False):
    """Bras : épaule ronde, coude marqué, avant-bras qui s'affine jusqu'au poignet, puis la main."""
    for side, arm, forearm, *_ in SIDES:
        z = side * SHOULDER
        out = lambda d: z + side * d
        s.part = arm
        s.loft(sleeve, [(0.5035, 0, out(-0.014), 0.012, 0.011), (0.4995, 0, out(-0.009), 0.0225, 0.0195),
                        (0.490, 0, out(-0.003), 0.0285 * wide, 0.0245 * wide), (0.475, 0, out(0.001), 0.0310 * wide, 0.0270 * wide),
                        (0.455, 0.001, out(0.001), 0.0295 * wide, 0.0260 * wide), (0.432, 0.002, z, 0.0268 * wide, 0.0240 * wide),
                        (0.408, 0.001, z, 0.0245 * wide, 0.0225 * wide, 0.05), (0.388, -0.001, z, 0.0232, 0.0220, 0.25),
                        (0.370, -0.003, z, 0.0238, 0.0220, 0.5), (0.353, -0.001, z, 0.0240, 0.0220, 0.75),
                        (0.335, 0.001, z, 0.0242 * wide, 0.0218 * wide, 0.96), (0.315, 0.001, z, 0.0222, 0.0200, 1),
                        (0.300 if glove else 0.296, 0, z, 0.0195, 0.0175, 1), (0.297 if glove else 0.286, 0, z, 0.0185, 0.0165, 1)], forearm, sides=12)
        if not glove:
            s.part = forearm
            s.loft(cuff, [(0.301, 0, z, 0.0195, 0.0175), (0.299, 0, z, 0.0222, 0.0200), (0.284, 0, z, 0.0215, 0.0192),
                          (0.282, 0, z, 0.0165, 0.0145)], sides=12)
        _hand(s, side, forearm, hand, glove)


def _hand(s, side, forearm, skin, glove):
    """Main ouverte, doigts tendus vers le bas, paume vers le corps, pouce devant. FigureRig la ferme sur ce qu'elle tient."""
    palm, fingers, tips, thumb, thumb_tip = HANDS[side]
    z = side * SHOULDER
    fat = 1.1 if glove else 1.0
    # Repère de la main : `t` vers le pouce, `f` vers les doigts, `n` vers la paume.
    at = lambda f, t, n: (WRIST - f, t, z - side * n)
    s.part = palm
    if glove:  # manchette évasée par-dessus la manche
        s.loft(skin, [(0.307, 0, z, 0.0215, 0.0195, (forearm, 1)), (0.306, 0, z, 0.0245, 0.0222, (forearm, 1)),
                      (0.292, 0, z, 0.0220, 0.0198, (forearm, 1)), (0.280, 0, z, 0.0172, 0.0145, (forearm, 0.6)),
                      (0.268, 0, z, 0.0160, 0.0110, (forearm, 0.1))], sides=12)
    s.loft(skin, [(*at(-0.018, 0, 0), 0.0130, 0.0110, (forearm, 1)), (*at(-0.006, 0, 0), 0.0130, 0.0105, (forearm, 0.7)),
                  (*at(0.003, 0.0005, 0), 0.0145 * fat, 0.0098 * fat, (forearm, 0.2)), (*at(0.012, 0.0005, 0.0005), 0.0175 * fat, 0.0092 * fat),
                  (*at(0.024, 0, 0), 0.0190 * fat, 0.0080 * fat), (*at(0.034, -0.0005, 0), 0.0185 * fat, 0.0068 * fat),
                  (*at(0.0375, -0.0005, 0.0005), 0.0165 * fat, 0.0045 * fat)], sides=12, square=2.6)
    # Quatre doigts : l'index, le majeur, l'annulaire, l'auriculaire.
    s.part = fingers
    for t, long, wide in ((0.0139, 0.96, 1.0), (0.0047, 1.04, 1.03), (-0.0045, 0.98, 1.0), (-0.0133, 0.80, 0.9)):
        r = 0.0053 * wide * fat
        end = FINGER + 0.0185 * long
        rings = [(-0.004, 0.8, (palm, 1)), (0.0, 1.03, (palm, 0.5)), (0.006, 1.0, (palm, 0.05)), (0.018, 0.94, (tips, 0.08)),
                 (FINGER - 0.003, 0.99, (tips, 0.3)), (FINGER + 0.003, 0.97, (tips, 0.7)), (FINGER + 0.009, 0.90, (tips, 1)),
                 (end - 0.003, 0.76, (tips, 1)), (end, 0.36, (tips, 1))]
        s.loft(skin, [(*at(KNUCKLE + d, t, KNUCKLE_N), r * k, r * k, share) for d, k, share in rings], sides=6)
    s.part = thumb
    lean = Matrix.Translation((THUMB_AT[0], WRIST - THUMB_AT[1], z - side * THUMB_AT[2])) @ \
        Vector((0, -1, 0)).rotation_difference(Vector((THUMB_WAY[0], -THUMB_WAY[1], -side * THUMB_WAY[2]))).to_matrix().to_4x4()
    r = 0.0060 * fat
    s.loft(skin, [(0.008, 0, 0, r * 0.9, r * 0.8, (palm, 1)), (0.0, 0, 0, r * 1.45, r * 1.3, (palm, 0.6)), (-0.009, 0, 0, r * 1.25, r * 1.12, (palm, 0.1)),
                  (0.004 - THUMB, 0, 0, r, r * 0.95, (thumb_tip, 0.25)), (-0.004 - THUMB, 0, 0, r * 1.02, r * 0.95, (thumb_tip, 0.75)),
                  (-0.012 - THUMB, 0, 0, r * 0.94, r * 0.84, (thumb_tip, 1)), (-0.0175 - THUMB, 0, 0, r * 0.66, r * 0.6, (thumb_tip, 1)),
                  (-0.0195 - THUMB, 0, 0, r * 0.3, r * 0.3, (thumb_tip, 1))], sides=8, matrix=lean)


def head(s, brow=SHADOW, hair=None):
    """Cou, visage : mâchoire, nez, arcades et oreilles. Assez de relief pour prendre l'ombre du casque."""
    s.part = HEAD
    s.loft(SKIN, [(0.485, -0.004, 0, 0.022, 0.022, 1), (0.505, -0.003, 0, 0.022, 0.022, 0.5), (0.522, -0.002, 0, 0.022, 0.022)], TORSO,
           sides=10)
    s.loft(SKIN, [(0.512, 0.012, 0, 0.018, 0.014), (0.516, 0.010, 0, 0.028, 0.022), (0.528, 0.007, 0, 0.036, 0.030),
                  (0.545, 0.004, 0, 0.041, 0.036), (0.562, 0.001, 0, 0.044, 0.040), (0.576, 0.0, 0, 0.042, 0.041),
                  (0.590, 0.0, 0, 0.045, 0.043), (0.612, -0.002, 0, 0.041, 0.040), (0.63, -0.003, 0, 0.026, 0.026)], sides=16, square=2.2)
    s.box(SKIN, (0.047, 0.562, 0), (0.016, 0.022, 0.012), 0.004, top=(0.5, 0.7), tilt=-8)
    for z in (-1, 1):
        s.box(SHADOW, (0.0405, 0.5765, z * 0.0165), (0.006, 0.006, 0.011), 0.0, turn=-z * 20)
        s.box(brow, (0.0405, 0.586, z * 0.0165), (0.008, 0.005, 0.019), 0.0, turn=-z * 20)
        s.ball(SKIN, (-0.003, 0.567, z * 0.042), 0.011, (0.9, 1.25, 0.5))
    s.box(brow, (0.0438, 0.541, 0), (0.005, 0.004, 0.022), 0.0)
    if hair:
        s.loft(hair, [(0.548, -0.017, 0, 0.026, 0.034), (0.556, -0.016, 0, 0.032, 0.040), (0.60, -0.010, 0, 0.040, 0.0445),
                      (0.61, -0.008, 0, 0.038, 0.042)], sides=14)


def helmet(s, shell, band):
    """Casque de chantier : calotte, nervure, visière à l'avant."""
    s.part = HEAD
    s.loft(shell, [(0.592, 0.004, 0, 0.055, 0.051), (0.595, 0.004, 0, 0.059, 0.055), (0.5985, 0.003, 0, 0.058, 0.054),
                   (0.602, -0.002, 0, 0.051, 0.049), (0.617, -0.002, 0, 0.0495, 0.0475), (0.634, -0.003, 0, 0.042, 0.040),
                   (0.646, -0.004, 0, 0.028, 0.026), (0.650, -0.004, 0, 0.012, 0.011)], sides=18)
    s.loft(shell, [(0.5905, 0.044, 0, 0.034, 0.036), (0.5965, 0.042, 0, 0.034, 0.038), (0.601, 0.036, 0, 0.022, 0.032)], sides=14)
    s.box(shell, (-0.004, 0.6475, 0), (0.066, 0.010, 0.014), 0.004)
    s.loft(band, [(0.6035, -0.002, 0, 0.0520, 0.0500), (0.6095, -0.002, 0, 0.0520, 0.0500)], sides=18)


def torso(s, jacket, girth=1.0, paint=None, hem=None):
    """Buste d'un seul tenant : hanches, taille, poitrine, épaules tombantes. Le bas de veste couvre la ceinture.

    Tronçons, de bas en haut : 0 à 2 bas de veste, 3 et 4 taille, 5 bande, 6 et 7 poitrine, 8 et 9 épaules."""
    s.part = PELVIS
    g = girth
    s.loft(jacket, [(0.284, 0, 0, 0.050 * g, 0.068 * g), (0.287, 0, 0, 0.059 * g, 0.078 * g, 0.0),
                    (0.314, 0, 0, 0.057 * g, 0.075 * g, 0.3), (0.335, 0, 0, 0.053 * g, 0.070 * g, 0.6),
                    (0.355, 0, 0, 0.052 * g, 0.069 * g, 0.9), (0.380, 0.001, 0, 0.055 * g, 0.073 * g, 1),
                    (0.402, 0.002, 0, 0.058 * g, 0.077 * g, 1), (0.435, 0.003, 0, 0.060 * g, 0.081 * g, 1),
                    (0.465, 0.001, 0, 0.056 * g, 0.080 * g, 1), (0.488, -0.002, 0, 0.045 * g, 0.071 * g, 1),
                    (0.503, -0.003, 0, 0.032, 0.044, 1), (0.508, -0.003, 0, 0.026, 0.028, 1)],
           TORSO, sides=20, square=2.5, paint=paint)
    # Col.
    s.part = TORSO
    s.loft(hem or jacket, [(0.494, -0.002, 0, 0.034, 0.036), (0.503, -0.002, 0, 0.034, 0.035), (0.514, -0.004, 0, 0.0305, 0.031),
                           (0.513, -0.004, 0, 0.025, 0.026)], sides=14)


def worker():
    """Ouvrier : casque et bandes jaune sodium, veste de toile, gants de cuir."""
    s = Shape("Body", skinned=True)
    legs(s, HOOD, RUBBER)
    # Bande autour du buste et deux bretelles, prises dans la veste.
    straps = {3, 7, 13, 17}
    torso(s, CLOTH, paint=lambda i, k: SODIUM if i == 5 or (i in (6, 7, 8, 9) and k in straps) else None)
    arms(s, CLOTH, SCARF, CLOTH, glove=True)
    s.part = TORSO
    for z in (-1, 1):
        s.box(CLOTH, (0.0565, 0.366, z * 0.033), (0.010, 0.022, 0.028), 0.003)
    s.part = PELVIS  # sacoche de ceinture
    s.box(SCARF, (-0.012, 0.300, 0.082), (0.040, 0.040, 0.018), 0.005)
    head(s, hair=HOOD)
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
    legs(s, COVERALL, RUBBER)
    # Fermeture sur le devant, ceinture d'outils.
    torso(s, COVERALL, paint=lambda i, k: RUBBER if i == 3 else (CLOTH if k == 0 and i > 3 else None))
    arms(s, COVERALL, SKIN, COVERALL)
    s.part = TORSO
    s.box(CLOTH, (0.0585, 0.43, -0.034), (0.008, 0.030, 0.028), 0.003)
    s.box(SCARF, (0.0590, 0.434, 0.036), (0.006, 0.026, 0.020), 0.002)
    s.box(ENAMEL, (0.0618, 0.431, 0.036), (0.003, 0.010, 0.014), 0.0)
    s.part = PELVIS
    s.box(STEEL, (0.0555, 0.344, 0), (0.006, 0.014, 0.018), 0.002)
    s.box(RUBBER, (0.004, 0.316, -0.080), (0.046, 0.044, 0.018), 0.005)
    s.rod(SODIUM, (0.012, 0.330, -0.082), (0.012, 0.352, -0.082), 0.006, sides=6)
    head(s, hair=CLOTH)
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


def saboteur():
    """Habitant en colère : capuche sombre et foulard rouille. Pince à long manche ou masse selon sa cible."""
    s = Shape("Body", skinned=True)
    legs(s, CLOTH, RUBBER, girth=1.02)
    torso(s, HOOD, girth=1.06, paint=lambda i, k: SHADOW if k == 0 and i < 9 else None)
    arms(s, HOOD, SKIN, HOOD, wide=1.05)
    s.part = TORSO  # poche ventrale
    s.box(HOOD, (0.0565, 0.350, 0), (0.012, 0.040, 0.076), 0.005, top=(1, 0.7))
    head(s)
    # Capuche : coque épaisse, ouverte sur le visage.
    s.part = HEAD
    rings = [(0.508, -0.012, 0, 0.040, 0.046), (0.525, -0.012, 0, 0.050, 0.054), (0.548, -0.010, 0, 0.055, 0.056),
             (0.575, -0.008, 0, 0.057, 0.056), (0.600, -0.008, 0, 0.056, 0.054), (0.622, -0.012, 0, 0.049, 0.046),
             (0.640, -0.020, 0, 0.034, 0.030), (0.648, -0.030, 0, 0.014, 0.012)]
    s.shell(HOOD, rings, 0.007, lambda i, k: 1 <= i <= 3 and k in (0, 1, 2, 16, 17), sides=18)
    # Foulard remonté sur le nez, noué dans la nuque.
    s.loft(SCARF, [(0.506, 0.010, 0, 0.030, 0.026), (0.514, 0.010, 0, 0.037, 0.033), (0.535, 0.007, 0, 0.0425, 0.037),
                   (0.556, 0.005, 0, 0.0455, 0.0395), (0.5615, 0.005, 0, 0.0445, 0.039)], sides=16)
    s.part = TORSO
    s.loft(SCARF, [(0.487, 0.002, 0, 0.042, 0.052), (0.493, 0.002, 0, 0.049, 0.058), (0.504, 0.002, 0, 0.049, 0.054),
                   (0.514, 0.001, 0, 0.041, 0.044)], sides=16)
    for z, tilt in ((0.012, 8), (0.030, 16)):
        s.box(SCARF, (-0.060, 0.455, z), (0.008, 0.072, 0.017), 0.003, tilt=-6, roll=tilt)
    s.part = TOOL_A  # coupe-boulon : la tête et un manche ; l'autre manche se referme (TOOL_C)
    x, y = TOOL_A_AT
    handle = lambda z: (s.rod(SCARF, (x, y - 0.035, z * 0.052), (x, y + 0.035, z * 0.038), GRIP, sides=8),
                        s.rod(STEEL, (x, y + 0.03, z * 0.039), (x, y + 0.150, z * 0.010), 0.0065, sides=6))
    handle(-1)
    s.box(STEEL, (x, y + 0.158, 0), (0.020, 0.044, 0.034), 0.004)
    s.rod(COPPER, (x - 0.013, y + 0.160, 0), (x + 0.013, y + 0.160, 0), 0.007, sides=8)
    for up in (-1, 1):  # mâchoires, de part et d'autre du câble
        s.box(STEEL, (x + up * 0.016, y + 0.196, 0), (0.012, 0.046, 0.018), 0.003, tilt=-up * 12)
        s.box(STEEL, (x + up * 0.015, y + 0.226, 0), (0.012, 0.030, 0.016), 0.003, tilt=up * 24)
    s.part = TOOL_C
    handle(1)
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
