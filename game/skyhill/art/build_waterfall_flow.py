"""Author Skyhill's waterfall curtain and lift wisps in Blender; export only the new meshes."""
from pathlib import Path
from math import pi, sin, cos
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = Path(__file__).resolve().parent


def surface(name, rows, cols, point):
    vertices = [point(i / rows, j / cols) for i in range(rows + 1) for j in range(cols + 1)]
    # The math uses Godot axes; Blender's glTF export converts Z up to Y up.
    vertices = [(x, -z, y) for x, y, z in vertices]
    polygons = []
    for i in range(rows):
        for j in range(cols):
            a = i * (cols + 1) + j
            polygons.append((a, a + cols + 1, a + cols + 2, a + 1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], polygons)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def curtain(t, u):
    across = (u - .5) * (5.05 + 2.05 * t)
    edge = abs(2 * u - 1)
    # Tuck the rim into the original cliff; flare the foot out into the existing pool.
    if t < .13:
        lip = t / .13
        return (5.75 - 2.63 * lip, 9.07 + .035 * sin(pi * lip), across)
    h = (t - .13) / .87
    fold = .13 * sin(u * 11 * pi + h * 1.5) + .09 * cos(u * 5 * pi - h * 4)
    return (3.12 - 2.40 * h - 1.47 * h * h + fold * sin(pi * h),
            9.08 - 17.51 * h + .22 * edge * sin(pi * h),
            across + .073 * sin(h * 13 + u * 11))


def wisp(t, u, index):
    angle = t * 4.7 + index * pi
    radius = .33 + .26 * sin(pi * t)
    width = (.02 + .21 * sin(pi * t) ** .7) * (u - .5) * 2.0
    return (sin(angle) * (radius + width),
            -1.60 + 3.55 * t + .16 * width,
            cos(angle) * (radius + width))


def export(name, objects):
    for obj in bpy.context.selected_objects:
        obj.select_set(False)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True)


export("skyhill-cascade-curtain", [surface("CascadeCurtain", 23, 12, curtain)])
wisps = [surface("LiftWisp" + str(i), 18, 1,
                 lambda t, u, i=i: wisp(t, u, i)) for i in range(2)]
for obj in bpy.context.selected_objects:
    obj.select_set(False)
for obj in wisps:
    obj.select_set(True)
bpy.context.view_layer.objects.active = wisps[0]
bpy.ops.object.join()
export("skyhill-lift-wisps", [wisps[0]])
