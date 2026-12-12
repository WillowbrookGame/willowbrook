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

# Keep the last three swatches for the shared suit. The original palette
# indices (including variable skin and hair colors) are unchanged.
w.COLORS.update({"deep":"25487b", "aqua":"13d4da", "reef":"0c96af"})
assert len(w.COLORS) <= 64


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


def wetsuit(rig):
    """A continuous dive skin with flexible knee, elbow and ankle seals."""
    suit = w.Part("Reef wetsuit", "torso")
    # High neck, shaped hip and shoulder panels, with a swept aqua chest seam.
    suit.rings([(137,78,58,0,20),(154,108,72,0,20),(179,116,83,0,14),
                (215,112,85,0,12),(267,106,80,0,12),(303,103,74,0,13),
                (319,90,66,0,13),(333,61,56,0,7)],
               ["ink","navy","navy","navy","navy","lagoon","teal"],12,.75)
    suit.rings([(321,60,53),(342,54,48),(348,53,47),(368,46,43)],
               ["ink","lagoon","skin"],10,caps=(False,False))
    for s in (-1,1):
        suit.panel([(0,251),(s*66,293),(s*68,309),(0,274)],-71,24,"lagoon")
        suit.panel([(0,251),(s*66,293),(s*66,287),(0,245)],-73,10,"ice")
    suit.panel([(-4,325),(4,325),(4,190),(-4,190)],-76,25,"ink")
    suit.panel([(-6,297),(6,297),(6,280),(-6,280)],-79,7,"mint")
    suit.rings([(193,118,87,0,12),(214,116,88,0,12)],"ink",12,.72)
    suit.panel([(-22,218),(22,218),(22,190),(-22,190)],-82,12,"slate")
    suit.panel([(-14,211),(14,211),(14,197),(-14,197)],-84,5,"lagoon")

    for s,side in [(1,"left"),(-1,"right")]:
        hip,knee,ankle = [name+"-"+side for name in ("leg","knee","ankle")]
        suit.rings([(35,32,36,s*83,29),(63,36,38,s*83,28),(73,38,39,s*82,28),
                    (81,38,39,s*81,27),(105,43,44,s*78,25),(124,48,50,s*75,22),
                    (142,54,57,s*71,21),(177,55,61,s*65,22),(187,46,48,s*65,22)],
                   ["ink","teal","lagoon","navy","ink","navy","navy","navy"],10,.79,
                   [{knee:.4,ankle:.6},knee,knee,knee,{knee:.5,hip:.5},hip,hip,hip,hip])
        suit.joint = hip
        suit.rings([(132,52,55,s*73,21),(146,56,59,s*71,21)],"lagoon",10,.79)
        suit.joint = ankle
        suit.rings([(0,42,63,s*83,0),(17,49,66,s*83,0),(42,43,58,s*83,11),
                    (65,38,38,s*83,26),(74,36,34,s*83,27)],["ink","navy","ink","ink"],10,.8)

    # Preserve the hand skin and joint weights, adding a contrast shoulder cap
    # and wrist seal to each sleeve.
    arms = kit.recolor(w.arms(rig), {"tomato":"navy","coral":"lagoon","cuff":"ink"})
    for s, side in [(1,"left"),(-1,"right")]:
        wrist = abs(rig.data.bones["wrist-"+side].head_local.x)*1000
        arms.joint = "arm-"+side
        arms.rings([(117,49,48),(141,46,46),(147,45,45)],["lagoon","ice"],8,
                   transform=lambda y,z,x: (s*x,17+s*y,288+z))
        arms.joint = "elbow-"+side
        arms.rings([(wrist-50,41,40),(wrist-25,40,39),(wrist-19,38,37)],
                   ["lagoon","mint"],8,transform=lambda y,z,x: (s*x,17+s*y,288+z))
    suit = kit.combine("Wetsuit",suit,arms)
    return kit.recolor(suit, {"navy":"deep", "lagoon":"aqua", "teal":"reef"})


def export_dive(rig, material, person, cut, base):
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    hair, crown = kit.hair(2*person+cut, diving=True)
    parts = [kit.face(person), hair, crown, wetsuit(rig)]
    w.export(base.with_name(base.name+"-dive.glb"), [rig, *(p.finish(rig, material) for p in parts)])


def build(name, preset, palette, avatar_id, dive_only=False):
    rig = w.load_rig()
    w.COLORS.update(zip(w.COLORS, palette, strict=True))
    material = w.make_material()
    person, cut, outfit, shoes, hat, bag = preset[:6]
    base = HERE.parent / name.lower()
    if dive_only:
        export_dive(rig, material, person, cut, base)
        return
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
    w.export(base.with_suffix(".glb"), [rig, *common, arms, *pack], True)
    # Only the active outfit is visible in the portrait, before changing the arm reach.
    portrait(rig, w.GAME.parent / "browser-preview/avatar-thumbs" / (avatar_id+".webp"))
    rig.rotation_euler.z = 0
    export_dive(rig, material, person, cut, base)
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
    # Only the six base rigs are baked. export_parts.py builds the extended roster.
    assert list(roster)[:6] == [entry[0] for entry in looks]
    for name, preset, skin, hair in looks:
        palette = list(w.COLORS.values())
        palette[:4], palette[7:11] = skin, hair
        build(name, preset, palette, roster[name][0], dive_only="--dive-only" in sys.argv)
