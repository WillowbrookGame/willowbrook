"""Build the decorative local-space path under the Skyhill Town trailhead."""
import math
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)

# x, distance behind the sign, half-width, in Godot scene units.
course = [
    (0.001, -3.902, 1.17),
    (0.000, 0.000, 1.13),
    (0.018, 7.169, 1.15),
    (3.098, 11.834, 1.13),
    (8.005, 12.935, 1.1),
    (13.509, 10.802, 1.04),
    (18.986, 12.116, 1),
    (21.929, 16.818, 0.96),
    (24.736, 21.556, 0.86),
]


def sample(a, b, c, d, t):
    return .5 * ((2*b) + (-a+c)*t + (2*a-5*b+4*c-d)*t*t + (-a+3*b-3*c+d)*t*t*t)


def point(i, t):
    rows = [course[max(0,i-1)],course[i],course[i+1],course[min(len(course)-1,i+2)]]
    return tuple(sample(*(p[k] for p in rows),t) for k in range(3))


centers = [point(i,k/6) for i in range(len(course)-1) for k in range(6)] + [course[-1]]
verts, faces = [], []
for i, (x, z, width) in enumerate(centers):
    before = centers[max(0,i-1)]
    after = centers[min(i+1,len(centers)-1)]
    dx, dz = after[0]-before[0], after[1]-before[1]
    length = math.hypot(dx,dz)
    for j, band in enumerate((-1, -.84, .82, 1)):
        offset = (width + math.sin(i*.74+j)*.037) * band
        # Blender -Y exports as Godot +Z. One flat mesh, never collision.
        verts.append((x+dz/length*offset, -(z-dx/length*offset), .019))
    if i:
        for j in range(3):
            a = 4*(i-1)+j
            faces.append((a,a+4,a+5,a+1))

mesh = bpy.data.meshes.new("Winding trail")
mesh.from_pydata(verts, [], faces)
mesh.update()
for name, rgb in [("Warm packed dirt", (.51,.32,.162)), ("Soft sandy edge", (.58,.416,.228))]:
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*rgb,1)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb,1)
    bsdf.inputs["Roughness"].default_value = 1
    mesh.materials.append(material)
for face in mesh.polygons:
    face.material_index = 0 if face.index%3 == 1 else 1
obj = bpy.data.objects.new("Skyhill dirt trail", mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("skyhill-town-trail.glb")),
                          export_format="GLB", export_animations=False)
