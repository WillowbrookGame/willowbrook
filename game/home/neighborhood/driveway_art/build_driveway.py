"""Build the neighborhood driveway visual: blender -b --python build_driveway.py."""
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
materials = []

def finish(name, rgb):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*rgb, 1)
    result.roughness = 0.94
    result.use_nodes = True
    surface = result.node_tree.nodes.get("Principled BSDF")
    surface.inputs["Base Color"].default_value = (*rgb, 1)
    surface.inputs["Roughness"].default_value = 0.94
    materials.append(result)

finish("Warm broom-finished concrete", (0.42, 0.39, 0.34))
finish("Second concrete pour", (0.46, 0.425, 0.365))
finish("Slate-gray expansion joints", (0.19, 0.165, 0.13))
finish("Edge pavers warm clay", (0.30, 0.19, 0.12))
finish("Edge pavers mottled clay", (0.35, 0.24, 0.16))
finish("Light cast curb wings", (0.55, 0.50, 0.41))
finish("Street gutter lip", (0.39, 0.365, 0.33))

verts, faces, surfaces = [], [], []

def points_face(points, color):
    # Godot X/Y/Z becomes Blender X/-Z/Y. Reverse top faces to +Z.
    faces.append(tuple(range(len(verts) + len(points) - 1, len(verts) - 1, -1)))
    verts.extend((x, -z, y) for x, z, y in points)
    surfaces.append(color)

def strip(z0, z1, l0, r0, l1, r1, y0, y1, color):
    points_face(((l0, z0, y0), (r0, z0, y0), (r1, z1, y1), (l1, z1, y1)), color)

def pave(name, back, half_lane, lane_y, fan, seams):
    verts.clear()
    faces.clear()
    surfaces.clear()
    shoulder = fan[0][0]
    inside = half_lane - .16
    strip(back, shoulder, -half_lane, half_lane, -half_lane, half_lane, lane_y, lane_y, 2)
    spans = max(2, round((shoulder-back) / 1.52))
    for i in range(spans):
        a = back + (shoulder-back) * i / spans
        b = back + (shoulder-back) * (i+1) / spans
        strip(a+.009, b-.009, -inside, inside, -inside, inside, lane_y+.002, lane_y+.002, i%2)
    bricks = round((shoulder-back)/.295)
    for i in range(bricks):
        a = back + (shoulder-back) * i / bricks
        b = back + (shoulder-back) * (i+1) / bricks
        for l, r in ((-half_lane,-inside-.009),(inside+.009,half_lane)):
            strip(a+.012,b-.012,l,r,l,r,lane_y+.003,lane_y+.003,3+(i%3==1))
    for i, ((za, wa, ha), (zb, wb, hb)) in enumerate(zip(fan, fan[1:])):
        strip(za, zb, -wa, wa, -wb, wb, ha, hb, 6 if i >= 4 else 1)
        if i < 4:
            for sign in (-1, 1):
                a = sorted((sign*wa, sign*(wa-.10)))
                b = sorted((sign*wb, sign*(wb-.10)))
                strip(za, zb, *a, *b, ha+.002, hb+.002, 5)
    for z, w, y in seams:
        strip(z-.009, z+.009, -w+.115, w-.115, -w+.115, w-.115, y+.002, y+.002, 2)
    export(name)


def export(name):
    mesh = bpy.data.meshes.new("Continuous driveway and apron")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("NeighborhoodDriveway", mesh)
    bpy.context.collection.objects.link(obj)
    for material in materials:
        mesh.materials.append(material)
    for poly, index in zip(mesh.polygons, surfaces):
        poly.material_index = index

    bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name(name + ".glb")),
                              export_format="GLB", export_yup=True, export_animations=False)


    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)


# The fan overlays only the road trim, before meeting the asphalt beyond it.
# Both profiles share the uninterrupted original physical ground.
pave("neighborhood-driveway", -2.72, 2.025, .061,
     [(2.45, 2.025, .063), (3.34, 2.025, .063), (3.67, 2.10, .061),
      (4.10, 2.36, .059), (4.59, 2.84, .056), (5.80, 2.84, .054),
      (6.00, 2.84, .042), (7.02, 2.84, .042)],
     [(2.45, 2.025, .063), (3.34, 2.025, .063), (4.59, 2.84, .056)])

# Town's asphalt is higher (curbs at y=.095), and its lanes connect toward
# the next cross street at row+12. Keep the whole old 4.8 m route clearance.
pave("town-driveway", -2.45, 2.398, .115,
     [(2.35, 2.398, .117), (2.82, 2.398, .115), (3.00, 2.41, .109),
      (3.18, 2.51, .105), (3.25, 2.63, .102), (4.42, 2.63, .098),
      (4.71, 2.63, .057), (5.73, 2.63, .056)],
     [(2.35, 2.398, .117), (3.25, 2.63, .102)])
