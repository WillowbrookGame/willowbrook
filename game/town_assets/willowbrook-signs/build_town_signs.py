"""Build original Willowbrook Town sign art. Text is authored in Godot."""
from math import cos, sin, tau
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = Path(__file__).parent

CEDAR = (.27, .102, .041)
MAPLE = (.62, .32, .112)
BRASS = (.73, .43, .14)
PINE = (.034, .095, .061)
IVORY = (.98, .80, .40)

# Named, reusable profiles. Outside dimensions are approximately one unit.
PROFILES = {
    "civic": (CEDAR, MAPLE, PINE),
    "street": ((.065,.088,.09), (.45,.57,.32), (.032,.106,.072)),
    "address": (CEDAR, BRASS, (.045,.088,.075)),
    "notice": (CEDAR, MAPLE, (.111,.063,.04)),
    "marine": ((.045,.095,.11), (.23,.55,.55), (.024,.083,.108)),
    "arena": ((.15,.083,.038), (.74,.43,.12), (.101,.105,.049)),
    "stage": ((.097,.044,.13), (.75,.44,.16), (.135,.045,.172)),
    "wheels": ((.045,.075,.135), (.45,.65,.74), (.027,.10,.17)),
    "library": (CEDAR, BRASS, (.028,.10,.09)),
    "cafe": ((.30,.106,.052), (.75,.42,.23), (.19,.061,.042)),
    "store": ((.11,.073,.024), BRASS, (.13,.070,.023)),
    "bank": ((.117,.13,.085), (.72,.52,.23), (.037,.12,.07)),
    "vet": ((.05,.128,.10), (.36,.72,.59), (.029,.143,.112)),
    "salon": ((.18,.067,.097), (.77,.42,.57), (.219,.054,.115)),
    "arcade": ((.047,.030,.105), (.92,.41,.067), (.058,.036,.142)),
}


def outline(w, h, chop):
    cx, cy = chop
    return [(-w+cx,-h),(w-cx,-h),(w,-h+cy),(w,h-cy),
            (w-cx,h),(-w+cx,h),(-w,h-cy),(-w,-h+cy)]


def generate(name, colors):
    verts, faces, slots = [], [], []
    if name == "arcade":
        colors = (*colors, IVORY, (.25,.61,.72), (.82,.12,.25))
    else:
        colors = (*colors, IVORY)
    materials = []
    for i, rgb in enumerate(colors):
        material = bpy.data.materials.new(name + " " + str(i))
        material.diffuse_color = (*rgb, 1)
        material.use_nodes = True
        if name == "arcade" and i == 3:
            nodes = material.node_tree.nodes
            nodes.clear()
            glow = nodes.new("ShaderNodeEmission")
            glow.inputs["Color"].default_value = (*rgb, 1)
            output = nodes.new("ShaderNodeOutputMaterial")
            material.node_tree.links.new(glow.outputs[0], output.inputs["Surface"])
        else:
            bsdf = material.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value = (*rgb, 1)
            bsdf.inputs["Roughness"].default_value = .86
        materials.append(material)

    def surface(points, slot):
        start = len(verts)
        verts.extend((x,-depth,z) for x,z,depth in points)
        faces.append(tuple(range(start,len(verts))))
        slots.append(slot)

    has_reverse = name == "street"
    chop = (.035,.16) if name == "arcade" else (.023,.16)
    rings = [(outline(.50,.50,chop), -.40), (outline(.50,.50,chop), .02),
             (outline(.479,.434,chop), .50), (outline(.453,.365,chop), .50),
             (outline(.445,.346,chop), .33)]
    if has_reverse:
        rings = [(p,-d) for p,d in reversed(rings[1:])] + rings[1:]
        wall_colors = [0,1,0,0,0,1,0]
    else:
        wall_colors = [0,1,1,0]
    surface([(x,z,rings[0][1]) for x,z in reversed(rings[0][0])],2 if has_reverse else 0)
    for k, ((outer, back), (inner, front)) in enumerate(zip(rings,rings[1:])):
        for i in range(8):
            j = (i+1)%8
            surface([(*outer[i],back),(*outer[j],back),(*inner[j],front),(*inner[i],front)],
                    wall_colors[k])
    surface([(x,z,.33) for x,z in rings[-1][0]],2)

    def rect(x,z,w,h,depth,slot):
        surface([(x-w,z-h,depth),(x+w,z-h,depth),(x+w,z+h,depth),(x-w,z+h,depth)],slot)

    def stud(x,z,rx,ry,depth,slot):
        surface([(x+rx*cos(tau*i/8),z+ry*sin(tau*i/8),depth) for i in range(8)],slot)

    if name == "arcade":
        for x in (-.391,-.34,-.29,-.24,-.19,-.14,-.09,-.04,.01,.06,.11,.16,.21,.26,.31,.36,.411):
            for z in (-.415,.415):
                stud(x,z,.0059,.044,.53,3)
        # Joystick emblem above a pair of accent stripes, all geometry, no light nodes.
        rect(-.335,-.192,.075,.037,.38,4)
        rect(-.334,-.074,.014,.125,.40,4)
        stud(-.334,.113,.027,.122,.43,5)
        rect(.373,-.235,.044,.020,.39,4)
        rect(.373,.235,.044,.020,.39,4)
    elif name in ("civic","marine","notice","arena","stage","wheels"):
        for x in (-.430,.430):
            for z in (-.258,.258):
                stud(x,z,.010,.040,.38,3)
    elif name == "address":
        for x in (-.34,.34):
            stud(x,0,.038,.067,.38,3)

    mesh = bpy.data.meshes.new(name.capitalize() + " sign")
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    for material in materials:
        mesh.materials.append(material)
    for face, slot in zip(mesh.polygons,slots):
        face.material_index = slot
    obj = bpy.data.objects.new(name.capitalize() + " sign",mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name+".glb")), export_format="GLB",
                              use_selection=True, export_animations=False)
    bpy.data.objects.remove(obj,do_unlink=True)


for name, colors in PROFILES.items():
    generate(name,colors)
