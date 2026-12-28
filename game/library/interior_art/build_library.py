"""Generate Library interior artwork with Blender: blender -b -P build_library.py."""
from pathlib import Path
import bpy, math, random, sys
walk = "--walk-in" in sys.argv
from mathutils import Vector

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
rng = random.Random(43)
palette = {}
def material(hexcode):
    if hexcode not in palette:
        m = bpy.data.materials.new(hexcode)
        m.use_nodes = True
        def linear(x):
            x /= 255
            return x / 12.92 if x < .04045 else ((x + .055) / 1.055) ** 2.4
        col = tuple(linear(int(hexcode[i:i+2],16)) for i in (0,2,4)) + (1,)
        m.diffuse_color = col
        bsdf = m.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Base Color'].default_value = col
        bsdf.inputs['Roughness'].default_value = .85
        palette[hexcode] = m
    return palette[hexcode]

def box(x,y,z,w,h,d,col,a=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y))
    o = bpy.context.object
    o.dimensions = (w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.z = a
    o.data.materials.append(material(col))

oak='a76f44'; light='d29e64'; dark='684635'; teal='3b615c'; teal_light='557c70'
cream='eaddbd'; rose='9e5752'; brass='ccaa65'
# Visible strips and joint lines; original collision floor remains in place.
for j in range(22):
    z = -6.825 + j * .65
    for k in range(7):
        x = -9.55 + k * 3.02 + (j % 3) * 1.006
        a,b = max(-9,x-1.51), min(9,x+1.51)
        if b-a > .03:
            box((a+b)/2,.004,z,b-a-.009,.008,.64,rng.choice(['b6865d','b98b62','c19469','c69870','bd8e64']))
# Wainscot and rails across the wall panels, above the historic room bounds.
for x,z,w,a in [(0,-6.978,18,0),(-8.971,0,13.9,math.pi/2),(8.971,0,13.9,math.pi/2),(-5.25,6.978,7.48,0),(5.25,6.978,7.48,0)]:
    box(x,.58,z,w,1.15,.045,teal,a)
    for off in [-w/2+.22+i*.53 for i in range(int(w/.53))]:
        box(x+off*math.cos(a),.55,z-off*math.sin(a),.032,1,.052,teal_light,a)
    for y,h,c in [(.11,.16,dark),(1.17,.105,oak),(3.85,.08,oak)]:
        box(x,y,z,w,h,.10,c,a)
# Shop-style fitted circulation desk; keeps exact original outline.
box(0,1.045,-.50,3.58,.11,1.24,light)
box(0,.515,-.50,3.45,1.02,1.10,oak)
box(0,.11,-.50,3.49,.20,1.13,dark)
for x in (-1.08,0,1.08):
    box(x,.55,.065,1.02,.65,.032,dark)
    box(x,.55,.086,.91,.55,.022,teal)
    for xx in (-.40,.40):
        box(x+xx,.55,.105,.034,.48,.017,teal_light)
# Readable department fascia above (never between player and target slots).
for x,col in [(-3.8,rose),(3.8,'357392')]:
    box(x,2.95,-6.26,2.43,.33,.76,dark)
    box(x,2.95,-5.864,2.25,.22,.045,col)
    box(x,2.95,-5.836,.80,.027,.017,brass)
    box(x,2.95,-5.820,.13,.13,.020,brass,0)
    for side in [-1,1]:
        xx = x + side*1.15
        box(xx,1.45,-5.94,.08,2.80,.10,light)
# Reading nook: side-wall display, low-pile fitted rug, and book on each existing table.
for side,col in [(-1,'576e65'),(1,'8e5d55')]:
    x=side*5
    box(x,.013,2.5,3.72,.008,3.23,dark)
    box(x,.018,2.5,3.61,.008,3.12,brass)
    box(x,.023,2.5,3.47,.008,2.98,col)
    for i in range(12):
        bx=x-1.61+i*.292
        for z in [1.14,3.86]:
            box(bx,.028,z,.11,.005,.11,cream,math.pi/4)
    box(side*8.90,2.27,2.5,2.18,1.11,.098,oak,math.pi/2)
    box(side*8.844,2.27,2.5,1.99,.95,.055,dark,math.pi/2)
    box(side*8.809,2.27,2.5,1.86,.82,.04,cream,math.pi/2)
# Glazed doorway stays open; the exit interaction/collision stays just as before.
for x in [-1.41,1.41]:
    box(x,1.57,7.00,.17,3.13,.20,dark)
    box(x,1.57,6.881,.09,3.12,.07,light)
box(0,3.11,7.00,2.95,.18,.20,dark)
box(0,3.23,6.88,2.97,.11,.10,light)
box(0,.016,6.86,2.73,.027,.27,oak)
if not walk:
    # Closed divided-light oak doors. Interaction still leads to Town from the room.
    for side in (-1,1):
        x = .685 * side
        box(x,1.48,7.028,1.32,2.93,.09,oak)
        box(x,.64,6.968,1.12,1.03,.04,dark)
        box(x,.64,6.941,.98,.88,.025,teal)
        box(x,2.08,6.959,1.10,1.42,.05,'a0b9a9')
        box(x,2.08,6.919,.046,1.42,.04,oak)
        box(x,2.08,6.917,1.10,.046,.04,oak)
        box(x-side*.49,1.40,6.905,.09,.29,.04,brass)
        box(x-side*.49,1.45,6.860,.19,.052,.06,brass)
    box(0,3.025,6.978,2.70,.14,.075,light)
# Single-sided ceiling: visible from below, culled if an orbit camera gets above it.
ceiling=bpy.data.meshes.new("Plaster underside")
ceiling.from_pydata([(-9.0,-7.02,4.00),(-9.0,7.02,4.00),(9.0,7.02,4.00),(9.0,-7.02,4.00)],[],[(0,1,2,3)])
ceiling.update()
ceiling.materials.append(material('e0d5bd'))
roof=bpy.data.objects.new("Plaster underside",ceiling)
bpy.context.collection.objects.link(roof)
for z in (-4.58,0,4.58):
    box(0,3.945,z,17.95,.11,.15,oak)
# Recessed window sash trim, no artificial local lights or added shadow work.
for x in [-1.77,1.77]:
    box(x,2.36,-6.877,.13,1.89,.10,oak)
for y in [1.43,3.29]:
    box(0,y,-6.877,3.65,.15,.16,oak)
# Librarian desk lamp (model only) and open ledger pages.
box(-1.15,1.127,-.59,.38,.055,.26,dark)
box(-1.15,1.328,-.59,.046,.40,.045,brass)
box(-1.15,1.53,-.59,.42,.12,.22,teal)
for x,a in [(-.27,.04),(.05,-.04)]:
    box(x,1.132,-.44,.32,.055,.29,cream,a)
    for z in [-.53,-.47,-.41,-.35]:
        box(x,1.161,z,.23,.003,.008,'ae967b',a)
# Book cases share the original 2.4m x .70m footprint. The return-book
# animations land on the center shelf (top 1.099), always clear of fixed books.
book_colors = [rose,'536e80','766542','c08c4f','687448','855a60','3a6263','755547']
page='eddbb5'
def hardback(x,y,z,w,h,d,tint,pose):
    def part(dx,dy,dz,pw,ph,pd,color):
        c,s=math.cos(pose),math.sin(pose)
        box(x+dx*c+dz*s,y+dy,z-dx*s+dz*c,pw,ph,pd,color,pose)
    for edge in (-1,1):
        part(edge*(w/2-.009),h/2,0,.018,h,d,tint)
    part(0,h/2,-.006,w-.031,h-.035,d-.036,page)
    part(0,h/2,d/2-.010,w-.011,h,.023,tint)
    for band in (.11,.21,.78):
        part(0,h*band,d/2+.003,w*.69,.010,.004,brass)
    part(0,h*.58,d/2+.003,w*.55,.043,.004,dark)

for cx,cz,face,is_back in [
    (-3.8,-6.3,0,True), (3.8,-6.3,0,True),
    (-8.3,-2.5,math.pi/2,False), (8.3,-2.5,-math.pi/2,False),
]:
    c,s=math.cos(face),math.sin(face)
    def case_box(x,y,z,w,h,d,tint):
        box(cx+x*c+z*s,y,cz-x*s+z*c,w,h,d,tint,face)
    case_box(0,1.37,-.304,2.29,2.71,.08,dark)
    for side in (-1,1):
        case_box(side*1.15,1.40,0,.10,2.80,.70,oak)
        case_box(side*1.15,1.39,.349,.073,2.77,.025,light)
    case_box(0,2.76,0,2.40,.08,.70,oak)
    case_box(0,.093,.06,2.31,.18,.58,teal)
    for top in (.29,1.099,1.89):
        case_box(0,top-.043,0,2.24,.086,.70,oak)
        case_box(0,top-.020,.349,2.25,.040,.025,light)
        clusters = [(-1.08,-.57),(.56,1.08)] if is_back and top==1.099 else [(-1.08,-.20),(.03,1.08)]
        for left,right in clusters:
            x=left
            while x+.13 <= right:
                width=min(rng.uniform(.10,.23),right-x)
                depth=rng.uniform(.27,.35)
                height=rng.uniform(.31,.54)
                z=rng.uniform(.085,.153)
                bx=x+width*.5
                hardback(cx+bx*c+z*s,top,cz-bx*s+z*c,width,height,depth,rng.choice(book_colors),face)
                x+=width+rng.uniform(.013,.037)

# Closed reading-table books and a short circulation stack. Their bottom
# covers touch the tabletops; page blocks and spines are separate geometry.
def flat_book(x,y,z,w,d,h,tint,angle):
    box(x,y+.010,z,w,.020,d,tint,angle)
    box(x,y+h-.010,z,w,.020,d,tint,angle)
    box(x,y+.5*h,z,w-.04,h-.038,d-.048,page,angle)
    box(x-w*.475*math.cos(angle),y+.5*h,z+w*.475*math.sin(angle),.032,h,d,tint,angle)
    box(x,y+h+.003,z+.035,w*.56,.006,d*.39,brass,angle)
    box(x,y+h+.008,z+.035,w*.47,.004,d*.29,dark,angle)

for x,col,angle in [(-5,rose,.23),(5,teal,-.31)]:
    flat_book(x-.19,.65,1.50,.40,.31,.062,col,angle)
    flat_book(x+.19,.65,1.26,.25,.23,.044,'766542',-.38)
flat_book(1.11,1.10,-.51,.43,.30,.071,teal,.09)
flat_book(1.12,1.171,-.49,.38,.27,.062,rose,-.11)

# Batch to a single vertex-colored surface in Blender.
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
bpy.ops.object.join()
o=bpy.context.object
o.name='LibraryInteriorWoodwork'
mesh=o.data
colors=mesh.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='CORNER')
for polygon in mesh.polygons:
    rgba=mesh.materials[polygon.material_index].diffuse_color[:]
    for i in polygon.loop_indices:
        colors.data[i].color=rgba
mesh.color_attributes.active_color=colors
mesh.materials.clear()
m=bpy.data.materials.new('LibraryPalette')
m.use_nodes=True
nodes=m.node_tree.nodes
attr=nodes.new('ShaderNodeVertexColor')
attr.layer_name='Palette'
m.node_tree.links.new(attr.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
mesh.materials.append(m)
mesh.calc_loop_triangles()
print(f'LIBRARY_ART {len(mesh.loop_triangles)} triangles, 1 material')
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name('walk-in-woodwork.glb' if walk else 'library-interior.glb')),
                         export_format='GLB', export_vertex_color='ACTIVE')
