"""Rebuild Willow Bank lobby mesh: blender -b -P build_bank.py."""
from pathlib import Path
import bpy, math, random
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
rng=random.Random(51)
colors={}
def color(hexcode):
    if hexcode not in colors:
        def lin(v):
            v=int(v,16)/255
            return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
        m=bpy.data.materials.new(hexcode)
        m.diffuse_color=tuple(lin(hexcode[i:i+2]) for i in (0,2,4))+(1,)
        colors[hexcode]=m
    return colors[hexcode]
def box(x,y,z,w,h,d,c,a=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y))
    o=bpy.context.object
    o.dimensions=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.z=a
    o.data.materials.append(color(c))
def disk(x,y,z,r,h,c,s=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=s,radius=r,depth=h,location=(x,-z,y))
    bpy.context.object.data.materials.append(color(c))
stone='e6d5b4'; trim='faf0d8'; dark='634c3e'; nut='8d634e'
green='4d7668'; moss='69917f'; brass='cea556'; pale='e3bf72'
# Limestone pavers and a flat runner lead from the front door to the teller.
for j in range(14):
    for i in range(12):
        box(i*1.50-8.25,.004,j-6.50,1.48,.008,.98,rng.choice(['d1bc9d','dbc8ac','d9c5a8','d8c4a4','dfccaf']))
box(0,.012,3.43,2.34,.009,5.79,dark)
box(0,.018,3.43,2.25,.008,5.70,brass)
box(0,.024,3.43,2.14,.008,5.59,green)
for z in (1.15,3.38,5.65):
    box(0,.029,z,.21,.003,.21,pale,math.pi/4)
for x in (-.90,.90):
    box(x,.030,3.43,.023,.004,5.31,moss)
# Embossed panels, cornice and limestone pilasters follow the original enclosure.
for x,z,w,a in [(0,-6.97,18,0),(-8.97,0,13.9,math.pi/2),(8.97,0,13.9,math.pi/2),(-5.25,6.97,7.48,0),(5.25,6.97,7.48,0)]:
    for y,h,d,c in [(.46,.92,.11,green),(.085,.17,.16,dark),(.91,.075,.16,trim),(3.77,.14,.16,trim),(3.61,.035,.12,brass)]:
        box(x,y,z,w,h,d,c,a)
    for i in range(1,int(w/.96)):
        off=-w/2+i*.96
        box(x+off*math.cos(a),.48,z-off*math.sin(a),.024,.69,.117,moss,a)
for x in (-8.79,-4.0,4.0,8.79):
    box(x,1.86,-6.89,.32,3.72,.24,stone)
    for y,h,w,d in [(.17,.34,.47,.38),(3.59,.24,.45,.36)]:
        box(x,y,-6.85,w,h,d,trim)
# Low teller window: the face and shoulders remain visible.
box(0,.045,-.50,3.55,.09,1.22,dark)
box(0,.365,-.50,3.46,.64,1.13,nut)
box(0,.715,-.50,3.59,.10,1.24,trim)
for x in (-1.10,0,1.10):
    box(x,.365,.077,.99,.47,.028,dark)
    box(x,.365,.097,.87,.36,.024,green)
    box(x,.230,.116,.71,.026,.016,brass)
box(1.10,.788,-.49,.39,.047,.25,dark)
box(1.10,.944,-.55,.46,.30,.075,green)
box(1.10,.944,-.501,.38,.23,.027,moss)
box(1.10,.788,-.17,.35,.043,.15,nut)
box(-1.10,.778,-.30,.43,.026,.27,green)
box(-1.10,.801,-.30,.30,.026,.20,trim)
# Floating-free perimeter fixtures: millwork, an oak writing desk and vault display.
for x in (-5.5,5.5):
    box(x,.10,-5.80,2.47,.20,.89,dark)
    box(x,1.37,-5.80,2.40,2.55,.81,nut)
    box(x,2.65,-5.80,2.50,.10,.90,trim)
    for off in (-.59,.59):
        for y,h in [(.68,.91),(1.92,1.05)]:
            box(x+off,y,-5.379,1.02,h,.04,dark)
            box(x+off,y,-5.353,.90,h-.11,.025,green)
            box(x+off,y,-5.331,.31,.059,.026,brass)
box(5.5,1.003,1,2.58,.091,1.18,trim)
box(5.5,.73,1.01,2.44,.44,1.09,nut)
for x in (4.38,6.62):
    box(x,.39,1.0,.16,.78,1.06,dark)
box(5.20,1.064,1.01,.53,.026,.37,green)
box(5.20,1.082,1.01,.39,.016,.24,trim)
box(6,1.061,1.06,.31,.025,.24,nut)
# Center heritage medallion, mounted to the bank's back wall.
box(0,2.46,-6.886,3.34,1.97,.18,trim)
box(0,2.46,-6.768,3.08,1.72,.09,green)
box(0,2.32,-6.702,2.03,.028,.018,brass)
box(0,2.83,-6.702,.19,.19,.02,brass,0)
box(0,2.83,-6.686,.13,.13,.02,green,0)
# Framed etched-glass panels along the waiting and writing walls.
for sx in (-1,1):
    for z in (-3.0,1.1,4.6):
        x=sx*8.92
        box(x,2.36,z,2.25,1.83,.12,trim,math.pi/2)
        box(x-sx*.07,2.36,z,2.04,1.64,.09,nut,math.pi/2)
        for off in (-.50,.50):
            box(x-sx*.127,2.36,z+off,.92,1.49,.046,'8da49d',math.pi/2)
            box(x-sx*.154,2.56,z+off,.88,.026,.02,'aabaac',math.pi/2)
        box(x-sx*.164,1.52,z,2.29,.09,.20,stone,math.pi/2)
# Closed double doors: collision is in the authored Godot layout.
box(0,1.60,7.00,2.98,3.20,.19,dark)
for s in (-1,1):
    x=.691*s
    box(x,1.52,6.878,1.34,3.02,.075,nut)
    box(x,.64,6.831,1.13,.98,.040,dark)
    box(x,.64,6.806,1.00,.85,.020,green)
    box(x,2.13,6.830,1.11,1.28,.039,'7a9893')
    box(x,2.13,6.805,.040,1.28,.025,nut)
    box(x,2.13,6.805,1.11,.040,.025,nut)
    box(x-s*.48,1.43,6.801,.11,.30,.060,brass)
    box(x-s*.43,1.44,6.749,.20,.042,.056,pale)
box(0,3.10,6.88,2.93,.14,.09,trim)
box(0,.017,6.85,2.67,.026,.28,brass)
# Single-sided ceiling, visually finished but never an exterior camera occluder.
bpy.ops.mesh.primitive_plane_add(size=1,location=(0,0,3.99),rotation=(math.pi,0,0))
o=bpy.context.object
o.dimensions=(18.0,14.0,0)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
o.data.materials.append(color(trim))
for z in (-4.3,0,4.3):
    box(0,3.87,z,17.95,.19,.12,stone)
    for x in (-4.3,4.3):
        disk(x,3.75,z,.22,.09,brass)
        disk(x,3.69,z,.17,.08,'fff2cd')
# One surface and one palette; no textures or live lamps.
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
bpy.ops.object.join()
o=bpy.context.object
o.name='WillowBankInterior'
mesh=o.data
pal=mesh.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='CORNER')
for face in mesh.polygons:
    rgba=mesh.materials[face.material_index].diffuse_color[:]
    for i in face.loop_indices:
        pal.data[i].color=rgba
mesh.color_attributes.active_color=pal
mesh.materials.clear()
m=bpy.data.materials.new('WillowBankPalette')
m.use_nodes=True
m.use_backface_culling=True
shader=m.node_tree.nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value=.88
attr=m.node_tree.nodes.new('ShaderNodeVertexColor')
attr.layer_name='Palette'
m.node_tree.links.new(attr.outputs['Color'],shader.inputs['Base Color'])
mesh.materials.append(m)
mesh.calc_loop_triangles()
print(f'BANK_ART {len(mesh.loop_triangles)} triangles; 1 material')
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name('bank-interior.glb')),export_format='GLB',export_vertex_color='ACTIVE')
