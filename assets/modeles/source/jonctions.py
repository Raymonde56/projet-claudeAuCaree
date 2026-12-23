"""Fabrique les fusionneurs, les répartiteurs et les trieurs de convoyeurs dans assets/modeles/,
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

from forme import CONCRETE, COPPER, ENAMEL, GLASS, PAINT, SHADOW, SIGNAL, SODIUM, STEEL, Shape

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
POST_TOP = 0.26
# Le plus haut des objets transportés monte à 0,38.
HOOD_BOTTOM = 0.43
HOOD_THICKNESS = 0.05
HOOD_DEPTH = 0.15
SORT_DEPTH = 0.2
# Plateau d'un côté trié, repris dans visuels/convoyeurs/sort_signs.gd.
TRAY = 0.19


def chevron(s, tip, height, z=0.0, half_span=0.085, depth=0.06, thickness=0.036, direction=1):
    """Chevron plat d'un seul tenant, symétrique, pointe vers +X (ou -X), bouts coupés droit comme sur les tapis."""
    outline = [(0, 0), (-depth, half_span), (-depth - thickness, half_span), (-thickness, 0),
               (-depth - thickness, -half_span), (-depth, -half_span)]
    layers = [[s.bm.verts.new((tip + direction * x, y, z + side)) for x, side in outline] for y in (height, height + 0.008)]
    count = len(outline)
    # Deux bras : une face concave se découperait mal.
    faces = [s.bm.faces.new([layer[i] for i in arm]) for layer in layers for arm in ((0, 1, 2, 3), (0, 3, 4, 5))]
    faces += [s.bm.faces.new((layers[0][i], layers[0][(i + 1) % count], layers[1][(i + 1) % count], layers[1][i]))
              for i in range(count)]
    for face in faces:
        for loop in face.loops:
            loop[s.uv].uv = (ENAMEL + 0.5, 0.0)


def add_hood(part, is_exit, is_sorted):
    """Portique au-dessus d'un côté."""
    top = HOOD_BOTTOM + HOOD_THICKNESS
    hood = SORT_DEPTH if is_sorted else HOOD_DEPTH
    center = EDGE - 0.005 - hood / 2
    part.box(PAINT, (center, HOOD_BOTTOM + HOOD_THICKNESS / 2, 0), (hood, HOOD_THICKNESS, 2 * HALF_BELT), 0.01)
    direction = 1 if is_exit else -1
    if not is_sorted:
        chevron(part, center + 0.048, top)
        for z in (-1, 1):
            part.box(SIGNAL, (center, top + 0.002, z * 0.235), (0.026, 0.012, 0.17), 0.0)
        return
    part.box(STEEL, (center, top + 0.004, 0), (TRAY, 0.018, TRAY + 0.06), 0.006)
    part.box(SHADOW, (center, top + 0.0105, 0), (TRAY - 0.03, 0.008, TRAY + 0.03), 0.0)
    for z in (-1, 1):
        part.box(SIGNAL, (center, top + 0.006, z * 0.142), (TRAY, 0.012, 0.016), 0.0)
        chevron(part, center + direction * 0.044, top, z=z * 0.245, half_span=0.075, depth=0.054, thickness=0.034, direction=direction)


def add_reader(part):
    """Œil de lecture à l'entrée d'un répartiteur trieur : une barre fine, sans flèche."""
    for z in (-1, 1):
        part.box(STEEL, (0.4, 0.34, z * POST_CENTER), (0.035, 0.18, 0.035), 0.005)
    part.box(STEEL, (0.4, HOOD_BOTTOM + 0.015, 0), (0.04, 0.03, 0.9), 0.006)
    part.box(PAINT, (0.4, HOOD_BOTTOM + 0.018, 0), (0.08, 0.05, 0.16), 0.01)
    part.box(SIGNAL, (0.4, HOOD_BOTTOM + 0.044, 0), (0.03, 0.01, 0.1), 0.0)


def add_side(s, side, is_open, is_exit, is_sorted, has_reader):
    """Un côté de la cellule, dessiné vers +X puis tourné."""
    part = Shape("Side")
    # Bas de caisse sous le tapis.
    part.box(PAINT, (0.455, 0.085, 0), (0.05, 0.1, 0.72), 0.008)
    if not is_open:
        part.box(STEEL, (HALF_BELT + RAIL_WIDTH / 2, 0.165, 0), (RAIL_WIDTH, 2 * (RAIL_TOP - 0.165), 0.72), 0.01)
        part.box(PAINT, (0.44, 0.185, 0), (0.08, 0.13, 0.72), 0.012)
        for z in (-0.22, 0, 0.22):
            part.box(STEEL, (0.484, 0.185, z), (0.012, 0.06, 0.09), 0.004)
    if is_exit or is_sorted:
        add_hood(part, is_exit, is_sorted)
    if has_reader:
        add_reader(part)
    merge(s, part, side)


def merge(s, part, quarter_turns):
    """Ajoute `part` à `s`, tournée dans le sens horaire vu de dessus."""
    part.bm.transform(Matrix.Rotation(-quarter_turns * math.pi / 2, 4, "Y"))
    mesh = bpy.data.meshes.new("part")
    part.bm.to_mesh(mesh)
    part.bm.free()
    s.bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)


def build(name):
    inputs, outputs, sorted_sides = JUNCTIONS[name]
    hooded = outputs + sorted_sides
    s = Shape("Body")
    for x in (-1, 1):
        for z in (-1, 1):
            s.box(CONCRETE, (x * POST_CENTER, 0.03, z * POST_CENTER), (POST, 0.06, POST), 0.012)
            s.box(PAINT, (x * POST_CENTER, 0.15, z * POST_CENTER), (POST, 0.2, POST), 0.02)
            s.box(STEEL, (x * POST_CENTER, POST_TOP - 0.01, z * POST_CENTER), (POST - 0.03, 0.03, POST - 0.03), 0.008)
    # Poteaux et têtes d'angle, partagés par deux portiques voisins.
    for corner in range(4):
        if corner in hooded or (corner + 1) % 4 in hooded:
            part = Shape("Corner")
            part.box(STEEL, (POST_CENTER, (POST_TOP + HOOD_BOTTOM) / 2, POST_CENTER),
                     (0.06, HOOD_BOTTOM - POST_TOP + 0.02, 0.06), 0.008)
            part.box(PAINT, (POST_CENTER - 0.005, HOOD_BOTTOM + HOOD_THICKNESS / 2 + 0.004, POST_CENTER - 0.005),
                     (POST - 0.01, HOOD_THICKNESS + 0.008, POST - 0.01), 0.014)
            merge(s, part, corner)
    # Fond sombre sous les tapis et les galets.
    s.box(SHADOW, (0, 0.13, 0), (0.88, 0.04, 0.88), 0.0)
    for side in range(4):
        add_side(s, side, side in inputs + outputs, side in outputs, side in sorted_sides,
                 bool(sorted_sides) and side == BACK and side not in sorted_sides and side in inputs)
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
SMALL_PARTS = {part.__name__: part for part in (sort_rest, sort_closed, silicon, circuit, module)}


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
