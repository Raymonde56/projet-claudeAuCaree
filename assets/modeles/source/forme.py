"""Petite boîte à outils de modelage : des formes simples réunies dans un seul maillage.

Repère de Godot : +X = sortie du bâtiment, +Y = haut, origine au sol, au centre de la cellule.
Chaque face porte le numéro de sa matière dans UV.x (voir usure.gdshaderinc) : un bâtiment ne coûte
ainsi qu'une seule matière et un seul appel de dessin. Un personnage écrit aussi dans UV.y le numéro du membre
(`part`) que le shader fait bouger, et dans UV2 un second membre et sa part : la peau plie sans trou aux articulations.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

# Même ordre que FactoryMaterials.Id dans visuels/matieres/factory_materials.gd.
(CONCRETE, STEEL, PAINT, RUBBER, COPPER, ENAMEL, GLASS, SIGNAL, EMBER, ORE, SHADOW, SODIUM, CLOTH, SKIN, COVERALL, HOOD,
 SCARF) = range(17)

TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))).to_4x4()
SMOOTH_ANGLE = math.radians(32)


class Shape:
    def __init__(self, name, skinned=False):
        self.name = name
        self.part = None
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("matiere")
        self.skin = self.bm.loops.layers.uv.new("second_membre") if skinned else None
        # Surfaces venues de humain.py : normales du modèle détaillé, faces déjà bien tournées, parts par sommet.
        self.normal = self.bm.verts.layers.float_vector.new("normale")
        self.kept = self.bm.faces.layers.int.new("tournee")
        self.weights = {}

    def _finish(self, faces, material, matrix):
        verts = {v for f in faces for v in f.verts}
        bmesh.ops.transform(self.bm, matrix=matrix, verts=list(verts))
        for face in faces:
            for loop in face.loops:
                self._write(loop, material, self.part, self.part, 0.0)

    # L'export retourne l'axe V : Godot relit 1 - v, soit part + 0,5, et la part du second membre.
    def _write(self, loop, material, part, second, weight):
        loop[self.uv].uv = (material + 0.5, 0.0 if part is None else 0.5 - part)
        if self.skin:
            loop[self.skin].uv = (second + 0.5, 1.0 - weight)

    def loft(self, material, rings, second=None, sides=14, square=2.0, paint=None, matrix=None):
        """Corps continu : des anneaux empilés le long de Y, bouts fermés.

        Anneau : (y, centre x, centre z, demi-largeur x, demi-largeur z[, part du membre `second`, ou (membre, part)]).
        `square` : 2 = ellipse, plus = coins plus carrés. `paint(anneau, colonne)` : autre matière pour une face, ou None.
        La colonne 0 regarde +X, puis on tourne vers +Z."""
        matrix = matrix or Matrix.Identity(4)
        loops, weights = [], {}
        for y, cx, cz, rx, rz, *weight in rings:
            loop = []
            for k in range(sides):
                a = 2 * math.pi * (k + 0.5) / sides
                c, d = math.cos(a), math.sin(a)
                v = self.bm.verts.new(matrix @ Vector((cx + rx * math.copysign(abs(c) ** (2 / square), c), y,
                                                      cz + rz * math.copysign(abs(d) ** (2 / square), d))))
                share = weight[0] if weight else 0.0
                weights[v] = share if isinstance(share, tuple) else (self.part if second is None else second, share)
                loop.append(v)
            loops.append(loop)
        made = [(self.bm.faces.new(loops[0]), material), (self.bm.faces.new(loops[-1]), material)]
        for i in range(len(loops) - 1):
            for k in range(sides):
                # La face k est centrée sur l'angle k / sides.
                j = (k - 1) % sides
                face = self.bm.faces.new((loops[i][j], loops[i][k], loops[i + 1][k], loops[i + 1][j]))
                made.append((face, (paint(i, k) if paint else None) or material))
        for face, chosen in made:
            for loop in face.loops:
                self._write(loop, chosen, self.part, *weights[loop.vert])

    def box(self, material, center, size, bevel=0.015, top=(1.0, 1.0), turn=0.0, tilt=0.0, roll=0.0):
        """Boîte chanfreinée. `top` : échelle du dessus. Angles en degrés (Y, puis Z, puis X)."""
        before = set(self.bm.faces)
        made = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        for v in made:
            wide = top if v.co.y > 0 else (1.0, 1.0)
            v.co = Vector((v.co.x * size[0] * wide[0], v.co.y * size[1], v.co.z * size[2] * wide[1]))
        if bevel > 0:
            edges = list({e for v in made for e in v.link_edges})
            bmesh.ops.bevel(self.bm, geom=edges, offset=min(bevel, min(size) * 0.45), segments=1, affect="EDGES")
        matrix = (Matrix.Translation(center) @ Matrix.Rotation(math.radians(turn), 4, "Y")
                  @ Matrix.Rotation(math.radians(tilt), 4, "Z") @ Matrix.Rotation(math.radians(roll), 4, "X"))
        self._finish([f for f in self.bm.faces if f not in before], material, matrix)

    def rod(self, material, start, end, radius, end_radius=None, sides=12, caps=True):
        """Cylindre ou cône tronqué entre deux points."""
        start, end = Vector(start), Vector(end)
        axis = end - start
        before = set(self.bm.faces)
        bmesh.ops.create_cone(self.bm, cap_ends=caps, segments=sides, radius1=radius,
                              radius2=radius if end_radius is None else end_radius, depth=axis.length)
        matrix = Matrix.Translation((start + end) / 2) @ Vector((0, 0, 1)).rotation_difference(axis).to_matrix().to_4x4()
        self._finish([f for f in self.bm.faces if f not in before], material, matrix)

    def ring(self, material, center, radius, thickness, axis="Y", sides=16, tube_sides=6):
        """Tore : bobines, volants, colliers."""
        before = set(self.bm.faces)
        rings = []
        for i in range(sides):
            a = 2 * math.pi * i / sides
            out = Vector((math.cos(a), 0, math.sin(a)))
            rings.append([self.bm.verts.new(out * (radius + thickness * math.cos(b)) + Vector((0, thickness * math.sin(b), 0)))
                          for b in (2 * math.pi * k / tube_sides for k in range(tube_sides))])
        for i in range(sides):
            for k in range(tube_sides):
                n, m = (i + 1) % sides, (k + 1) % tube_sides
                self.bm.faces.new((rings[i][k], rings[i][m], rings[n][m], rings[n][k]))
        turn = {"Y": Matrix.Identity(4), "X": Matrix.Rotation(math.pi / 2, 4, "Z"),
                "Z": Matrix.Rotation(math.pi / 2, 4, "X")}[axis]
        self._finish([f for f in self.bm.faces if f not in before], material, Matrix.Translation(center) @ turn)

    def pipe(self, material, points, radius, sides=8):
        """Conduite coudée : tronçons droits et rotules."""
        for a, b in zip(points, points[1:]):
            self.rod(material, a, b, radius, sides=sides)
        for p in points[1:-1]:
            self.ball(material, p, radius * 1.15)

    def tube(self, material, points, radii, sides=10):
        """Tube courbe d'un seul tenant : un anneau par point, bouts fermés."""
        before = set(self.bm.faces)
        points = [Vector(p) for p in points]
        loops = []
        up = None
        for i, p in enumerate(points):
            way = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            side = way.orthogonal().normalized() if up is None else (up - way * up.dot(way)).normalized()
            up, other = side, way.cross(side)
            loops.append([self.bm.verts.new(p + radii[i] * (side * math.cos(a) + other * math.sin(a)))
                          for a in (2 * math.pi * k / sides for k in range(sides))])
        self.bm.faces.new(loops[0]), self.bm.faces.new(loops[-1])
        for a, b in zip(loops, loops[1:]):
            for k in range(sides):
                self.bm.faces.new((a[k - 1], a[k], b[k], b[k - 1]))
        self._finish([f for f in self.bm.faces if f not in before], material, Matrix.Identity(4))

    def blade(self, material, bevel, back, edge, thick, center):
        """Lame plate dans le plan YZ : dos épais, tranchant fin et affûté (`bevel`). `back` et `edge` : autant de points (y, z) chacun."""
        before = set(self.bm.faces)
        x, y, z = center
        loops = []
        for (by, bz), (ey, ez) in zip(back, edge):
            my, mz = by * 0.35 + ey * 0.65, bz * 0.35 + ez * 0.65
            t = thick / 2
            loops.append([self.bm.verts.new((x + d, y + v, z + w)) for d, v, w in (
                (-t, by, bz), (t, by, bz), (t, my, mz), (t * 0.12, ey, ez), (-t * 0.12, ey, ez), (-t, my, mz))])
        self.bm.faces.new(loops[0]), self.bm.faces.new(loops[-1])
        ground = []
        for a, b in zip(loops, loops[1:]):
            for k in range(6):
                face = self.bm.faces.new((a[k - 1], a[k], b[k], b[k - 1]))
                if k in (3, 4, 5):
                    ground.append(face)
        self._finish([f for f in self.bm.faces if f not in before and f not in ground], material, Matrix.Identity(4))
        self._finish(ground, bevel, Matrix.Identity(4))

    def ball(self, material, center, radius, squash=(1, 1, 1), detail=1, rough=0.0, seed=0):
        """Boule facettée ; `rough` la cabosse (roches, minerai)."""
        before = set(self.bm.faces)
        made = bmesh.ops.create_icosphere(self.bm, subdivisions=detail, radius=radius)["verts"]
        for i, v in enumerate(made):
            wobble = 1 + rough * math.sin(i * 12.9898 + seed * 78.233)
            v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) * wobble
        self._finish([f for f in self.bm.faces if f not in before], material, Matrix.Translation(center))

    def shell(self, material, rings, thickness, opening, sides=18):
        """Coque épaisse comme `loft`, sans les faces où `opening(anneau, colonne)` est vrai : capuche."""
        inner = [(y - (thickness if i == len(rings) - 1 else 0), cx, cz, max(rx - thickness, 0.002), max(rz - thickness, 0.002))
                 for i, (y, cx, cz, rx, rz) in enumerate(rings)]
        layers = []
        for profile in (rings, inner):
            layers.append([[self.bm.verts.new((cx + rx * math.cos(a), y, cz + rz * math.sin(a)))
                            for a in (2 * math.pi * (k + 0.5) / sides for k in range(sides))] for y, cx, cz, rx, rz in profile])
        outer, lining = layers
        made = [outer[-1], lining[-1][::-1]]
        solid = lambda i, k: 0 <= i < len(rings) - 1 and not opening(i, k % sides)
        for i in range(len(rings) - 1):
            for k in range(sides):
                if not solid(i, k):
                    continue
                j, n = (k - 1) % sides, i + 1
                made.append((outer[i][j], outer[i][k], outer[n][k], outer[n][j]))
                made.append((lining[i][k], lining[i][j], lining[n][j], lining[n][k]))
                # Tranche de la coque, au bord de l'ouverture et en bas.
                if not solid(i - 1, k):
                    made.append((outer[i][k], outer[i][j], lining[i][j], lining[i][k]))
                if n < len(rings) - 1 and not solid(n, k):
                    made.append((outer[n][j], outer[n][k], lining[n][k], lining[n][j]))
                if not solid(i, k - 1):
                    made.append((outer[i][j], outer[n][j], lining[n][j], lining[i][j]))
                if not solid(i, k + 1):
                    made.append((outer[n][k], outer[i][k], lining[i][k], lining[n][k]))
        self._finish([self.bm.faces.new(corners) for corners in made], material, Matrix.Identity(4))

    def skips(self, face):
        """Vrai pour un outil : il change de place, l'ombre du corps ne doit pas y rester."""
        return 13 <= round(0.5 - face.loops[0][self.uv].uv.y) <= 15

    # Blender se trompe sur les volumes très plats (bord de casque) : le volume signé, lui, ne ment pas.
    def turn_outwards(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=[f for f in self.bm.faces if not f[self.kept]])
        self.bm.faces.ensure_lookup_table()
        left = {f for f in self.bm.faces if not f[self.kept]}
        while left:
            island, queue = [], [left.pop()]
            while queue:
                face = queue.pop()
                island.append(face)
                for other in {f for e in face.edges for f in e.link_faces} & left:
                    left.discard(other)
                    queue.append(other)
            volume = sum(f.verts[0].co.dot(a.co.cross(b.co)) for f in island for a, b in zip(f.verts[1:], f.verts[2:]))
            if volume < 0:
                bmesh.ops.reverse_faces(self.bm, faces=island)

    def to_object(self, faceted=False, smooth_angle=SMOOTH_ANGLE):
        self.bm.transform(TO_BLENDER)
        if self.skin:
            self.turn_outwards()
        else:
            bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        self.bm.verts.index_update()
        detailed = {v.index: TO_BLENDER.to_3x3() @ v[self.normal] for v in self.bm.verts if v[self.normal].length > 0.5}
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for polygon in mesh.polygons:
            polygon.use_smooth = not faceted
        if not faceted:
            mesh.set_sharp_from_angle(angle=smooth_angle)
        if detailed:
            mesh.normals_split_custom_set([detailed.get(loop.vertex_index, loop.normal)[:] for loop in mesh.loops])
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj
