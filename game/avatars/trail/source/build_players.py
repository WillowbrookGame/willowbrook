"""Export the six fixed looks with a single skinned mesh and material per player."""
import json
import subprocess
import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build_wardrobe as kit
import build_walker as w


def portrait(rig, target):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 20
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 144
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "WEBP"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.quality = 100
    scene.view_settings.view_transform = "Khronos PBR Neutral"
    scene.world = bpy.data.worlds.new("Sky")
    scene.world.color = (.68, .79, .92)
    scene.view_settings.exposure = .48
    scene.frame_set(8)
    rig.rotation_mode = "XYZ"
    rig.rotation_euler.z = radians(14)
    center = Vector((0, 0, .34))
    for location, power, color in [((-2,-2.6,4),190,(1,.92,.81)),
                                   ((.3,1.7,1.6),85,(1,.87,.73)),
                                   ((2.4,-1.4,1.1),65,(.73,.92,1)),
                                   ((0,-2,.55),62,(1,.93,.87))]:
        bpy.ops.object.light_add(type="AREA", location=location)
        lamp = bpy.context.object
        lamp.data.energy = power
        lamp.data.color = color
        lamp.data.size = 2.6
        lamp.rotation_euler = (center-lamp.location).to_track_quat("-Z","Y").to_euler()
    bpy.ops.object.camera_add(location=(0,-5,1.12))
    camera = scene.camera = bpy.context.object
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = .76
    camera.rotation_euler = (center-camera.location).to_track_quat("-Z","Y").to_euler()
    scene.render.filepath = str(target)
    bpy.ops.render.render(write_still=True)


def build(name, preset, palette, avatar_id):
    rig = w.load_rig()
    w.COLORS.update(zip(w.COLORS, palette, strict=True))
    material = w.make_material()
    person, cut, outfit, shoes, hat, bag = preset[:6]
    hair, crown = kit.hair(2*person + cut)
    clothes, colors = kit.outfits(outfit)
    common = [kit.face(person), hair, kit.hats()[hat-1] if hat else crown,
              clothes, kit.footwear(shoes)]
    common = [part.finish(rig, material) for part in common]
    pack = [kit.backpack(bag).finish(rig, material)] if bag else []

    def sleeves():
        part = kit.recolor(w.arms(rig), dict(zip(("brick","cuff","tomato","coral"), colors)))
        return part.finish(rig, material)

    arms = sleeves()
    w.animate(rig)
    base = HERE.parent / name.lower()
    w.export(base.with_suffix(".glb"), [rig, *common, arms, *pack], True)
    # Only the active outfit is visible in the portrait, before changing the arm reach.
    portrait(rig, w.GAME.parent / "browser-preview/avatar-thumbs" / (avatar_id+".webp"))
    rig.rotation_euler.z = 0
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    w.export(base.with_name(base.name+"-dive.glb"), [rig, *common, arms])
    w.skate_reach(rig)
    w.export(base.with_name(base.name+"-skate.glb"), [rig, *common, sleeves(), *pack])


if __name__ == "__main__":
    roster = json.loads((HERE.parents[1]/"player_roster.json").read_text())
    # Read the exact outfits and color choices used in the standalone preview.
    looks = json.loads(subprocess.check_output(["node", "--input-type=module", "-e", """
        import {names, presets, skin, hair} from './preview/kit.mjs';
        console.log(JSON.stringify(presets.map(look => {
            const colors = skin[look[6]].slice();
            if (!look[8]) colors[3] = colors[2];
            return [names[look[0]], look, colors, hair[look[7]]];
        })));
    """], cwd=HERE))
    assert set(roster) == {entry[0] for entry in looks}
    for name, preset, skin, hair in looks:
        palette = list(w.COLORS.values())
        palette[:4], palette[7:11] = skin, hair
        build(name, preset, palette, roster[name][0])
