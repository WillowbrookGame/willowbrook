"""Author four low-poly canvas parasols (Blender 5). Run blender -b --python build_umbrellas.py."""
from collections import defaultdict
from math import cos, sin, pi
from pathlib import Path

import bpy
from mathutils import Vector

OUT=Path(__file__).resolve().parent
PALETTES={
    "dune":((.86,.51,.12),(.68,.37,.104)),
    "coral":((.86,.198,.139),(.66,.136,.106)),
    "lagoon":((.041,.49,.438),(.030,.348,.323)),
    "ocean":((.079,.337,.669),(.055,.223,.48)),
}
PANELS=10
DETAIL=4
N=PANELS*DETAIL

def make_material(name,color):
    mat=bpy.data.materials.new(name)
    mat.diffuse_color=(*color,1)
    mat.use_backface_culling=False
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*color,1)
    shader.inputs['Roughness'].default_value=.81
    return mat

def build(name, palette):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    palette=dict(cream=(.93,.831,.612), cream_edge=(.744,.636,.44), stripe=palette[0], binding=palette[1],
                 cedar=(.44,.219,.098), maple=(.62,.363,.168), alloy=(.175,.233,.245), stone=(.52,.438,.336))
    materials={k:make_material(k,v) for k,v in palette.items()}
    parts=defaultdict(lambda: ([],[],[]))
    def mesh(group, points, polygons, material):
        vs,fs,ms=parts[group]
        start=len(vs)
        vs.extend((x,-z,y) for x,y,z in points)
        fs.extend(tuple(start+i for i in f) for f in polygons)
        ms.extend(material for _ in polygons)

    def cyl(group, a, b, r1, r2, material, sides=8, caps=True):
        a,b=Vector(a),Vector(b)
        direction=(b-a).normalized()
        side=direction.cross(Vector((1,0,0)))
        if side.length<.1:
            side=direction.cross(Vector((0,0,1)))
        side=side.normalized()
        up=direction.cross(side)
        pts=[p+(side*cos(i*2*pi/sides)+up*sin(i*2*pi/sides))*r for p,r in [(a,r1),(b,r2)] for i in range(sides)]
        fs=[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
        if caps:
            fs.extend([tuple(reversed(range(sides))),tuple(range(sides,2*sides))])
        mesh(group,pts,fs,material)

    def cloth(i,r,y,crown=0,scallop=0):
        phase=i*2*pi/N
        corner=cos(phase*PANELS)
        return (r*cos(phase)*(1-.012*(1-corner)),y+corner*crown-scallop*(1-corner)*.5,r*sin(phase)*(1-.012*(1-corner)))

    # Five radii form a soft dome rather than a hard cone. Ribs hold up the
    # panel borders; the small curved flounces are sewn into the lower rim.
    rings=[(.062,3.245,0),(.53,3.214,.015),(1.17,3.061,.030),(1.79,2.807,.037),(2.20,2.574,.038)]
    shell=[ [cloth(i,r,y,c) for i in range(N)] for r,y,c in rings]
    for j in range(len(shell)-1):
        for i in range(N):
            k=(i+1)%N
            material='cream' if i//DETAIL%2==0 else 'stripe'
            points=[shell[j][i],shell[j][k],shell[j+1][k],shell[j+1][i]]
            mesh("Canvas",points,[(0,1,2,3)],material)
    for i in range(N):
        j=(i+1)%N
        main='cream' if i//DETAIL%2==0 else 'stripe'
        edge='cream_edge' if main=='cream' else 'binding'
        a,b=shell[-1][i],shell[-1][j]
        c,d=cloth(j,2.221,2.458,.029,.084),cloth(i,2.221,2.458,.029,.084)
        e,f=cloth(j,2.222,2.426,.029,.084),cloth(i,2.222,2.426,.029,.084)
        mesh("ScallopedHem",[a,b,c,d,e,f],[(0,1,2,3)],main)
        mesh("ScallopedHem",[a,b,c,d,e,f],[(3,2,4,5)],edge)

    # Timber mast, a sandstone anchor, and slender exposed canopy ribs.
    for y0,y1,r0,r1,m in [
        (.009,.068,.288,.300,'stone'),(.068,.161,.300,.245,'stone'),(.161,.204,.245,.132,'stone'),
        (.193,.284,.073,.067,'alloy'),(.284,3.245,.058,.047,'cedar'),(1.86,1.94,.064,.064,'alloy'),
        (2.61,2.68,.082,.067,'alloy'),(2.982,3.040,.066,.064,'maple'),(3.245,3.314,.105,.064,'maple'),
        (3.314,3.355,.063,.025,'maple')]:
        cyl("StandAndRibs",(0,y0,0),(0,y1,0),r0,r1,m,10)
    for i in range(0,N,DETAIL):
        row=[tuple(p-v if x==1 else p for x,p in enumerate(ring[i])) for v,ring in zip([.05,.044,.042,.041,.041],shell)]
        for a,b in zip(row,row[1:]):
            cyl("StandAndRibs",a,b,.017,.017,'maple',4,caps=False)
        cyl("StandAndRibs",(0,2.66,0),row[2],.017,.014,'alloy',4,caps=False)

    for group,(vs,fs,ms) in parts.items():
        model=bpy.data.meshes.new(group)
        model.from_pydata(vs,[],fs)
        model.update()
        obj=bpy.data.objects.new(group,model)
        bpy.context.collection.objects.link(obj)
        slots={}
        for k in dict.fromkeys(ms):
            slots[k]=len(model.materials)
            model.materials.append(materials[k])
        for poly,material in zip(model.polygons,ms):
            poly.material_index=slots[material]
    bpy.ops.export_scene.gltf(filepath=str(OUT/f"umbrella-{name}.glb"),export_format="GLB")

for name,palette in PALETTES.items():
    build(name,palette)
