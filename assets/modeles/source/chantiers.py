"""Fabrique les grands chantiers dans assets/modeles/ : le château d'eau du village.

    pip install bpy==5.3.1
    python assets/modeles/source/chantiers.py [nom ...]

« Body » est le terrain, visible dès le début. Chaque étape apporte ses morceaux, « S<étape>_<rang> », que
visuels/machines/works_view.gd pose un à un au fil des livraisons. « Scaffold » disparaît une fois l'ouvrage fini.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import BUDGET, OUT, REACH, slab
from forme import CONCRETE, COPPER, ORE, PAINT, SHADOW, SIGNAL, STEEL, Shape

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


MODELS = [water_tower]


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
