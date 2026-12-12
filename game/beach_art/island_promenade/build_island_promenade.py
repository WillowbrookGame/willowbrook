"""Build the island promenade. Run with Blender 5+: blender -b -P this_file.py.

Coordinates below are Godot (x, height, z); meshes are baked into four sector
batches with one vertex palette and no collision, shadows, or new lights.
"""
import bpy
from math import sin, cos, tau, sqrt
from pathlib import Path
from random import Random

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
rng = Random(72901)
parts = {}
sector = 'Arrival'
wood = ['AB825D','B58763','BB8963','C09168','BF906D','C09370','C69A74']
edge = '704E38'
cream = 'F6E3A9'
teal = '3F8B84'
deep = '276575'
coral = 'C46B50'
iron = '354D50'
sand = 'DDBB88'
green = ['567B56','728F54','49684C','8A9B59']

def rgb(text, shade=1):
    def linear(x):
        x = int(x,16)/255
        return x/12.92 if x < .04045 else ((x+.055)/1.055)**2.4
    return tuple(min(1,linear(text[i:i+2])*shade) for i in (0,2,4))+(1,)

def mesh(v, f, color, shade=1):
    vs, fs, cs = parts.setdefault(sector, ([],[],[]))
    offset = len(vs)
    vs.extend([(x,-z,y) for x,y,z in v])
    fs.extend([tuple(offset+i for i in face) for face in f])
    cs.extend([rgb(color,shade)]*len(f))

def box(x,y,z,w,h,d,color,shade=1):
    a,b,c = w/2,h/2,d/2
    v = [(x+sx*a,y+sy*b,z+sz*c) for sy in (-1,1) for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    mesh(v,[(0,1,2,3),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)],color,shade)

def prism(points,y0,y1,color,shade=1):
    n=len(points)
    assert sum(points[i][0]*points[(i+1)%n][1]-points[(i+1)%n][0]*points[i][1] for i in range(n))>0
    v = [(x,y,z) for y in (y0,y1) for x,z in points]
    mesh(v,[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i+n,(i+1)%n+n,(i+1)%n,i) for i in range(n)],color,shade)

def post(x,z,y0,y1,r,color,top=1,n=8):
    v=[(x+cos(tau*i/n)*r*factor,y,z+sin(tau*i/n)*r*factor) for y,factor in ((y0,1),(y1,top)) for i in range(n)]
    mesh(v,[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i+n,(i+1)%n+n,(i+1)%n,i) for i in range(n)],color)

def planks(x0,x1,z0,z1,along_z):
    a,b = (z0,z1) if along_z else (x0,x1)
    count=round((b-a)/.42)
    step=(b-a)/count
    across=(x1-x0) if along_z else (z1-z0)
    center=(x0+x1)/2 if along_z else (z0+z1)/2
    if along_z:
        box(center,.008,(a+b)/2,across,.042,b-a,edge)
    else:
        box((a+b)/2,.008,center,b-a,.042,across,edge)
    for n in range(count):
        at=a+(n+.5)*step
        col=rng.choice(wood)
        if along_z:
            box(center,.012,at,across,.069,step-.017,col)
        else:
            box(at,.012,center,step-.017,.069,across,col)
        if n%3==1:
            # Hairline discontinuous grain, not an extra texture/material.
            u=rng.uniform(-across*.28,across*.28)
            ln=rng.uniform(.27,.76)
            if along_z: box(center+u,.0472,at+.055,ln,.002,.009,col,.85)
            else: box(at+.055,.0472,center+u,.009,.002,ln,col,.85)
    for sign in (-1,1):
        side=center+sign*(across/2-.095)
        if along_z: box(side,.036,(a+b)/2,.165,.040,b-a,edge)
        else: box((a+b)/2,.036,side,b-a,.040,.165,edge)

def joint(x,z,w,d):
    box(x,.015,z,w,.078,d,wood[4])
    for i in range(1,8):
        box(x,.057,z-d/2+i*d/8,w-.12,.005,.014,edge)
    for dx in (-w/2+.11,w/2-.11):
        box(x+dx,.047,z,.18,.029,d,edge)
    for dz in (-d/2+.11,d/2-.11):
        box(x,.047,z+dz,w,.029,.18,edge)

def pile(x,z):
    post(x,z,-.02,.75,.12,wood[1],.95)
    post(x,z,.50,.59,.126,cream,1)
    post(x,z,.68,.78,.136,teal,.85)

def grass(x,z,r=.49):
    post(x,z,.01,.17,r,'B99569',.78,n=9)
    for j in range(9):
        a=rng.random()*tau
        dx,dz=cos(a),sin(a)
        bx,bz=x+dx*rng.uniform(.02,r*.68),z+dz*rng.uniform(.02,r*.68)
        h=rng.uniform(.21,.62)
        lean=rng.uniform(.09,.24)
        w=rng.uniform(.024,.047)
        v=[(bx-dz*w,.115,bz+dx*w),(bx+dz*w,.115,bz-dx*w),
           (bx+dx*lean+dz*w*.50,h*.68,bz+dz*lean-dx*w*.50),
           (bx+dx*lean*2,h,bz+dz*lean*2),
           (bx+dx*lean-dz*w*.50,h*.68,bz+dz*lean+dx*w*.50)]
        mesh(v,[(0,1,2,4),(4,2,3)],rng.choice(green))

def plaque(x,y,z,w,h,tint=teal):
    box(x,y,z,w,h,.125,edge)
    box(x,y,z,w-.13,h-.115,.153,tint)
    for xx in (-w/2+.12,w/2-.12):
        for yy in (-h/2+.11,h/2-.11):
            box(x+xx,y+yy,z,.045,.045,.171,cream)

def board(x,z):
    for dx in (-.91,.91):
        post(x+dx,z,0,2.25,.10,wood[1])
        post(x+dx,z,2.19,2.30,.11,cream,.8)
    plaque(x,1.91,z,2.43,.52,deep)
    plaque(x,1.35,z,2.11,.48,teal)

# Walk from the existing ferry slab across the sand at essentially ground level.
planks(-2.55,2.55,22.75,38.3,True)
for z in (26.5,30.4,36.1):
    for x in (-2.67,2.67): pile(x,z)
for x,z,r in [(-3.7,31.8,.61),(3.52,31.4,.56),(-3.37,28,.45),(3.38,26,.53)]:
    grass(x,z,r)

# Landmark: tidal-marina style shaped gateway, no fiddly decorative geometry.
for x in (-2.84,2.84):
    post(x,32.35,0,3.52,.19,wood[0],.94)
    post(x,32.35,.06,.36,.235,deep,.93)
    post(x,32.35,2.64,2.85,.208,cream,1)
    post(x,32.35,3.45,3.61,.221,teal,.85)
    box(x,2.97,32.35,.75,.25,.31,edge)
box(0,2.69,32.29,6.19,.17,.24,wood[0])
plaque(0,3.21,32.35,5.10,.95,deep)
box(0,3.72,32.35,4.67,.09,.27,wood[-1])
box(0,2.71,32.35,4.67,.09,.27,wood[-1])
for x in (-2.37,2.37):
    # Octagonal buoys with dipped coral bottom and a small metal fitting.
    post(x,32.35,2.14,2.36,.16,coral,1.07)
    post(x,32.35,2.36,2.50,.171,cream,.74)
    post(x,32.35,2.50,2.66,.071,iron,1)
    post(x,32.35,2.06,2.14,.078,coral,2.05)

sector='Junction'
joint(0,20.0,5.5,5.5)
planks(-2.13,2.13,2.8,17.25,True)
board(-4.95,23.55)
board(5.0,23.55)
board(4.29,8.3)
for x,z,r in [(-3.35,23.89,.43),(3.48,24.2,.43),(-3.38,16.82,.46),(3.51,17.02,.52),
              (-2.97,6.05,.40),(3.0,6.40,.46),(3.4,9.50,.43)]:
    grass(x,z,r)
for z in (5.2,12.75):
    for x in (-2.25,2.25): pile(x,z)

sector='West'
joint(-43.0,20.0,3.0,3.88)
planks(-41.5,-2.75,18.06,21.94,False)
for x,z,r in [(-13.4,17.2,.45),(-20.8,22.8,.46),(-32.9,17.2,.42),(-41.65,23.3,.60)]:
    grass(x,z,r)
for x in (-11,-24,-35.5,-43):
    pile(x,22.15)
board(-42,16.4)

sector='East'
planks(2.75,30.1,18.06,21.94,False)
joint(32.0,20.0,3.8,3.88)
planks(30.1,33.9,5.0,18.06,True)
for x,z,r in [(13,22.91,.50),(21,17.12,.62),(28.3,22.8,.58),(34.61,14.4,.46),(29.05,8.1,.5)]:
    grass(x,z,r)
for x in (11,24,32):
    pile(x,22.14)
board(35.62,10.9)

for group, (v,f,c) in parts.items():
    model = bpy.data.meshes.new(group)
    model.from_pydata(v, [], f)
    if model.validate(verbose=True):
        raise RuntimeError('Invalid geometry in '+group)
    model.update()
    attr=model.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='CORNER')
    for poly,color in zip(model.polygons,c):
        for i in poly.loop_indices: attr.data[i].color=color
    model.color_attributes.active_color=attr
    obj=bpy.data.objects.new(group,model)
    bpy.context.collection.objects.link(obj)
    model.calc_loop_triangles()
    print(group,len(model.loop_triangles),'triangles')

path=Path(__file__).with_name('island-promenade.glb')
bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_vertex_color='ACTIVE',
                         export_texcoords=False,export_tangents=False,export_materials='NONE')
