"""Build original Village Green recycling and litter models with Blender."""
from math import cos, sin, tau, radians
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parent


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = m.diffuse_color
    p.inputs["Roughness"].default_value = .74
    return m


def mesh(name, verts, faces, materials, colors=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    o = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(o)
    for m in materials:
        data.materials.append(m)
    if colors:
        for index, m in enumerate(colors):
            data.polygons[index].material_index = m
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    return o


def ring(w, d, cut, z):
    return [(-w+cut,-d,z),(w-cut,-d,z),(w,-d+cut,z),(w,d-cut,z),
            (w-cut,d,z),(-w+cut,d,z),(-w,d-cut,z),(-w,-d+cut,z)]


def bin_mesh():
    start()
    teal = mat("Deep lake enamel", (.06,.29,.24))
    trim = mat("Jade lid and trim", (.13,.47,.35))
    dark = mat("Recess and foot", (.028,.075,.065))
    front = mat("Dark green badge", (.035,.19,.15))
    levels = [(.31,.245,.045,.018),(.335,.267,.05,.065),(.335,.267,.05,.105),
              (.352,.281,.055,.75),(.392,.315,.06,.775),(.391,.315,.06,.849),
              (.356,.286,.055,.905),(.228,.109,.038,.905),
              (.192,.082,.03,.867),(.192,.082,.03,.81)]
    verts = [p for args in levels for p in ring(*args)]
    faces = [(i*8+j,i*8+(j+1)%8,(i+1)*8+(j+1)%8,(i+1)*8+j)
             for i in range(len(levels)-1) for j in range(8)]
    faces += [tuple(reversed(range(8))),tuple(range(len(verts)-8,len(verts)))]
    mesh("Recycling bin", verts, faces, [teal,trim,dark], [c for c in [2,2,0,1,1,1,1,2,2] for _ in range(8)]+[2,2])
    verts = ring(.218,.012,.011,.45) + ring(.218,.012,.011,.61)
    verts = [(x,y-.284,z) for x,y,z in verts]
    faces = [(j,(j+1)%8,8+(j+1)%8,8+j) for j in range(8)]
    mesh("Enamel badge",verts,faces+[tuple(reversed(range(8))),tuple(range(8,16))],[front])
    export("park-recycling-bin")


def paper():
    start()
    ivory = mat("Blue snack-wrapper paper", (.025,.115,.27))
    crease = mat("Fold shadow", (.014,.045,.105))
    pale = mat("Paper highlights", (.06,.215,.39))
    ink = mat("Cream printed bars", (.78,.66,.38))
    vertices = [(-.31,-.09,.026),(-.21,-.24,.018),(.03,-.18,.034),(.25,-.11,.02),
                (.23,.065,.054),(.16,.19,.029),(-.08,.21,.02),(-.27,.095,.03),
                (-.126,.019,.112),(.075,-.033,.062),(.047,.106,.096)]
    vertices = [(x*1.23,y*1.23,z) for x,y,z in vertices]
    faces = [(0,1,8),(1,2,8),(2,9,8),(2,3,9),(3,4,9),(4,10,9),
             (4,5,10),(5,6,10),(6,7,8,10),(7,0,8),(8,9,10)]
    # Thin closed edges keep the wrinkled sheet visible from any camera angle.
    verts = vertices + [(x,y,z-.012) for x,y,z in vertices]
    n = len(vertices)
    mesh("Crumpled paper", verts, faces + [tuple(i+n for i in reversed(f)) for f in faces] +
         [(i,(i+1)%8,(i+1)%8+n,i+n) for i in range(8)],
         [ivory,crease,pale,ink],[0,1,0,2,1,0,2,0,1,2,2]+[0]*len(faces)+[1]*8)
    # Ink strokes hug one long facet.
    a,b,c = [Vector(vertices[i]) for i in (2,3,9)]
    lines=[]
    for left,right,y in ((.08,.64,.18),(.10,.55,.37),(.10,.36,.56)):
        lines.extend([a+(b-a)*x+(c-a)*v+Vector((0,0,.003)) for x,v in
                      [(left,y),(right,y),(right,y+.08),(left,y+.08)]])
    mesh("Printed strokes",lines,[(i,i+1,i+2,i+3) for i in (0,4,8)],[ink])
    ink.use_backface_culling = False
    export("park-crumpled-paper")


def cup():
    start()
    coral = mat("Terracotta paper cup", (.43,.065,.026))
    white = mat("Golden band and rim", (.64,.35,.105))
    dark = mat("Unlit cup interior", (.24,.081,.036))
    levels = [(.095,-.205),(.103,-.192),(.117,-.095),(.137,.052),(.155,.18),
              (.163,.19),(.163,.205),(.149,.215),(.139,.199),(.127,.135),(.09,-.166)]
    n = 12
    verts = [Vector((r*cos(tau*j/n),r*sin(tau*j/n),z)) for r,z in levels for j in range(n)]
    rot = Matrix.Rotation(radians(84),3,'X') @ Matrix.Rotation(radians(14),3,'Y')
    verts = [rot @ (v*1.16) for v in verts]
    lift = .009-min(v.z for v in verts)
    for v in verts:
        v.z += lift
    faces = [(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j)
             for i in range(len(levels)-1) for j in range(n)]
    faces += [tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))]
    mesh("Tipped cup with open rim",verts,faces,[coral,white,dark],
         [c for c in [1,0,1,0,1,1,1,1,2,2] for _ in range(n)]+[0,2])
    export("park-tipped-cup")


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB")


bin_mesh()
paper()
cup()
