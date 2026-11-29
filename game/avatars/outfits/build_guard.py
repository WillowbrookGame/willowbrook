"""Generate the swappable Town guard rig from Kenney Mini Characters 2.0 (CC0).

Run: blender --background --factory-startup --python-exit-code 1 --python game/avatars/outfits/build_guard.py
"""
import bmesh
import bpy
import json
import math
import struct
from pathlib import Path
from mathutils import Vector

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1]
OUT = HERE / "town-guard.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(GAME / "avatars/models/character-male-c.glb"))
rig, = (obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
body, = (obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith("body-mesh"))
head, = (obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith("head-mesh"))
head.name = "BaseHead"
# Separate the stock baseball cap from the underlying head. The security hat
# replaces it rather than sitting on top of the old brim.
head_to_rig = rig.matrix_world.inverted() @ head.matrix_world
head_uv = head.data.uv_layers.active
hat_faces = set()
for face in head.data.polygons:
    u,v = head_uv.data[face.loop_indices[0]].uv
    bottom = min((head_to_rig @ head.data.vertices[i].co).z for i in face.vertices)
    if (abs(u-.4688)<.005 and bottom >= .55) or (abs(u-.0938)<.005 and (v>.55 or bottom>.678)):
        hat_faces.add(face.index)
if not 35 <= len(hat_faces) <= 90:
    raise RuntimeError("The source cap geometry changed")
head_edit = bmesh.new()
head_edit.from_mesh(head.data)
bmesh.ops.delete(head_edit, geom=[face for face in head_edit.faces if face.index in hat_faces], context="FACES")
head_edit.to_mesh(head.data)
head_edit.free()

# Keep the real shared skeleton, bind weights and the original idle/walk clips.
allowed_clips = {"idle", "walk"}
for track in list(rig.animation_data.nla_tracks):
    if track.name not in allowed_clips:
        rig.animation_data.nla_tracks.remove(track)
for bone in rig.pose.bones:
    bone.matrix_basis.identity()

def apply_skate_rig():
    """Copy the joint definitions from the shipping skate rig onto male-c."""
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(GAME / "skatepark/rig/male-a-skate.glb"))
    imported = set(bpy.context.scene.objects) - before
    template, = (o for o in imported if o.type == "ARMATURE")
    names = [f"{name}-{side}" for side in ("left","right")
             for name in ("knee","ankle","elbow","wrist")]
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name in names:
        source = template.data.bones[name]
        parent = rig.data.edit_bones[source.parent.name]
        bone = rig.data.edit_bones.new(name)
        bone.parent = parent
        bone.head = source.head_local
        bone.tail = source.tail_local
        bone.align_roll(source.matrix_local.to_3x3().col[2])
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)

    def smooth(value, center, half_width):
        u = max(0.0,min(1.0,.5 + (value-center)/(2*half_width)))
        return u*u*(3-2*u)

    # The rig is the same; skin weights still need fitting to male-c's mesh.
    to_rig = rig.matrix_world.inverted() @ body.matrix_world
    for side, sign in (("left",1),("right",-1)):
        for parent, mid, end in (("leg","knee","ankle"),("arm","elbow","wrist")):
            upper = body.vertex_groups[f"{parent}-{side}"]
            lower = body.vertex_groups.new(name=f"{mid}-{side}")
            distal = body.vertex_groups.new(name=f"{end}-{side}")
            pivot = rig.data.bones[lower.name].head_local
            tip = rig.data.bones[distal.name].head_local
            counts = [0,0]
            for v in body.data.vertices:
                weight = next((item.weight for item in v.groups if item.group==upper.index),0.0)
                if weight <= 0:
                    continue
                p = to_rig @ v.co
                if parent == "leg":
                    below = smooth(-p.z, -pivot.z, .045)
                    foot = smooth(-p.z, -tip.z, .014)
                else:
                    below = smooth(p.x*sign, pivot.x*sign, .043)
                    foot = smooth(p.x*sign, tip.x*sign-.0035, .0235)
                for group, share in ((upper,1-below),(lower,below*(1-foot)),(distal,below*foot)):
                    if share > 0:
                        group.add([v.index],weight*share,"REPLACE")
                    elif group == upper:
                        group.remove([v.index])
                counts[0] += weight*below*(1-foot) > .05
                counts[1] += weight*below*foot > .05
            if min(counts) < 8:
                raise RuntimeError(f"Insufficient weights on {lower.name}/{distal.name}: {counts}")


apply_skate_rig()

def mat(name, color, metal=0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = .73
    shader.inputs["Metallic"].default_value = metal
    return material

navy = mat("Midnight blue uniform", (.034,.103,.195))
trousers = mat("Ink blue trousers", (.025,.049,.081))
boots = mat("Charcoal boots", (.017,.023,.031))
trim = mat("Sky blue shoulder trim", (.093,.37,.59))
gold = mat("Warm brass badge", (.76,.39,.077), .18)
cream = mat("Pale nameplate", (.82,.85,.7))
undersuit = mat("Neutral base layer", (.28,.309,.32))
undersuit_bottom = mat("Neutral base leggings", (.156,.193,.208))
cool = mat("Rust sweatshirt", (.52,.158,.065))
hair = mat("Warm brown hair", (.36,.137,.066))
denim = mat("Soft denim", (.076,.17,.236))

# Clip the actual mesh along the same wrist planes on both sides of the
# seam. Selecting triangles by their centers leaves skin wedges in the sleeves.
WRIST = .306
HAIRLINE = .612

def clipped(source, name, planes):
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = name
    bpy.context.collection.objects.link(obj)
    to_rig = rig.matrix_world.inverted() @ source.matrix_world
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.transform(bm, matrix=to_rig, verts=list(bm.verts))
    for origin, normal in planes:
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                              dist=.00001, plane_co=origin, plane_no=normal,
                              clear_outer=True)
        if not bm.faces or any((vert.co - Vector(origin)).dot(Vector(normal)) > .00005 for vert in bm.verts):
            raise RuntimeError(f"{name}: failed to trim the covered mesh")
    bmesh.ops.transform(bm, matrix=to_rig.inverted(), verts=list(bm.verts))
    bm.to_mesh(obj.data)
    bm.free()
    return obj

def garment(name, colors):
    obj = clipped(body, name, [((WRIST,0,0),(1,0,0)),((-WRIST,0,0),(-1,0,0))])
    to_rig = rig.matrix_world.inverted() @ obj.matrix_world
    obj.data.materials.clear()
    for material in colors:
        obj.data.materials.append(material)
    for face in obj.data.polygons:
        p = to_rig @ face.center
        if p.z < .053:
            face.material_index = 2
        elif p.z < .177 and abs(p.x) < .19:
            face.material_index = 1
        elif len(colors) == 4 and abs(p.x) > .268:
            face.material_index = 3
        else:
            face.material_index = 0
    return obj

meshes = [head, clipped(head,"SecurityHead",[((0,0,HAIRLINE),(0,0,1))]),
          clipped(body,"BaseHandLeft",[((WRIST,0,0),(-1,0,0))]),
          clipped(body,"BaseHandRight",[((-WRIST,0,0),(1,0,0))]),
          garment("BaseBody",[undersuit,undersuit_bottom,boots]),
          garment("SecurityUniform",[navy,trousers,boots,trim]),
          garment("CasualOutfit",[cool,denim,boots])]

def detail(name, bone, materials, primitives):
    verts, faces, ids = [], [], []
    def add(vs, fs, material):
        offset = len(verts)
        verts.extend(vs)
        faces.extend([tuple(offset+j for j in face) for face in fs])
        ids.extend([material]*len(fs))
    for kind, center, size, material in primitives:
        x,y,z = center
        sx,sy,sz = size
        if kind == "box":
            add([(x+i*sx/2,y+j*sy/2,z+k*sz/2) for k in (-1,1) for j in (-1,1) for i in (-1,1)],
                [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],material)
        elif kind == "shield":
            outline = [(-.5,.5),(-.5,-.14),(0,-.5),(.5,-.14),(.5,.5)]
            ring = [(x+a*sx,y+d*sy/2,z+b*sz) for d in (-1,1) for a,b in outline]
            add(ring,[(4,3,2,1,0),(5,6,7,8,9)]+[(i,(i+1)%5,(i+1)%5+5,i+5) for i in range(5)],material)
        else:
            n=12
            ring = [(x+math.cos(i*math.tau/n)*sx/2*t,y+math.sin(i*math.tau/n)*sy/2*t,z+dz)
                    for t,dz in ((1,0),(.86,sz)) for i in range(n)]
            add(ring,[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],material)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    for material in materials:
        mesh.materials.append(material)
    for poly,index in zip(mesh.polygons,ids):
        poly.material_index = index
    group = obj.vertex_groups.new(name=bone)
    group.add(list(range(len(verts))),1,"REPLACE")
    modifier = obj.modifiers.new("Shared Kenney Rig","ARMATURE")
    modifier.object = rig
    obj.parent = rig
    meshes.append(obj)

# The model faces Blender -Y. Parts have their own mesh and follow the same rig.
detail("SecurityInsignia", "torso", [gold,cream,boots,trim], [
    ("shield",(-.070,-.103,.278),(.052,.016,.061),0),
    ("box",(.072,-.106,.273),(.055,.013,.018),1),
    ("box",(.132,-.066,.217),(.034,.033,.084),2),
    ("box",(.130,-.070,.27),(.007,.008,.040),2),
    ("box",(0,-.113,.19),(.263,.022,.027),2),
    ("box",(0,-.128,.19),(.036,.013,.028),0),
])
detail("BaseHairCrown", "head", [hair], [
    ("round",(0,.016,.562),(.341,.342,.102),0),
])
detail("SecurityCap", "head", [navy,trim,gold], [
    ("round",(0,.012,.609),(.425,.418,.084),0),
    ("round",(0,-.161,.604),(.372,.237,.018),0),
    ("box",(0,-.202,.636),(.150,.015,.021),1),
    ("shield",(0,-.210,.650),(.046,.018,.042),2),
])
detail("CasualPocket", "torso", [denim], [
    ("box",(0,-.103,.229),(.138,.016,.052),0),
])

bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
for obj in meshes:
    obj.select_set(True)
bpy.context.view_layer.objects.active = rig
result = bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True,
                                   export_animations=True, export_animation_mode="NLA_TRACKS")
if "FINISHED" not in result:
    raise RuntimeError("Town guard export failed")

# Externalize the source palette instead of duplicating the original PNG in the game.
raw = OUT.read_bytes()
n, = struct.unpack_from("<I",raw,12)
doc = json.loads(raw[20:20+n])
data = raw[28+n:]
image, = doc["images"]
view_id = image.pop("bufferView")
view = doc["bufferViews"].pop(view_id)
start = view["byteOffset"]
end = (start+view["byteLength"]+3)&~3
palette = GAME / "Textures/colormap.png"
if data[start:start+view["byteLength"]] != palette.read_bytes():
    raise RuntimeError("Source palette changed")
for v in doc["bufferViews"]:
    if v.get("byteOffset",0) >= end:
        v["byteOffset"] -= end-start
for a in doc["accessors"]:
    i = a.get("bufferView",-1)
    if i == view_id or "sparse" in a:
        raise RuntimeError("Unexpected glTF buffer layout")
    if i > view_id:
        a["bufferView"] -= 1
image.pop("mimeType")
image["uri"] = "../../Textures/colormap.png"
data = data[:start]+data[end:]
doc["buffers"][0]["byteLength"] = len(data)
header = json.dumps(doc,separators=(",",":")).encode()
header += b" "*(-len(header)%4)
OUT.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(header)+len(data))
                + struct.pack("<I4s",len(header),b"JSON") + header
                + struct.pack("<I4s",len(data),b"BIN\0") + data)
print("Generated guard with security and casual outfits.")
