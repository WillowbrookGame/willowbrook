"""Render the browser welcome scene from the same GLBs that ship in Town.

Run from the project root in Blender 5.3, in background mode:
blender -b --factory-startup --python-exit-code 1 -P browser-preview/render_welcome.py
Use -- draft for a small proof. The scene is staged for the login, with room
for the game title and form. No player data or running server is needed.
"""
from math import radians
from pathlib import Path
from random import Random
import sys

import bpy
from mathutils import Vector

ROOT = Path.cwd()
DRAFT = "draft" in sys.argv
OUT = ROOT / ("build/welcome" if DRAFT else "browser-preview/welcome")
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "WEBP"
scene.render.image_settings.quality = 94
scene.cycles.samples = 5 if DRAFT else 44
scene.cycles.max_bounces = 4
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Khronos PBR Neutral"
scene.view_settings.exposure = .09
scene.world = bpy.data.worlds.new("Morning")
scene.world.color = (.49, .64, .97)
rng = Random(812)


def load(path):
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "game" / (path + ".glb")))
    return list(bpy.context.selected_objects)


def place(obj, xyz, scale, angle=0):
    obj.location = xyz
    obj.rotation_mode = "XYZ"
    obj.rotation_euler.z = radians(angle)
    obj.scale = (scale,) * 3
    return obj


def prop(path, xyz, scale, angle=0):
    root = bpy.data.objects.new(path, None)
    scene.collection.objects.link(root)
    for obj in load(path):
        if not obj.parent:
            obj.parent = root
    return place(root, xyz, scale, angle)


kit = {obj.name: obj for obj in load("town_assets/jubilee/festival")}
for obj in kit.values():
    obj.hide_render = True

# The Festival mesh uses sRGB paint values as linear vertex colors.
paint = kit["Pippin"].data.materials[0].node_tree
base = paint.nodes.get("Principled BSDF").inputs["Base Color"]
gamma = paint.nodes.new("ShaderNodeGamma")
gamma.inputs["Gamma"].default_value = 1.88
paint.links.new(base.links[0].from_socket, gamma.inputs[0])
paint.links.new(gamma.outputs[0], base)


def stamp(name, xyz, scale, angle=0):
    obj = bpy.data.objects.new(name, kit[name].data)
    scene.collection.objects.link(obj)
    return place(obj, xyz, scale, angle)


def actor(path, xyz, scale, angle, clip, frame):
    objects = load(path)
    # Lift the shadows on faces under brims and hair.
    mesh = next(obj for obj in objects if obj.type == "MESH")
    material = mesh.data.materials[0]
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    color = shader.inputs["Base Color"]
    palette = color.links[0].from_socket
    gamma = nodes.new("ShaderNodeGamma")
    gamma.inputs["Gamma"].default_value = .69 if path.endswith(("zoe", "kai")) else .96
    material.node_tree.links.new(palette, gamma.inputs[0])
    material.node_tree.links.new(gamma.outputs[0], color)
    rig = next(obj for obj in objects if obj.type == "ARMATURE")
    animation = rig.animation_data
    track = next(track for track in animation.nla_tracks if track.name == clip)
    animation.action = track.strips[0].action
    animation.use_nla = False
    scene.frame_set(frame)
    # Freeze this actor's pose before setting the frame for the next one.
    pose = [bone.matrix_basis.copy() for bone in rig.pose.bones]
    rig.animation_data_clear()
    for bone, matrix in zip(rig.pose.bones, pose):
        bone.matrix_basis = matrix
    # Turn toward the player and wave.
    def aim(name, direction):
        bpy.context.view_layer.update()
        bone = rig.pose.bones[name]
        axis = bone.children[0].head - bone.head if bone.children else bone.vector
        turn = axis.rotation_difference(Vector(direction)).to_matrix().to_4x4()
        transform = turn @ bone.matrix
        transform.translation = bone.head
        bone.matrix = transform

    if path.endswith("zoe"):
        aim("arm-right", (-1, -.41, -.49))
        aim("elbow-right", (-.96, -.54, .22))
        aim("arm-left", (.53, -.7, -.66))
        aim("elbow-left", (.16, -1, .63))
        aim("head", (.15, .09, 1))
    if path.endswith("finn"):
        aim("arm-right", (-.7, .4, -.68))
        aim("elbow-right", (-.52, -.62, -.57))
        aim("arm-left", (.48, -.75, -.87))
        aim("elbow-left", (.09, -1, .7))
        aim("head", (-.09, 0, 1))
    if path.endswith("kai"):
        aim("arm-left", (.95, -.1, .41))
        aim("elbow-left", (.5, -.5, .89))
        aim("arm-right", (-.62, .4, -.77))
        aim("elbow-right", (-.73, -.52, -.41))
        aim("head", (-.14, .065, 1))
    place(rig, xyz, scale, angle)
    bpy.context.view_layer.update()
    posed = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    rig.location.z += xyz[2] - min((posed.matrix_world @ v.co).z for v in posed.data.vertices)
    return rig


def block(xyz, size, color, bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mat = bpy.data.materials.new("Paving")
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = .85
    obj.data.materials.append(mat)
    if bevel:
        edge = obj.modifiers.new("Soft edge", "BEVEL")
        edge.width = bevel
        edge.segments = 2
    return obj


def light(kind, position, energy, color, size):
    bpy.ops.object.light_add(type=kind, location=position)
    lamp = bpy.context.object
    lamp.data.energy = energy
    lamp.data.color = color
    if kind == "SUN":
        lamp.data.angle = radians(size)
    else:
        lamp.data.size = size
    lamp.rotation_euler = (Vector((0, 0, .85)) - lamp.location).to_track_quat("-Z", "Y").to_euler()


# The camera looks along Town's main street. The horizontal shift keeps
# the vanishing point under the wordmark, even with the right-hand form.
bpy.ops.object.camera_add(location=(0, -5.5, 1.12))
camera = scene.camera = bpy.context.object
camera.rotation_euler = (radians(90), 0, 0)
camera.data.lens = 36 * 5.5 / 10.24
camera.data.shift_x = .125
camera.data.shift_y = .06 / 3.2
camera.data.dof.use_dof = True
camera.data.dof.focus_distance = 5.6
camera.data.dof.aperture_fstop = .74
light("SUN", (-6, -3, 8), 2.65, (1, .84, .62), 9)
light("AREA", (1.3, 2.5, 3.8), 335, (1, .82, .52), 3.2)
light("AREA", (1.3, -3, 1.8), 64, (.96, .96, 1), 4)

light("AREA", (-1.7, -1.95, 1.15), 110, (1, .89, .78), 2.2)
light("AREA", (2.3, -1.3, 1.55), 75, (1, .9, .85), 2.2)

# A graded sky behind the festival's modeled clouds and hills.
sky = block((0, 92, 28), (240, 1, 58), (1, 1, 1))
sky.visible_shadow = False
mat = sky.data.materials[0]
nodes = mat.node_tree.nodes
link = mat.node_tree.links.new
coord = nodes.new("ShaderNodeTexCoord")
split = nodes.new("ShaderNodeSeparateXYZ")
ramp = nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (.82, 1.27, 1.43, 1)
ramp.color_ramp.elements[1].color = (.022, .18, .61, 1)
ramp.color_ramp.elements.new(.50).color = (.038, .40, 1.04, 1)
emission = nodes.new("ShaderNodeEmission")
link(coord.outputs["Generated"], split.inputs[0])
link(split.outputs["Z"], ramp.inputs[0])
link(ramp.outputs[0], emission.inputs[0])
link(emission.outputs[0], nodes.get("Material Output").inputs[0])
# Keep the reflected color of the lawn off the undersides of the clouds.
cloud_mat = bpy.data.materials.new("Haze")
cloud_shader = cloud_mat.node_tree.nodes.get("Principled BSDF")
cloud_shader.inputs["Base Color"].default_value = (.55, .62, .84, 1)
cloud_shader.inputs["Emission Color"].default_value = (.52, .76, 1, 1)
cloud_shader.inputs["Emission Strength"].default_value = .85
kit["Cloud"].data.materials[0] = cloud_mat
for x, z, s in [(-22, 16, 7), (-13, 9.2, 3.7), (6, 6.9, 4), (18, 8, 4),
                (29, 15, 7), (42, 9, 4), (12, 24.5, 4.3), (-11, 24, 5.3)]:
    stamp("Cloud", (x, 45, z), s).visible_shadow = False
for x in (-18, 27):
    prop("town_assets/willowbrook-ridges/double", (x, 68, -2), .75)
    stamp("Forest", (x, 40, 0), 1)

# Festival avenue, shops and planting
block((0, 32, -.13), (150, 88, .2), (.17, .46, .035))
block((0, 16, -.066), (5, 51, .12), (.28, .15, .08))
for row in range(-6, 24):
    for i in range(7):
        x = (i - 3.25) * .85 + (row % 2) * .42
        shade = rng.uniform(.82, 1.0)
        block((x, row * .55, -.033), (.844, .544, .064),
              (.45 * shade, .284 * shade, .175 * shade), .009)
for side in (-1, 1):
    block((2.56 * side, 12, .007), (.18, 32, .09), (.94, .78, .49), .025)
    for y in (1, 3.2, 5.4, 7.6, 9.8, 12, 14.2):
        stamp("Blossoms", (2.96 * side, y, -.015), .61, 90)
    prop("park/green_art/park-lantern", (3.38 * side, 2.55, 0), .67)
    for y, size in [(6.5, .38), (14, .45), (19, .63)]:
        stamp("Peach" if side > 0 else "Pear", (6.2 * side, y, 0), size, y * 36)
arcade = prop("arcade/exterior_art/willow-arcade", (-4.6, 10.5, 0), .57, 16)
bpy.ops.object.text_add()
sign = bpy.context.object
sign.parent = arcade
sign.location = (0, -4.516, 3.8)
sign.rotation_euler.x = radians(90)
sign.data.body = "WILLOW ARCADE"
sign.data.align_x = sign.data.align_y = "CENTER"
sign.data.size = .645
sign.data.extrude = .014
sign.data.offset = .012
prop("cafe/exterior_art/sunny-cafe", (5.52, 9.64, 0), .32, 158)
prop("store/exterior_art/town-store", (0, 24, 0), .48, 180)
prop("park/green_art/park-willow", (6.8, 4.3, 0), .82)
stamp("Garland", (0, 7.3, 0), .505)
stamp("Pear", (3.48, 13.2, 0), .33)
stamp("Sorbet", (-6.50, 15, 5.51), .72)
stamp("Peach", (10, 12, 0), .81)
stamp("Blossoms", (4.75, -.5, 0), .69, 5)
stamp("Blossoms", (-2.89, -1.35, 0), .56, 45)
stamp("Blossoms", (2.85, -1.35, 0), .56, -45)
stamp("Pear", (-6.85, 2.1, 0), .72)
stamp("Peach", (-7.4, 1.2, 0), .45)
stamp("Pear", (9.15, 6, 0), .59)
stamp("Peach", (-7.5, 10, 0), .57)
stamp("Blossoms", (7.9, 2.9, 0), .86, 8)
stamp("Blossoms", (5.6, 3.9, 0), .74, 65)
for x in (-1.8, 1.8):
    stamp("Blossoms", (x * 1.25, -1.77, -.065), .48, 10)
    stamp("Blossoms", (x * 1.19, -2.69, -.12), .62, -9)
stamp("Chalk", (0, -.76, .002), .6)
actor("avatars/trail/finn", (-.01, -.08, .025), 2.65, -11, "sprint", 6)
actor("avatars/trail/zoe", (-1.19, .57, .14), 2.33, 21, "sprint", 6)
actor("avatars/trail/kai", (1.23, .8, .06), 2.42, -8, "sprint", 12)
actor("pets/models/dog", (.67, -.63, .064), 1.07, -16, "run", 3)

scene.render.resolution_x, scene.render.resolution_y = (1600, 800) if DRAFT else (3584, 1792)
scene.render.filepath = str(OUT / "town.webp")
bpy.ops.render.render(write_still=True)

# Render Pippin separately so the balloon can drift over the sky and
# stay clear of the sign-in controls as the viewport changes shape.
for obj in scene.objects:
    if obj.type == "MESH" or obj.type == "FONT":
        obj.hide_render = True
stamp("Pippin", (0, 0, 1.4), 1, -16)
camera.location = (0, -10, .25)
camera.rotation_euler = (Vector((0, 0, 1.14)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.shift_x = camera.data.shift_y = 0
camera.data.lens = 36 * 10 / 3.08
camera.data.dof.use_dof = False
scene.render.film_transparent = True
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_x = scene.render.resolution_y = 420
scene.render.filepath = str(OUT / "pippin.webp")
bpy.ops.render.render(write_still=True)
