"""Build Skyhill's original carved trailhead plaque in Blender."""
import math
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)


def timber(name, color):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = .88
    return mat


cedar = timber("Cedar end grain", (.28, .105, .037))
bevel = timber("Sanded cedar edge", (.53, .26, .10))
green = timber("Painted pine", (.037, .135, .092))
grain = timber("Quiet grain", (.048, .155, .105))
carve = timber("Carved recess", (.042, .060, .041))
ochre = timber("Oiled maple", (.73, .38, .11))
linen = timber("Cream sail", (.94, .77, .44))
fawn = timber("Golden sail", (.73, .49, .19))
brown = timber("Cut groove", (.26, .10, .035))

verts, faces, indexes = [], [], []
palette = [cedar, bevel, green, grain, carve, ochre, linen, fawn, brown]


def add_surface(points, ink):
    # Points wind counterclockwise in the sign plane. Blender -Y is Godot +Z.
    start = len(verts)
    verts.extend((x, -depth, z) for x, z, depth in points)
    faces.append(tuple(range(start, len(verts))))
    indexes.append(palette.index(ink))


def octagon(w, h, cut):
    return [(-w+cut, -h), (w-cut, -h), (w, -h+cut), (w, h-cut),
            (w-cut, h), (-w+cut, h), (-w, h-cut), (-w, -h+cut)]


rings = [(octagon(1.47,.47,.105),-.082), (octagon(1.47,.47,.105),.035),
         (octagon(1.41,.41,.08),.088), (octagon(1.35,.355,.06),.088),
         (octagon(1.31,.32,.05),.064)]
outline, d = rings[0]
add_surface([(x,z,d) for x,z in reversed(outline)], cedar)
for k, ((outer, back), (inner, front)) in enumerate(zip(rings, rings[1:])):
    for i in range(len(outer)):
        j = (i + 1) % len(outer)
        add_surface([(*outer[i],back),(*outer[j],back),(*inner[j],front),(*inner[i],front)],
                    [cedar,bevel,cedar,carve][k])
add_surface([(x,z,rings[-1][1]) for x,z in rings[-1][0]], green)


def emblem(points, ink, depth):
    add_surface([(x-.91,z,depth) for x,z in points], ink)


# The wings and A-frame make the badge read as a hang glider, not an arrow.
emblem([(-.382,0),(-.282,-.248),(.278,-.248),(.382,0),(.278,.248),(-.282,.248)], carve,.068)
emblem([(-.344,0),(-.254,-.215),(.254,-.215),(.344,0),(.254,.215),(-.254,.215)], ochre,.071)
emblem([(-.023,.052),(-.146,-.14),(-.105,-.146),(0,.016),(.105,-.146),
        (.146,-.14),(.023,.052)], brown,.074)
emblem([(-.119,-.146),(.119,-.146),(.119,-.116),(-.119,-.116)], brown,.076)
emblem([(0,.01),(0,.149),(-.033,.117),(-.293,-.026)], linen,.078)
emblem([(.293,-.026),(.033,.117),(0,.149),(0,.01)], fawn,.078)
# Restrained graphic woodgrain at the margins, never behind the lettering.
for x,z,w in [(-.46,.275,.34),(.30,.276,.44),(.78,-.267,.34),(-.18,-.266,.32)]:
    add_surface([(x,z,.065),(x+w*.55,z-.006,.065),(x+w,z,.065),
                 (x+w*.33,z+.009,.065)],grain)
for x in [-1.22,1.22]:
    for z in [-.269,.269]:
        add_surface([(x+.027*math.cos(i*math.tau/8),z+.027*math.sin(i*math.tau/8),.070)
                     for i in range(8)], cedar)

data = bpy.data.meshes.new("Carved cedar sign")
data.from_pydata(verts, [], faces)
data.update()
obj = bpy.data.objects.new("Skyhill trailhead plaque", data)
bpy.context.scene.collection.objects.link(obj)
for mat in palette:
    data.materials.append(mat)
for face, index in zip(data.polygons, indexes):
    face.material_index = index

out = Path(__file__).with_name("skyhill-trailhead-sign.glb")
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_animations=False)
