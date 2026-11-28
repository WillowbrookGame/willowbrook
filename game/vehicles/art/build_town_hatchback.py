"""Rebuild Willowbrook's hatchback, convertible, and Sporty Car with Blender's Python runner."""
import math
import sys
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
args = sys.argv[sys.argv.index("--") + 1:]
out = Path(args[0]).resolve()
closed = args[1] == "hatchback"
sport = args[1] == "sporty"
assert args[1] in {"hatchback", "convertible", "sporty"}
out.mkdir(parents=True, exist_ok=True)

def material(name, color, roughness=.6):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = m.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    return m

paint = material("Cherry sport enamel" if sport else ("Lagoon enamel" if closed else "Apricot enamel"),
                 (.62,.045,.073) if sport else ((.10,.50,.42) if closed else (.75,.29,.13)),.36)
cream = material("Buttercream trim", (.91, .76, .48), .46)
rubber = material("Tire charcoal", (.033, .041, .055))
cabin = material("Cocoa upholstery", (.15, .074, .055))
glass = material("Pond-blue windshield", (.17, .40, .49), .27)
head = material("Warm headlamp lenses", (1, .84, .43), .32)
tail = material("Cherry tail lenses", (.68, .049, .046), .4)
plate = material("Porcelain badge", (.68, .82, .66))

def finish(mesh, mat, bevel=0):
    mesh.data.materials.append(mat)
    if bevel:
        b = mesh.modifiers.new("Soft toy edges", "BEVEL")
        b.width, b.segments = bevel, 2
        b.limit_method = "ANGLE"
        mesh.modifiers.new("Weighted surface normals", "WEIGHTED_NORMAL")
    return mesh

def box(name, at, size, mat, bevel=.045, tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = bpy.context.object
    obj.name, obj.dimensions = name, size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.x = tilt
    return finish(obj, mat, bevel)

def loft(name, rings, mat):
    verts = [(x,y,z) for z, w, l, cut, shift in rings for x,y in
             [(-w+cut,-l+shift),(w-cut,-l+shift),(w,-l+cut+shift),
              (w,l-cut+shift),(w-cut,l+shift),(-w+cut,l+shift),
              (-w,l-cut+shift),(-w,-l+cut+shift)]]
    faces = [tuple(reversed(range(8)))]
    for off in range(0, len(verts)-8, 8):
        faces.extend((off+n,off+(n+1)%8,off+(n+1)%8+8,off+n+8) for n in range(8))
    faces.append(tuple(range(len(verts)-8,len(verts))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj,mat,.045)

def pivot(name, position, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent, obj.location = parent, position
    return obj

# +Y front in Blender becomes -Z front in Godot; tires meet the ground at 0.
if sport:
    # Wide roadster, low wedge-shaped nose, twin cream stripes, and a raised tail wing.
    loft("Sporty wide shell",[(.29,.66,1.54,.23,0),(.39,.81,1.77,.22,0),
                             (.58,.83,1.73,.23,0),(.70,.77,1.64,.20,-.04)],paint)
    box("Sloping hood",(0,1.095,.716),(1.50,1.13,.15),paint,.061,-.125)
    box("Short fastback deck",(0,-1.265,.75),(1.54,.83,.24),paint,.075,.04)
    box("Front splitter",(0,1.69,.345),(1.54,.26,.11),rubber,.048)
    box("Rear diffuser",(0,-1.65,.365),(1.51,.235,.13),rubber,.051)
    box("Wide intake",(0,1.714,.515),(.85,.085,.16),rubber,.052)
    box("Rear badge",(0,-1.678,.71),(.30,.08,.13),plate,.037)
    for x in [-.17,.17]:
        box("Cream bonnet stripe",(x,1.098,.792),(.15,.98,.027),cream,.010,-.125)
        box("Cream deck stripe",(x,-1.265,.872),(.15,.70,.027),cream,.010,.04)
    for x in [-.49,.49]:
        box("Rear wing post",(x,-1.43,.93),(.105,.115,.28),rubber,.036)
    box("Rear wing",(0,-1.47,1.072),(1.68,.34,.125),paint,.052,.10)
    for x in [-.76,.76]:
        box("Rear wing end",(x,-1.47,1.085),(.105,.34,.115),cream,.033,.10)
else:
    loft("Rounded lower body", [( .31,.64,1.53,.17,0),(.43,.75,1.69,.18,0),(.65,.79,1.72,.19,0),(.76,.75,1.67,.20,0)], paint)
    box("Sculpted hood",(0,1.11,.765),(1.47,1.02,.22),paint,.105,-.06)
    box("Hatch sill" if closed else "Rear deck",(0,-1.25,.78),(1.47,.75,.26),paint,.12,.04)
    box("Front bumper",(0,1.69,.36),(1.44,.25,.18),cream,.078)
    box("Rear bumper",(0,-1.69,.36),(1.44,.25,.18),cream,.078)
    box("Nose grille",(0,1.717,.575),(.54,.07,.15),rubber,.044)
    box("Rear badge",(0,-1.657,.71),(.33,.08,.15),plate,.04)
if not closed:
    box("Windshield frame",(0,.61,.955 if sport else 1.01),(1.34,.11,.26 if sport else .37),cream,.048 if sport else .055,.48 if sport else .37)
    box("Windshield glass",(0,.649,.960 if sport else 1.017),(1.21,.064,.17 if sport else .265),glass,.03,.48 if sport else .37)
else:
    pane = material("Transparent sea glass", (.20,.45,.51),.24)
    pane.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .22
    def beam(name, a, b, width):
        from mathutils import Vector
        a,b = Vector(a),Vector(b)
        part=box(name,(a+b)/2,(width,width,(b-a).length),paint,.022)
        part.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler()
    def window(name, corners):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(corners,[],[(0,1,2,3)])
        mesh.update()
        obj=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
        finish(obj,pane)
    # An actual hollow glasshouse rather than painted windows on a solid block.
    floor = [(-.73,-1.57,.84),(.73,-1.57,.84),(.73,.83,.88),(-.73,.83,.88)]
    roof = [(-.65,-1.34,1.71),(.65,-1.34,1.71),(.65,.39,1.71),(-.65,.39,1.71)]
    loft("Rounded hatchback roof",[(1.68,.67,.91,.14,-.49),(1.76,.66,.91,.15,-.49),(1.82,.61,.86,.15,-.49)],cream)
    for i in range(4):
        j=(i+1)%4
        beam("Corner pillar",floor[i],roof[i],.105)
        window(["Rear hatch glass","Right door glass","Windscreen","Left door glass"][i],[floor[i],floor[j],roof[j],roof[i]])
    for sign in [-1,1]:
        beam("Door pillar",(sign*.73,-.57,.85),(sign*.65,-.56,1.73),.075)
    box("Hatch handle",(0,-1.605,.87),(.29,.07,.06),cream,.024)
for sign, side in [(-1,"Left"),(1,"Right")]:
    box(side+" beltline",(sign*.727,-.105,.75),(.18,1.26,.27),paint,.075)
    box(side+" cream stripe",(sign*.793,-.085,.735),(.036,1.23,.070),cream,.017)
    box(side+" door handle",(sign*.802,-.42,.825),(.033,.22,.040),cream,.012)
    box(side+" mirror",(sign*.852,.55,.95),(.18,.155,.12),paint,.035)
    box(side+" headlamp",(sign*.558,1.662,.706),(.335,.18,.095 if sport else .18),head,.04 if sport else .075)
    box(side+" taillamp",(sign*.554,-1.638,.72),(.255,.13,.17),tail,.048)
    box(side+" seat base",(sign*.43,-.052,.762),(.48,.53,.11),cabin,.05)
    box(side+" seat back",(sign*.43,-.36,.855),(.48,.16,.30),cabin,.052,.17)

# All variants have a small dashboard and a real steering wheel on the driver side.
box("Dashboard",(0,.59,.85),(1.28,.31,.12),cabin,.045)
bpy.ops.mesh.primitive_torus_add(major_segments=16,minor_segments=6,location=(-.48,.43,.99),major_radius=.128,minor_radius=.024)
steering=bpy.context.object
steering.name="Steering wheel"
steering.rotation_euler.x=.91
finish(steering,rubber)
box("Steering wheel spoke",(-.48,.43,.99),(.20,.028,.04),rubber,.012)

def cylinder(name, parent, pos, radius, depth, mat, bevel):
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=depth)
    obj = bpy.context.object
    obj.name, obj.parent, obj.location = name, parent, pos
    obj.rotation_euler.y = math.pi/2
    finish(obj,mat,bevel)

for sign, side in [(-1,"L"),(1,"R")]:
    for y, end in [(1.11,"F"),(-1.11,"R")]:
        steer = pivot("Steer"+end+side,(sign*.803,y,.32))
        spin = pivot("Spin"+end+side,(0,0,0),steer)
        cylinder("Tire"+end+side,spin,(0,0,0),.32,.27,rubber,.026)
        cylinder("Hub"+end+side,spin,(sign*.144,0,0),.195,.036,cream,.017)
        # The off-center accent makes wheel spin readable at the gameplay camera distance.
        bolt = box("Hub accent "+end+side,(0,0,0),(.021,.092,.086),glass,.012)
        bolt.parent, bolt.location = spin, (sign*.165,.076,.004)

# Bake small parts into the shell by material. Wheels remain four independently moving meshes.
def batch_by_material(objects):
    # Applying transforms/geometry keeps pivots stable and reduces the number of mesh nodes.
    for o in objects:
        bpy.context.view_layer.objects.active = o
        for modifier in tuple(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()

body = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.parent is None]
groups = {}
for obj in body:
    groups.setdefault(obj.data.materials[0].name, []).append(obj)
for name, parts in groups.items():
    if len(parts) > 1:
        batch_by_material(parts)
    parts[0].name = name
for spin in [o for o in bpy.context.scene.objects if o.name.startswith("Spin")]:
    batch_by_material(list(spin.children))
bpy.ops.object.select_all(action="DESELECT")
bpy.ops.export_scene.gltf(filepath=str(out/("town-"+args[1]+".glb")),export_format="GLB",export_yup=True)
