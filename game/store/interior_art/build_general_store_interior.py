"""Blender background generator for Willowbrook's General Store fixtures."""
import bpy
from math import sin,cos,tau
from mathutils import Vector
from random import Random
from pathlib import Path
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
rng=Random(179)
book={}
ink='29443C'; green='52715C'; mint='A5B485'; cream='EFE0B6'; sand='D4AE79'
cedar='9D673E'; amber='B68050'; pine='CF9C66'; dark='5A4135'; brass='CD9E54'
red='B85A49'; sage='74956C'; blue='548890'; ochre='D6A355'; paper='F5E4C0'
def rgb(h):
    vals=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4 for x in vals)+(1,)
def add(v,f,c):
    vs,fs,cs=book.setdefault(g,([],[],[])); n=len(vs)
    vs.extend((x,-z,y) for x,y,z in v)
    fs.extend(tuple(n+i for i in q) for q in f)
    cs.extend([rgb(c)]*len(f))
def box(x,y,z,w,h,d,c):
    a,b,k=w/2,h/2,d/2
    v=[(x+dx*a,y+dy*b,z+dz*k) for dy in (-1,1) for dx,dz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    add(v,[(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],c)
def lathe(x,y,z,rings,c,n=8):
    v=[(x+r*cos(tau*i/n),y+h,z+r*sin(tau*i/n)) for h,r in rings for i in range(n)]
    f=[tuple(range(n)),tuple(reversed(range(len(v)-n,len(v))))]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            f.append((a,a+n,b+n,b))
    add(v,f,c)
def leaf(a,b,w,c):
    a,b=Vector(a),Vector(b);m=a.lerp(b,.56)
    flat=(b-a).cross(Vector((0,1,0))).normalized()*w
    ridge=m+Vector((0,.09,0))
    add([a,m+flat,b,m-flat,ridge],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],c)
    add([a,m+flat,b,m-flat,ridge],[(4,1,0),(4,2,1),(4,3,2),(4,0,3)],c)
def plank(x,z,w,d,y,c):
    box(x,y-.016,z,w,.032,d,c)
def picture(x,y,z,w,h):
    box(x,y,z,w,h,.07,dark);box(x,y,z+.04,w-.11,h-.11,.024,blue)
    box(x,y-h*.20,z+.056,w*.83,h*.23,.014,sage)
    lathe(x+.21,y+.14,z+.054,[(0,.075),(.13,.075)],ochre,8)
def crate(x,y,z,w,d,h):
    box(x,y+.045,z,w,.09,d,dark)
    for yy in (.14,h-.035):
        for side in (-1,1):
            box(x,y+yy,z+side*(d/2-.035),w,.105,.065,amber)
            box(x+side*(w/2-.035),y+yy,z,.065,.105,d,pine)
    for side in (-1,1):
        for end in (-1,1): box(x+side*(w/2-.07),y+h/2,z+end*(d/2-.07),.10,h,.10,cedar)
def package(x,y,z,w,h,d,c):
    box(x,y+h/2,z,w,h,d,c)
    box(x,y+h*.55,z+d/2+.009,w*.66,h*.41,.014,paper)
    box(x,y+h*.55,z+d/2+.018,w*.45,.017,.009,c)
def shelf(bags=False):
    for x in (-1.145,1.145):
        for z in (-.86,.86): box(x,.63,z,.11,1.26,.11,cedar)
    box(0,.67,0,2.26,1.14,.09,green)
    for y,d in ((.32,1.83),(.78,1.58),(1.23,1.75)):
        box(0,y,0,2.39,.097,d,pine)
        for side in (-1,1): box(0,y+.004,side*d*.5,2.41,.052,.034,amber)
    for side in (-1,1):
        for j,x in enumerate((-.83,-.37,.10,.55,.92)):
            for level,y in enumerate((.37,.83)):
                if (j+level+side)%7==0: continue
                c=(red,blue,sage,ochre,cream)[(j+level*2+side)%5]
                if bags:
                    lathe(x,y,side*.45,[(0,.13),(.05,.16),(.24,.14),(.27,.085),(.30,.087)],c,7)
                    box(x,y+.16,side*.606,.13,.066,.015,paper)
                elif level==0 and j%2==0:
                    lathe(x,y,side*.46,[(0,.117),(.213,.117),(.227,.11)],c,9)
                    lathe(x,y+.213,side*.46,[(0,.117),(.025,.114)],brass,9)
                else: package(x,y,side*.48,.24,.27 if j%2 else .31,.29,c)
    for x in (-.76,0,.76):
        box(x,1.23,.894,.37,.071,.025,ink)
        for i in range(3): box(x-.10+i*.084,1.23,.91,.048,.014,.006,paper)
g='Floorboards'
for i in range(23):
    z=-6.68+i*.607
    edges=[-8.98, -5.75+(i%3)*.65, -1.64+(i%3)*.65, 2.47+(i%3)*.65, 6.58+(i%3)*.45, 8.98]
    for j,(a,b) in enumerate(zip(edges,edges[1:])):
        plank((a+b)/2,z,b-a-.003,.605,.006,rng.choice(['BB8A59','BF8F60','C29565','C69968','BE8D5F']))
g='Millwork'
for side in (-1,1):
    x=side*8.965
    box(x,.59,0,.046,1.16,13.93,green)
    for i in range(34): box(x-side*.026,.61,-6.8+i*.412,.011,1.08,.018,ink)
    box(x-side*.027,1.17,0,.073,.095,13.92,pine)
    box(x-side*.024,.089,0,.068,.16,13.92,dark)
    for z in (-2.65,3.75):
        for y in (2.03,3.5): box(x-side*.059,y,z,.11,.095,2.78,pine)
        box(x-side*.029,2.76,z,.08,1.42,2.59,'ACCBBD')
        for zz in (-1.32,0,1.32): box(x-side*.085,2.76,z+zz,.065,1.50,.075,cream)
        box(x-side*.085,2.78,z,.07,.06,2.58,cream)
        box(x-side*.093,1.98,z,.16,.078,2.81,amber)
box(0,.57,-6.966,17.9,1.12,.048,green)
for i in range(43): box(-8.7+i*.414,.60,-6.939,.016,1.03,.015,ink)
box(0,1.15,-6.934,17.91,.081,.10,pine)
box(0,.085,-6.934,17.91,.15,.10,dark)
for x in (-6.6,-3.1,3.1,6.6):
    box(x,3.87,-6.91,2.7,.15,.12,amber)
for x in (-5.65,5.65):
    picture(x,2.88,-6.926,1.15,.88)
box(0,3.57,-6.85,3.91,.53,.11,ink)
box(0,3.57,-6.786,3.78,.442,.024,green)
for x in (-1.80,1.80): box(x,3.57,-6.767,.033,.36,.009,brass)
# Open-backed ceiling: retain the normal indoor camera above the trim if it jumps.
g='Ceiling'
for i in range(18):
    a=-8.99+i*.999; b=a+.999
    c=['E4C697','EAD0A3','DEC194'][i%3]
    add([(a,4.0,-7.10),(b,4.0,-7.10),(b,4.0,7.10),(a,4.0,7.10)],[(0,1,2,3)],c)
    box(a,3.987,0,.014,.020,14.19,'C8A579')
for z in (-5.15,-.9,3.41):
    box(0,3.895,z,18.03,.19,.20,cedar)
    box(0,3.797,z,17.98,.039,.168,pine)
for x,z in ((-2.8,-.90),(2.8,-.90),(2.1,-5.15),(0,3.41)):
    lathe(x,3.57,z,[(0,.025),(.22,.025)],brass,8)
    lathe(x,3.37,z,[(0,.275),(.031,.291),(.127,.22),(.217,.064)],green,12)
    lathe(x,3.36,z,[(0,.235),(.030,.237)],cream,12)
g='CheckoutMillwork'
box(0,.075,0,2.46,.15,2.20,dark)
box(0,.63,0,2.33,1.15,2.03,green)
for x in (-.72,0,.72):
    box(x,.665,1.029,.64,.93,.10,cedar)
    box(x,.665,1.089,.534,.81,.045,amber)
    for dx in (-.20,.20): box(x+dx,.665,1.116,.025,.72,.020,pine)
box(0,1.28,0,2.49,.16,2.28,dark)
for i in range(6): box(0,1.378,-.93+i*.371,2.49,.052,.364,rng.choice([pine,pine,amber]))
# Register, screen, paper roll and countertop order book.
box(-.71,1.44,-.14,.50,.09,.49,ink)
box(-.71,1.53,-.18,.40,.19,.35,green)
box(-.71,1.66,-.30,.43,.13,.13,ink)
box(-.71,1.665,-.229,.34,.064,.016,'C5D6A1')
for j in range(3):
    for i in range(4): box(-.843+i*.082,1.633,-.106+j*.055,.051,.014,.032,cream if j<2 else ochre)
box(.61,1.416,.26,.48,.027,.34,dark)
box(.61,1.437,.266,.419,.015,.296,paper)
for i in range(5): box(.61,1.449,.175+i*.040,.29,.006,.011,amber)
g='BoxAisle'
shelf()
g='BagAisle'
shelf(True)
g='ProduceCrate'
for x in (-.81,.81):
    for z in (-.75,.75): box(x,.49,z,.14,.98,.13,cedar)
box(0,.91,0,1.94,.13,1.91,pine)
for x in (-.48,.48):
    crate(x,.985,0,.90,1.57,.33)
    for a in range(3):
        for b in range(4):
            xx=x-.27+a*.25+rng.uniform(-.025,.025); zz=-.53+b*.35
            lathe(xx,1.122,zz,[(0,.075),(.035,.116),(.137,.127),(.20,.078)],red if x<0 else sage,7)
            box(xx,1.337,zz,.022,.055,.022,dark)
g='BreadCrate'
for x in (-.89,.89):
    for z in (-.72,.72): box(x,.49,z,.14,.98,.13,cedar)
box(0,.91,0,2.04,.13,1.73,pine)
for x in (-.5,.5):
    crate(x,.985,0,.92,1.55,.33)
    for i in range(4):
        lathe(x,1.08,-.52+i*.34,[(0,.15),(.04,.195),(.135,.186),(.208,.107)],amber,9)
        for off in (-.071,.025,.104): box(x+off,1.277,-.52+i*.34,.024,.016,.113,cream)
g='ColdCabinet'
box(0,.055,0,3.14,.11,1.22,dark)
box(0,1.32,0,3.11,2.51,1.22,green)
box(0,2.57,0,3.17,.135,1.28,ink)
for x in (-1.017,0,1.017):
    box(x,1.38,.615,.947,1.97,.07,ink)
    box(x,1.43,.659,.815,1.67,.025,blue)
    box(x-.25,1.44,.676,.072,1.62,.008,'82ACAA')
    for y in (.83,1.30,1.77): box(x,y,.674,.76,.024,.012,cream)
    box(x+.365,1.28,.700,.038,.35,.065,brass)
g='Plant'
lathe(0,0,0,[(0,.25),(.10,.27),(.48,.36),(.53,.36)],red,10)
lathe(0,.45,0,[(0,.358),(.08,.362),(.12,.34)],ochre,10)
lathe(0,.547,0,[(0,.32),(.013,.31)],dark,10)
for i in range(12):
    a=i*tau/12; h=.90+(i%4)*.142
    leaf((0,.555,0),(.36*cos(a),h,.36*sin(a)),.094,sage if i%3 else mint)
g='CatalogShelf'
for x in (-.93,.93): box(x,1.01,0,.11,2.02,.62,cedar)
box(0,1.05,-.27,1.8,1.98,.076,green)
for y in (.11,.51,.95,1.40,1.94): box(0,y,0,1.9,.08,.65,pine)
for row,y in enumerate((.55,.99,1.44)):
    for i in range(9):
        x=-.777+i*.189; h=.24+((i+row)%3)*.037
        package(x,y,.032,.118,h,.26,(red,sage,ochre,blue,cream)[(i+row)%5])
g='ParcelWayfinding'
# Painted floor mat and an overhead sign; the real parcel and pickup stay put.
plank(0,0,1.45,1.15,.011,ink)
for x in (-.65,.65): plank(x,0,.028,.97,.014,brass)
for z in (-.51,.51): plank(0,z,1.33,.029,.014,brass)
box(0,2.63,-.10,1.60,.42,.085,ink)
box(0,2.63,-.051,1.50,.322,.027,green)
for x in (-.62,.62):
    box(x,3.15,-.105,.027,.69,.023,brass)
    box(x,2.646,-.03,.035,.255,.010,brass)
g='ExitMillwork'
# Interior-facing glazed double doors, aligned to the existing 3m opening.
for x in (-1.431,1.431):
    box(x,1.547,0,.138,3.094,.23,cedar)
    box(x,1.547,-.13,.084,3.094,.039,pine)
box(0,3.131,0,3.00,.124,.26,cedar)
box(0,3.132,-.148,2.86,.067,.037,pine)
box(0,.025,-.017,2.74,.050,.255,dark)
box(0,2.914,.008,2.75,.389,.108,ink)
for x in (-.672,.672):
    box(x,2.914,-.052,1.267,.30,.025,'A8C8BB')
    box(x-.39,2.914,-.07,.081,.28,.013,'BDD4C2')
box(0,2.751,-.070,2.73,.080,.048,pine)
box(0,1.379,.068,.040,2.698,.060,ink)
for x in (-.678,.678):
    box(x,1.392,0,1.329,2.698,.10,ink)
    box(x,1.408,-.056,1.22,2.574,.035,green)
    box(x,1.891,-.079,1.092,1.45,.028,dark)
    box(x,1.891,-.098,1.015,1.368,.018,'A8C8BB')
    box(x-.312,1.89,-.110,.13,1.30,.008,'BDD4C2')
    box(x,1.88,-.113,1.02,.052,.024,pine)
    box(x,1.897,-.113,.043,1.38,.024,pine)
    box(x,.615,-.081,1.067,.80,.021,amber)
    box(x,.615,-.101,.896,.64,.028,green)
    for off in (-.22,.22): box(x+off,.615,-.119,.022,.556,.012,mint)
    handle=x-(-1 if x<0 else 1)*.474
    box(handle,1.285,-.13,.107,.237,.037,dark)
    for h in (1.223,1.405): box(handle,h,-.173,.052,.041,.090,brass)
    box(handle,1.314,-.224,.046,.214,.034,brass)
# Woven entry mat, set into the doorway's palette without an arrow or text.
box(0,.016,-.726,2.38,.024,.758,ink)
box(0,.028,-.726,2.27,.009,.658,'465447')
for x in (-1.108,1.108):
    box(x,.033,-.726,.020,.006,.635,brass)
for z in (-1.036,-.416):
    box(0,.033,z,2.230,.006,.020,brass)
for i in range(11):
    box(0,.033,-.977+i*.050,2.126,.003,.012,'4A594B')
g='WaitingChairMillwork'
# Turned posts, ladder back, inset upholstered seat. Keep the .60m seat contact.
for x in (-.339,.339):
    for z in (-.288,.273):
        lathe(x,0,z,[(0,.037),(.05,.044),(.16,.041),(.185,.053),(.224,.046),(.46,.052),(.523,.055)],cedar,8)
    box(x,.29,0,.057,.066,.58,amber)
    box(x,.828,-.341,.084,.635,.089,cedar)
    lathe(x,1.118,-.341,[(0,.049),(.022,.038)],pine,8)
for z in (-.298,.326):
    box(0,.462,z,.772,.125,.084,cedar)
    box(0,.490,z+(.043 if z>0 else -.043),.723,.028,.012,pine)
for y in (.792,.937,1.073):
    box(0,y,-.342,.710,.094,.061,amber)
    box(0,y+.012,-.307,.649,.038,.015,pine)
box(0,.501,0,.79,.066,.707,pine)
def chamfered_pad(y,w,d,k):
    a,b=w*.5,d*.5
    return [(x,y,z-.015) for x,z in [(-a+k,-b),(a-k,-b),(a,-b+k),(a,b-k),(a-k,b),(-a+k,b),(-a,b-k),(-a,-b+k)]]
pad=chamfered_pad(.527,.71,.62,.058)+chamfered_pad(.565,.746,.65,.060)+chamfered_pad(.600,.698,.60,.066)
faces=[tuple(range(8)),tuple(reversed(range(16,24)))]
for j in (0,8):
    for i in range(8):
        a=j+i;b=j+(i+1)%8
        faces.append((a,a+8,b+8,b))
add(pad,faces,'658663')
for x in (-.27,.27):
    box(x,.574,.310,.065,.018,.011,brass)
mat=bpy.data.materials.new('Store finish palette')
mat.use_nodes=True
nodes=mat.node_tree.nodes
vcol=nodes.new('ShaderNodeVertexColor')
vcol.layer_name='Palette'
bsdf=nodes.get('Principled BSDF')
mat.node_tree.links.new(vcol.outputs['Color'],bsdf.inputs['Base Color'])
bsdf.inputs['Roughness'].default_value=.92
total=0
for name,(v,f,cols) in book.items():
    m=bpy.data.meshes.new(name)
    m.from_pydata(v,[],f); m.update()
    o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o)
    m.materials.append(mat)
    col=m.color_attributes.new(name='Palette',type='FLOAT_COLOR',domain='CORNER')
    for face,c in zip(m.polygons,cols):
        total+=len(face.loop_indices)-2
        for i in face.loop_indices: col.data[i].color=c
out=Path(__file__).with_name('general-store-interior.glb')
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_materials='EXPORT',export_animations=False,export_vertex_color='MATERIAL',export_normals=True)
print('STORE KIT TRIANGLES',total)
