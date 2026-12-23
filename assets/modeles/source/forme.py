"""Petite boîte à outils de modelage : des formes simples réunies dans un seul maillage.

Repère de Godot : +X = sortie du bâtiment, +Y = haut, origine au sol, au centre de la cellule.
Chaque face porte le numéro de sa matière dans UV.x (voir usure.gdshaderinc) : un bâtiment ne coûte
ainsi qu'une seule matière et un seul appel de dessin. Un personnage écrit aussi dans UV.y le numéro du membre
(`part`), que le shader fait bouger.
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
    def __init__(self, name):
        self.name = name
        self.part = None
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("matiere")

    def _finish(self, faces, material, matrix):
        verts = {v for f in faces for v in f.verts}
        bmesh.ops.transform(self.bm, matrix=matrix, verts=list(verts))
        # L'export retourne l'axe V : Godot relit 1 - v, soit part + 0,5.
        row = 0.0 if self.part is None else 0.5 - self.part
        for face in faces:
            for loop in face.loops:
                loop[self.uv].uv = (material + 0.5, row)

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

    def ball(self, material, center, radius, squash=(1, 1, 1), detail=1, rough=0.0, seed=0):
        """Boule facettée ; `rough` la cabosse (roches, minerai)."""
        before = set(self.bm.faces)
        made = bmesh.ops.create_icosphere(self.bm, subdivisions=detail, radius=radius)["verts"]
        for i, v in enumerate(made):
            wobble = 1 + rough * math.sin(i * 12.9898 + seed * 78.233)
            v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) * wobble
        self._finish([f for f in self.bm.faces if f not in before], material, Matrix.Translation(center))

    def _face_outwards(self):
        """Retourne les volumes que recalc_face_normals a laissés à l'envers : ils seraient invisibles en jeu."""
        left = set(self.bm.faces)
        while left:
            stack, island = [left.pop()], []
            while stack:
                face = stack.pop()
                island.append(face)
                for near in {f for e in face.edges for f in e.link_faces} & left:
                    left.remove(near)
                    stack.append(near)
            middle = sum((f.calc_center_median() for f in island), Vector()) / len(island)
            if sum((f.verts[0].co - middle).dot((f.verts[1].co - middle).cross(f.verts[2].co - middle)) for f in island) < 0:
                bmesh.ops.reverse_faces(self.bm, faces=island)

    def to_object(self, faceted=False):
        self.bm.transform(TO_BLENDER)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        self._face_outwards()
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for polygon in mesh.polygons:
            polygon.use_smooth = not faceted
        if not faceted:
            mesh.set_sharp_from_angle(angle=SMOOTH_ANGLE)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj
