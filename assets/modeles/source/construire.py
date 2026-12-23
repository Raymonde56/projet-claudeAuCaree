"""Fabrique tous les modèles du jeu (assets/modeles/*.glb).

    pip install bpy==5.3.1
    python assets/modeles/source/construire.py [nom ...]

Chaque fichier contient « Body » et, si le bâtiment bouge, « Moving », dont l'origine est l'axe du mouvement.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from forme import (CLOTH, CONCRETE, COPPER, COVERALL, EMBER, ENAMEL, GLASS, HOOD, ORE, PAINT, RUBBER, SCARF, SHADOW,
                   SIGNAL, SKIN, SODIUM, STEEL, Shape)

OUT = Path(__file__).parent.parent
BUDGET = 2500  # triangles par bâtiment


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


# --- Personnages : chaque forme appartient à un membre, animé par visuels/personnages/ ---

# Même ordre que FigureRig.Part. Le personnage regarde vers +X, sa droite est vers +Z.
(PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TOOL_A,
 TOOL_B) = range(15)
# Articulations des outils, comme dans FigureRig.JOINTS.
TOOL_A_AT = (0.13, 0.09)
TOOL_B_AT = (0.13, 0.0)


def body(s, trousers, jacket, gloves, boots=SHADOW, girth=1.0):
    """Corps commun aux quatre silhouettes : grosses mains et gros pieds, pour rester lisible de haut."""
    s.part = PELVIS
    s.box(trousers, (0, 0.262, 0), (0.088 * girth, 0.06, 0.125 * girth), 0.018)
    s.part = TORSO
    s.box(jacket, (0, 0.352, 0), (0.1 * girth, 0.15, 0.145 * girth), 0.028, top=(0.92, 1.12))
    for side, arm, forearm, thigh, shin, foot in ((-1, ARM_L, FOREARM_L, THIGH_L, SHIN_L, FOOT_L),
                                                  (1, ARM_R, FOREARM_R, THIGH_R, SHIN_R, FOOT_R)):
        s.part = arm
        s.rod(jacket, (0, 0.418, side * 0.09), (0, 0.308, side * 0.09), 0.031, 0.026, sides=7)
        s.part = forearm
        s.rod(jacket, (0, 0.322, side * 0.09), (0, 0.24, side * 0.09), 0.026, 0.021, sides=7)
        s.box(gloves, (0.004, 0.222, side * 0.09), (0.046, 0.046, 0.04), 0.012)
        s.part = thigh
        s.rod(trousers, (0, 0.262, side * 0.038), (0, 0.128, side * 0.038), 0.036, 0.029, sides=7)
        s.part = shin
        s.rod(trousers, (0, 0.146, side * 0.038), (0, 0.03, side * 0.038), 0.029, 0.025, sides=7)
        s.part = foot
        s.box(boots, (0.016, 0.02, side * 0.038), (0.095, 0.04, 0.052), 0.012)


def worker():
    """Ouvrier : casque et bandes jaune sodium, veste de toile. Il tient le levier de sa machine."""
    s = Shape("Body")
    body(s, CLOTH, CLOTH, SKIN)
    s.part = TORSO
    s.box(SODIUM, (0, 0.335, 0), (0.106, 0.024, 0.158), 0.004)
    for z in (-1, 1):  # bretelles réfléchissantes, vues de haut
        s.box(SODIUM, (0, 0.388, z * 0.043), (0.107, 0.088, 0.02), 0.004)
    s.part = HEAD
    s.ball(SKIN, (0.004, 0.468, 0), 0.05, detail=2)
    s.ball(SODIUM, (-0.002, 0.488, 0), 0.06, (1, 0.72, 1), detail=2)
    s.rod(SODIUM, (0.008, 0.478, 0), (0.008, 0.486, 0), 0.071, 0.067, sides=12)
    s.part = TOOL_B  # pied du levier
    x = TOOL_B_AT[0]
    s.box(STEEL, (x, 0.045, 0), (0.07, 0.09, 0.09), 0.01)
    s.part = TOOL_A
    x, y = TOOL_A_AT
    s.rod(STEEL, (x, y - 0.01, 0), (x, y + 0.23, 0), 0.0105, sides=6)
    s.rod(SCARF, (x, y + 0.225, -0.05), (x, y + 0.225, 0.05), 0.017, sides=7)
    return [(s, None)]


def technician():
    """Technicien : combinaison claire, casque blanc, sacoche à outils. Un visiteur officiel."""
    s = Shape("Body")
    body(s, COVERALL, COVERALL, RUBBER, RUBBER)
    s.part = TORSO
    s.box(SCARF, (0.05, 0.375, 0.035), (0.012, 0.035, 0.028), 0.0)  # badge
    s.box(RUBBER, (0, 0.29, 0), (0.106, 0.022, 0.15), 0.004)
    s.part = HEAD
    s.ball(SKIN, (0.004, 0.468, 0), 0.05, detail=2)
    s.ball(ENAMEL, (-0.002, 0.488, 0), 0.06, (1, 0.72, 1), detail=2)
    s.rod(ENAMEL, (0.008, 0.478, 0), (0.008, 0.486, 0), 0.071, 0.067, sides=12)
    s.part = TOOL_A  # sacoche, tenue par la poignée
    x, y = TOOL_A_AT
    s.box(RUBBER, (x, y - 0.075, 0), (0.15, 0.1, 0.055), 0.012)
    s.box(COPPER, (x, y - 0.045, 0), (0.156, 0.014, 0.061), 0.003)
    s.box(STEEL, (x, y - 0.008, 0), (0.06, 0.014, 0.014), 0.0)
    s.part = TOOL_B  # tournevis
    x, y = TOOL_B_AT
    s.rod(SODIUM, (x, y - 0.035, 0), (x, y + 0.03, 0), 0.014, sides=6)
    s.rod(STEEL, (x, y + 0.03, 0), (x, y + 0.11, 0), 0.006, sides=5)
    return [(s, None)]


def saboteur():
    """Habitant en colère : capuche sombre et foulard rouille. Pince à long manche ou masse selon sa cible."""
    s = Shape("Body")
    body(s, SHADOW, HOOD, SKIN, RUBBER, girth=1.04)
    s.part = TORSO
    s.ring(SCARF, (0.002, 0.43, 0), 0.042, 0.021, sides=10, tube_sides=5)
    s.box(SCARF, (-0.056, 0.375, 0.022), (0.014, 0.1, 0.036), 0.004, roll=10)
    s.part = HEAD
    s.ball(SKIN, (0.012, 0.466, 0), 0.046, detail=2)
    s.ball(HOOD, (-0.008, 0.478, 0), 0.061, (1, 1.02, 0.95), detail=2)
    s.rod(HOOD, (-0.03, 0.5, 0), (-0.075, 0.492, 0), 0.036, 0.008, sides=7)  # pointe de la capuche
    s.part = TOOL_A  # coupe-boulon, tenu par le bas des manches
    x, y = TOOL_A_AT
    for z in (-1, 1):
        s.rod(SCARF, (x, y - 0.03, z * 0.045), (x, y + 0.07, z * 0.026), 0.012, sides=6)
        s.rod(STEEL, (x, y + 0.07, z * 0.026), (x, y + 0.19, z * 0.008), 0.009, sides=6)
        s.box(STEEL, (x, y + 0.225, z * 0.014), (0.016, 0.07, 0.014), 0.003, roll=z * 12)
    s.part = TOOL_B  # masse, tenue au milieu du manche
    x, y = TOOL_B_AT
    s.rod(COPPER, (x, y - 0.1, 0), (x, y + 0.2, 0), 0.011, sides=6)
    s.box(STEEL, (x, y + 0.2, 0), (0.13, 0.065, 0.065), 0.01)
    return [(s, None)]


# Membres du robot, comme FigureRig.RobotPart.
BASE, TURRET, UPPER, FORE, CLAW = range(5)


def robot():
    """Le remplaçant : un bras d'émail blanc, sans visage."""
    s = Shape("Body")
    s.part = BASE
    s.rod(STEEL, (0, 0, 0), (0, 0.05, 0), 0.115, 0.1, sides=12)
    s.part = TURRET
    s.rod(ENAMEL, (0, 0.05, 0), (0, 0.135, 0), 0.08, 0.066, sides=12)
    s.rod(SIGNAL, (0, 0.108, 0), (0, 0.124, 0), 0.0765, 0.0725, sides=12)
    for z in (-1, 1):
        s.box(ENAMEL, (0, 0.17, z * 0.046), (0.075, 0.1, 0.022), 0.01)
    s.part = UPPER  # de (0, 0.18) à (-0.05, 0.4)
    s.rod(STEEL, (0, 0.18, -0.062), (0, 0.18, 0.062), 0.03, sides=10)
    s.box(ENAMEL, (-0.025, 0.29, 0), (0.06, 0.225, 0.064), 0.016, tilt=12.8)
    s.box(SIGNAL, (-0.056, 0.297, 0), (0.008, 0.13, 0.018), 0.0, tilt=12.8)
    s.part = FORE  # de (-0.05, 0.4) à (0.16, 0.42)
    s.rod(STEEL, (-0.05, 0.4, -0.05), (-0.05, 0.4, 0.05), 0.036, sides=10)
    s.box(ENAMEL, (0.05, 0.412, 0), (0.19, 0.052, 0.056), 0.014, tilt=5.4)
    s.box(SIGNAL, (0.05, 0.44, 0), (0.12, 0.008, 0.016), 0.0, tilt=5.4)
    s.part = CLAW
    s.rod(STEEL, (0.16, 0.42, -0.036), (0.16, 0.42, 0.036), 0.024, sides=8)
    s.rod(STEEL, (0.16, 0.42, 0), (0.16, 0.36, 0), 0.02, 0.026, sides=8)
    for z in (-1, 1):
        s.box(RUBBER, (0.16, 0.335, z * 0.024), (0.026, 0.06, 0.014), 0.004, roll=z * 8)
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


FACETED = {"deposit", "metal"}
MODELS = [extractor, smelter, generator, relay, floodlight, counter, timer, gate, delivery, core, worker, technician,
          saboteur, robot, deposit, metal, plate]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    triangles = 0
    for shape, pivot in build():
        obj = shape.to_object(build.__name__ in FACETED)
        if pivot:
            obj.location = (pivot[0], -pivot[2], pivot[1])
        triangles += len(obj.data.polygons)
    assert triangles <= BUDGET, f"{build.__name__} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{build.__name__}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{build.__name__:12} {triangles:5} triangles")


for model in MODELS:
    if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
        export(model)
