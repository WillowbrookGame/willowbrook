"""Build the Sunny Cafe kitchen's original low-poly models in Blender.
Run: blender --background --factory-startup --python game/cafe/kitchen_art/build_kitchen.py
"""
import math
from pathlib import Path
import bpy

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
root = None

def material(name, color, metal=0.0, rough=.68):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    m.use_nodes = True
    shader = m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*color,1.0)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    return m

wood=material('Honey maple',(.52,.28,.125))
edge=material('Golden rounded maple',(.69,.385,.18))
grain=material('Maple endgrain',(.39,.179,.075))
green=material('Deep jade cabinetry',(.09,.30,.23))
green_l=material('Painted raised panels',(.15,.40,.31))
stone=material('Cream quartz',(.73,.62,.44))
chrome=material('Satin steel',(.37,.45,.43),.58,.32)
bright=material('Clean steel edge',(.65,.71,.64),.55,.27)
stove=material('Enameled range',(.055,.080,.086),.25,.40)
iron=material('Cast iron',(.074,.091,.085),.18,.76)
rubber=material('Heatproof handle',(.105,.128,.11))
red=material('Paprika handle',(.50,.15,.083))
porc=material('Warm glazed porcelain',(.90,.87,.71),0,.27)
mint=material('Jade glazed rim',(.28,.60,.44),0,.26)
butter=material('Whipped butter',(.99,.77,.32))
cheese=material('Cheddar',(.98,.52,.075))
crust=material('Bread crust',(.60,.29,.10))
crumb=material('Bread crumb',(.95,.72,.40))
toast=material('Grilled golden bread',(.72,.32,.078))
toast_dark=material('Griddle marks',(.34,.12,.035))
spent=material('Dark overdone bread',(.12,.053,.026))

def group(name):
    global root
    root=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(root)
    return root

def finish(o, name, mat, bevel=0):
    o.name=name
    o.parent=root
    o.data.materials.append(mat)
    if bevel:
        b=o.modifiers.new('Rounded edges','BEVEL')
        b.width=bevel
        b.segments=3
        o.modifiers.new('Smooth hard edges','WEIGHTED_NORMAL')
    return o

def box(name, loc, size, mat, bevel=.012, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o=bpy.context.object
    o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.z=angle
    return finish(o,name,mat,bevel)

def disk(name,loc,radius,depth,mat,s=40,bevel=.004):
    bpy.ops.mesh.primitive_cylinder_add(vertices=s,radius=radius,depth=depth,location=loc)
    return finish(bpy.context.object,name,mat,bevel)

def ring(name,loc,radius,thickness,mat):
    bpy.ops.mesh.primitive_torus_add(major_segments=36,minor_segments=8,location=loc,major_radius=radius,minor_radius=thickness)
    o=finish(bpy.context.object,name,mat)
    for p in o.data.polygons:p.use_smooth=True
    return o

def extrude(name, poly, low, high, material_, bevel):
    verts=[(x,y,z) for z in (low,high) for x,y in poly]
    n=len(poly)
    faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    o=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    return finish(o,name,material_,bevel)

def lathe(name,rings,material_):
    # Radius, height pairs sweep around Z for a solid, shaded bowl or pan.
    n=40
    verts=[(r*math.cos(math.tau*i/n),r*math.sin(math.tau*i/n),z) for r,z in rings for i in range(n)]
    faces=[(l*n+i,l*n+(i+1)%n,(l+1)*n+(i+1)%n,(l+1)*n+i) for l in range(len(rings)-1) for i in range(n)]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    finish(obj,name,material_)
    for p in mesh.polygons:p.use_smooth=True
    return obj

def cabinet(name, width, depth, serving=False):
    group(name)
    box('Cabinet carcass',(0,0,.51),(width-.07,depth-.04,.92),green,.025)
    box('Maple apron',(0,0,.92),(width,depth,.13),wood,.025)
    box('Rounded counter top',(0,0,1.00),(width+.08,depth+.08,.08),stone if serving else edge,.025)
    box('Recessed toe kick',(0,0,.065),(width-.18,depth-.16,.13),grain,.012)
    n=5 if width>3 else 3
    for sign in (-1,1):
        for i in range(n):
            x=(i+.5-n*.5)*(width-.12)/n
            box('Shaker frame',(x,sign*(depth/2-.006),.49),(width/n-.105,.031,.59),green_l,.036)
            box('Recessed door',(x,sign*(depth/2+.016),.49),(width/n-.204,.018,.465),green,.024)
            box('Brass drawer pull',(x,sign*(depth/2+.032),.66),(.16,.044,.030),bright,.01)
        if not serving:
            for k in range(11):
                box('Maple plank grain',(-width*.39+k*width*.078,0,1.041),(.003,depth*.84,.001),wood,.0003)

cabinet('PrepCounter',4.55,1.22)
cabinet('ServiceCounter',3.28,.73,True)
group('PrepBoard')
box('Maple cutting board',(0,0,.025),(.74,.59,.05),wood,.045)
box('Sanded work face',(0,0,.048),(.67,.52,.009),edge,.03)
for x in (-.22,-.11,0,.11,.22):
    box('Cutting board grain',(x,0,.053),(.004,.43,.0015),wood,.0005)
group('Range')
box('Single-burner range',(0,0,.09),(.90,.72,.18),stove,.045)
box('Steel stove top',(0,0,.176),(.85,.674,.026),chrome,.026)
disk('Matte hob',(0,0,.193),.268,.016,stove)
ring('Copper burner ring',(0,0,.205),.22,.010,red)
for x in [-.12,.12]:
    box('Cast pot rest',(x,0,.215),(.026,.45,.028),iron,.008)
for x in [-.23,.23]:
    o=disk('Control knob',(x,-.371,.095),.058,.052,rubber,24)
    o.rotation_euler.x=math.pi/2
group('Skillet')
lathe('Cast pan',[(.002,.023),(.175,.019),(.208,.032),(.239,.093),(.242,.109),(.231,.121),(.218,.10),(.188,.05),(.002,.047)],iron)
ring('Seasoned rim',(0,0,.103),.233,.009,rubber)
box('Steel shank',(.255,0,.072),(.18,.048,.035),chrome,.012)
box('Long heatproof handle',(.376,0,.081),(.235,.065,.056),rubber,.025)
group('Spatula')
box('Rosewood handle',(.095,0,.042),(.28,.059,.058),red,.025)
box('Steel neck',(-.06,0,.031),(.17,.027,.026),bright,.011)
box('Turner blade',(-.19,0,.021),(.19,.158,.024),chrome,.029)
for y in [-.037,0,.037]:
    box('Inset slots',(-.185,y,.034),(.108,.013,.001),iron,.003)
group('Plate')
lathe('Glazed dinner plate',[(.002,.017),(.179,.017),(.206,.022),(.239,.042),(.251,.065),(.245,.081),(.224,.066),(.192,.042),(.002,.036)],porc)
ring('Jade pinstripe',(0,0,.067),.235,.005,mint)
group('ScrapBowl')
lathe('Glazed scraps bowl',[(.002,.012),(.12,.012),(.169,.048),(.201,.133),(.201,.145),(.189,.148),(.174,.10),(.111,.032),(.002,.032)],mint)
ring('Reinforced rim',(0,0,.144),.195,.01,porc)
group('Butter')
box('Butter saucer',(0,0,.023),(.33,.27,.045),porc,.034)
box('Wrapped stick of butter',(0,0,.088),(.249,.178,.09),butter,.027)
for x in [-.053,.034]:
    box('Butter curl',(x,0,.132),(.009,.13,.002),porc,.001)
group('Cheese')
for z in [.012,.033,.054]:
    box('Cut cheddar slice',(0,0,z),(.27,.233,.024),cheese,.013, z*1.5)
    disk('Cheddar pockmark',(.056,-.028,z+.013),.021,.002,red,18,.0004)

outline=[(-.176,-.169),(.176,-.169),(.176,.025),(.204,.071),(.189,.143),(.118,.185),(-.118,.185),(-.189,.143),(-.204,.071),(-.176,.025)]
def bread_layer(z, outside, centre, angle=0):
    c,s=math.cos(angle),math.sin(angle)
    poly=[(x*c-y*s,x*s+y*c) for x,y in outline]
    extrude('Baked crust',poly,z,z+.050,outside,.011)
    extrude('Soft inner crumb',[(x*.86,y*.85) for x,y in poly],z+.048,z+.054,centre,.002)
def sandwich(name, outside, center, grilled=False):
    group(name)
    bread_layer(.005,outside,center)
    box('Melting cheddar',(0,0,.062),(.319,.307,.046),cheese,.018,.13)
    bread_layer(.079,outside,center,-.10)
    if grilled:
        for x,y in [(-.086,-.052),(.057,-.058),(.096,.032),(-.019,.064)]:
            disk('Toasted spot',(x,y,.135),.024,.002,toast_dark,7,.0004)
group('Bread')
bread_layer(.004,crust,crumb)
group('ButterSpread')
box('Butter sheen',(0,0,.009),(.245,.229,.018),butter,.018,.13)
sandwich('RawSandwich',crust,crumb)
sandwich('ToastSandwich',crust,toast,True)
sandwich('OverdoneSandwich',toast_dark,spent,True)
group('Bell')
disk('Bell footing',(0,0,.02),.098,.036,stove)
lathe('Brass service dome',[(.08,.035),(.084,.058),(.074,.102),(.028,.125),(.002,.125)],bright)
disk('Bell plunger',(0,0,.139),.025,.020,bright,24)
# A second, narrow station keeps the soup tools and skillet visually distinct.
cabinet('SoupCounter',1.56,1.22)
tomato=material('Tomato red',(.70,.085,.040),0,.45)
soup=material('Tomato soup',(.68,.135,.032),0,.39)
basil=material('Fresh basil',(.15,.34,.055))
enamel=material('Blue enamel stockpot',(.09,.24,.34),.28,.34)
group('SoupPot')
lathe('Enamel pot',[(.002,.019),(.194,.019),(.229,.065),(.240,.286),(.235,.313),(.216,.309),(.212,.075),(.002,.076)],enamel)
ring('Steel rim',(0,0,.301),.231,.010,bright)
for x in (-.274,.274):
    ring('Loop handle',(x,0,.211),.054,.011,bright)
group('PotSoup')
disk('Simmering surface',(0,0,.028),.205,.03,soup)
for x,y,r in [(-.064,.062,.025),(.051,.056,.027),(.009,-.094,.031)]:
    disk('Tomato pieces',(x,y,.047),r,.011,tomato,15)
group('TomatoBowl')
lathe('Chopped tomato dish',[(.002,.009),(.158,.009),(.181,.045),(.187,.132),(.180,.139),(.166,.134),(.143,.046),(.002,.040)],mint)
for i,(x,y,z) in enumerate([(-.095,.055,.079),(.032,-.064,.085),(.07,.075,.078),(-.022,.010,.122),(-.079,-.06,.074),(.085,-.005,.103)]):
    box('Chopped tomato',(x,y,z),(.087,.074,.060),tomato,.014,i*.80)
group('Ladle')
box('Ladle handle',(.105,0,.05),(.33,.053,.050),red,.020)
box('Ladle neck',(-.11,0,.040),(.19,.036,.029),bright,.011)
lathe('Ladle scoop',[(.002,.006),(.053,.006),(.086,.029),(.093,.069),(.087,.078),(.079,.069),(.071,.030),(.002,.025)],chrome).location.x=-.189
group('SoupBowl')
lathe('Glazed soup bowl',[(.002,.014),(.111,.014),(.173,.048),(.224,.126),(.229,.168),(.219,.183),(.206,.170),(.175,.106),(.106,.056),(.002,.052)],porc)
ring('Jade bowl stripe',(0,0,.167),.221,.007,mint)
group('BowlSoup')
disk('Tomato soup serving',(0,0,.019),.199,.025,soup)
for i,(x,y) in enumerate([(.009,.046),(.033,.014),(-.032,-.018)]):
    box('Basil garnish',(x,y,.037),(.064,.031,.008),basil,.010,i*1.8)
cabinet('LemonadeCounter',1.22,1.22)
lemon=material('Fresh lemon',(.95,.73,.075))
lemonade=material('Cloudy lemonade',(.91,.65,.20),0,.31)
glass=material('Frosted pale blue glass',(.47,.65,.64),.06,.22)
group('LemonPitcher')
lathe('Ceramic lemonade pitcher',[(.002,.01),(.139,.01),(.182,.08),(.186,.252),(.169,.361),(.182,.393),(.155,.399),(.132,.351),(.153,.075),(.002,.053)],porc)
lathe('Blue lower glaze',[(.161,.043),(.181,.071),(.184,.103),(.184,.144)],glass)
ring('Pitcher handle',(.216,0,.214),.096,.023,porc).rotation_euler.x=math.pi/2
extrude('Pitcher spout',[(-.185,-.047),(-.257,-.026),(-.260,.026),(-.182,.044)],.351,.391,porc,.013)
disk('Pitcher contents',(0,0,.335),.139,.012,lemonade)
group('LemonGlass')
lathe('Frosted tumbler',[(.002,.012),(.083,.012),(.103,.030),(.127,.249),(.121,.263),(.109,.254),(.086,.041),(.002,.035)],glass)
ring('Polished glass lip',(0,0,.252),.117,.006,porc)
group('GlassLemonade')
lathe('Poured lemonade',[(.002,.030),(.084,.030),(.108,.188),(.110,.211),(.002,.211)],lemonade)
disk('Lemon garnish',(.101,.043,.217),.062,.026,lemon,24).rotation_euler.x=.39
for x,y in [(-.036,.019),(.041,-.017),(.002,-.043)]:
    box('Ice cube',(x,y,.209),(.053,.047,.037),porc,.010, x*8)
out=Path(__file__).with_name('cafe-kitchen-kit.glb')
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_apply=True,export_yup=True)
print('Wrote',out)
