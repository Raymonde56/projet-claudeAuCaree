"""Corps humain libre (MakeHuman, CC0) adapté au squelette de FigureRig : bras, manches et torse d'une seule surface.

`humain.npz` contient le corps, la combinaison et les chaussures d'origine (voir extraire_humain.py et assets/CREDITS.md).
Repère d'origine : décimètres, X vers la gauche du personnage, Y vers le haut, Z vers l'avant."""
import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PART_COUNT = 26
PELVIS, TORSO, HEAD = 0, 1, 2
ARMS = {-1: 3, 1: 5}
THIGHS = {-1: 7, 1: 9}
FEET = {-1: 11, 1: 12}
HANDS = {-1: 16, 1: 21}
# Dans le modèle, les bras sont écartés du corps : la manche ne se froisse ni bras ballants ni bras levés. Comme FigureRig.REST_SPREAD.
SPREAD = math.radians(40)
SHOULDER = np.array((0.0, 0.475, 0.072))
UPPER_ARM, FOREARM = 0.105, 0.095
WAIST = 2.2
# Épaisseurs, en mètres par décimètre d'origine. Un peu plus fort que nature : lisible depuis la caméra haute.
GIRTH = {"torso": (0.0372, 0.0383), "pelvis": (0.0372, 0.0345), "head": 0.0445, "leg": 0.0375, "arm": 0.0435, "foot": 0.0400, "hand": 0.0400}
# La main garde les proportions du corps d'origine : une seule échelle pour la paume, les doigts et le pouce.
# KNUCKLE : du poignet aux jointures. FINGER : première phalange du majeur. Mêmes valeurs que FigureRig.JOINTS.
HAND = 0.0370
KNUCKLE, FINGER = 0.042, 0.014
# Par doigt : place en travers, avance de la jointure, avance de l'articulation du milieu. Un seul axe plie les quatre doigts.
FINGER_AT = {2: (0.0136, 0.0, -0.001), 3: (0.0046, 0.0, 0.0), 4: (-0.0045, 0.0, -0.0005), 5: (-0.0132, -0.001, -0.003)}
KNUCKLE_N = 0.002
# Doigts au repos : la dernière phalange plie un peu, comme une vraie main.
TIP_BEND = 0.45
THUMB_AT, THUMB_WAY, THUMB = (0.012, 0.014, 0.004), np.array((0.62, 0.75, 0.2)), 0.015
OCCLUSION_RAYS, OCCLUSION_REACH = 40, 0.07


def _unit(v):
    return v / np.linalg.norm(v)


def _axes(along, front):
    a = _unit(along)
    f = _unit(front - a * front.dot(a))
    return np.array((a, f, np.cross(a, f)))


class Fit:
    """Une transformation par os d'origine : son repère, posé et mis à l'échelle sur celui de FigureRig."""

    def __init__(self, data):
        self.joints = dict(zip(data["joint_names"].tolist(), _turn(data["joints"])))
        self.bones = data["bone_names"].tolist()
        self.maps, self.parts = {}, {}
        self._trunk(), [self._leg(s) for s in (-1, 1)], [self._arm(s) for s in (-1, 1)]

    def at(self, name):
        return self.joints[name]

    def _set(self, names, part, source, axes, goal, goal_axes, scale):
        matrix = goal_axes.T @ np.diag(scale) @ axes
        for name in names:
            self.maps[name], self.parts[name] = (matrix, goal - matrix @ source), part

    def _trunk(self):
        up, front = np.array((0, 1.0, 0)), np.array((1.0, 0, 0))
        axes = _axes(up, front)
        hip = self.at("upperleg01.R____head")[1]
        depth, wide = GIRTH["pelvis"]
        self._set([b for b in self.bones if b.startswith(("root", "pelvis", "spine05", "spine04"))], PELVIS, np.array((0, hip, 0)), axes,
                  np.array((0, 0.30, 0)), axes, ((0.335 - 0.30) / (WAIST - hip), depth, wide))
        depth, wide = GIRTH["torso"]
        shoulder = self.at("upperarm01.R____head")
        self._set([b for b in self.bones if b.startswith(("spine03", "spine02", "spine01", "breast", "clavicle", "shoulder"))], TORSO,
                  np.array((0, WAIST, 0)), axes, np.array((0, 0.335, 0)), axes,
                  ((SHOULDER[1] - 0.335) / (shoulder[1] - WAIST), depth, SHOULDER[2] / shoulder[2]))
        size = GIRTH["head"]
        self._set([b for b in self.bones if b not in self.maps and "." not in b or b.startswith(
            ("eye", "levator", "oculi", "orbic", "oris", "risor", "special", "tempor", "tongue"))], HEAD, self.at("neck01____head"), axes,
            np.array((0.002, 0.505, 0)), axes, (size, size, size * 1.12))

    def _leg(self, side):
        s = ".R" if side > 0 else ".L"
        hip, knee, ankle, toe = (self.at(n + s + "____head") for n in ("upperleg01", "lowerleg01", "foot", "toe3-1"))
        front, down, g = np.array((1.0, 0, 0)), np.array((0, -1.0, 0)), GIRTH["leg"]
        z = side * 0.036
        goal = _axes(down, front)
        self._set(["upperleg01" + s, "upperleg02" + s], THIGHS[side], hip, _axes(knee - hip, front), np.array((0, 0.30, z)), goal,
                  (0.135 / np.linalg.norm(knee - hip), g, g))
        self._set(["lowerleg01" + s, "lowerleg02" + s], THIGHS[side] + 1, knee, _axes(ankle - knee, front), np.array((0, 0.165, z)), goal,
                  (0.135 / np.linalg.norm(ankle - knee), g, g))
        flat = toe - ankle
        flat[1] = 0
        g = GIRTH["foot"]
        self._set([b for b in self.bones if b.endswith(s) and b.startswith(("foot", "toe"))], FEET[side], ankle, _axes(down, flat),
                  np.array((0, 0.03, z)), goal, (0.03 / (ankle[1] - self.sole), g, g))

    sole = -8.72

    def _arm(self, side):
        s = ".R" if side > 0 else ".L"
        shoulder, elbow, wrist = (self.at(n + s + "____head") for n in ("upperarm01", "lowerarm01", "wrist"))
        knuckles = {k: self.at(f"finger{k}-1{s}____head") for k in range(2, 6)}
        across = knuckles[2] - knuckles[5]
        swing = np.array(((1, 0, 0), (0, math.cos(SPREAD), side * math.sin(SPREAD)), (0, -side * math.sin(SPREAD), math.cos(SPREAD))))
        root = SHOULDER * (1, 1, side)
        place = lambda p: root + swing @ (np.asarray(p, float) - root)
        turn = lambda axes: (swing @ axes.T).T
        front, down, g = np.array((1.0, 0, 0)), np.array((0, -1.0, 0)), GIRTH["arm"]
        z = side * SHOULDER[2]
        upper, lower = elbow - shoulder, wrist - elbow
        goal = turn(_axes(down, front))
        arm = ARMS[side]
        self._set(["upperarm01" + s, "upperarm02" + s], arm, shoulder, _axes(upper, lower), root, goal,
                  (UPPER_ARM / np.linalg.norm(upper), g, g))
        scale = (FOREARM / np.linalg.norm(lower), g, g)
        start = place((0, SHOULDER[1] - UPPER_ARM, z))
        self._set(["lowerarm01" + s], arm + 1, elbow, _axes(lower, -upper), start, goal, scale)
        self._set(["lowerarm02" + s], arm + 1, elbow, _axes(lower, _unit(across) - _unit(upper)), start, goal, scale)
        # Main : vers les doigts, vers le pouce, vers la paume.
        g, hand = GIRTH["hand"], HANDS[side]
        wrist_y = SHOULDER[1] - UPPER_ARM - FOREARM
        spot = lambda t, f, n: place((t, wrist_y - f, z - side * n))
        middle = sum(knuckles.values()) / 4
        palm = middle - wrist
        wide = (FINGER_AT[2][0] - FINGER_AT[5][0]) / np.linalg.norm(across)
        self._set([b for b in self.bones if b.endswith(s) and b.startswith(("wrist", "metacarpal"))], hand, wrist, _axes(palm, across),
                  spot(0, 0, 0), goal, (KNUCKLE / np.linalg.norm(palm), wide, g))
        inward = np.array((0, 0, -side * 1.0))
        bent = lambda way, a: turn(_axes(way * math.cos(a) + inward * math.sin(a), front))
        for k, (t, f, j) in FINGER_AT.items():
            a, b, c = (self.at(f"finger{k}-{i}{s}____head") for i in (1, 2, 3))
            end = self.at(f"finger{k}-3{s}____tail")
            joint = KNUCKLE + FINGER + j
            self._set([f"finger{k}-1{s}"], hand + 1, a, _axes(b - a, across), spot(t, KNUCKLE + f, KNUCKLE_N), goal,
                      ((joint - KNUCKLE - f) / np.linalg.norm(b - a), g, g))
            self._set([f"finger{k}-2{s}"], hand + 2, b, _axes(c - b, across), spot(t, joint, KNUCKLE_N), goal, (HAND, g, g))
            self._set([f"finger{k}-3{s}"], hand + 2, c, _axes(end - c, across), spot(t, joint + HAND * np.linalg.norm(c - b), KNUCKLE_N),
                      bent(down, TIP_BEND), (HAND, g, g))
        way = _unit(THUMB_WAY)
        a, b, c = (self.at(f"finger1-{i}{s}____head") for i in (1, 2, 3))
        end = self.at(f"finger1-3{s}____tail")
        world = np.array((way[0], -way[1], -side * way[2]))
        across_thumb = np.cross(palm, across) * 0 + across
        goal = turn(_axes(world, front))
        self._set([f"finger1-1{s}"], hand + 3, a, _axes(b - a, across_thumb), spot(*THUMB_AT), goal, (THUMB / np.linalg.norm(b - a), g, g))
        tip = np.array(THUMB_AT) + THUMB * way
        long = HAND * np.linalg.norm(c - b)
        self._set([f"finger1-2{s}"], hand + 4, b, _axes(c - b, across_thumb), spot(*tip), goal, (HAND, g, g))
        self._set([f"finger1-3{s}"], hand + 4, c, _axes(end - c, across_thumb), spot(*(tip + long * way)), goal, (HAND, g, g))

    def move(self, points, weights):
        """`weights` : (points, os). Rend les points posés et leurs parts par membre."""
        points = _turn(points)
        out, parts = np.zeros_like(points), np.zeros((len(points), PART_COUNT))
        for i, bone in enumerate(self.bones):
            w = weights[:, i:i + 1]
            if not w.any():
                continue
            matrix, shift = self.maps[bone]
            out += w * (points @ matrix.T + shift)
            parts[:, self.parts[bone]] += w[:, 0]
        return out, parts


# Repère de Godot : X vers l'avant, Z vers la droite du personnage.
def _turn(p):
    return np.stack((p[:, 2], p[:, 1], -p[:, 0]), 1).astype(float)


class Human:
    """Pièces posées sur notre squelette : corps, combinaison, chandail, chaussures, yeux."""

    def __init__(self, path=Path(__file__).with_name("humain.npz")):
        self.data = np.load(path)
        self.fit = Fit(self.data)
        self.pieces = {}

    def piece(self, name):
        if name not in self.pieces:
            d = self.data
            weights = np.zeros((len(d[name + "_points"]), len(self.fit.bones)))
            np.add.at(weights, (np.arange(len(weights))[:, None], d[name + "_bones"]), d[name + "_weights"] / 255.0)
            weights /= weights.sum(1, keepdims=True)
            points, parts = self.fit.move(d[name + "_points"], weights)
            self.pieces[name] = points, [tuple(dict.fromkeys(q)) for q in d[name + "_faces"].tolist()], parts
        return self.pieces[name]

    def wear(self, s, name, triangles, paint, keep=None, cuts=(), grow=0.0, stiff=None):
        """Ajoute une pièce à la forme `s`, réduite à `triangles`.

        `paint(centre, part dominante)` : matière d'une face. `keep(centre, part)` : faces gardées. `grow` : épaisseur en plus.
        `stiff(point)` : membre qui porte seul ce point, ou None. `cuts` : plans (point, normale, membres) où couper les faces, pour une limite nette entre deux matières."""
        points, faces, parts = self.piece(name)
        lead = parts.argmax(1)
        if keep:
            faces = [f for f in faces if keep(points[list(f)].mean(0), lead[f[0]])]
        used = sorted({v for f in faces for v in f})
        index = {v: i for i, v in enumerate(used)}
        points, parts, faces = points[used], parts[used], [tuple(index[v] for v in f) for f in faces]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(points.tolist(), [], faces)
        normals = np.array([v.normal[:] for v in mesh.vertices])
        if grow:
            points = points + normals * grow
            mesh.vertices.foreach_set("co", points.astype(np.float32).ravel())
        whole = BVHTree.FromPolygons(points.tolist(), faces)
        light = self._reduce(mesh, triangles)
        self._cut(light, cuts, whole, faces, parts)
        light.normal_update()
        made = {}
        for v in light.verts:
            share, normal = self._sample(v.co, whole, points, faces, parts, normals)
            if stiff and (alone := stiff(v.co)) is not None:
                share = np.eye(PART_COUNT)[alone]
            made[v] = s.bm.verts.new(v.co)
            made[v][s.normal] = normal
            s.weights[made[v]] = share
        for f in light.faces:
            corners = [made[v] for v in f.verts]
            share = sum(s.weights[v] for v in corners)
            material = paint(np.array(f.calc_center_median()), int(share.argmax()))
            if material is None:
                continue
            face = s.bm.faces.new(corners)
            face[s.kept] = 1
            for loop in face.loops:
                s._write(loop, material, *_pair(s.weights[loop.vert]))
        light.free()

    @staticmethod
    def _reduce(mesh, triangles):
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        count = sum(len(p.vertices) - 2 for p in mesh.polygons)
        if triangles < count:
            less = obj.modifiers.new("less", "DECIMATE")
            less.ratio = triangles / count
            less.use_symmetry, less.symmetry_axis = True, "Z"
        light = bmesh.new()
        light.from_object(obj, bpy.context.evaluated_depsgraph_get())
        bpy.data.objects.remove(obj)
        return light

    def _cut(self, light, cuts, whole, faces, parts):
        for point, normal, members in cuts:
            def inside(face):
                spot = whole.find_nearest(face.calc_center_median())[2]
                return parts[list(faces[spot])].sum(0).argmax() in members
            chosen = [f for f in light.faces if inside(f)]
            geometry = chosen + list({e for f in chosen for e in f.edges}) + list({v for f in chosen for v in f.verts})
            bmesh.ops.bisect_plane(light, geom=geometry, plane_co=point, plane_no=normal, dist=0.0008)
        bmesh.ops.triangulate(light, faces=light.faces)

    @staticmethod
    def _sample(co, whole, points, faces, parts, normals):
        spot, _, face, _ = whole.find_nearest(co)
        corners = list(faces[face])
        near = 1.0 / (np.linalg.norm(points[corners] - np.array(spot), axis=1) + 1e-5)
        near /= near.sum()
        return near @ parts[corners], Vector(_unit(near @ normals[corners]))

    def surface(self, name):
        points, faces, _ = self.piece(name)
        return BVHTree.FromPolygons(points.tolist(), faces)


# Le personnage n'a que deux membres par sommet : le plus lourd, et son voisin direct.
def _pair(share):
    first = int(share.argmax())
    near = [k for k in range(PART_COUNT) if PARENT.get(k) == first or PARENT.get(first) == k]
    second = max(near, key=lambda k: share[k])
    total = share[first] + share[second]
    return first, second, float(share[second] / total)


PARENT = {1: 0, 2: 1, 3: 1, 4: 3, 5: 1, 6: 5, 7: 0, 8: 7, 9: 0, 10: 9, 11: 8, 12: 10}
for _hand, _arm in ((16, 4), (21, 6)):
    PARENT.update({_hand: _arm, _hand + 1: _hand, _hand + 2: _hand + 1, _hand + 3: _hand, _hand + 4: _hand + 3})


def swing(side):
    """Passe d'un bras vertical au bras écarté du modèle : pour les manchettes et ce qui est cousu au bras."""
    from mathutils import Matrix
    root = Matrix.Translation((SHOULDER[0], SHOULDER[1], side * SHOULDER[2]))
    return root @ Matrix.Rotation(-side * SPREAD, 4, "X") @ root.inverted()


def shade(s):
    """Creux assombris, une valeur par sommet, rangée dans la partie décimale de UV.x (0,5 = pleine lumière)."""
    s.turn_outwards()
    s.bm.verts.index_update()
    s.bm.normal_update()
    tree = BVHTree.FromBMesh(s.bm)
    golden = math.pi * (3 - math.sqrt(5))
    rays = []
    for i in range(OCCLUSION_RAYS):
        up = math.sqrt((i + 0.5) / OCCLUSION_RAYS)
        flat = math.sqrt(1 - up * up)
        rays.append((flat * math.cos(golden * i), flat * math.sin(golden * i), up))
    skip = {face for face in s.bm.faces if s.skips(face)}
    for vert in s.bm.verts:
        normal = vert[s.normal] if vert[s.normal].length > 0.5 else vert.normal
        if normal.length < 0.5 or all(f in skip for f in vert.link_faces):
            continue
        side = normal.orthogonal().normalized()
        other = normal.cross(side)
        blocked = 0.0
        for a, b, c in rays:
            hit = tree.ray_cast(vert.co + normal * 0.0012, side * a + other * b + normal * c, OCCLUSION_REACH)
            if hit[0]:
                blocked += 1.0 - 0.6 * hit[3] / OCCLUSION_REACH
        light = 1.0 - blocked / OCCLUSION_RAYS
        for loop in vert.link_loops:
            uv = loop[s.uv].uv
            uv.x = math.floor(uv.x) + 0.02 + 0.48 * light
