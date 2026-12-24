"""Fabrique les fusionneurs, les répartiteurs, les trieurs et la porte des convoyeurs dans assets/modeles/,
ainsi que les ressources qu'ils trient :
    python jonctions.py [nom ...]

Une cellule chacun, quatre côtés. Un portique fléché couvre chaque sortie ; une entrée reste basse et ouverte.
Un côté trié a un portique plus large, avec un plateau qui montre la ressource choisie ; la flèche dit si elle entre ou sort.
Les tapis, les rouleaux et les galets, qui bougent, sont dans visuels/convoyeurs/junction_mesh.gd.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

from batiments import extrude
from forme import CONCRETE, COPPER, ENAMEL, GLASS, PAINT, RUBBER, SHADOW, SIGNAL, SODIUM, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 2500

# Quarts de tour dans le sens horaire vu de dessus, depuis +X.
FRONT, RIGHT, BACK, LEFT = range(4)
# Pièce -> (entrées, sorties, côtés triés).
JUNCTIONS = {
    "merger_2": ((LEFT, RIGHT), (FRONT,), ()),
    "merger_3": ((BACK, LEFT, RIGHT), (FRONT,), ()),
    "splitter_2": ((BACK,), (LEFT, RIGHT), ()),
    "splitter_3": ((BACK,), (FRONT, LEFT, RIGHT), ()),
    "sort_merger_2": ((LEFT, RIGHT), (FRONT,), (LEFT, RIGHT)),
    "sort_merger_3": ((BACK, LEFT, RIGHT), (FRONT,), (BACK, LEFT, RIGHT)),
    "sort_splitter_2": ((BACK,), (LEFT, RIGHT), (LEFT, RIGHT)),
    "sort_splitter_3": ((BACK,), (FRONT, LEFT, RIGHT), (FRONT, LEFT, RIGHT)),
}

# Repris de ConveyorMesh : les longerons des tapis voisins doivent tomber en face.
HALF_BELT = 0.35
RAIL_WIDTH = 0.05
RAIL_TOP = 0.235
EDGE = 0.5
POST = EDGE - HALF_BELT
POST_CENTER = HALF_BELT + POST / 2
# Le plus haut des objets transportés monte à 0,38.
HOOD_BOTTOM = 0.43
HOOD_THICKNESS = 0.05
TOP = HOOD_BOTTOM + HOOD_THICKNESS
SORT_DEPTH = 0.2
# Plateau d'un côté trié, repris dans visuels/convoyeurs/sort_signs.gd.
TRAY = 0.19


def merge(s, part, quarter_turns):
    """Ajoute `part` à `s`, tournée dans le sens horaire vu de dessus."""
    part.bm.transform(Matrix.Rotation(-quarter_turns * math.pi / 2, 4, "Y"))
    mesh = bpy.data.meshes.new("part")
    part.bm.to_mesh(mesh)
    part.bm.free()
    s.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


def octagon(x, z, half, cut):
    return [(x - half + cut, z - half), (x + half - cut, z - half), (x + half, z - half + cut), (x + half, z + half - cut),
            (x + half - cut, z + half), (x - half + cut, z + half), (x - half, z + half - cut), (x - half, z - half + cut)]


def corner_post(s, x, z, tall):
    """Borne d'angle : pied de béton, fût peint à pans coupés, chapeau d'acier. `tall` : porte un portique."""
    extrude(s, CONCRETE, octagon(x, z, POST / 2, 0.022), 0.0, 0.055, "y")
    extrude(s, PAINT, octagon(x, z, 0.066, 0.02), 0.055, 0.235, "y")
    s.box(STEEL, (x, 0.1, z), (0.142, 0.018, 0.142), 0.0)
    extrude(s, STEEL, octagon(x, z, 0.071, 0.024), 0.235, 0.257, "y")
    if not tall:
        s.rod(COPPER, (x, 0.257, z), (x, 0.268, z), 0.026, 0.02, sides=8)
        return
    # Montant en H, puis tête boulonnée.
    for side in (-1, 1):
        s.box(STEEL, (x + side * 0.026, 0.345, z), (0.012, 0.18, 0.066), 0.0)
    s.box(STEEL, (x, 0.345, z), (0.044, 0.18, 0.012), 0.0)
    extrude(s, STEEL, octagon(x, z, 0.07, 0.02), HOOD_BOTTOM - 0.004, HOOD_BOTTOM + 0.012, "y")
    extrude(s, PAINT, octagon(x, z, 0.068, 0.022), HOOD_BOTTOM + 0.012, TOP + 0.004, "y")
    s.rod(COPPER, (x, TOP + 0.004, z), (x, TOP + 0.014, z), 0.022, 0.017, sides=6)


def visor(s, inner, is_exit):
    """Capot à pans, bord d'acier, bavette de caoutchouc du côté où l'on sort."""
    outer = EDGE - 0.006
    profile = [(inner, HOOD_BOTTOM), (outer, HOOD_BOTTOM), (outer, HOOD_BOTTOM + 0.02), (outer - 0.022, TOP), (inner + 0.016, TOP),
               (inner, TOP - 0.016)]
    extrude(s, PAINT, profile, -HALF_BELT, HALF_BELT)
    s.box(STEEL, (outer - 0.004, HOOD_BOTTOM + 0.004, 0), (0.016, 0.022, 2 * HALF_BELT), 0.0)
    if is_exit:
        for i in range(6):
            s.box(RUBBER, (outer - 0.004, HOOD_BOTTOM - 0.016, (i - 2.5) * 0.112), (0.007, 0.034, 0.102), 0.0)


def raised_chevron(s, tip, z=0.0, half_span=0.105, depth=0.05, thickness=0.036, direction=1):
    """Flèche en relief posée sur la peinture du capot, pointe vers +X (ou -X) : émail blanc sur un liseré d'acier."""
    border = 0.0063
    flat_chevron(s, STEEL, tip + direction * border, z, half_span + border, depth, thickness + 2 * border, TOP + 0.006, direction)
    flat_chevron(s, ENAMEL, tip, z, half_span, depth, thickness, TOP + 0.016, direction)


def flat_chevron(s, material, tip, z, half_span, depth, thickness, top, direction):
    """Chevron plein, pointe vers `direction`, posé dans la peinture du capot."""
    for side in (-1, 1):
        outline = [(tip, z), (tip - direction * depth, z + side * half_span), (tip - direction * (depth + thickness), z + side * half_span),
                   (tip - direction * thickness, z)]
        extrude(s, material, outline, TOP - 0.004, top, "y")


def plain_hood(s):
    """Sortie simple : une grande flèche sur la peinture, entre deux lampes."""
    visor(s, 0.345, True)
    center = 0.417
    raised_chevron(s, center + 0.047)
    for z in (-1, 1):
        s.box(STEEL, (center, TOP + 0.001, z * 0.24), (0.05, 0.012, 0.17), 0.0)
        s.box(SIGNAL, (center, TOP + 0.005, z * 0.24), (0.028, 0.012, 0.15), 0.0)


def sorted_hood(s, is_exit):
    """Côté trié : plateau peint dans un cadre d'acier, flèches de part et d'autre sur la peinture du capot."""
    visor(s, 0.295, is_exit)
    center = EDGE - 0.005 - SORT_DEPTH / 2
    direction = 1 if is_exit else -1
    s.box(STEEL, (center, TOP + 0.004, 0), (TRAY, 0.018, TRAY + 0.06), 0.006)
    s.box(PAINT, (center, TOP + 0.0105, 0), (TRAY - 0.03, 0.008, TRAY + 0.03), 0.0)
    for x in (-1, 1):
        for z in (-1, 1):
            s.rod(COPPER, (center + x * 0.0865, TOP + 0.012, z * 0.117), (center + x * 0.0865, TOP + 0.018, z * 0.117), 0.0065, sides=4)
    for z in (-1, 1):
        s.box(SIGNAL, (center, TOP + 0.006, z * 0.142), (TRAY, 0.012, 0.016), 0.0)
        raised_chevron(s, center + direction * 0.05, z * 0.25, 0.072, 0.045, direction=direction)


def reader(s):
    """Œil de lecture : arceau tubulaire, tête à lentille, câble d'alimentation."""
    y = HOOD_BOTTOM + 0.015
    s.tube(STEEL, [(0.4, 0.25, -POST_CENTER), (0.4, y - 0.05, -POST_CENTER), (0.4, y - 0.012, -POST_CENTER + 0.03), (0.4, y, -POST_CENTER + 0.075),
                   (0.4, y, POST_CENTER - 0.075), (0.4, y - 0.012, POST_CENTER - 0.03), (0.4, y - 0.05, POST_CENTER), (0.4, 0.25, POST_CENTER)],
           [0.016] * 8, sides=6)
    s.box(PAINT, (0.4, HOOD_BOTTOM + 0.018, 0), (0.08, 0.05, 0.16), 0.01)
    s.box(SIGNAL, (0.4, HOOD_BOTTOM + 0.044, 0), (0.03, 0.01, 0.1), 0.0)
    s.rod(STEEL, (0.4, HOOD_BOTTOM - 0.022, 0), (0.4, HOOD_BOTTOM - 0.004, 0), 0.036, sides=8)
    s.rod(GLASS, (0.4, HOOD_BOTTOM - 0.028, 0), (0.4, HOOD_BOTTOM - 0.02, 0), 0.026, sides=8)
    for z in (-0.13, 0.13):
        s.rod(COPPER, (0.4, y, z - 0.012), (0.4, y, z + 0.012), 0.022, sides=6)
    s.tube(RUBBER, [(0.435, HOOD_BOTTOM + 0.02, 0.05), (0.452, HOOD_BOTTOM + 0.012, 0.16), (0.448, HOOD_BOTTOM - 0.01, 0.3), (0.45, 0.33, 0.4), (0.44, 0.255, 0.42)],
           [0.009] * 5, sides=4)


def closed_wall(s):
    """Côté fermé : longeron, carter de chaîne à ouïes et motoréducteur à ailettes."""
    s.box(STEEL, (HALF_BELT + RAIL_WIDTH / 2, 0.165, 0), (RAIL_WIDTH, 2 * (RAIL_TOP - 0.165), 0.72), 0.008)
    s.box(PAINT, (0.442, 0.18, -0.19), (0.084, 0.13, 0.3), 0.014)
    for i in range(5):
        s.box(SHADOW, (0.445, 0.245, -0.29 + i * 0.034), (0.046, 0.004, 0.015), 0.0)
    s.box(STEEL, (0.486, 0.18, -0.19), (0.008, 0.08, 0.22), 0.0)
    s.box(STEEL, (0.445, 0.105, 0.15), (0.07, 0.03, 0.24), 0.0)
    s.rod(PAINT, (0.445, 0.182, -0.04), (0.445, 0.182, 0.24), 0.042, sides=12)
    for z in (0.03, 0.09, 0.15):
        s.rod(STEEL, (0.445, 0.182, z - 0.007), (0.445, 0.182, z + 0.007), 0.052, sides=12)
    s.rod(COPPER, (0.445, 0.182, 0.24), (0.445, 0.182, 0.262), 0.036, 0.024, sides=10)
    s.box(SODIUM, (0.445, 0.236, 0.205), (0.034, 0.02, 0.036), 0.0)


def open_side(s, is_guided):
    """Bas de caisse sous le tapis ; une entrée simple a deux galets de guidage."""
    s.box(PAINT, (0.455, 0.085, 0), (0.05, 0.1, 0.72), 0.008)
    s.box(STEEL, (0.482, 0.085, 0), (0.008, 0.045, 0.5), 0.0)
    for z in (-0.17, 0.17):
        s.rod(COPPER, (0.484, 0.085, z), (0.493, 0.085, z), 0.013, sides=6)
    if is_guided:
        for z in (-1, 1):
            s.rod(STEEL, (0.455, 0.2, z * 0.362), (0.455, 0.3, z * 0.362), 0.02, sides=10)
            s.rod(SODIUM, (0.455, 0.3, z * 0.362), (0.455, 0.312, z * 0.362), 0.024, 0.018, sides=10)


def build(name):
    inputs, outputs, sorted_sides = JUNCTIONS[name]
    hooded = outputs + sorted_sides
    s = Shape("Body")
    # Coin k : entre les côtés k et k + 1.
    for k, (x, z) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        corner_post(s, x * POST_CENTER, z * POST_CENTER, k in hooded or (k + 1) % 4 in hooded)
    s.box(SHADOW, (0, 0.13, 0), (0.88, 0.04, 0.88), 0.0)
    for side in range(4):
        part = Shape("Side")
        has_reader = bool(sorted_sides) and side == BACK and side in inputs and side not in sorted_sides
        if side in inputs + outputs:
            open_side(part, side in inputs and side not in sorted_sides and not has_reader)
        else:
            closed_wall(part)
        if side in sorted_sides:
            sorted_hood(part, side in outputs)
        elif side in outputs:
            plain_hood(part)
        if has_reader:
            reader(part)
        merge(s, part, side)
    return s


def gate():
    """Porte : quatre montants, deux longerons rayés et une couronne où tourne l'aiguille."""
    s = Shape("Body")
    for x in (-1, 1):
        for z in (-1, 1):
            cx, cz = x * 0.448, z * 0.448
            extrude(s, CONCRETE, octagon(cx, cz, 0.052, 0.014), 0.0, 0.07, "y")
            s.box(STEEL, (cx, 0.082, cz), (0.08, 0.024, 0.08), 0.0)
            for side in (-1, 1):
                s.box(PAINT, (cx + side * 0.018, 0.25, cz), (0.01, 0.32, 0.052), 0.0)
            s.box(STEEL, (cx, 0.25, cz), (0.03, 0.32, 0.01), 0.0)
            s.rod(STEEL, (cx, 0.33, cz), (cx - x * 0.1, 0.42, cz), 0.009, sides=5)
    for z in (-1, 1):
        s.box(PAINT, (0, 0.44, z * 0.45), (0.96, 0.05, 0.07), 0.01)
        for x in (-1, 1):  # rayures de danger, aux deux bouts
            for i in range(4):
                s.box(SODIUM if i % 2 == 0 else SHADOW, (x * (0.425 - i * 0.045), 0.4655, z * 0.45), (0.045, 0.005, 0.072), 0.0)
        s.box(STEEL, (0, 0.466, z * 0.45), (0.36, 0.008, 0.05), 0.0)
        s.box(SIGNAL, (0, 0.471, z * 0.45), (0.32, 0.008, 0.024), 0.0)
    # Couronne de rotation : l'aiguille y est suspendue par ses deux bouts, rien ne la cache vue de dessus.
    s.ring(STEEL, (0, 0.462, 0), 0.408, 0.017, sides=32)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        x, z = math.cos(a), math.sin(a)
        s.rod(PAINT, (x * 0.41, 0.462, z * 0.41), (x * 0.6, 0.45, z * 0.6), 0.016, sides=6)
        s.rod(COPPER, (x * 0.408, 0.474, z * 0.408), (x * 0.408, 0.488, z * 0.408), 0.02, 0.015, sides=6)
    # Moteur d'orientation, sur un longeron, et son câble.
    s.rod(PAINT, (0.0, 0.47, -0.452), (0.0, 0.53, -0.452), 0.044, 0.038, sides=12)
    for y in (0.49, 0.508):
        s.rod(STEEL, (0.0, y - 0.004, -0.452), (0.0, y + 0.004, -0.452), 0.049, sides=12)
    s.rod(COPPER, (0.0, 0.53, -0.452), (0.0, 0.54, -0.452), 0.022, sides=8)
    s.tube(RUBBER, [(0.04, 0.5, -0.455), (0.1, 0.485, -0.47), (0.3, 0.478, -0.472), (0.42, 0.474, -0.46), (0.45, 0.4, -0.478)], [0.009] * 5, sides=4)
    return s


def gate_arm():
    """Aiguille de la porte : barre rayée pendue à la couronne. Origine au centre, au milieu de la barre."""
    s = Shape("Body")
    s.box(STEEL, (0, 0, 0), (0.78, 0.034, 0.05), 0.006)
    count = 8
    for i in range(count):
        x = (i - (count - 1) / 2) * 0.096
        if abs(x) > 0.05:
            s.box(SODIUM if i % 2 else SHADOW, (x, 0, 0), (0.094, 0.044, 0.064), 0.0)
    s.rod(STEEL, (0, -0.03, 0), (0, 0.045, 0), 0.052, sides=14)
    for x in (-1, 1):
        s.rod(RUBBER, (x * 0.395, -0.028, 0), (x * 0.395, 0.028, 0), 0.034, sides=10)
    return s


def sort_rest():
    """Posé sur un plateau : « tout le reste »."""
    s = Shape("Body")
    for z in (-0.06, 0, 0.06):
        s.rod(ENAMEL, (0, 0, z), (0, 0.016, z), 0.021, sides=12)
    return s


def sort_closed():
    """Posé sur un plateau : rien ne passe par ce côté."""
    s = Shape("Body")
    for turn in (-45, 45):
        s.box(SODIUM, (0, 0.008 + 0.0005 * turn / 45, 0), (0.03, 0.016, 0.15), 0.0, turn=turn)
    return s


def silicon():
    """Pierre pâle, en éclats."""
    s = Shape("Body")
    for x, z, height, radius, lean in ((0, 0, 0.17, 0.06, 0.02), (0.065, 0.03, 0.11, 0.045, 0.045), (-0.06, 0.035, 0.12, 0.048, -0.045),
                                       (0.01, -0.065, 0.1, 0.045, 0.01)):
        s.rod(GLASS, (x, 0, z), (x + lean, height * 0.65, z * 1.2), radius, radius * 0.85, sides=5)
        s.rod(GLASS, (x + lean, height * 0.65, z * 1.2), (x + lean * 1.4, height, z * 1.3), radius * 0.85, 0.008, sides=5)
    return s


def circuit():
    """Plaquette sombre, pistes de cuivre, une puce au centre."""
    s = Shape("Body")
    s.box(SHADOW, (0, 0.016, 0), (0.27, 0.028, 0.21), 0.006)
    s.box(STEEL, (0.02, 0.043, 0), (0.09, 0.03, 0.09), 0.006)
    for z in (-0.075, -0.045, 0.045, 0.075):
        s.box(COPPER, (0, 0.032, z), (0.23, 0.006, 0.012), 0.0)
    for x in (-0.115, -0.09):
        s.box(COPPER, (x, 0.033, 0), (0.012, 0.008, 0.17), 0.0)
    for z in (-0.035, 0.035):
        s.rod(ENAMEL, (-0.055, 0.03, z), (-0.055, 0.075, z), 0.016, sides=8)
    return s


def module():
    """Boîtier fermé à poignées : le produit fini le plus cher."""
    s = Shape("Body")
    s.box(PAINT, (0, 0.06, 0), (0.24, 0.11, 0.2), 0.016)
    s.box(STEEL, (0, 0.121, 0), (0.17, 0.014, 0.13), 0.005)
    s.box(COPPER, (0, 0.13, 0), (0.1, 0.008, 0.06), 0.0)
    for x in (-1, 1):
        s.box(STEEL, (x * 0.122, 0.07, 0), (0.014, 0.03, 0.1), 0.004)
    return s


FACETED = {"silicon"}
SMALL_PARTS = {part.__name__: part for part in (gate, gate_arm, sort_rest, sort_closed, silicon, circuit, module)}


def export(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shape = build(name) if name in JUNCTIONS else SMALL_PARTS[name]()
    obj = shape.to_object(name in FACETED)
    triangles = len(obj.data.polygons)
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{name:12} {triangles:5} triangles")


for model in [*JUNCTIONS, *SMALL_PARTS]:
    if len(sys.argv) < 2 or model in sys.argv[1:]:
        export(model)
