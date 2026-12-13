"""Generate the wild fox separately, leaving adoptable companions untouched."""
from math import pi, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Euler

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent / "pets/source"))
import build_pets as pets


class Maple(pets.Pet):
    def scarf(self, y, z, width, color):
        # Two layers of white ruff instead of a pet collar.
        self.ball((0, y - 13, z - 52), (133, 84, 93), "snow", 10)
        self.ball((0, y - 24, z - 103), (91, 70, 70), "snow", 9)


def behavior(rig, name, length):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    rig.animation_data.action = action
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

    for frame in range(0, length + 1, 2):
        def pose(joint, x=0, y=0, z=0):
            bone = rig.pose.bones[joint]
            bone.rotation_quaternion = Euler((x, y, z)).to_quaternion()
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=joint)

        a = tau * frame / length
        nap, nose, greet, alert = (int(name == s) for s in ("sleep", "sniff", "happy", "alert"))
        lift = -.137 * nap + .006 * sin(a) + .047 * greet * (1 - sin(a + pi/2))
        body = rig.pose.bones["body"]
        body.location = (0, 0, lift)
        body.keyframe_insert("location", frame=frame)
        pose("body", nose*.19, 0, nap*.22)
        pose("head", nap*.42 + nose*(.58+.08*sin(3*a)) - alert*.21 - greet*.20,
             .17*greet*sin(a)+nap*.25, -nap*.91+.22*nose*sin(a)+.34*alert*sin(a))
        blink = rig.pose.bones["blink"]
        blink.scale.z = .055 if nap else 1
        blink.keyframe_insert("scale", frame=frame)
        pose("tail", -.81*nap-.24*alert, .08*sin(a), -nap*1.77+(.13+.51*greet)*sin(2*a))
        pose("tail-tip", -1.02*nap, .18*sin(a), -.98*nap+.13*sin(2*a))
        for s, side in pets.SIDES:
            pose("ear-"+side, -.25*nap+.24*max(0,sin(a+s))**10, .12*alert*s)
        for joint,_ in fox.legs:
            bend = -1 if joint.startswith("front") else 1
            pose(joint, bend*nap*1.16 - greet*.4)
            pose("knee-"+joint, -2.15*bend*nap)
            pose("paw-"+joint, bend*nap)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 30
fox = Maple("fox")
pets.mammal(fox)
rig = fox.build_rig()
mesh = fox.finish(rig, pets.make_material())
for clip, frames in {"idle":120, "walk":15, "run":9}.items():
    pets.animate(fox, rig, clip, frames)
for clip, frames in {"sleep":96, "sniff":56, "happy":28, "alert":40}.items():
    behavior(rig, clip, frames)
rig.animation_data.action = bpy.data.actions["idle"]
bpy.context.scene.frame_set(0)
pets.export(HERE / "maple.glb", [rig, mesh], True)
