"""Simple flat-shaded per-corner color meshes. Input uses Godot axes (Y up)."""
from math import cos, sin, tau
from pathlib import Path

import bpy


def palette(hex_color):
    # Match the compatibility renderer's vertex palette, not PBR base-color inputs.
    return tuple(v / 255 for v in bytes.fromhex(hex_color)) + (1,)


class Prop:
    def __init__(self):
        self.verts, self.faces, self.colors = [], [], []

    def face(self, points, color):
        start = len(self.verts)
        self.verts.extend((x, -z, y) for x, y, z in points)
        self.faces.append(list(range(start, len(self.verts))))
        self.colors.append(palette(color))

    def shell(self, lower, upper, color, caps=True):
        if caps:
            self.face(lower[::-1], color)
            self.face(upper, color)
        for i in range(len(lower)):
            self.face([lower[i-1], lower[i], upper[i], upper[i-1]], color)

    def box(self, x, y, z, w, h, d, color):
        def plane(depth):
            return [(x + i*w/2, y + j*h/2, depth)
                    for i, j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        self.shell(plane(z-d/2), plane(z+d/2), color)

    def taper(self, x, y, z, r, top, h, color, n=8, depth=1, angle=0):
        def ring(radius, height):
            return [(x + radius*cos(i*tau/n+angle), height,
                     z - radius*depth*sin(i*tau/n+angle)) for i in range(n)]
        self.shell(ring(r,y), ring(top,y+h), color)

    def save(self, name, path, budget):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.update()
        palette = mesh.color_attributes.new(name="Palette", type="FLOAT_COLOR", domain="CORNER")
        for face, color in zip(mesh.polygons, self.colors):
            for loop in face.loop_indices:
                palette.data[loop].color = color
        mesh.color_attributes.active_color = palette
        mat = bpy.data.materials.new(name + "Palette")
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = (1,1,1,1)
        shader.inputs["Roughness"].default_value = 0.94
        mat.use_backface_culling = True
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        triangles = len(mesh.loop_triangles)
        print(name, triangles, "triangles")
        if not 0 < triangles <= budget:
            raise ValueError("Check triangle budget before exporting")
        bpy.ops.export_scene.gltf(filepath=str(Path(path).resolve()), export_format="GLB",
                                  use_selection=True, export_vertex_color="ACTIVE")
