"""Fabrique le village des verriers dans assets/modeles/ : sablière, four à verre, leurs produits (sable, verre), le
gisement de sable et la verrière, grand chantier du village :

    pip install bpy==5.3.1
    python assets/modeles/source/verriers.py [nom ...]

Mêmes règles que batiments.py et chantiers.py. L'avant, côté sortie, regarde +X.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from batiments import BUDGET, OUT, REACH, bolts, outlet, slab, strip
from forme import CONCRETE, COPPER, COVERALL, EMBER, GLASS, ORE, PAINT, RUBBER, SHADOW, SIGNAL, STEEL, Shape
from machines import lathe

# La toile claire des combinaisons : la seule matière mate et pâle, le sable s'y reconnaît sans couleur nouvelle.
SAND = COVERALL
CARGO_BUDGET = 250  # ce qui roule sur les tapis se compte par centaines
CORNERS = [(1, 1), (-1, 1), (-1, -1), (1, -1)]


def heap(s, center, radius, height, seed=0):
    """Tas de sable : une boule aplatie, à peine irrégulière."""
    s.ball(SAND, center, radius, (1.0, height / radius, 1.0), detail=2, rough=0.05, seed=seed)


def sand_pit():
    """Sablière : une roue à godets puise le sable d'un côté et le verse dans la trémie de sortie."""
    s = Shape("Body")
    slab(s)
    s.box(SHADOW, (-0.2, 0.1, 0), (0.46, 0.012, 0.5), 0.0)
    heap(s, (-0.3, 0.09, 0.02), 0.17, 0.09, 1)
    heap(s, (-0.12, 0.09, -0.16), 0.1, 0.05, 2)
    # Deux flasques portent l'axe de la roue.
    for z in (-1, 1):
        s.box(PAINT, (-0.1, 0.34, z * 0.25), (0.3, 0.5, 0.05), 0.012, top=(0.4, 1.0))
        s.rod(COPPER, (-0.1, 0.56, z * 0.225), (-0.1, 0.56, z * 0.3), 0.05, sides=12)
        s.rod(STEEL, (0.02, 0.14, z * 0.25), (0.2, 0.5, z * 0.2), 0.018, sides=6)
    s.box(STEEL, (0.02, 0.13, 0.36), (0.3, 0.07, 0.12), 0.01)
    s.rod(PAINT, (-0.12, 0.23, 0.37), (0.12, 0.23, 0.37), 0.07, sides=12)
    s.rod(STEEL, (0.12, 0.23, 0.37), (0.14, 0.23, 0.37), 0.055, sides=12)
    # Trémie à claire-voie, pleine de sable.
    s.box(PAINT, (0.27, 0.27, 0), (0.24, 0.32, 0.4), 0.018)
    s.box(STEEL, (0.27, 0.44, 0), (0.28, 0.03, 0.44), 0.006)
    heap(s, (0.27, 0.45, 0), 0.13, 0.08, 3)
    for z in (-1, 1):
        s.box(STEEL, (0.27, 0.28, z * 0.202), (0.16, 0.14, 0.01), 0.0)
    strip(s, (0.375, 0.47, 0), 0.24, "z")
    outlet(s)
    bolts(s, [(a * 0.38, 0.094, b * 0.4) for a, b in CORNERS])
    m = Shape("Moving")  # roue à godets : tourne sur l'axe Z
    m.rod(STEEL, (0, 0, -0.26), (0, 0, 0.26), 0.026, sides=8)
    for z in (-1, 1):
        m.ring(STEEL, (0, 0, z * 0.15), 0.3, 0.016, axis="Z", sides=20, tube_sides=4)
        for k in range(4):
            a = math.pi / 4 * k
            m.rod(PAINT, (math.cos(a) * -0.3, math.sin(a) * -0.3, z * 0.15), (math.cos(a) * 0.3, math.sin(a) * 0.3, z * 0.15), 0.014, sides=5)
    for k in range(8):
        a = math.pi / 4 * k
        m.box(PAINT, (math.cos(a) * 0.31, math.sin(a) * 0.31, 0), (0.1, 0.12, 0.27), 0.01, top=(0.75, 0.95), tilt=math.degrees(a))
    return [(s, None), (m, (-0.1, 0.56, 0))]


def glass_furnace():
    """Four à verre : une coupole de brique cerclée, trois ouvreaux de braise, un plateau de verres qui tourne devant."""
    s = Shape("Body")
    slab(s, (0.92, 0.9))
    cx = -0.12
    s.rod(STEEL, (cx, 0.09, 0), (cx, 0.13, 0), 0.32, sides=18)
    # Coupole basse et ronde : rien à voir avec le haut fourneau élancé de la fonderie.
    lathe(s, CONCRETE, [(0.12, 0.3), (0.36, 0.305), (0.52, 0.27), (0.65, 0.19), (0.72, 0.1)], (cx, 0))
    for y, r in ((0.2, 0.306), (0.44, 0.297)):
        s.ring(STEEL, (cx, y, 0), r, 0.015, sides=18, tube_sides=3)
    for angle in (90, 180, 270):  # ouvreaux, et la canne de souffleur posée dans celui du sud
        c, d = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        s.rod(STEEL, (cx + c * 0.28, 0.33, d * 0.28), (cx + c * 0.325, 0.33, d * 0.325), 0.085, 0.08, sides=12)
        s.rod(EMBER, (cx + c * 0.322, 0.33, d * 0.322), (cx + c * 0.33, 0.33, d * 0.33), 0.055, sides=12)
    s.rod(COPPER, (cx, 0.33, 0.33), (cx + 0.1, 0.26, 0.46), 0.011, sides=6)
    # Cheminée conique au sommet.
    s.rod(CONCRETE, (cx, 0.7, 0), (cx, 0.8, 0), 0.105, 0.085, sides=14)
    s.rod(STEEL, (cx, 0.8, 0), (cx, 1.16, 0), 0.07, 0.055, sides=12)
    s.ring(STEEL, (cx, 0.95, 0), 0.066, 0.01, sides=10, tube_sides=3)
    for a in (30, 150, 270):
        c, d = math.cos(math.radians(a)) * 0.05, math.sin(math.radians(a)) * 0.05
        s.rod(STEEL, (cx + c, 1.15, d), (cx + c, 1.2, d), 0.006, sides=4)
    s.rod(PAINT, (cx, 1.2, 0), (cx, 1.24, 0), 0.09, 0.02, sides=12)
    # Table de refroidissement devant la bouche, et son auvent.
    s.box(EMBER, (0.185, 0.36, 0), (0.012, 0.1, 0.18), 0.0)
    s.box(STEEL, (0.2, 0.44, 0), (0.08, 0.035, 0.3), 0.006)
    for z in (-1, 1):
        s.box(STEEL, (0.18, 0.28, z * 0.13), (0.06, 0.34, 0.04), 0.0)
    s.box(PAINT, (0.28, 0.17, 0), (0.2, 0.15, 0.42), 0.014)
    s.rod(STEEL, (0.28, 0.24, 0), (0.28, 0.27, 0), 0.05, sides=10)
    strip(s, (0.2, 0.47, 0), 0.2, "z")
    outlet(s, 0.24)
    # Caisse de sable et cadran.
    s.box(PAINT, (-0.36, 0.15, -0.36), (0.16, 0.12, 0.14), 0.01)
    heap(s, (-0.36, 0.2, -0.36), 0.065, 0.045, 5)
    s.pipe(COPPER, [(0.1, 0.1, -0.36), (0.1, 0.42, -0.36), (cx + 0.12, 0.55, -0.2)], 0.018, sides=6)
    m = Shape("Moving")  # plateau : quatre verres refroidissent en tournant
    m.rod(STEEL, (0, 0, 0), (0, 0.016, 0), 0.105, sides=16)
    for k in range(4):
        a = math.pi / 2 * k + 0.4
        x, z = math.cos(a) * 0.062, math.sin(a) * 0.062
        m.rod(GLASS, (x, 0.016, z), (x, 0.05, z), 0.02, 0.028, sides=8)
        m.rod(GLASS, (x, 0.05, z), (x, 0.085, z), 0.028, 0.012, sides=8)
    return [(s, None), (m, (0.28, 0.27, 0))]


def sand():
    """Sac de sable ouvert : le tas dépasse du bord."""
    s = Shape("Body")
    s.rod(STEEL, (0, 0, 0), (0, 0.085, 0), 0.085, 0.112, sides=9)
    s.rod(SHADOW, (0, 0.085, 0), (0, 0.092, 0), 0.115, sides=9)
    s.rod(SAND, (0, 0.09, 0), (0, 0.15, 0), 0.1, 0.022, sides=9)
    return [(s, None)]


def glass():
    """Trois vitres debout dans leur châssis."""
    s = Shape("Body")
    s.box(STEEL, (0, 0.012, 0), (0.22, 0.024, 0.2), 0.0)
    for x in (-0.06, 0.0, 0.06):
        s.box(GLASS, (x, 0.115, 0), (0.016, 0.18, 0.18), 0.0, tilt=6)
    for z in (-1, 1):
        s.box(PAINT, (0, 0.06, z * 0.098), (0.2, 0.075, 0.014), 0.0)
    return [(s, None)]


def sand_deposit():
    """Banc de sable clair : des dunes basses, quelques galets."""
    s = Shape("Body")
    for i, (x, z, r, h) in enumerate(((-0.14, -0.1, 0.32, 0.12), (0.2, 0.14, 0.27, 0.1), (-0.12, 0.28, 0.19, 0.07), (0.24, -0.26, 0.18, 0.06))):
        s.ball(SAND, (x, -0.012, z), r, (1.1, h / r, 0.9), detail=2, rough=0.04, seed=i + 11)
    for i, (x, z, r) in enumerate(((0.38, -0.02, 0.04), (-0.38, 0.12, 0.05), (0.06, -0.36, 0.035), (-0.3, -0.34, 0.04))):
        s.ball(CONCRETE, (x, 0.006, z), r, (1.2, 0.7, 1.0), detail=1, rough=0.08, seed=i + 3)
    return [(s, None)]


# --- Verrière ---

LONG, WIDE = 0.92, 0.66  # nef
EAVES, RIDGE = 0.52, 0.9
BAYS = 5


def bay(rank):
    return -LONG / 2 + LONG * rank / BAYS


def pane(s, corners, inset=0.012):
    """Vitre mince entre quatre points, un peu en retrait de son châssis."""
    middle = [sum(p[i] for p in corners) / 4 for i in range(3)]
    inner = [tuple(p[i] + (middle[i] - p[i]) * inset * 8 for i in range(3)) for p in corners]
    a, b, c = (inner[k] for k in range(3))
    u, v = [b[i] - a[i] for i in range(3)], [c[i] - a[i] for i in range(3)]
    n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    size = math.sqrt(sum(w * w for w in n))
    off = [w / size * 0.004 for w in n]
    before = set(s.bm.faces)
    front = [s.bm.verts.new([p[i] + off[i] for i in range(3)]) for p in inner]
    back = [s.bm.verts.new([p[i] - off[i] for i in range(3)]) for p in inner]
    s.bm.faces.new(front)
    s.bm.faces.new(back[::-1])
    for k in range(4):
        s.bm.faces.new((front[k - 1], back[k - 1], back[k], front[k]))
    from mathutils import Matrix
    s._finish([f for f in s.bm.faces if f not in before], GLASS, Matrix.Identity(4))


def glasshouse():
    """Verrière : une nef de fer et de verre sur un muret, le vieux four à main au milieu, des lampes sous le faîtage."""
    half = WIDE / 2
    body = Shape("Body")
    slab(body, (1.04, 0.98), 0.05, 0.05)
    body.box(SHADOW, (0, 0.067, 0), (LONG + 0.02, 0.008, WIDE + 0.02), 0.0)

    scaffold = Shape("Scaffold")
    x, z = 0.5, 0.44
    for a, b in CORNERS:
        scaffold.rod(STEEL, (a * x, 0.05, b * z), (a * x, 0.96, b * z), 0.01, sides=5, caps=False)
    for height in (0.45, 0.9):
        for i in range(4):
            (a, b), (c, d) = CORNERS[i], CORNERS[(i + 1) % 4]
            scaffold.rod(STEEL, (a * x, height, b * z), (c * x, height, d * z), 0.007, sides=4, caps=False)
    for side in (-1, 1):
        scaffold.box(ORE, (0, 0.462, side * z), (0.98, 0.016, 0.07), 0.0)

    # Charpente : muret, poteaux, arbalétriers, sablières et faîtage.
    base, posts, rafters, ridge = Shape("S1_0"), Shape("S1_1"), Shape("S1_2"), Shape("S1_3")
    for side in (-1, 1):
        base.box(CONCRETE, (0, 0.12, side * half), (LONG, 0.11, 0.05), 0.004)
        base.box(CONCRETE, (side * LONG / 2, 0.12, 0), (0.05, 0.11, WIDE), 0.004)
        ridge.rod(STEEL, (-LONG / 2, EAVES, side * half), (LONG / 2, EAVES, side * half), 0.013, sides=6)
        for rank in range(BAYS + 1):
            posts.box(STEEL, (bay(rank), 0.34, side * half), (0.024, 0.36, 0.024), 0.0)
            rafters.rod(STEEL, (bay(rank), EAVES, side * half), (bay(rank), RIDGE, 0), 0.012, sides=5)
    ridge.rod(STEEL, (-LONG / 2, RIDGE, 0), (LONG / 2, RIDGE, 0), 0.018, sides=6)
    for rank in range(1, BAYS):
        ridge.rod(COPPER, (bay(rank), EAVES, -half), (bay(rank), EAVES, half), 0.006, sides=4)

    # Vitres : murs, versant nord, versant sud, pignons.
    walls, north, south, gables = Shape("S2_0"), Shape("S2_1"), Shape("S2_2"), Shape("S2_3")
    for rank in range(BAYS):
        a, b = bay(rank), bay(rank + 1)
        for side, slope in ((-1, north), (1, south)):
            pane(walls, [(a, 0.18, side * half), (b, 0.18, side * half), (b, EAVES, side * half), (a, EAVES, side * half)])
            pane(slope, [(a, EAVES, side * half), (b, EAVES, side * half), (b, RIDGE, 0), (a, RIDGE, 0)])
    for side in (-1, 1):
        x = side * LONG / 2
        for lane in (-1, 1):
            pane(gables, [(x, 0.18, lane * half), (x, 0.18, lane * 0.1), (x, 0.78, lane * 0.1), (x, EAVES, lane * half)])
        gables.box(STEEL, (x, 0.5, 0), (0.02, 0.05, 0.2), 0.0)
        for lane in (-1, 1):
            gables.box(STEEL, (x, 0.32, lane * 0.1), (0.02, 0.32, 0.02), 0.0)

    # Dedans : le four à main, les établis, la porte, les lampes.
    oven = Shape("S3_0")
    lathe(oven, CONCRETE, [(0.07, 0.13), (0.2, 0.13), (0.29, 0.09), (0.34, 0.04)], (0, 0))
    oven.rod(EMBER, (0.125, 0.18, 0), (0.137, 0.18, 0), 0.035, sides=10)
    oven.rod(STEEL, (0, 0.33, 0), (0, 0.99, 0), 0.026, sides=8)
    oven.rod(PAINT, (0, 0.99, 0), (0, 1.02, 0), 0.045, 0.01, sides=8)
    benches = Shape("S3_1")
    for side in (-1, 1):
        benches.box(PAINT, (side * 0.3, 0.17, 0), (0.12, 0.02, 0.4), 0.0)
        for lane in (-1, 1):
            benches.box(STEEL, (side * 0.3, 0.12, lane * 0.16), (0.1, 0.09, 0.02), 0.0)
        for k in range(4):
            benches.rod(GLASS, (side * 0.3, 0.18, -0.14 + 0.09 * k), (side * 0.3, 0.24, -0.14 + 0.09 * k), 0.018, 0.026, sides=7)
    door = Shape("S3_2")
    door.box(PAINT, (LONG / 2 + 0.012, 0.3, 0), (0.014, 0.3, 0.17), 0.0)
    door.box(PAINT, (LONG / 2 + 0.03, 0.54, 0), (0.05, 0.014, 0.26), 0.0)
    lights = Shape("S3_3")
    for rank in range(BAYS):
        middle = (bay(rank) + bay(rank + 1)) / 2
        if rank == BAYS // 2:
            continue
        lights.rod(STEEL, (middle, 0.72, 0), (middle, RIDGE, 0), 0.005, sides=4)
        lights.ball(SIGNAL, (middle, 0.7, 0), 0.034)
    lights.box(SIGNAL, (LONG / 2 + 0.05, 0.528, 0), (0.012, 0.012, 0.2), 0.0)
    return [(part, None) for part in (body, scaffold, base, posts, rafters, ridge, walls, north, south, gables, oven, benches, door, lights)]


CARGO = {"sand", "glass"}
MODELS = [sand_pit, glass_furnace, sand, glass, sand_deposit, glasshouse]


def export(build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    name, triangles, reach = build.__name__, 0, 0.0
    for shape, pivot in build():
        obj = shape.to_object()
        if pivot:
            obj.location = (pivot[0], -pivot[2], pivot[1])
        triangles += len(obj.data.polygons)
        if shape.name != "Moving":
            reach = max([reach] + [max(abs(v.co.x), abs(v.co.y)) for v in obj.data.vertices])
    budget = CARGO_BUDGET if name in CARGO else BUDGET
    print(f"{name:14} {triangles:5} triangles, portée {reach:.3f}")
    assert triangles <= budget, f"{name} : {triangles} triangles"
    assert reach <= REACH, f"{name} dépasse de sa cellule : {reach:.3f} m"
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True,
                              export_materials="NONE", export_animations=False)


if __name__ == "__main__":
    for model in MODELS:
        if len(sys.argv) < 2 or model.__name__ in sys.argv[1:]:
            export(model)
