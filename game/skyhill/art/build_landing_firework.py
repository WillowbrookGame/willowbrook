"""Build the original Skyhill landing firework. Run with Blender, not system Python."""
import math
import sys
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start, scene.frame_end = 1, 61


def ink(name, rgb):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*rgb, 1)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    glow = nodes.new("ShaderNodeEmission")
    glow.inputs["Color"].default_value = (*rgb, 1)
    output = nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(glow.outputs[0], output.inputs["Surface"])
    return material


gold = ink("Sunflower", (1, .57, .07))
cream = ink("Vanilla", (1, .95, .65))
orange = ink("Apricot", (1, .32, .09))
teal = ink("Mint", (.10, .85, .78))


def mesh(name, verts, faces, inks, indices=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    for color in inks:
        data.materials.append(color)
    if indices:
        for face, index in zip(data.polygons, indices):
            face.material_index = index
    return obj


def star(name, radius, points=5):
    verts = [(0, -.10, 0), (0, .08, 0)]
    for i in range(points * 2):
        theta = math.tau * i / (points * 2) + math.pi / 2
        r = radius * (1 if i % 2 == 0 else .46)
        verts.append((r * math.cos(theta), 0, r * math.sin(theta)))
    faces, palette = [], []
    for i in range(points * 2):
        pair = (2 + i, 2 + (i + 1) % (points * 2))
        faces.extend([(0, *pair), (1, *reversed(pair))])
        palette.extend([i % 2, 0])
    return mesh(name, verts, faces, [gold, cream], palette)


def motion(obj, samples):
    for frame, size, position, angle in samples:
        obj.scale = (size,) * 3
        obj.location = position
        obj.rotation_euler.y = math.radians(angle)
        for prop in ("location", "rotation_euler", "scale"):
            obj.keyframe_insert(data_path=prop, frame=frame)
    obj.animation_data.action.name = obj.name
    track = obj.animation_data.nla_tracks.new()
    track.name = "Unfurl"
    track.strips.new("Unfurl", 1, obj.animation_data.action)
    obj.animation_data.action = None


motion(star("Faceted Gold Star", .76), [
    (1, .01, (0, 0, .01), -35), (10, 1.20, (0, 0, .66), 10),
    (21, 1.0, (0, 0, .88), -8), (41, .94, (0, 0, 1.02), 7),
    (61, .001, (0, 0, 1.35), 24),
])
for j, color in enumerate([gold, teal, orange, cream]):
    a = math.tau * j / 4 + .45
    verts, faces = [], []
    for i in range(19):
        p = i / 18
        theta = a + .75 * p + .22 * math.sin(4 * p)
        r = .67 + 1.22 * p
        width = .125 * math.sin(.08 + math.pi * .965 * p) + .012
        for sign in [-1, 1]:
            verts.append(((r + sign * width) * math.cos(theta),
                          .07 * math.sin(math.tau * p),
                          (r + sign * width) * math.sin(theta)))
        if i:
            n = 2 * i
            faces.append((n-2, n-1, n+1, n))
    ribbon = mesh("Curl %d" % j, verts, faces, [color])
    motion(ribbon, [(1,.001,(0,0,.08),-25), (7+j,.015,(0,0,.3),-25),
                    (20+j,1.18,(0,0,.73),8), (39+j,1.06,(0,0,.98),21),
                    (58+j,.001,(0,0,1.25),46)])

for j in range(8):
    a = math.tau * j / 8 + .36
    ray = math.cos(a), math.sin(a)
    mark = star("Spark %02d" % j, .21 + .04 * (j % 2), 4)
    motion(mark, [
        (1,.001,(0,0,.12),0), (8+j%4,.001,(ray[0]*.63,0,.5+ray[1]*.63),0),
        (20+j%4,1.12,(ray[0]*1.65,-.05,.68+ray[1]*1.52),40),
        (37+j%4,.75,(ray[0]*2.1,-.03,.88+ray[1]*1.94),95),
        (53+j%4,.001,(ray[0]*2.44,0,.79+ray[1]*2.35),190),
    ])

scene.frame_set(1)
out = Path(__file__).with_name("skyhill-landing-firework.glb")
if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 1:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--") + 1])
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB",
                          export_animation_mode="NLA_TRACKS", export_cameras=False)
