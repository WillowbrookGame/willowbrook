"""Build the loading-screen walker, the packed Blender source and both activity rigs.

blender --background --factory-startup --python-exit-code 1 --python game/avatars/trail/source/build_walker.py
"""
from math import cos, sin, tau, radians, copysign
from pathlib import Path

import bpy
from mathutils import Vector, Quaternion

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[2]
LAND = HERE.parent / "trail-walker.glb"
# Keep standalone prototype exports separate from the stock guard and NPC sources.
SKATE = HERE / "prototype-skate.glb"
DIVE = HERE / "prototype-dive.glb"

# Coordinates below are in millimetres, in Blender's Z-up, -Y-facing bind pose.
# A single point-sampled swatch per face keeps the graphics crisp at any distance.
COLORS = {
    "skin": "ffbd8d", "ear": "e98058", "cheek": "ff8e75", "freckle": "bc593a",
    "eye": "2e1b27", "smile": "702e27", "light": "fffef3", "brow": "602b1b",
    "chestnut": "833f25", "lock": "9f522f", "cocoa": "602920",
    "ivory": "f9e3be", "sand": "ebc18c", "straw": "d79b5b", "linen": "fff2dc",
    "tomato": "ea532c", "coral": "ff723b", "brick": "b72a20", "cuff": "d93d23",
    "denim": "346eab", "blue": "559bd1",
    "leather": "8e4020", "tan": "bd6221", "amber": "ed9d20", "honey": "ffc632",
    "gold": "ffdb62", "lemon": "ffeaaa", "pine": "166260", "leaf": "29a875",
    "gum": "c68658", "sole": "ffe6bf", "canvas": "fff8e8",
}


def make_material():
    image = bpy.data.images.new("Trail swatches", width=64, height=64, alpha=False)

    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4

    palette = [(*map(linear, bytes.fromhex(color)), 1) for color in COLORS.values()]
    image.pixels[:] = [c for y in range(64) for x in range(64)
                       for c in palette[((y // 8) * 8 + x // 8) % len(palette)]]
    image.pack()
    material = bpy.data.materials.new("Willowbrook • Trail")
    nodes = material.node_tree.nodes
    swatch = nodes.new("ShaderNodeTexImage")
    swatch.image = image
    swatch.interpolation = "Closest"
    swatch.location = (-420, 260)
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .86
    material.node_tree.links.new(swatch.outputs["Color"], shader.inputs["Base Color"])
    return material


def signed_power(v, p):
    return copysign(abs(v) ** p, v)


class Part:
    """One editable, skinned object. Loft rings can have different bone weights."""
    def __init__(self, name, joint):
        self.name, self.joint = name, joint
        self.verts, self.faces, self.colors, self.weights = [], [], [], []

    def loft(self, rows, colors, weights=None, caps=(True, True)):
        n = len(rows[0])
        base = len(self.verts)
        for row, points in enumerate(rows):
            self.verts.extend(Vector(point) * .001 for point in points)
            weight = weights[row] if weights else self.joint
            self.weights.extend([weight] * n)
        if isinstance(colors, str):
            colors = [colors] * (len(rows) - 1)
        if caps[0]:
            self.faces.append(tuple(reversed(range(base, base+n))))
            self.colors.append(colors[0])
        for color in colors:
            for i in range(n):
                a, b = base + i, base + (i+1) % n
                self.faces.append((a, b, b+n, a+n))
                self.colors.append(color)
            base += n
        if caps[1]:
            self.faces.append(tuple(range(base, base+n)))
            self.colors.append(colors[-1])

    def rings(self, sections, colors, n=10, p=1, weights=None, transform=None, caps=(True, True)):
        # Each section is (height, radius x, radius y, [center x, center y]).
        rows = []
        for z, rx, ry, *center in sections:
            x, y = center or (0, 0)
            row = []
            for i in range(n):
                a = tau * (i + .5) / n
                point = (x + rx * signed_power(sin(a), p), y - ry * signed_power(cos(a), p), z)
                row.append(transform(*point) if transform else point)
            rows.append(row)
        self.loft(rows, colors, weights, caps)

    def oval(self, center, radii, color, n=8, tilt=0):
        x, y, z = center
        w, d, h = radii
        self.rings([(i*h, f*w, f*d) for i, f in [(-.94,.47), (0,1), (.94,.47)]],
                   color, n, transform=lambda a,b,c: (x+a+c*tilt, y+b, z+c))

    def spot(self, center, width, height, color, n=8, slope=0):
        x,y,z = center
        base = len(self.verts)
        for i in range(n):
            a = tau*i/n
            dx = sin(a)*width
            self.verts.append(Vector((x+dx,y+slope*dx,z-cos(a)*height))*.001)
            self.weights.append(self.joint)
        self.faces.append(tuple(range(base,base+n)))
        self.colors.append(color)

    def panel(self, outline, y, thickness, color):
        # The outline lies in the XZ plane. Omit the hidden face against the garment.
        area = sum(a*d-b*c for (a,b),(c,d) in zip(outline, outline[1:]+outline[:1]))
        if area > 0:
            outline = outline[::-1]
        self.loft([[(x, depth, z) for x,z in outline] for depth in (y,y+thickness)], color,
                  caps=(y<0, y>0))

    def finish(self, rig, material):
        data = bpy.data.meshes.new(self.name)
        data.from_pydata(self.verts, [], self.faces)
        data.update()
        obj = bpy.data.objects.new(self.name, data)
        bpy.context.collection.objects.link(obj)
        data.materials.append(material)
        uv = data.uv_layers.new()
        for face, color in zip(data.polygons, self.colors, strict=True):
            if self.name.startswith("Face") and color == "skin":
                face.use_smooth = True
            index = list(COLORS).index(color)
            for loop in face.loop_indices:
                uv.data[loop].uv = ((index % 8 + .5)/8, (index // 8 + .5)/8)
        groups = {}
        for i, weights in enumerate(self.weights):
            if isinstance(weights, str):
                weights = {weights: 1.0}
            assert abs(sum(weights.values()) - 1) < .00001 and len(weights) <= 4
            for name, weight in weights.items():
                assert name in rig.data.bones
                if name not in groups:
                    groups[name] = obj.vertex_groups.new(name=name)
                groups[name].add([i], weight, "REPLACE")
        obj.parent = rig
        obj.modifiers.new("Walker", "ARMATURE").object = rig
        return obj


def head(split=False):
    h = Part("Face and hair", "head")
    # A broad flat cheek plane for the small graphic eyes and smile.
    h.rings([(355,54,69,0,-9), (371,99,110,0,-6), (398,132,136,0,-4),
             (457,138,139,0,-2), (513,130,131)], "skin", 12, .68, caps=(True,False))
    for s in (-1,1):
        h.oval((s*133,-3,426), (25,22,28), "skin", 7)
        h.spot((s*144,-22,426),10,14,"ear",7,s*.35)
        # Dark oval eyes, a warm brow, sunny cheek and two freckles.
        h.spot((s*55,-140,447),13,19,"eye",12,s*.18)
        h.spot((s*55-3,-142,454),4.6,5,"light",8,s*.18)
        h.panel([(s*x,z) for x,z in [(39,478),(49,484),(64,483),(69,477),
                 (55,479),(43,476)]], -139, 9, "brow")
        h.spot((s*81,-125,422),17,9,"cheek",10,s*.43)
        for x,y,z in [(77,-129,424), (87,-125,420)]:
            h.spot((s*x,y,z),2.5,2.5,"freckle",6,s*.43)
    h.panel([(-21,414),(-13,409),(0,407),(13,409),(21,415),(19,408),(10,402),
             (0,400),(-11,402),(-19,408)], -140, 6, "smile")
    if split:
        face = h
        h = Part("Hair00", "head")
    # The lobed back follows the hat; the front is cut back above the brows.
    rows = []
    for ring in range(3):
        row = []
        for i in range(16):
            a = tau*i/16
            bottom = (510,506,493,459,446,392,380,392,373,389,380,398,446,451,499,506)[i]
            r = [.96,1.015,.89][ring]
            row.append((r*149*signed_power(sin(a),.78), 6-r*156*signed_power(cos(a),.78),
                        [bottom,(bottom+542)/2,542][ring]))
        rows.append(row)
    # Close the open hairline with a recessed inner ring, not a flat cap across the eyes.
    h.loft([[(x*.79,y*.79,z+14) for x,y,z in rows[0]], *rows], ["cocoa","chestnut","lock"],caps=(False,False))
    h.panel([(-103,509),(-74,518),(57,521),(29,509),(-15,488),(-10,501),
             (-60,493),(-47,506),(-99,499)], -151, 32, "chestnut")
    h.panel([(-68,514),(22,519),(-12,502),(-2,510),(-55,505)], -153, 6, "lock")
    for s in (-1,1):
        h.oval((s*119,-88,486),(22,25,39),"chestnut",6,s*.22)
        h.oval((s*129,57,416),(20,35,35),"lock",6,s*.22)
    return (face, h) if split else h


def hat():
    h = Part("Sun hat", "head")
    # The brim dips gently on either side. Keep the front high enough for the eyes.
    h.rings([(516,153,160), (504,193,196), (511,196,198), (517,191,193),
             (539,164,166), (547,162,164), (557,160,162), (609,134,135),
             (630,97,97)],
            ["sand","straw","ivory","linen","sand","tomato","ivory","linen"],
            12, transform=lambda x,y,z: (x,y+3,z+max(0,540-z)*(-y/640)))
    # Willow sprig tucked into the band.
    h.panel([(-14,551),(-37,562),(-46,582),(-25,579),(-14,566)], -158, 20, "pine")
    h.panel([(-13,551),(-8,575),(14,589),(13,569)], -159, 21, "leaf")
    h.oval((-15,-161,554),(9,5,9),"gold",7)
    return h


def jacket():
    t = Part("Windbreaker", "torso")
    t.rings([(174,104,79,0,12),(181,112,83,0,12),(197,113,84,0,12),
             (208,118,87,0,12),(282,106,77,0,13),(314,95,70,0,14),
             (330,73,58,0,12)], ["brick","cuff","coral","tomato","tomato","coral"], 10,.73)
    t.rings([(319,48,46),(369,46,43)],"skin",8,caps=(False,False))
    t.rings([(307,83,70,0,12),(327,102,87,0,20),(349,82,73,0,24),
             (344,48,46,0,12)],["brick","coral","cuff"],10,.8)
    t.panel([(-37,330),(37,330),(0,286)],-70,32,"linen")
    t.panel([(-3,296),(3,296),(3,180),(-3,180)],-76,18,"brick")
    t.panel([(-2,295),(2,295),(2,181),(-2,181)],-77,5,"sand")
    t.spot((0,-80,286),7,9,"gold",8)
    for s in (-1,1):
        t.panel([(s*x,z) for x,z in [(37,234),(75,210),(71,203),(34,226)]], -73,17,"cuff")
    return t


def pack():
    b = Part("Daypack", "torso")
    for s in (-1,1):
        strap = [(88,193,61),(86,231,77),(78,289,72),(76,324,47),
                 (76,332,-10),(76,314,-54),(74,273,-64),(82,227,-61),(91,205,-47),(97,202,-9)]
        b.loft([[(x*s+i*13,y+j*5,z) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
                for x,z,y in strap[:4]], "tan")
        b.loft([[(x*s+i*13,y+j*6,z) for i,j in [(-1,1),(1,1),(1,-1),(-1,-1)]]
                for x,z,y in strap[3:]], ["honey","honey","amber","amber","tan","tan"])
        b.panel([(s*60,260),(s*89,260),(s*90,248),(s*61,248)],-73,14,"leather")
        b.panel([(s*65,257),(s*85,257),(s*85,252),(s*65,252)],-75,5,"lemon")
    def bag(rows, colors):
        # A rounded rectangle, lofted from the wearer's back toward the camera.
        b.rings(rows, colors, 10,.54,transform=lambda x,z,y: (x,y,252-z),caps=(False,True))
    bag([(76,84,81),(123,94,89),(151,89,85),(158,81,76)],["amber","honey","gold"])
    bag([(157,73,37,0,33),(180,72,36,0,33),(187,65,30,0,33)],["amber","honey"])
    b.panel([(-66,243),(66,243),(63,251),(-63,251)],183,5,"tan")
    b.panel([(-51,248),(-41,248),(-41,229),(-51,227)],187,6,"lemon")
    b.panel([(-26,297),(0,317),(26,297),(0,276)],156,5,"tan")
    b.panel([(-19,297),(0,312),(19,297),(0,282)],160,4,"lemon")
    b.panel([(-9,290),(-8,300),(9,305),(6,293)],164,3,"leaf")
    return b


def shorts():
    waist = Part("Shorts", "torso")
    waist.rings([(141,88,62,0,22),(164,117,75,0,22),(189,106,70,0,22)],
                "denim", 8,.72, caps=(True,False))
    return waist


def legs(split=False):
    part = Part("Legs and sneakers", None)
    lower = part
    shoes = Part("Shoes0", None) if split else part
    for side,s in (("left",1), ("right",-1)):
        part = lower
        hip, knee, ankle = [name+"-"+side for name in ("leg","knee","ankle")]
        part.joint = hip
        part.rings([(128,55,60,71*s,21),(140,59,63,71*s,21),(181,56,66,65*s,23)],
                   ["blue","denim"],8,.78)
        part.rings([(47,31,32,83*s,29),(81,35,36,80*s,29),(105,38,40,78*s,25),
                    (144,41,42,75*s,23)],"skin",8,
                   weights=[knee,knee,{knee:.5,hip:.5},hip],caps=(False,False))
        part.joint = knee
        part.rings([(41,36,37,83*s,29),(70,37,38,82*s,29),(75,38,38,82*s,29),
                    (82,38,39,82*s,29)], ["canvas","tomato","canvas"],8,caps=(False,True))
        part = shoes
        part.joint = ankle
        part.rings([(0,51,74,83*s,1),(6,56,79,83*s,1),(17,57,80,83*s,1),
                    (37,51,73,83*s,2),(54,43,45,83*s,26),
                    (59,42,42,83*s,28)],["gum","sole","canvas","canvas","blue"],8,.68)
        for y in (-58,-40):
            z = 39+(y+63)*.34
            x = s*83
            part.loft([[(x-23,y-4,z+d-1),(x+23,y-4,z+d-1),
                        (x+23,y+4,z+d+1),(x-23,y+4,z+d+1)] for d in (-6,1)],"sand",caps=(False,True))
        part.panel([(83*s-21,25),(83*s+21,25),(83*s+17,41),(83*s-17,41)],73,8,"tomato")
    return (lower, shoes) if split else part


def arms(rig, skate=False):
    part = Part("Sleeves and hands", None)
    for side,s in (("left",1),("right",-1)):
        upper, lower, hand = [name+"-"+side for name in ("arm","elbow","wrist")]
        e, w = [abs(rig.data.bones[name].head_local.x)*1000 for name in (lower,hand)]
        if skate:
            e, w = 140, 251
        part.rings([(68,27,31),(95,45,46),(120,48,47),(e-24,41,41),(e,40,40),
                    (e+24,40,39),(w-24,38,37),(w-10,34,34)],
                   ["tomato","coral","tomato","tomato","tomato","tomato","cuff"],8,
                   weights=[upper,upper,upper,upper,{upper:.5,lower:.5},lower,lower,lower],
                   transform=lambda y,z,x: (s*x,17+s*y,288+z))
        part.rings([(w-19,26,27),(w,30,30),(w+22,32,32),(w+40,20,20)],
                   "skin",7,weights=[lower,{lower:.5,hand:.5},hand,hand],caps=(False,True),
                   transform=lambda y,z,x: (s*x,17+s*y,288+z))
        part.joint = hand
        part.oval((s*(w+9),-11,299),(18,14,15),"skin",5)
    return part


def load_rig():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    # All of the source clips, including the 5/12 s gestures, land on whole frames.
    scene.render.fps = 60
    bpy.ops.import_scene.gltf(filepath=str(GAME / "avatars/models/character-male-c.glb"),
                              bone_heuristic="BLENDER")
    rig, = [o for o in scene.objects if o.type == "ARMATURE"]
    for obj in list(scene.objects):
        if obj != rig:
            bpy.data.objects.remove(obj, do_unlink=True)
    rig.name = "TrailWalker"
    rig.data.name = "Walker"
    rig.data.display_type = "STICK"
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones
    for side,s in (("left",1),("right",-1)):
        leg = bones["leg-"+side]
        knee = bones.new("knee-"+side)
        knee.head = leg.head + Vector((0,0,-.0712))
        knee.tail = leg.head + Vector((0,0,-.132))
        knee.parent = leg
        ankle = bones.new("ankle-"+side)
        ankle.head = leg.head + Vector((0,0,-.1302))
        ankle.tail = leg.head + Vector((0,-.101,-.1382))
        ankle.parent = knee
        arm = bones["arm-"+side]
        elbow = bones.new("elbow-"+side)
        elbow.head = arm.head + Vector((s*.093,0,0))
        elbow.tail = arm.head + Vector((s*.168,0,0))
        elbow.parent = arm
        wrist = bones.new("wrist-"+side)
        wrist.head = elbow.tail
        wrist.tail = arm.head + Vector((s*.201,0,0))
        wrist.parent = elbow
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def skate_reach(rig):
    # The skate IK targets assume longer arms for the two board grabs and invert.
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones
    for side,s in (("left",1),("right",-1)):
        arm, elbow, wrist = [bones[name+"-"+side] for name in ("arm","elbow","wrist")]
        elbow.head = arm.head + Vector((s*.140,0,0))
        elbow.tail = arm.head + Vector((s*.251,0,0))
        wrist.head = elbow.tail
        wrist.tail = arm.head + Vector((s*.284,0,0))
    bpy.ops.object.mode_set(mode="OBJECT")


def animate_gait(rig, end, running):
    # One foot, starting on the heel. Angles in degrees are thigh
    # pitch, knee flexion and shoe pitch relative to the pavement (toe down +).
    walk = [
        (-38,10,-13), (-36,16,-5), (-30,20,0), (-23,18,0), (-15,14,0),
        (-6,10,0), (3,6,0), (11,5,0), (17,7,1), (20,18,4),
        (19,33,7.3), (14,51,12), (4,68,14), (-12,77,12), (-26,76,7),
        (-38,67,3), (-45,52,-3), (-48,36,-7), (-47,20,-12), (-42,10,-15),
    ]
    sprint = [
        (-38,14,-14), (-37,29,-6), (-36,50,-1), (-29,63,0), (-13,59,2),
        (4,51,9), (16,44,17), (22,45,23), (23,53,27), (20,65,31),
        (15,76,34), (8,87,36), (0,95,36), (-10,101,34), (-20,105,31),
        (-30,107,27), (-40,107,23), (-49,105,17), (-56,101,12), (-62,95,7),
        (-66,86,2), (-68,76,-3), (-69,66,-7), (-68,55,-10), (-66,44,-13),
        (-63,34,-15), (-58,25,-17), (-52,17,-18), (-46,12,-18), (-41,10,-17),
    ]
    # Walking covers 18 mm per 30 Hz sample, running 32 mm per 60 Hz sample
    # while planted. Keep these in sync with ground_motion.gd.
    steps, planted, distance = (sprint, 6, .032) if running else (walk, 10, .018)
    bones = rig.pose.bones
    half = len(steps)//2
    inward = radians(7)

    def pitch(a):
        return Quaternion((1,0,0), radians(a))

    def roll(a):
        return Quaternion((0,0,1), radians(a))

    def pose(name, rotation, offset=None):
        bone = bones[name]
        bone.rotation_quaternion = rotation
        bone.keyframe_insert("rotation_quaternion", frame=frame, group=name)
        if offset is not None:
            bone.location = offset
            bone.keyframe_insert("location", frame=frame, group=name)

    # Both feet have the same rest orientation. Remove the inward tilt of the
    # legs at the ankles so the soles still land squarely.
    rest = rig.data.bones
    foot_axes = (rest["leg-left"].matrix_local.inverted() @ rest["ankle-left"].matrix_local).to_quaternion()
    def ground_pose(sample):
        # Roll around the heel at landing and the toe at push-off. Solve the
        # hip offset so that the contact point recedes at constant speed.
        thigh, knee, shoe = map(radians, steps[sample])
        pivot = .098 if shoe > 0 else -.042
        sole = .04605*cos(shoe) + pivot*sin(shoe)
        reach = .0712*cos(thigh) + .059*cos(thigh+knee)
        travel = (planted*.5 - sample)*distance
        shift = travel + .0712*sin(thigh) + .059*sin(thigh+knee)
        shift += .04605*sin(shoe) + pivot*(1-cos(shoe))
        return reach*cos(inward)+sole, shift

    landing, front = ground_pose(0)
    takeoff, back = ground_pose(planted)
    for i in range(len(steps)+1):
        frame = round(end*i/len(steps))
        phase = tau*i/len(steps)
        weight = sin(phase)
        tick = i % half
        if tick <= planted:
            height, _ = ground_pose(tick)
        else:
            # Short flight between steps at running speed.
            t = (tick-planted)/(half-planted)
            height = takeoff*(1-t) + landing*t + .092*t*(1-t)
        sway = (.004 if running else .0065)*weight
        pose("root", Quaternion(), (sway, height-.17625, 0))

        # The shoulders lead the opposite leg. Let the head ride quietly above them.
        twist = phase + .91 if running else phase-.12
        yaw = Quaternion((0,1,0), radians((9 if running else 6)*cos(twist)))
        torso = yaw @ roll(-1.4*weight) @ pitch((10 if running else 3) + .8*sin(2*phase))
        pose("torso", torso)
        pose("head", torso.inverted() @ pitch(.9*sin(2*phase-.45)) @ roll(-.65*weight))
        for side,s in (("left",1),("right",-1)):
            sample = (i + (0 if s == 1 else half)) % len(steps)
            hip, knee, shoe = steps[sample]
            lean = Quaternion((0,0,1), -s*inward)
            if sample <= planted:
                _, shift = ground_pose(sample)
            else:
                t = (sample-planted)/(len(steps)-planted)
                shift = back + (front-back)*t*t*(3-2*t)
            reach = .0712*cos(radians(hip)) + .059*cos(radians(hip+knee))
            offset = s*(reach*sin(inward)-.019)-sway
            pose("leg-"+side, lean @ pitch(hip), (offset, 0, shift))
            pose("knee-"+side, pitch(knee))
            level = pitch(-hip-knee) @ lean.inverted() @ pitch(shoe)
            pose("ankle-"+side, foot_axes.inverted() @ level @ foot_axes)

            swing = s*cos(twist-.06)
            bend = (48 if running else 18) - 9*s*cos(twist-.32)
            angle = 17+33*swing if running else 6+23*swing
            pose("arm-"+side, pitch(angle) @ roll(-s*(67+1.5*swing)))
            pose("elbow-"+side, roll(-s*bend))
            pose("wrist-"+side, roll(s*(4-4*s*cos(twist-.53))))


def animate(rig):
    # Retain the original action library. Key the new hinges in pose-bone space.
    anim = rig.animation_data
    for track in list(anim.nla_tracks):
        anim.nla_tracks.remove(track)
    for action in list(bpy.data.actions):
        action.use_fake_user = True
        anim.action = action
        end = round(action.frame_range[1])
        name = action.name
        if name == "static":
            continue
        bag = action.layers[0].strips[0].channelbags[0]
        if name in ("walk", "sprint"):
            for fc in list(bag.fcurves):
                bag.fcurves.remove(fc)
            animate_gait(rig, end, name == "sprint")
            continue
        relax = name in ("idle","sit","emote-yes","emote-no")
        for fc in list(bag.fcurves):
            replace_arms = (relax or name == "crouch") and '["arm-' in fc.data_path
            replace_legs = name == "crouch" and ('["leg-' in fc.data_path or fc.data_path.endswith(".location"))
            if replace_arms or replace_legs:
                bag.fcurves.remove(fc)

        def key(joint, q):
            bone = rig.pose.bones[joint]
            bone.rotation_quaternion = q
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=joint)

        step = 2 if name in ("jump","fall") else max(1,end//4)
        for frame in sorted(set(range(0,end,step)) | {end}):
            phase = tau*frame/end
            if name == "crouch":
                root = rig.pose.bones["root"]
                root.location = (0, .1302*cos(radians(50))-.1302, 0)
                root.keyframe_insert("location", frame=frame, group="root")
            for side,s in (("left",1),("right",-1)):
                bend, wrist, flex, toe = 0,0,0,0
                if relax:
                    angle = 66+2*cos(phase)
                    swing = 5
                    if name == "sit":
                        swing, angle = -46, 66
                    key("arm-"+side, Quaternion((1,0,0),radians(swing)) @
                        Quaternion((0,0,1),radians(-s*angle)))
                    bend = 12+2*sin(phase)
                    if name == "sit":
                        bend = 12
                    wrist = -bend*.26
                if name in ("jump","fall"):
                    flex = (30+12*s if name == "jump" else 15) + 6*cos(phase)
                    toe, bend, wrist = -flex*.5, 16+6*sin(phase), -7
                elif name == "sit":
                    flex, toe = 72, 3
                elif name == "drive":
                    flex, toe, bend = 36, 12, 12
                elif name == "crouch":
                    key("leg-"+side, Quaternion((1,0,0),radians(-50)))
                    key("arm-"+side, Quaternion((1,0,0),radians(-42)) @
                        Quaternion((0,0,1),radians(-s*64)))
                    flex, toe, bend = 100, -50, 28
                elif name.startswith("wheelchair-"):
                    flex, toe, bend = 42, 7, 12
                key("elbow-"+side, Quaternion((0,0,1), radians(-s*bend)))
                key("wrist-"+side, Quaternion((0,0,1), radians(-s*wrist)))
                key("knee-"+side, Quaternion((1,0,0),radians(flex)))
                key("ankle-"+side, Quaternion((1,0,0),radians(toe)))
    anim.action = bpy.data.actions["idle"]
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.scene.frame_start = 0
    bpy.context.scene.frame_end = 80
    bpy.context.scene.frame_set(0)


def export(path, objects, motion=False):
    # Join just the export copies. The Blender master keeps separately editable parts.
    rig, *parts = objects
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        copy = obj.copy()
        copy.data = obj.data.copy()
        bpy.context.collection.objects.link(copy)
        copy.select_set(True)
    bpy.context.view_layer.objects.active = copy
    bpy.ops.object.join()
    copy.name = "Walker-mesh"
    copy.data.name = "Walker"
    rig.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
        export_animations=motion, export_animation_mode="ACTIONS", export_rest_position_armature=True,
        export_force_sampling=False, export_optimize_animation_size=True, export_yup=True)
    if "FINISHED" not in result:
        raise RuntimeError(f"Failed to export {path}")
    bpy.data.objects.remove(copy, do_unlink=True)
    bpy.context.view_layer.objects.active = rig


def build():
    rig = load_rig()
    material = make_material()
    common = [part.finish(rig,material) for part in (head(),hat(),jacket(),shorts(),legs())]
    backpack = pack().finish(rig,material)
    sleeves = arms(rig).finish(rig,material)
    animate(rig)
    full = [rig,*common,sleeves,backpack]
    print("Walker triangles:",sum(len(o.data.loop_triangles) for o in full if o.type=="MESH"))
    export(LAND, full, True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.preferences.filepaths.file_preview_type = "NONE"
    # Open the master framed on the textured idle pose.
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active
            view.shading.color_type = "TEXTURE"
            view.overlay.show_overlays = False
            view.region_3d.view_distance = 1.24
            view.region_3d.view_location = (0,0,.32)
            view.region_3d.view_rotation = Vector((.36,1,-.18)).to_track_quat("-Z","Y")
    bpy.data.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "trail-walker.blend"), compress=True)
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    export(DIVE, [rig,*common,sleeves])
    skate_reach(rig)
    export(SKATE, [rig,*common,arms(rig).finish(rig,material),backpack])


if __name__ == "__main__":
    build()
