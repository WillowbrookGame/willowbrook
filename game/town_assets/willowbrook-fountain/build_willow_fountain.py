"""Build the original Village Green fountain mesh. Run with Blender in background."""
import bpy
import bmesh
import sys
from math import cos, sin, pi, tau
from pathlib import Path
from mathutils import Vector

OUT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, color, metal=0, rough=.75):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = m.diffuse_color
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    return m

sand = material("Honey limestone", (.64,.46,.26))
cream = material("Buff stone coping", (.90,.74,.50))
shadow = material("Warm mortar", (.32,.23,.15))
stones = [material("Limestone %d" % i, c) for i,c in enumerate([
    (.72,.56,.37), (.67,.49,.32), (.79,.61,.42), (.74,.55,.38)])]
green = material("Willow patina", (.13,.31,.20), .18, .55)
leaf_lit = material("Willow gold green", (.38,.49,.16), .18,.48)
bronze = material("Aged bronze", (.40,.24,.10), .28,.53)
water = material("Aqua water ribbons", (.27,.76,.83), .08,.32)

def obj(name, verts, faces, mat):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    o = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    return o

def lathe(name, profile, mat, n=24):
    v = [(r*cos(tau*j/n),r*sin(tau*j/n),z) for r,z in profile for j in range(n)]
    f = [(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j)
         for i in range(len(profile)-1) for j in range(n)]
    obj(name,v,f,mat)

def masonry():
    for i in range(24):
        a,b = (i+.045)*tau/24,(i+.955)*tau/24
        pts = [(r*cos(k),r*sin(k),z) for z in (.115,.384)
               for r,k in ((1.29,a),(1.405,a),(1.405,b),(1.29,b))]
        obj("Cut limestone block",pts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],stones[i%4])

def tube(name, points, sizes, mat, n=7):
    v = []
    for i,p in enumerate(points):
        tang = (points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
        x = tang.cross(Vector((0,1,0))).normalized()
        y = tang.cross(x)
        for j in range(n):
            a=tau*j/n
            v.append(p+sizes[i]*(cos(a)*x+sin(a)*y))
    f=[(i*n+j,(i+1)*n+j,(i+1)*n+(j+1)%n,i*n+(j+1)%n)
       for i in range(len(points)-1) for j in range(n)]
    f += [tuple(range(n-1,-1,-1)),tuple((len(points)-1)*n+j for j in range(n))]
    obj(name,v,f,mat)

def leaf(angle, r, z, length, width, material, tilt, root_angle=None):
    outward=Vector((cos(angle),sin(angle),0))
    across=Vector((-sin(angle),cos(angle),0))
    a = angle if root_angle is None else root_angle
    root=Vector((r*cos(a),r*sin(a),z))
    direction=(outward*tilt+Vector((0,0,1))).normalized()
    tip=root+length*direction
    mid=root+length*.47*direction
    crest=mid+outward*.042
    v=[root,mid+across*width,tip,mid-across*width,crest,mid-outward*.029]
    obj("Folded willow leaf",v,[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(1,0,5),(2,1,5),(3,2,5),(0,3,5)],material)

lathe("Low stepped foot", [(0,.016),(1.46,.016),(1.51,.052),(1.51,.078),(1.46,.102),(0,.102)],sand)
lathe("Basin backing", [(0,.102),(1.39,.102),(1.39,.395),(1.26,.395),(1.23,.14),(0,.14)],shadow)
masonry()
lathe("Rounded coping",[(1.23,.39),(1.46,.39),(1.5,.43),(1.5,.48),(1.46,.51),(1.26,.51),(1.21,.467),(1.21,.418),(1.23,.39)],cream)
lathe("Pedestal",[(0,.20),(.35,.20),(.35,.38),(.30,.43),(.245,.49),(.17,.82),(.205,.91),(.24,.96),(0,.96)],sand,16)
lathe("Scalloped upper cup",[(0,.88),(.20,.88),(.29,.94),(.39,1.01),(.49,1.06),(.5,1.115),(.465,1.155),(.42,1.155),(.38,1.105),(.23,1.039),(0,1.039)],cream,18)
lathe("Bronze sculpture foot",[(0,1.035),(.195,1.035),(.195,1.093),(.136,1.123),(0,1.123)],bronze,12)

for i,(angle,height,span) in enumerate([(0.38,.94,.27),(2.55,.76,.36),(4.53,.68,.36)]):
    u=Vector((cos(angle),sin(angle),0))
    pts=[u*(.05+span*t*t)+Vector((0,0,1.10+height*t)) for t in [j/10 for j in range(11)]]
    tube("Willow stem",pts,[.032-.021*j/10 for j in range(11)],bronze)
    for t,offset in [(0.38,.65),(.55,-.78),(.72,.78),(.9,-.55)]:
        leaf(angle+offset,.05+span*t*t,1.10+height*t,.27,.082,green if offset>0 else leaf_lit,1.4,angle)
    leaf(angle,.05+span,1.10+height,.23,.068,leaf_lit,.65)

for angle in (.38, 2.47, 4.56):
    u=Vector((cos(angle),sin(angle),0))
    pts=[u*(.46+.45*t)+Vector((0,0,1.105-.737*t*t)) for t in [j/14 for j in range(15)]]
    tube("Spillway stream",pts,[.024-.010*j/14 for j in range(15)],water)

# Merge shape batches by material so this replacement is inexpensive in the browser build.
parts = [o for o in bpy.context.scene.objects if o.type=="MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
mesh=bpy.context.object
mesh.name="Willow Fountain"
# Keep source editable and avoid a large collection of runtime nodes.
if "--" in sys.argv:
    args = sys.argv[sys.argv.index("--") + 1:]
    if len(args) != 2 or args[0] != "--blend":
        raise SystemExit("Expected -- --blend /path/to/willow-fountain.blend")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[1]).resolve()))
bpy.ops.export_scene.gltf(filepath=str(OUT/"willow-fountain.glb"),export_format="GLB")
