"""Fabrique les fusionneurs et les répartiteurs de convoyeurs dans assets/modeles/ :
    python jonctions.py [nom ...]

Une cellule chacun, quatre côtés. Un portique fléché couvre chaque sortie ; une entrée reste basse et ouverte.
Les tapis, les rouleaux et les galets, qui bougent, sont dans visuels/convoyeurs/junction_mesh.gd.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

from forme import CONCRETE, ENAMEL, PAINT, SHADOW, SIGNAL, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 1500

# Quarts de tour dans le sens horaire vu de dessus, depuis +X.
FRONT, RIGHT, BACK, LEFT = range(4)
# Pièce -> (entrées, sorties).
JUNCTIONS = {
    "merger_2": ((LEFT, RIGHT), (FRONT,)),
    "merger_3": ((BACK, LEFT, RIGHT), (FRONT,)),
    "splitter_2": ((BACK,), (LEFT, RIGHT)),
    "splitter_3": ((BACK,), (FRONT, LEFT, RIGHT)),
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


def add_side(s, side, is_open, is_exit):
    """Un côté de la cellule, dessiné vers +X puis tourné."""
    part = Shape("Side")
    # Bas de caisse sous le tapis.
    part.box(PAINT, (0.455, 0.085, 0), (0.05, 0.1, 0.72), 0.008)
    if not is_open:
        part.box(STEEL, (HALF_BELT + RAIL_WIDTH / 2, 0.165, 0), (RAIL_WIDTH, 2 * (RAIL_TOP - 0.165), 0.72), 0.01)
        part.box(PAINT, (0.44, 0.185, 0), (0.08, 0.13, 0.72), 0.012)
        for z in (-0.22, 0, 0.22):
            part.box(STEEL, (0.484, 0.185, z), (0.012, 0.06, 0.09), 0.004)
    if is_exit:
        top = HOOD_BOTTOM + HOOD_THICKNESS
        center = EDGE - 0.005 - HOOD_DEPTH / 2
        part.box(PAINT, (center, HOOD_BOTTOM + HOOD_THICKNESS / 2, 0), (HOOD_DEPTH, HOOD_THICKNESS, 2 * HALF_BELT), 0.01)
        for z in (-1, 1):
            # Chevron vers l'extérieur, le même signe que sur les tapis.
            part.box(ENAMEL, (center, top + 0.002, z * 0.052), (0.032, 0.014, 0.135), 0.0, turn=-z * 50)
            part.box(SIGNAL, (center, top + 0.002, z * 0.235), (0.026, 0.012, 0.17), 0.0)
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
    inputs, outputs = JUNCTIONS[name]
    s = Shape("Body")
    for x in (-1, 1):
        for z in (-1, 1):
            s.box(CONCRETE, (x * POST_CENTER, 0.03, z * POST_CENTER), (POST, 0.06, POST), 0.012)
            s.box(PAINT, (x * POST_CENTER, 0.15, z * POST_CENTER), (POST, 0.2, POST), 0.02)
            s.box(STEEL, (x * POST_CENTER, POST_TOP - 0.01, z * POST_CENTER), (POST - 0.03, 0.03, POST - 0.03), 0.008)
    # Poteaux et têtes d'angle, partagés par deux portiques voisins.
    for corner in range(4):
        if corner in outputs or (corner + 1) % 4 in outputs:
            part = Shape("Corner")
            part.box(STEEL, (POST_CENTER, (POST_TOP + HOOD_BOTTOM) / 2, POST_CENTER),
                     (0.06, HOOD_BOTTOM - POST_TOP + 0.02, 0.06), 0.008)
            part.box(PAINT, (POST_CENTER - 0.005, HOOD_BOTTOM + HOOD_THICKNESS / 2 + 0.004, POST_CENTER - 0.005),
                     (POST - 0.01, HOOD_THICKNESS + 0.008, POST - 0.01), 0.014)
            merge(s, part, corner)
    # Fond sombre sous les tapis et les galets.
    s.box(SHADOW, (0, 0.13, 0), (0.88, 0.04, 0.88), 0.0)
    for side in range(4):
        add_side(s, side, side in inputs + outputs, side in outputs)
    return s


def export(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = build(name).to_object()
    triangles = len(obj.data.polygons)
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)
    print(f"{name:12} {triangles:5} triangles")


for junction in JUNCTIONS:
    if len(sys.argv) < 2 or junction in sys.argv[1:]:
        export(junction)
