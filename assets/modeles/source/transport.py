"""Fabrique le camion, sa roue, le quai et le muret de l'usine dans assets/modeles/ (essai de l'Issue 105) :

    pip install bpy==5.3.1
    python assets/modeles/source/transport.py [nom ...]

Mêmes règles que construire.py. Le camion regarde vers +X ; ses roues sont à part, visuels/transport/ les fait tourner.
Le quai est dessiné route derrière lui (-X), puis retourné à l'export : son avant (+X) regarde la route, comme dans la
simulation. Son plateau est à la hauteur du tapis.
"""
import sys
from math import pi
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
from batiments import bolts, extrude, hazard, slab
from forme import CONCRETE, ENAMEL, GLASS, PAINT, RUBBER, SCARF, SHADOW, SIGNAL, SODIUM, STEEL, Shape

OUT = Path(__file__).resolve().parent.parent
BUDGET = 2500
REACH = 0.53
WHEEL_RADIUS = 0.115


def truck():
    """Camion à cabine avancée et benne ouverte : on compte la cargaison depuis la caméra haute."""
    s = Shape("Body")
    # Châssis : deux longerons, traverses, essieux.
    for z in (-0.12, 0.12):
        s.box(STEEL, (-0.03, 0.15, z), (1.36, 0.05, 0.035), 0.006)
    for x in (-0.62, -0.2, 0.2):
        s.box(STEEL, (x, 0.15, 0), (0.05, 0.035, 0.24), 0.0)
    for x in (-0.44, 0.5):
        s.rod(SHADOW, (x, WHEEL_RADIUS, -0.24), (x, WHEEL_RADIUS, 0.24), 0.022, sides=8)
    # Réservoir d'un côté, coffre de batteries de l'autre.
    s.rod(STEEL, (-0.12, 0.125, 0.225), (0.2, 0.125, 0.225), 0.052, sides=10)
    s.box(PAINT, (0.04, 0.125, -0.225), (0.3, 0.1, 0.09), 0.01)
    # Benne : plancher de tôle, ridelles basses à montants, hayon.
    s.box(STEEL, (-0.24, 0.192, 0), (0.98, 0.028, 0.58), 0.006)
    for z in (-0.283, 0.283):
        s.box(PAINT, (-0.24, 0.275, z), (0.98, 0.14, 0.022), 0.005)
        s.box(STEEL, (-0.24, 0.35, z), (1.0, 0.018, 0.034), 0.004)
        for i in range(5):
            s.box(STEEL, (-0.7 + i * 0.23, 0.272, z * 1.045), (0.026, 0.15, 0.014), 0.0)
    for x, high in ((-0.722, 0.14), (0.242, 0.26)):
        s.box(PAINT, (x, 0.205 + high / 2, 0), (0.022, high, 0.57), 0.005)
        s.box(STEEL, (x, 0.21 + high, 0), (0.034, 0.018, 0.6), 0.004)
    # Cabine : profil à pare-brise incliné, capot court, toit plat.
    extrude(s, PAINT, [(0.3, 0.17), (0.715, 0.17), (0.735, 0.33), (0.665, 0.52), (0.625, 0.56), (0.3, 0.56)], -0.265, 0.265)
    s.box(STEEL, (0.51, 0.155, 0), (0.45, 0.05, 0.5), 0.01)
    # Pare-brise et vitres sombres : personne ne se voit au volant.
    s.box(SHADOW, (0.703, 0.43, 0), (0.014, 0.155, 0.45), 0.003, tilt=20)
    s.box(GLASS, (0.708, 0.43, 0), (0.01, 0.125, 0.41), 0.0, tilt=20)
    for z in (-0.267, 0.267):
        s.box(SHADOW, (0.5, 0.44, z), (0.21, 0.13, 0.008), 0.003)
        s.box(GLASS, (0.5, 0.44, z * 1.012), (0.18, 0.1, 0.006), 0.0)
        s.box(STEEL, (0.5, 0.255, z), (0.26, 0.012, 0.01), 0.0)
        s.box(STEEL, (0.41, 0.33, z * 1.01), (0.045, 0.012, 0.012), 0.0)
        # Rétroviseurs et marchepieds.
        s.box(STEEL, (0.665, 0.45, z * 1.12), (0.018, 0.085, 0.034), 0.003)
        s.rod(STEEL, (0.655, 0.48, z), (0.665, 0.48, z * 1.12), 0.006, sides=5)
    # Passages de roue.
    for x, y in ((-0.44, 0.0), (0.5, 0.0)):
        for z in (-0.262, 0.262):
            s.box(RUBBER, (x, 0.243, z), (0.27, 0.014, 0.05), 0.003)
    # Calandre, pare-chocs, phares et feux.
    s.box(SHADOW, (0.733, 0.275, 0), (0.012, 0.085, 0.26), 0.0)
    for y in (0.25, 0.275, 0.3):
        s.box(STEEL, (0.739, y, 0), (0.008, 0.008, 0.26), 0.0)
    s.box(STEEL, (0.735, 0.17, 0), (0.05, 0.065, 0.56), 0.01)
    for z in (-0.2, 0.2):
        s.box(STEEL, (0.735, 0.245, z), (0.016, 0.062, 0.095), 0.004)
        s.box(SIGNAL, (0.744, 0.245, z), (0.01, 0.042, 0.075), 0.0)
        s.box(STEEL, (-0.72, 0.165, z * 1.15), (0.03, 0.05, 0.1), 0.004)
        s.box(SCARF, (-0.737, 0.165, z * 1.15), (0.008, 0.032, 0.075), 0.0)
    # Le liseré de l'IA court sur le toit : elle conduit.
    s.box(STEEL, (0.47, 0.568, 0), (0.2, 0.02, 0.32), 0.005)
    s.box(SIGNAL, (0.47, 0.58, 0), (0.035, 0.012, 0.26), 0.0)
    s.box(ENAMEL, (-0.24, 0.275, 0.2955), (0.2, 0.07, 0.004), 0.0)
    s.box(ENAMEL, (-0.24, 0.275, -0.2955), (0.2, 0.07, 0.004), 0.0)
    return s


def truck_wheel():
    """Roue du camion, axe le long de Z, centrée sur son moyeu."""
    s = Shape("Body")
    s.rod(RUBBER, (0, 0, -0.035), (0, 0, 0.035), WHEEL_RADIUS, sides=16)
    for z in (-0.037, 0.037):
        s.rod(STEEL, (0, 0, z * 0.9), (0, 0, z), WHEEL_RADIUS * 0.6, sides=10)
        s.box(SHADOW, (0, 0, z), (WHEEL_RADIUS * 0.95, 0.02, 0.006), 0.0)
        s.box(SHADOW, (0, 0, z), (0.02, WHEEL_RADIUS * 0.95, 0.006), 0.0)
    return s


def dock():
    """Quai : plateau à rouleaux à hauteur de tapis, butoirs et portique côté route."""
    s = Shape("Body")
    slab(s)
    s.box(CONCRETE, (-0.03, 0.12, 0), (0.86, 0.1, 0.8), 0.015)
    for z in (-0.39, 0.39):
        s.box(STEEL, (-0.03, 0.185, z), (0.9, 0.06, 0.04), 0.006)
    # Rouleaux, du bord de la route jusqu'aux tapis.
    for i in range(9):
        x = -0.44 + i * 0.105
        s.rod(STEEL, (x, 0.175, -0.365), (x, 0.175, 0.365), 0.026, sides=8)
    # Lèvre et butoirs, face au camion.
    s.box(STEEL, (-0.495, 0.178, 0), (0.06, 0.02, 0.74), 0.004)
    for z in (-0.3, 0.3):
        s.box(RUBBER, (-0.495, 0.09, z), (0.05, 0.1, 0.12), 0.01)
    hazard(s, (-0.465, -0.36), (0.0, 0.09), 9, 0.191, (0.03, 0.006, 0.09))
    # Portique : deux poteaux, une poutre, la lampe de l'IA vers la route.
    for z in (-0.44, 0.44):
        s.box(STEEL, (-0.36, 0.39, z), (0.06, 0.62, 0.05), 0.006)
        s.box(STEEL, (-0.36, 0.1, z), (0.12, 0.03, 0.08), 0.004)
        bolts(s, [(-0.4, 0.112, z), (-0.32, 0.112, z)])
    s.box(PAINT, (-0.36, 0.675, 0), (0.085, 0.085, 0.95), 0.01)
    s.box(STEEL, (-0.41, 0.675, 0), (0.02, 0.05, 0.5), 0.0)
    s.box(SIGNAL, (-0.42, 0.675, 0), (0.014, 0.03, 0.46), 0.0)
    s.box(SIGNAL, (-0.36, 0.72, 0), (0.026, 0.012, 0.6), 0.0)
    # Pupitre de l'ancien chef de quai.
    s.box(PAINT, (0.36, 0.31, 0.42), (0.1, 0.22, 0.07), 0.008)
    s.box(SODIUM, (0.36, 0.43, 0.42), (0.05, 0.014, 0.04), 0.0)
    return s


def yard_wall():
    """Muret d'enceinte d'une cellule, le long de X : la dalle de l'usine a un bord."""
    s = Shape("Body")
    s.box(CONCRETE, (0, 0.17, 0), (1.0, 0.34, 0.1), 0.012)
    s.box(STEEL, (0, 0.352, 0), (1.0, 0.024, 0.13), 0.004)
    for x in (-0.25, 0.25):
        s.box(CONCRETE, (x, 0.15, 0), (0.09, 0.3, 0.15), 0.01)
    return s


MODELS = [truck, truck_wheel, dock, yard_wall]
TURNED = {"dock"}


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name = build.__name__
    obj = build().to_object()
    if name in TURNED:
        # Repère de Blender : un demi-tour autour de la verticale.
        obj.data.transform(Matrix.Rotation(pi, 4, "Z"))
    triangles = len(obj.data.polygons)
    reach = max(max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices)
    print(f"{name:12} {triangles:5} triangles, déborde de {reach:.3f} m")
    assert triangles <= BUDGET, f"{name} : {triangles} triangles"
    assert name == "truck" or reach <= REACH, f"{name} dépasse de sa cellule : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
