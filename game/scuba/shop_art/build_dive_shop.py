"""Rebuild the original low-poly Island Dive Shop kit with Blender."""
from pathlib import Path
import bpy, math, random
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
rng=random.Random(824)
materials={}
def mat(c):
    if c not in materials:
        m=bpy.data.materials.new(c)
        m.diffuse_color=tuple(int(c[i:i+2],16)/255 for i in (0,2,4))+(1,)
        materials[c]=m
    return materials[c]
def finish(o,c):
    o.data.materials.append(mat(c))
    return o
def box(x,y,z,w,h,d,c,a=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y))
    o=bpy.context.object
    o.dimensions=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.z=a
    return finish(o,c)
def disc(x,y,z,r,depth,c,n=16,face='z'):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=depth,location=(x,-z,y))
    o=bpy.context.object
    o.rotation_euler={'z':(math.pi/2,0,0),'x':(0,math.pi/2,0),'y':(0,0,0)}[face]
    return finish(o,c)
def plate(points,y,z,c):
    mesh=bpy.data.meshes.new('silhouette')
    vertices=[(x,-z,yy+y) for x,yy in points]
    mesh.from_pydata(vertices,[],[tuple(range(len(vertices)))])
    o=bpy.data.objects.new('silhouette', mesh)
    bpy.context.collection.objects.link(o)
    return finish(o,c)
oak='ba8f62'; warm='d8ab76'; aged='9d704b'; cream='e8debc'
petrol='286c70'; navy='23464e'; teal='478888'; jade='62a29a'
coral='c76851'; brass='cfaa64'; sand='e1bf76'
# Pale timber floor over the sealed collision plane. Staggered board joins.
box(0,-.045,-.43,12.43,.09,10.15,aged)
for j in range(26):
    z=-5.14+j*.385
    for i in range(7):
        x=-7.3+i*2.31+(j%3)*.77
        a,b=max(-6.14,x-1.155), min(6.14,x+1.155)
        if b-a>.02:
            box((a+b)/2,.007,z,b-a-.012,.014,.374,rng.choice(['c6a479','caa879','d0ac7f','d3ad7e','cba47d']))
# Matching room walls and side baseboards, without interior clutter.
for x,z,w,a in [(0,-5.425,12.46,0),(-6.16,-.43,9.92,math.pi/2),(6.16,-.43,9.92,math.pi/2),(0,4.55,12.46,0)]:
    box(x,1.96,z,w,3.92,.18,cream,a)
    for y,h,d,c in [(.53,1.06,.225,petrol),(.105,.15,.304,navy),(1.09,.10,.284,oak),(3.81,.16,.244,warm)]:
        box(x,y,z,w,h,d,c,a)
    for i in range(1,int(w/.57)):
        off=-w/2+i*.57
        box(x+off*math.cos(a),.55,z-off*math.sin(a),.026,.82,.235,teal,a)
# White rafters and non-emitting pendant fixtures.
bpy.ops.mesh.primitive_plane_add(size=1,location=(0,.43,3.90),rotation=(math.pi,0,0))
o=bpy.context.object
o.dimensions=(12.2,9.9,0)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
finish(o,'e0d6b6')
for z in (-3.95,-1.60,.75,3.10):
    box(0,3.78,z,12.2,.18,.14,'c7af8d')
for x,z in [(-2.32,-2.15),(3.12,-.25),(0,2.1)]:
    disc(x,3.64,z,.026,.31,navy,8,'y')
    disc(x,3.45,z,.22,.10,petrol,12,'y')
    disc(x,3.39,z,.16,.045,'fff0b8',12,'y')
    box(x,3.81,z,.11,.21,.15,petrol)
# Wide beach exit, closed and neatly finished with push hardware and lookout panes.
dr=2.20
box(dr,1.55,4.427,2.16,3.10,.15,oak)
box(dr,1.47,4.324,1.82,2.93,.12,petrol)
box(dr,.60,4.246,1.51,.84,.045,navy)
box(dr,.60,4.217,1.40,.73,.027,teal)
box(dr,2.04,4.246,1.44,1.06,.046,navy)
for x in (dr-.35,dr+.35):
    box(x,2.05,4.217,.65,.95,.025,'7dafa8')
    box(x,2.08,4.201,.65,.035,.012,jade)
box(dr,1.38,4.21,1.19,.08,.07,brass)
box(dr,1.32,4.203,1.39,.20,.032,navy)
box(dr,1.39,4.151,1.26,.051,.059,brass)
box(dr,.018,3.76,2.17,.012,.84,navy)
box(dr,.026,3.76,2.04,.009,.73,jade)
# Counter is tucked left of the walk-in path, and low enough to see check-in host.
cx,cz=-2.35,-2.12
box(cx,.073,cz,2.43,.14,.87,navy)
box(cx,.37,cz,2.40,.54,.81,petrol)
box(cx,.676,cz,2.53,.09,.98,warm)
for i in range(12):
    box(cx-1.10+i*.20,.382,cz+.414,.065,.48,.031,teal)
box(cx,.34,cz+.441,1.35,.26,.044,navy)
box(cx,.34,cz+.469,1.24,.20,.018,cream)
box(cx-.74,.74,cz+.14,.48,.047,.35,navy)
box(cx-.74,.766,cz+.14,.39,.012,.29,cream)
box(cx-.60,.783,cz+.16,.030,.018,.21,coral)
disc(cx+.82,.734,cz+.14,.093,.027,navy,12,'y')
disc(cx+.82,.778,cz+.14,.067,.071,brass,12,'y')
disc(cx+.82,.819,cz+.14,.023,.018,navy,8,'y')
# Gear and map hangers only extend a few inches into the circulation zone.
map_x,map_z=.12,-5.286
box(map_x,2.57,map_z,4.38,2.17,.15,oak)
box(map_x,2.57,map_z+.089,4.17,1.96,.041,navy)
box(map_x,2.57,map_z+.114,4.05,1.84,.032,'68a2a4')
for dx in (-1.5,-1,-.5,0,.5,1,1.5):
    box(map_x+dx,2.53,map_z+.133,.018,1.65,.006,'8bb2ae')
for dy in (-.48,0,.48):
    box(map_x,2.54+dy,map_z+.133,3.92,.018,.006,'8bb2ae')
for x,y,r in [(-1.03,2.82,.48),(-.71,2.66,.40),(-.92,2.46,.27),(.99,2.21,.23),(1.19,2.15,.17),(1.34,2.43,.14)]:
    disc(x,y,map_z+.143,r,.018,sand,8)
    disc(x,y,map_z+.158,r*.69,.018,'648c66',8)
for i in range(7):
    x=-.5+i*.239
    y=2.36-.21*math.sin(i*.48)
    disc(x,y,map_z+.148,.025,.017,cream,8)
# Guest-side bench integrated into the side wall, not in the path.
box(-5.58,.43,.85,1.05,.16,3.07,oak)
box(-5.72,.58,.85,.79,.17,2.88,coral)
for z in (-.38,2.06):
    box(-5.58,.19,z,.88,.38,.13,navy)
box(-6.00,.89,.85,.22,.69,3.06,oak)
# Wall display: paired open-heel dive fins, with a molded foot pocket and channeled blade.
def display_fin(zz, blade_color, rib_color):
    # Each row shares its vertices with the next: the ribs and dark edging
    # are part of the closed blade, not pieces suspended in front of it.
    rows=[(0,.105,0),(-.17,.12,0),(-.28,.159,0),(-.34,.167,1),
          (-.63,.213,1),(-.70,.208,0),(-.76,.20,0),(-.80,.145,0)]
    columns=[(-1,0),(-.85,0),(-.43,0),(-.34,1),(-.25,0),(-.09,0),
             (0,1),(.09,0),(.25,0),(.34,1),(.43,0),(.85,0),(1,0)]
    n=len(columns)
    back=len(rows)*n
    vertices=[(5.650-.014*rise*ridge,-(zz+w*t),2.43+h)
              for h,w,rise in rows for t,ridge in columns]
    vertices += [(5.688,-(zz+w*t),2.43+h) for h,w,_ in rows for t,_ in columns]
    faces=[]; shades=[]
    for row in range(len(rows)-1):
        for col in range(n-1):
            k=row*n+col
            panel=(k,k+n,k+n+1,k+1)
            faces.append(panel)
            shades.append(2 if col in (0,n-2) else
                          1 if row in (2,3,4) and (columns[col][1] or columns[col+1][1]) else 0)
            faces.append(tuple(back+i for i in reversed(panel)))
            shades.append(0)
    top=list(range(n-1,-1,-1))
    left=[r*n for r in range(len(rows))]
    bottom=list(range(back-n,back))
    right=[r*n+n-1 for r in range(len(rows)-1,-1,-1)]
    for edge in (top,left,bottom,right):
        for a,b in zip(edge,edge[1:]):
            faces.append((b,a,a+back,b+back)); shades.append(2)
    blade=bpy.data.meshes.new('Closed molded fin blade')
    blade.from_pydata(vertices,[],faces); blade.update()
    for color in (blade_color,rib_color,'24494d'):
        blade.materials.append(mat(color))
    for face, shade in zip(blade.polygons,shades):
        face.material_index=shade
    o=bpy.data.objects.new('Closed molded fin blade',blade)
    bpy.context.collection.objects.link(o)
    # The dark pocket is scooped out at the heel, framed by a thick rubber rim.
    box(5.613,2.30,zz,.079,.26,.227,'17343a')
    count=12
    verts=[]
    for xx,wide,tall in [(5.568,.123,.124),(5.535,.084,.086),(5.583,.075,.075)]:
        for i in range(count):
            a=2*math.pi*i/count
            verts.append((xx,-(zz+wide*math.cos(a)),2.337+tall*math.sin(a)))
    faces=[]
    for band in range(2):
        for i in range(count):
            j=(i+1)%count
            k=band*count
            faces.append((k+i,k+j,k+count+j,k+count+i))
    m=bpy.data.meshes.new('Rubber heel cup')
    m.from_pydata(verts,[],faces); m.update()
    cup=bpy.data.objects.new('Rubber heel cup',m)
    bpy.context.collection.objects.link(cup)
    finish(cup,'213b41')
    # A short adjustable strap hooks the fin over the display rail.
    box(5.607,2.472,zz,.10,.028,.22,'213b41')
    for edge in (-1,1):
        box(5.594,2.435,zz+edge*.093,.049,.093,.032,'213b41')
        box(5.571,2.410,zz+edge*.108,.022,.038,.042,'a6b6ac')

for z in (-2.70,-.74,1.22):
    box(5.99,2.02,z,.30,1.34,1.54,oak)
    box(5.831,2.02,z,.057,1.18,1.41,navy)
    box(5.781,2.48,z,.072,.071,1.25,brass)
    for side in (-1,1):
        zz=z+side*.34
        disc(5.71,2.47,zz,.035,.16,brass,8,'x')
        display_fin(zz,coral if z>0 else '4e9eb9','c98372' if z>0 else '74afc4')
# Porthole-like underwater illustrations on the waiting wall, mounted to backing.
for z in (-2.5,1.1,3.15):
    disc(-6.028,2.55,z,.73,.18,aged,20,'x')
    disc(-5.921,2.55,z,.63,.07,brass,20,'x')
    disc(-5.873,2.55,z,.54,.054,'4b899b',20,'x')
    for i in range(4):
        a=math.pi*.5*i
        disc(-5.87,2.55+math.cos(a)*.584,z+math.sin(a)*.584,.030,.035,navy,8,'x')
    for dy,dz,sz in [(.19,.15,.16),(-.10,-.15,.22)]:
        disc(-5.838,2.55+dy,z+dz,sz,.014,'8cc3b9',8,'x')
        disc(-5.825,2.56+dy,z+dz+.07,.026,.012,navy,8,'x')
# Plaques for the fixed labels.
box(3.93,2.71,-5.29,2.77,.36,.15,navy)
# Combine one surface. The in-game material uses the authored vertex palette.
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
bpy.ops.object.join()
o=bpy.context.object
o.name='IslandDiveShopInterior'
mesh=o.data
pal=mesh.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='CORNER')
for f in mesh.polygons:
    rgba=mesh.materials[f.material_index].diffuse_color[:]
    for ix in f.loop_indices:
        pal.data[ix].color=rgba
mesh.color_attributes.active_color=pal
mesh.materials.clear()
m=bpy.data.materials.new('IslandDivePalette')
m.use_nodes=True
m.use_backface_culling=True
n=m.node_tree.nodes.new('ShaderNodeVertexColor')
n.layer_name='Palette'
m.node_tree.links.new(n.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
mesh.materials.append(m)
mesh.calc_loop_triangles()
print(f'DIVE SHOP {len(mesh.loop_triangles)} triangles; 1 material')
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name('island-dive-interior.glb')),export_format='GLB',export_vertex_color='ACTIVE')
