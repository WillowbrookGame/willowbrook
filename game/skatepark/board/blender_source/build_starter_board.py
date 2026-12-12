"""Build Willowbrook's original low-poly maple starter skateboard in Blender.
Run Blender in background with --factory-startup --python this_file.py.
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector

SOURCE = Path(__file__).resolve().parent
OUT = SOURCE.parent
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for col in list(bpy.data.collections):
    bpy.data.collections.remove(col)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.length_unit = "METERS"


def group(name):
    col = bpy.data.collections.new(name)
    scene.collection.children.link(col)
    return col


deck_parts = group("01 Deck | maple and grip")
truck_parts = group("02 Truck master | aluminum")
wheel_parts = group("03 Wheel master | cream urethane")
assembly = group("04 Assembly duplicates | do not export as masters")
studio = group("05 Studio")


def mat(name, rgb, roughness, metal=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    return m


maple = mat("Maple face", (.68, .39, .15), .67)
light_ply = mat("Maple veneer", (.84, .57, .29), .68)
dark_ply = mat("Dark ply seam", (.42, .20, .074), .68)
grip = mat("Charcoal grip tape", (.022, .028, .028), .96)
steel = mat("Aluminum hanger", (.45, .54, .56), .38, .57)
zinc = mat("Brushed zinc", (.24, .28, .29), .39, .65)
rubber = mat("Amber bushings", (.57, .23, .052), .58)
cream = mat("Cream urethane", (.91, .77, .52), .56)
hub = mat("Warm inset", (.53, .36, .19), .50)
floor = mat("Studio ground", (.075, .16, .17), .84)


def mesh_object(col, name, vs, faces, materials, indices=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vs, [], faces)
    data.update()
    ob = bpy.data.objects.new(name, data)
    col.objects.link(ob)
    for m in materials:
        data.materials.append(m)
    if indices is not None:
        for poly, i in zip(data.polygons, indices):
            poly.material_index = i
    return ob


def adopt(col, name, material):
    ob = bpy.context.object
    ob.name = name
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    col.objects.link(ob)
    ob.data.materials.append(material)
    return ob


def box(col, name, dimensions, location, material, bevel=.003):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    ob = adopt(col, name, material)
    ob.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = ob.modifiers.new("Rounded cast edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        mod = ob.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
    return ob


def cylinder(col, name, radius, depth, xyz, material, axis="Z", sides=12):
    rot = (0, math.pi / 2, 0) if axis == "X" else (0, 0, 0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=depth, location=xyz, rotation=rot)
    ob = adopt(col, name, material)
    for poly in ob.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    return ob


# Rounded nose and tail. The top is slightly concave across its width; both
# ends are kicked up. Ply seams are part of the mesh, not a texture.
outline = []
for j in range(9):
    theta = math.pi * j / 8
    outline.append((.133 * math.cos(theta), .316 + .160 * math.sin(theta)))
outline.append((-.133, 0))
for j in range(9):
    theta = math.pi + math.pi * j / 8
    outline.append((.133 * math.cos(theta), -.316 + .153 * math.sin(theta)))
outline.append((.133, 0))
n = len(outline)


def top_height(x, y):
    kick = .070 * (max(0, y - .246) / .230) ** 2 + .060 * (max(0, -y - .246) / .223) ** 2
    concave = .012 * (abs(x) / .133) ** 2
    return .021 + kick + concave


vs = []
for offset in (0, -.004, -.009, -.013, -.020, -.025):
    for x, y in outline:
        vs.append((x, y, top_height(x, y) + offset))
# Use center strips down the deck so the ends and concave are real surfaces.
# Paired outline vertices share their longitudinal coordinate.
# Explicit cross-sections sorted along Y; exact middle of each end is singular.
ys = sorted(set(round(y, 7) for _, y in outline) | {-.316, 0., .316})
faces, styles = [], []
for ring, mi in enumerate((0, 1, 2, 1, 0)):
    for j in range(n):
        k = (j + 1) % n
        faces.append(((ring + 1) * n + j, (ring + 1) * n + k, ring * n + k, ring * n + j))
        styles.append(mi)
for surface, reverse, offset, mi in ((0, False, 0., 3), (5, True, -.025, 0)):
    row = []
    for y in ys:
        matches = [j for j, (_, q) in enumerate(outline) if abs(q - y) < 1e-6]
        matches.sort(key=lambda j: outline[j][0])
        if len(matches) == 1:
            p = surface * n + matches[0]
            row.append((p, p, p))
        else:
            center = len(vs)
            vs.append((0, y, top_height(0, y) + offset))
            row.append((surface * n + matches[0], center, surface * n + matches[-1]))
    for a, b in zip(row, row[1:]):
        for j in range(2):
            face = tuple(dict.fromkeys((a[j], a[j + 1], b[j + 1], b[j])))
            if len(face) >= 3:
                faces.append(face[::-1] if reverse else face)
                styles.append(mi)
mesh_object(deck_parts, "Laminated maple deck", vs, faces, [maple, light_ply, dark_ply, grip], styles)
for y in (-.265, .265):
    for dy in (-.021, .021):
        for x in (-.030, .030):
            cylinder(deck_parts, "Countersunk mounting bolt", .006, .0025,
                     (x, y + dy, top_height(x, y + dy) + .0031), zinc, sides=8)

# Local origin for each truck is at the axle center, with X along the axle.
box(truck_parts, "Rounded mount plate", (.084, .088, .010), (0, 0, .048), steel)
box(truck_parts, "Black riser", (.079, .081, .006), (0, 0, .054), zinc, .001)
cylinder(truck_parts, "Straight axle", .005, .269, (0, 0, 0), zinc, "X")
box(truck_parts, "Cast hanger", (.205, .034, .024), (0, 0, 0), steel, .006)
box(truck_parts, "Center yoke", (.068, .039, .033), (0, .007, .012), steel, .005)
cylinder(truck_parts, "Amber bushing", .016, .026, (0, .013, .029), rubber)
cylinder(truck_parts, "Kingpin nut", .010, .011, (0, .013, -.015), zinc, sides=6)

# Turned wheel with softened shoulders, sidewall rings and inset bearings.
profile = [(-.018, .016), (-.018, .037), (-.014, .044), (.014, .044),
           (.018, .037), (.018, .016)]
wheel_vs, wheel_faces, wheel_styles = [], [], []
segments = 16
for x, radius in profile:
    for i in range(segments):
        t = math.tau * i / segments
        wheel_vs.append((x, math.cos(t) * radius, math.sin(t) * radius))
for k in range(len(profile)-1):
    for i in range(segments):
        j = (i+1) % segments
        wheel_faces.append((k*segments+i, k*segments+j, (k+1)*segments+j, (k+1)*segments+i))
        wheel_styles.append(1 if k in (0, 4) else 0)
wheel_faces.extend([tuple(range(segments-1, -1, -1)), tuple(range(5*segments, 6*segments))])
wheel_styles.extend([2, 2])
ob = mesh_object(wheel_parts, "Cast cream urethane", wheel_vs, wheel_faces, [cream, hub, zinc], wheel_styles)
for face in ob.data.polygons:
    face.use_smooth = face.material_index == 0
for x in (-.019, .019):
    cylinder(wheel_parts, "Inset bearing cap", .009, .0025, (x, 0, 0), steel, "X")


def export_mesh(col, file_name):
    # Evaluate the detail parts into one mesh for runtime batching without
    # flattening the editable Blender master objects.
    bpy.ops.object.select_all(action="DESELECT")
    temporary = group("Temporary export")
    clones = []
    deps = bpy.context.evaluated_depsgraph_get()
    for source in col.objects:
        data = bpy.data.meshes.new_from_object(source.evaluated_get(deps), depsgraph=deps)
        clone = bpy.data.objects.new(source.name, data)
        temporary.objects.link(clone)
        clone.matrix_world = source.matrix_world.copy()
        clone.select_set(True)
        clones.append(clone)
    bpy.context.view_layer.objects.active = clones[0]
    bpy.ops.object.join()
    joined = bpy.context.object
    scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    joined.name = file_name
    bpy.ops.export_scene.gltf(filepath=str(OUT / (file_name + ".glb")), export_format="GLB",
                              use_selection=True, export_texcoords=False,
                              export_tangents=False, export_yup=True)
    bpy.data.objects.remove(joined, do_unlink=True)
    bpy.data.collections.remove(temporary)


for collection, file_name in ((deck_parts, "maple_deck"), (truck_parts, "starter_truck"), (wheel_parts, "cream_wheel")):
    export_mesh(collection, file_name)


def place(col, positions):
    originals = list(col.objects)
    for pos in positions[1:]:
        for source in originals:
            dupe = source.copy()
            assembly.objects.link(dupe)
            dupe.location += Vector(pos)
    for source in originals:
        source.location += Vector(positions[0])


place(deck_parts, [(0, 0, .106)])
place(truck_parts, [(0, .265, .044), (0, -.265, .044)])
place(wheel_parts, [(-.116, .265, .044), (.116, .265, .044),
                    (-.116, -.265, .044), (.116, -.265, .044)])

def aim(ob, target):
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()


def area(name, p, power, size, tint):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.shape = "DISK"
    data.size = size
    data.color = tint
    lamp = bpy.data.objects.new(name, data)
    studio.objects.link(lamp)
    lamp.location = p
    aim(lamp, (0, 0, .07))


base = box(studio, "Studio floor", (200, 200, .04), (0, 0, -.026), floor, 0)
# Large stage stays out of the way when editing the mesh.
base.hide_set(True)
cam_data = bpy.data.cameras.new("Board review camera")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.28
cam = bpy.data.objects.new("Board review camera", cam_data)
studio.objects.link(cam)
cam.location = (.83, -.70, .49)
aim(cam, (0, 0, .08))
scene.camera = cam
area("Warm key", (.34, -.48, 1.1), 65, 1.0, (1, .87, .71))
area("Soft fill", (-.75, .25, .72), 35, .95, (.74, .89, 1))
area("Rim", (.10, .72, .63), 34, .55, (1, .95, .8))
scene.world = bpy.data.worlds.new("Board studio world")
scene.world.use_nodes = True
scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = .30
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1050
scene.render.resolution_y = 760
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
bpy.ops.object.select_all(action="DESELECT")
target = deck_parts.objects.get("Laminated maple deck")
target.select_set(True)
bpy.context.view_layer.objects.active = target
for screen in bpy.data.screens:
    for a in screen.areas:
        if a.type == "VIEW_3D":
            a.spaces.active.region_3d.view_distance = 1.42
            a.spaces.active.region_3d.view_location = Vector((0, 0, .09))
            a.spaces.active.region_3d.view_rotation = cam.rotation_euler.to_quaternion()
            a.spaces.active.shading.color_type = "MATERIAL"
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "starter_skateboard.blend"), compress=True)
if "--" in __import__("sys").argv:
    preview = __import__("sys").argv[__import__("sys").argv.index("--") + 1]
    base.hide_set(False)
    scene.render.filepath = preview
    bpy.ops.render.render(write_still=True)
