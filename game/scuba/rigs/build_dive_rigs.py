"""Build lightweight, dive-only Kenney rigs for every avatar in catalog.gd.

Run Blender with --background --factory-startup --python-exit-code 1 --python
game/scuba/rigs/build_dive_rigs.py from the repository checkout. Originals stay
untouched. Godot applies the shared swim animation at runtime.
"""
import json
import re
import struct
from pathlib import Path

import bpy

out = Path(__file__).resolve().parent
game = out.parents[1]
catalog = (game / "avatars/catalog.gd").read_text(encoding="utf-8")
entries = re.findall(r'"([^"]+)":"([^"]+\.glb)"', catalog)
if not entries:
    raise RuntimeError("The avatar catalog is empty")


def reuse_palette(path):
    # The roster shares this exact palette. Reference the existing PNG instead
    # of importing and packaging a second copy for every diver.
    raw = path.read_bytes()
    json_length, = struct.unpack_from("<I", raw, 12)
    doc = json.loads(raw[20:20+json_length])
    bin_start = 28 + json_length
    data = raw[bin_start:]
    image, = doc["images"]
    image_view = image.pop("bufferView")
    views = doc["bufferViews"]
    view = views.pop(image_view)
    offset = view.get("byteOffset", 0)
    size = view["byteLength"]
    if data[offset:offset+size] != (game / "Textures/colormap.png").read_bytes():
        raise RuntimeError(f"{path.name}: palette differs from the shared source")
    end = (offset+size+3) & ~3
    for remaining in views:
        if remaining.get("byteOffset", 0) >= end:
            remaining["byteOffset"] -= end-offset
    for accessor in doc["accessors"]:
        index = accessor.get("bufferView", -1)
        if index > image_view:
            accessor["bufferView"] = index-1
        if index == image_view or "sparse" in accessor:
            raise RuntimeError("Unexpected glTF buffer layout")
    data = data[:offset] + data[end:]
    doc["buffers"][0]["byteLength"] = len(data)
    image.pop("mimeType", None)
    image["uri"] = "../../Textures/colormap.png"
    header = json.dumps(doc,separators=(",",":")).encode("utf-8")
    header += b" "*(-len(header)%4)
    path.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(header)+len(data))
                     + struct.pack("<I4s",len(header),b"JSON")+header
                     + struct.pack("<I4s",len(data),b"BIN\0")+data)


def rig_avatar(char_id, source):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    scene = bpy.context.scene
    rig, = (o for o in scene.objects if o.type == "ARMATURE")
    skin = [o for o in scene.objects if o.type == "MESH"
            and any(m.type == "ARMATURE" and m.object == rig for m in o.modifiers)]
    if not skin:
        raise RuntimeError(f"{char_id}: no rigged meshes")
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for side in ("left", "right"):
        leg = rig.data.edit_bones["leg-" + side]
        x, y, hip = leg.head
        if not (.13 < hip < .23):
            raise RuntimeError(f"{char_id}: unexpected hip height {hip}")
        knee = rig.data.edit_bones.new("knee-" + side)
        knee.head, knee.tail, knee.parent = (x,y,hip-.0712), (x,y,hip-.132), leg
        ankle = rig.data.edit_bones.new("ankle-" + side)
        ankle.head, ankle.tail, ankle.parent = (x,y,hip-.1302), (x,y-.101,hip-.1382), knee
    bpy.ops.object.mode_set(mode="OBJECT")

    def blend(z, center, band):
        ratio = min(1, max(0, .5 + (center-z)/(2*band)))
        return ratio*ratio*(3-2*ratio)

    for side in ("left", "right"):
        leg_name = "leg-" + side
        knee_name = "knee-" + side
        ankle_name = "ankle-" + side
        knee_z = rig.data.bones[knee_name].head_local.z
        ankle_z = rig.data.bones[ankle_name].head_local.z
        count = [0,0]
        for model in skin:
            leg = model.vertex_groups.get(leg_name)
            if leg is None:
                continue
            knee = model.vertex_groups.new(name=knee_name)
            ankle = model.vertex_groups.new(name=ankle_name)
            for vertex in model.data.vertices:
                weight = next((g.weight for g in vertex.groups if g.group == leg.index),0)
                if weight <= 0:
                    continue
                z = (rig.matrix_world.inverted() @ model.matrix_world @ vertex.co).z
                shin = blend(z,knee_z,.045)
                foot = blend(z,ankle_z,.014)
                weights = (weight*(1-shin), weight*shin*(1-foot), weight*shin*foot)
                for group, w in zip((leg,knee,ankle),weights):
                    if w > 0:
                        group.add([vertex.index],w,"REPLACE")
                    else:
                        group.remove([vertex.index])
                count[0] += weights[1] > .05
                count[1] += weights[2] > .05
        if min(count) < 8:
            raise RuntimeError(f"{char_id}: insufficient {side} knee/ankle skin {count}")
        print(f"{char_id} {side}: {count[0]} knee, {count[1]} ankle vertices")

    bpy.ops.object.select_all(action="DESELECT")
    for model in [rig, *skin]:
        model.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(out / (char_id+".glb")), export_format="GLB",
                                       use_selection=True, export_animations=False)
    if 'FINISHED' not in result:
        raise RuntimeError(f"Failed to export {char_id}")
    reuse_palette(out / (char_id+".glb"))


for char_id, model in entries:
    rig_avatar(char_id, game / model)
print(f"Built {len(entries)} dive rigs")
