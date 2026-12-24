"""Fabrique les personnages et les bornes de câble (assets/modeles/*.glb). Les autres modèles viennent de machines.py,
de batiments.py et de jonctions.py.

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
from forme import (CLOTH, CONCRETE, COPPER, COVERALL, ENAMEL, GLASS, HOOD, PAINT, RUBBER, SCARF, SHADOW, SIGNAL,
                   SKIN, SMOOTH_ANGLE, SODIUM, STEEL, Shape)
from humain import Human, shade, swing

OUT = Path(__file__).parent.parent
BUDGET = 2500  # triangles par bâtiment
FIGURE_BUDGET = 12500  # une silhouette humaine


def cable_terminal():
    """Borne où s'accroche un câble ; l'origine est au centre du câble. Le poteau est à part : sa hauteur varie."""
    s = Shape("Body")
    s.rod(STEEL, (0, -0.115, 0), (0, -0.095, 0), 0.034, sides=10)
    s.rod(ENAMEL, (0, -0.097, 0), (0, -0.068, 0), 0.058, 0.034, sides=12)
    s.rod(ENAMEL, (0, -0.07, 0), (0, -0.036, 0), 0.05, 0.03, sides=12)
    s.rod(COPPER, (0, -0.04, 0), (0, 0.036, 0), 0.046, 0.043, sides=12)
    s.rod(STEEL, (0, 0.034, 0), (0, 0.05, 0), 0.026, sides=6)
    return [(s, None)]


def cable_post():
    """Poteau d'un mètre, étiré par visuels/reseau/cable_terminals.gd du sol, à travers le socle, à la borne."""
    s = Shape("Body")
    s.rod(STEEL, (0, 0, 0), (0, 0.175, 0), 0.044, 0.034, sides=8)
    s.rod(STEEL, (0, 0.08, 0), (0, 1.0, 0), 0.02, sides=8)
    return [(s, None)]


# --- Personnages : le corps est animé par visuels/personnages/ ---

# Même ordre que FigureRig.Part. Le personnage regarde vers +X, sa droite est vers +Z.
(PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TOOL_A,
 TOOL_B, TOOL_C) = range(16)
SIDES = ((-1, ARM_L, FOREARM_L, THIGH_L, SHIN_L, FOOT_L), (1, ARM_R, FOREARM_R, THIGH_R, SHIN_R, FOOT_R))
# Écarts des membres, comme dans FigureRig.JOINTS.
SHOULDER, HIP = 0.072, 0.036
# Articulations des outils : levier et pupitre dans FigureRig.JOINTS, le reste est tenu en main.
# Membres de chaque main, comme FigureRig : main, doigts, bouts des doigts, pouce, bout du pouce.
HANDS = {-1: range(16, 21), 1: range(21, 26)}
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
    human.wear(s, "body", 1500, lambda c, k: hands_and_head(c, hair), keep=lambda c, k: k == HEAD or (k == TORSO and c[1] > 0.462 and abs(c[2]) < NECK_WIDTH + max(0.0, c[1] - 0.488) and (c[0] > 0.012 or c[1] > 0.495)),
               cuts=[((HAIR_BACK, 0, 0), (1, 0, 0), {HEAD}), ((0, HAIR_LOW, 0), (0, 1, 0), {HEAD})])
    human.wear(s, "body", 1500, lambda c, k: hand, keep=lambda c, k: is_hand(k) or (k in (FOREARM_L, FOREARM_R) and abs(c[2]) > 0.17))
    # Fond du col : sans lui, on voit le jour entre le cou et le vêtement.
    s.part = TORSO
    s.loft(SKIN, [(0.470, 0.004, 0, 0.026, 0.028), (0.481, 0.002, 0, 0.025, 0.027)], sides=14)
    human.wear(s, "eyes", 80, lambda c, k: SHADOW)
    brows(s, HOOD)


HAIR_BACK, HAIR_LOW = 0.004, 0.545
NECK_WIDTH = 0.0135  # au-delà, la peau est sous le vêtement et le traverserait dans les gestes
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
        s.loft(material, [(0.303, 0, z, 0.0215, 0.0195), (0.302, 0, z, 0.0265, 0.0245), (0.288, 0, z, 0.0240, 0.0220),
                          (0.276, 0, z, 0.0205, 0.0185, 0.4), (0.268, 0, z, 0.0185, 0.0150, 0.9)], HANDS[side][0], sides=16, matrix=swing(side))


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


def hammer(s):
    """Masse, tenue par le manche."""
    s.part = TOOL_B
    x, y = TOOL_B_AT
    s.rod(COPPER, (x, y - 0.115, 0), (x, y + 0.2, 0), GRIP, sides=8)
    s.rod(SCARF, (x, y - 0.123, 0), (x, y - 0.115, 0), 0.0115, sides=8)
    s.box(STEEL, (x, y + 0.2, 0), (0.120, 0.052, 0.052), 0.010)
    for end in (-1, 1):
        s.box(STEEL, (x + end * 0.056, y + 0.2, 0), (0.016, 0.060, 0.060), 0.006)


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
    hammer(s)
    return [(s, None)]


def militiaman():
    """Milicien : gilet de plaques, casque à visière et brassard. Il garde la masse du saboteur, pour ses gestes."""
    s = Shape("Body", skinned=True)
    body(s, HOOD, HOOD, RUBBER, RUBBER, HOOD)
    gauntlets(s, RUBBER)
    # Gilet : la surface de la combinaison, un peu plus large, coupée net.
    low, high, side_z = 0.350, 0.462, 0.066
    cuts = [((0, y, 0), (0, 1, 0), CHEST | {PELVIS}) for y in (low, high)]
    cuts += [((0, 0, side * side_z), (0, 0, 1), CHEST) for side in (-1, 1)]
    vest = lambda c, k: PAINT if k in CHEST | {PELVIS} and low < c[1] < high and abs(c[2]) < side_z else None
    dressed().wear(s, "suit", 5600, vest, cuts=cuts, grow=0.008)
    s.part = TORSO
    s.box(SCARF, (0.066, 0.438, 0), (0.008, 0.016, 0.070), 0.002)
    for z in (-0.036, 0.0, 0.036):
        s.box(CLOTH, (0.063, 0.372, z), (0.020, 0.036, 0.028), 0.004)
    for side, arm, *_ in SIDES:
        s.part = arm
        s.ball(PAINT, (0, 0.474, side * 0.080), 0.034, (1.05, 0.8, 0.9), detail=2)
        if side > 0:
            s.loft(SCARF, [(0.412, 0, SHOULDER, 0.0275, 0.0265), (0.414, 0, SHOULDER, 0.0300, 0.0290), (0.434, 0, SHOULDER, 0.0310, 0.0300),
                           (0.436, 0, SHOULDER, 0.0285, 0.0275)], sides=16, matrix=swing(side))
    # Casque enveloppant, visière baissée et fente de vue.
    s.part = HEAD
    s.shell(PAINT, [(0.520, -0.002, 0, 0.056, 0.053), (0.545, 0.002, 0, 0.061, 0.057), (0.570, 0.004, 0, 0.063, 0.058),
                    (0.595, 0.003, 0, 0.061, 0.056), (0.620, -0.001, 0, 0.051, 0.048), (0.640, -0.004, 0, 0.032, 0.030),
                    (0.648, -0.004, 0, 0.012, 0.011)], 0.006, lambda i, k: i <= 2 and k in (0, 1, 2, 3, 20, 21, 22, 23), sides=24)
    s.box(GLASS, (0.061, 0.565, 0), (0.007, 0.040, 0.078), 0.003, tilt=-8)
    s.box(PAINT, (0.060, 0.590, 0), (0.018, 0.010, 0.088), 0.003)
    s.box(SCARF, (-0.004, 0.646, 0), (0.080, 0.010, 0.014), 0.003)
    hammer(s)
    return [(s, None)]


def villager():
    """Verrier en habits de ville : casquette de toile, chemise claire, tablier de cuir et foulard."""
    s = Shape("Body", skinned=True)

    def apron(c, k):
        front = c[0] > 0.0 and abs(c[2]) < STRAP[1]
        return SCARF if front and k in CHEST | {PELVIS} and c[1] < BAND[1] else None

    body(s, COVERALL, CLOTH, RUBBER, SKIN, HOOD, stripes=apron)
    # Foulard noué au col, puis casquette plate : une calotte basse qui avance sur une visière courte.
    s.part = TORSO
    s.loft(HOOD, [(0.480, 0.006, 0, 0.042, 0.050), (0.485, 0.006, 0, 0.049, 0.055), (0.493, 0.007, 0, 0.049, 0.052),
                  (0.500, 0.009, 0, 0.042, 0.043)], sides=18)
    s.part = HEAD
    s.loft(HOOD, [(0.589, 0.010, 0, 0.050, 0.046), (0.593, 0.010, 0, 0.056, 0.052), (0.606, 0.014, 0, 0.060, 0.054),
                  (0.617, 0.012, 0, 0.054, 0.048), (0.625, 0.006, 0, 0.034, 0.031), (0.628, 0.004, 0, 0.012, 0.011)], sides=20)
    s.loft(HOOD, [(0.586, 0.060, 0, 0.022, 0.034), (0.590, 0.058, 0, 0.026, 0.038), (0.595, 0.054, 0, 0.024, 0.036)], sides=16)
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


FIGURES = {"worker", "technician", "saboteur", "militiaman", "villager"}
MODELS = [cable_terminal, cable_post, worker, technician, saboteur, militiaman, villager, robot, console]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    triangles = 0
    for shape, pivot in build():
        if build.__name__ in FIGURES:
            shade(shape)
        obj = shape.to_object(False, SKIN_ANGLE if build.__name__ in FIGURES else SMOOTH_ANGLE)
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
