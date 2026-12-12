"""Build the skatepark-only elbow rig from Willowbrook's CC0 Kenney dive variants.

From the repository root:
blender --background --factory-startup --python-exit-code 1 --python game/skatepark/rig/build_skate_rig.py
"""
import json
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Vector

out = Path(__file__).resolve().parent

def smooth(value, lo, hi):
    weight = min(1, max(0, (value - lo) / (hi - lo)))
    return weight * weight * (3 - 2 * weight)


def use_shared_palette(path):
    # Keep the shipped GLB pointed at the existing Kenney palette.
    raw = path.read_bytes()
    size, = struct.unpack_from("<I", raw, 12)
    doc = json.loads(raw[20:20+size])
    data = raw[28+size:]
    image, = doc["images"]
    index = image.pop("bufferView")
    view = doc["bufferViews"].pop(index)
    start = view.get("byteOffset", 0)
    end = (start + view["byteLength"] + 3) & ~3
    if data[start:start+view["byteLength"]] != (out.parents[1] / "Textures/colormap.png").read_bytes():
        raise RuntimeError("Unexpected skate palette")
    for view in doc["bufferViews"]:
        if view.get("byteOffset", 0) >= end:
            view["byteOffset"] -= end-start
    for acc in doc["accessors"]:
        slot = acc.get("bufferView", -1)
        if slot == index or "sparse" in acc:
            raise RuntimeError("Unexpected skate buffer layout")
        if slot > index:
            acc["bufferView"] -= 1
    data = data[:start] + data[end:]
    doc["buffers"][0]["byteLength"] = len(data)
    image.pop("mimeType")
    image["uri"] = "../../Textures/colormap.png"
    header = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    header += b" " * (-len(header) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(header)+len(data))
                     + struct.pack("<I4s", len(header), b"JSON") + header
                     + struct.pack("<I4s", len(data), b"BIN\0") + data)


def build(source):
    target = out / (source.stem + "-skate.glb")
    print(f"Building {source.stem}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    rig, = (obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"
              and any(mod.type == "ARMATURE" and mod.object == rig for mod in obj.modifiers)]
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for side, sign in (("left", 1), ("right", -1)):
        arm = rig.data.edit_bones[f"arm-{side}"]
        axis = Vector((sign, 0, 0))
        elbow = rig.data.edit_bones.new(f"elbow-{side}")
        elbow.head = arm.head + axis * .140
        elbow.tail = arm.head + axis * .251
        elbow.parent = arm
        wrist = rig.data.edit_bones.new(f"wrist-{side}")
        wrist.head = elbow.tail
        wrist.tail = arm.head + axis * .284
        wrist.parent = elbow
    bpy.ops.object.mode_set(mode="OBJECT")


    for side, sign in (("left", 1), ("right", -1)):
        shoulder = rig.data.bones[f"arm-{side}"].head_local.x
        counts = [0, 0]
        for mesh in meshes:
            arm = mesh.vertex_groups.get(f"arm-{side}")
            if arm is None:
                continue
            to_rig = rig.matrix_world.inverted() @ mesh.matrix_world
            elbow = mesh.vertex_groups.new(name=f"elbow-{side}")
            wrist = mesh.vertex_groups.new(name=f"wrist-{side}")
            for vertex in mesh.data.vertices:
                original = next((g.weight for g in vertex.groups if g.group == arm.index), 0)
                if not original:
                    continue
                along = ((to_rig @ vertex.co).x - shoulder) * sign
                lower = smooth(along, .095, .181)
                hand = smooth(along, .224, .271)
                weights = (original * (1-lower), original * lower * (1-hand), original * lower * hand)
                for group, weight in zip((arm, elbow, wrist), weights):
                    if weight > 0:
                        group.add([vertex.index], weight, "REPLACE")
                    elif group == arm:
                        group.remove([vertex.index])
                counts[0] += weights[1] > .05
                counts[1] += weights[2] > .05
        if min(counts) < 8:
            raise RuntimeError(f"Insufficient {side} forearm/hand skin: {counts}")
        print(f"{side}: {counts[0]} forearm and {counts[1]} hand vertices")

    for mesh in meshes:
        mesh.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB",
                                       use_selection=True, export_animations=False)
    if "FINISHED" not in result:
        raise RuntimeError("Skate rig export failed")
    use_shared_palette(target)

if __name__ == "__main__":
    rigs = out.parents[1] / "scuba/rigs"
    requested = set(sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else set()
    sources = sorted(path for path in rigs.glob("*.glb") if not requested or path.stem in requested)
    if not sources or (requested and {path.stem for path in sources} != requested):
        raise RuntimeError("Unknown skate rig preset")
    for source in sources:
        build(source)
