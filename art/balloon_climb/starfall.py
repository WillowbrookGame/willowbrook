"""Starfall • sculpt the HALO terminal, sail, rings and cinematic cast.
Launch this from the project root with Blender 5.3 in background mode.
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
sys.dont_write_bytecode=True
import wonders as kit
from wonders import *
from math import sqrt, exp
ice='e5f3ff';metal='7699c5'; void='101839'; fuel='ff5a21';lit='65fff5'
apricot='ff9743'; alloy='445993'; teal='02849f';plum='492b77';aero='2346af'
def face(p,w,h,c):
    x,y,z=p
    tile([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],c)
def disc(p,r,c,n=16):
    for a,b in circle(n):
        tile([p,V(p)+V((cos(a)*r,sin(a)*r,0)),V(p)+V((cos(b)*r,sin(b)*r,0))],c)
def end(name):
    finish(name,name)
def arc(r,w,z,c,start,span,n=5,mid=0):
    def pt(a,t):return (cos(a)*t,mid+sin(a)*t,z)
    for i in range(n):
        a=start+span*i/n;b=a+span/n
        tile([pt(a,r),pt(a,r+w),pt(b,r+w),pt(b,r)],c)
def insignia():
    # A brass winged parachute. Negative space between the shroud lines.
    for s in SIDES:
        for j in range(3):
            with at((s*(1.33-j*.14),.05-j*.22,0),rz=s*12):
                box((0,0,0),(1.03-j*.14,.14,.15),GOLD)
                face((0,.018,.078),.94-j*.14,.056,LIGHT)
    for j in range(9):
        x=(j-4)*.19
        y=.45-.56*x*x
        with at((x,y,0),rz=-x*51):
            oval((0,0,0),(.137,.26,.17),[SNOW,RED,RED,GOLD,SNOW,GOLD,RED,RED,SNOW][j],8,4)
        if j%2==0: rod((x,y-.09,0),(0,-.51,.06),.024,CREAM,n=4)
    disc((0,-.51,.08),.32,void)
    jewel((0,-.51,.11),.31,GOLD,5)
def lock():
    # Pressure casing with an inset runway of luminous tiles.
    with at((0,2.23,0)):
        hoop((0,0,0),2.62,.86,void,40,.63)
        hoop((0,0,.12),3.38,.2,metal,40,.34)
        hoop((0,0,.21),2.86,.48,lambda i:ice if i%8 not in (0,7) else fuel,40,.35)
        for i in range(40):
            a=i*TAU/40
            arc(2.65,.113,.332,lit if i%5 else SNOW,a+.012,TAU/40-.024,2)
            arc(2.80,.036,.337,SKY,a,TAU/40,1)
            arc(3.47,.051,.394,SKY if i%4 else GOLD,a,.127,1)
            with at((3.137*cos(a),3.137*sin(a),.41),rz=i*9):
                face((0,0,0),.439,.025,alloy)
        for i in range(8):
            with at(rz=i*45):
                box((3.39,0,.15),(.57,.61,.79),INK)
                box((3.39,0,.36),(.61,.49,.48),ice if i%2 else fuel)
                face((3.39,0,.61),.44,.23,void)
                for j in [-1,0,1]:face((3.39+j*.126,0,.62),.064,.16,lit)
    for s in SIDES:
        box((3.32*s,.97,0),(.82,2,1.41),alloy)
        box((3.32*s,1.07,.29),(.95,1.84,1.03),ice)
        box((3.32*s,.21,.44),(1.22,.43,1.33),INK)
        face((3.32*s,1,.818),.71,.87,void)
        for n in range(3):
            face((3.32*s,.76+n*.24,.828),.46,.109,lit)
        with at((4.32*s,.9,-.18)):
            form((0,0,0),[(-1.2,.44),(-.93,.32),(-.66,.54),(1.45,.54),(1.62,.49),(2.24,.2),(2.34,0)],
                lambda k,j:[alloy,void,ice,fuel,ice,metal][j],10)
            for y in [-.54,.37,1.12]:pole((0,y,0),.14,.56,BLUE,n=10)
            box((0,.86,.524),(.25,.66,.08),void)
            face((0,.86,.57),.116,.53,lit)
            pole((0,2.26,0),.86,.032,ice,n=5)
            oval((0,3.12,0),.11,RED,7,4)
            rod((0,1,0),(4.6*s,1,0),.109,GOLD)
            for k in range(5):
                x=s*(1.08+k*.751)
                box((x,1,-.02),(.72,1.98,.12),metal)
                for j in range(5):
                    face((x,.25+j*.379,.05),.651,.33,'345ac3' if (j+k)%2==0 else aero)
                    face((x,.25+j*.379,.058),.037,.32,SKY)
    end('Airlock')
    for i in range(6):
        a=TAU*i/6
        arc(2.515,.097,.32,lit,a,.70,7)
        arc(2.475,.03,.32,SNOW,a,.70,7)
        for j in range(4):
            arc(2.49,.10,.32,GOLD,a+.75+j*.064,.038,1)
    end('Rotor')
    insignia()
    end('Badge')
    for s in SIDES:
        form((s*4.32,-.32,-.18),[(-1.85,0),(-.9,.25),(-.27,.39),(.1,.38)],
             lambda k,j:[(BLUE,SKY),(SKY,CYAN),(lit,SNOW)][j],10)
    end('Burn')
def foil():
    # Ribbed airfoil. Top and bottom profiles meet at a taut trailing edge.
    palette=[void,aero,teal,lit,ice,RED,fuel,apricot,GOLD,apricot,fuel,RED,ice,lit,teal,aero,void]
    # Each fan ends in a buckle outside the pilot's shoulders.
    def buckle(s):return (s*.625,1.13,.32)
    for i,color in enumerate(palette):
        def cloth(u,v,top=True):
            x=(i-8.5+u)*.298
            h=4.43-.183*x*x
            camber=.295*abs(sin(v*pi))**.62+.072*sin(u*pi)*(.42+sin(v*pi))
            return (x,h+(camber if top else -.052*sin(v*pi)),.96-2.06*v+.095*abs(x))
        for a in range(3):
            u=a/3;u1=(a+1)/3
            for j in range(5):
                v=j/5;v1=(j+1)/5
                pigment=ink=color
                if j==0 and i not in (0,16):pigment=ice if i in (4,12) else RED if 4<i<12 else BLUE
                if j==4:pigment=ice if i%2 else color
                poly([cloth(u,v),cloth(u1,v),cloth(u1,v1),cloth(u,v1)],pigment,fade=tint(pigment,SNOW,.20 if a==1 else 0))
        for j in range(5):
            a=j/5;b=(j+1)/5
            for u in [0,1] if i in [0,16] else [0]:
                poly([cloth(u,a),cloth(u,b),cloth(u,b,False),cloth(u,a,False)],void)
            poly([cloth(0,a,False),cloth(0,b,False),cloth(1,b,False),cloth(1,a,False)],color)
        if i in [0,2,4,6,10,12,14,16]:
            s=-1 if i<8 else 1
            for j in [.18,.88]:
                rod(buckle(s),cloth(.5,j,False),.014,void,n=4)
    for s in SIDES:
        # The small loops clip to the pack, not to the helmet.
        clip=(s*.22,.75,.43)
        bend=(s*.454,.845,.35)
        rod((s*.19,.69,.21),clip,.046,INK,n=5)
        rod(clip,bend,.054,INK,n=6)
        rod(bend,buckle(s),.055,INK,n=6)
        rod((s*.48,.887,.39),(s*.58,1.07,.37),.022,fuel,n=5)
        oval(buckle(s),(.088,.081,.071),GOLD,8,4)
        oval(clip,(.071,.082,.063),metal,8,4)
    end('Parafoil')
def pack():
    box((0,0,0),(.59,.65,.27),void)
    box((0,.03,.135),(.52,.56,.12),fuel)
    box((0,.04,.196),(.43,.39,.03),ice)
    disc((0,.04,.22),.193,NAVY)
    jewel((0,.04,.227),.16,GOLD,5)
    for s in SIDES:
        pole((s*.311,-.26,0),.56,.074,ice,n=8)
        pole((s*.311,-.17,0),.28,.078,TEAL,n=8)
        box((s*.18,.27,-.118),(.086,.108,.38),INK)
    end('Rig')
def gate(gold):
    with at(rx=-90):
        col=GOLD if gold else '18ffdf'
        accent=fuel if gold else SKY
        hoop((0,0,0),1,.175,void,40,.061)
        for i in range(8):
            a=TAU*i/8
            arc(1.009,.117,.033,accent,a,pi/4,5)
            arc(1.007,.073,.034,col,a,pi/4,5)
            arc(1.147,.013,.035,col,a+.04,.69,6)
            arc(1.026,.019,.035,SNOW,a+.18,.49,4)
            with at(rz=i*45):
                box((1.114,0,.05),(.24,.128,.087),void)
                face((1.105,0,.096),.157,.112,SNOW)
                tile([(.89,0,.109),(1.042,-.096,.109),(1.042,.096,.109)],void)
                tile([(.924,0,.111),(1.037,-.065,.111),(1.037,.065,.111)],col)
                if i%2==0:
                    for j in [-1,1]:
                        tile([(1.19,j*.057,.078),(1.22,j*.28,.044),(1.12,j*.061,.076)],accent)
                    if gold:jewel((1.124,0,.107),.087,apricot,5)
                arc(.39,.014,.02,SNOW,a,.23,3)
    end('Solar' if gold else 'Gate')
def spaceplane():
    # Stubby delta lifting body with a deep blue glazing ribbon.
    with at(rx=90):
        form((0,0,0),[(-2.9,.78),(-2.4,1.11),(-1.9,1.23),(.65,1.11),(1.33,1.),(2.55,.64),(3.15,.37),(3.46,0)],
            lambda k,j:[alloy,fuel,ice,ice,ice,void,void][j] if k<9 else [void,alloy,NAVY,void,void,void,void][j],18,.83)
    oval((0,.69,1.11),(.84,.65,1.51),void,16,7)
    oval((0,.764,1.15),(.81,.625,1.421),'1864ab',16,7)
    oval((-.32,1.3,1.37),(.142,.071,.68),CYAN,9,4)
    for s in SIDES:
        points=[(.7,0,1.5),(4.27,0,-1.76),(4.23,0,-2.16),(.82,0,-2.52)]
        for top in [0,-.24]:
            poly([(s*x,top,z) for x,y,z in points],ice if top==0 else void,(0,1,0))
        for i in range(4):
            a,b=[V((x*s,y,z)) for x,y,z in [points[i],points[(i+1)%4]]]
            poly([a,b,b-V((0,.24,0)),a-V((0,.24,0))],void)
        tile([(s*3,.018,-.645),(s*4.27,.018,-1.76),(s*4.23,.018,-2.16),(s*3,.018,-2.25)],fuel)
        with at((s*2.36,.05,-1.19),rx=-90,s=.33):
            disc((0,0,0),1,BLUE);jewel((0,0,.018),.9,SNOW,5)
        with at((s*1.15,.42,-1.85),rz=-s*16):
            poly([(-.05,0,.9),(-.05,1.67,-.73),(-.05,1.67,-1.3),(-.05,0,-.92)],ice)
            rod((0,0,.9),(0,1.67,-.73),.067,fuel,n=5)
            rod((0,1.67,-1.31),(0,1.67,-.72),.078,fuel,n=5)
        with at((s*.68,-.24,-2.23),rx=-90):
            form((0,0,0),[(-.65,.44),(-.44,.56),(.58,.56),(.84,.53),(1.19,.46),(1.32,.42)],lambda i,j:[metal,ice,RED,void,metal][j])
            pole((0,1.3,0),.024,.38,SKY,n=12)
            pole((0,1.33,0),1.8,.288,CYAN,.008,n=10,d=VIOLET)
    end('Comet')
def crew():
    # A goggle-wearing bear from the launch balloon, now in a pressure suit.
    oval((0,-.22,0),(.66,.79,.52),ice,16,8)
    box((0,-.27,.476),(.68,.51,.134),aero)
    box((0,-.26,.551),(.54,.34,.064),void)
    jewel((0,-.26,.589),.163,GOLD,5)
    for z in [-.39,.03,.41]:
        face((-.21,z*.23-.257,.59),.057,.046,lit)
    pole((0,.246,0),.213,.715,fuel,n=18)
    oval((0,1.,0),(1.055,1.052,.915),ice,22,13)
    oval((0,1.02,.39),(1.01,.914,.673),GOLD,22,13)
    oval((0,1.02,.49),(.947,.848,.59),void,22,13)
    oval((0,1.,.616),(.877,.756,.51),'9f4f2b',22,12)
    oval((0,.925,.794),(.811,.649,.436),'da803b',20,10)
    oval((0,.735,1.184),(.415,.29,.138),'ffd694',16,7)
    oval((0,.842,1.319),(.144,.104,.082),void,12,6)
    ribbon([(-.147,.719,1.313),(-.09,.65,1.316),(0,.637,1.323),(.09,.65,1.316),(.15,.716,1.313)],.028,void)
    for s in SIDES:
        oval((s*.84,1.727,.013),.33,ice,12,7)
        oval((s*.846,1.751,.18),.232,fuel,12,6)
        oval((s*.368,1.031,1.176),(.113,.143,.085),void,12,6)
        oval((s*.368-.034,1.086,1.25),.036,SNOW,8,4)
        oval((s*.531,.826,1.127),(.112,.056,.036),ROSE,10,4)
        with at((s*.35,1.534,1.009),ry=s*16):
            hoop((0,0,0),.238,.068,GOLD,20,.189)
            oval((0,0,.049),(.24,.24,.093),aero,12,7)
            jewel((-.041,.026,.144),.145,CYAN,4)
        with at((.958*s,1.012,0),ry=s*90):
            hoop((0,0,0),.264,.087,void,18,.24)
            disc((0,0,.134),.271,fuel)
            jewel((0,0,.14),.21,SNOW,5)
        with at((.414*s,-.707,-.05),rz=s*24):
            pole((0,-.76,0),.89,.28,ice,n=12)
            pole((0,-.51,0),.13,.3,BLUE,n=12)
            oval((0,-.803,.046),(.317,.314,.399),void,12,6)
            oval((0,-.761,.1),(.323,.266,.39),fuel,12,6)
    end('Cosmo')
    for s in SIDES:
        with at(rz=-s*90):
            pole((0,-.07,0),.78,.248,ice,n=12)
            oval((0,.02,0),.263,BLUE,12,6)
            pole((0,.33,0),.09,.259,metal,n=12)
            pole((0,.635,0),.118,.27,fuel,n=12)
            oval((0,.943,0),(.267,.344,.274),void,12,7)
            oval((s*.197,.909,.16),.136,void,10,5)
        end('Left' if s<0 else 'Right')

def export(c,file):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in c.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/file),export_format='GLB',use_selection=True,
        export_normals=False,export_texcoords=False,export_materials='NONE',
        export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
        export_cameras=False,export_animations=False,export_skins=False,export_morph=False)
    print(file,[(o.name,len(o.data.loop_triangles)) for o in c.objects],flush=True)

def cast():
    spaceplane()
    satellite()
    end('Scout')
    crew()
def fabric():
    foil()
    pack()
def loops():
    gate(True)
    gate(False)
groups=[('01 • Launch door',lock,'airlock.glb'),('02 • Silks',fabric,'canopy.glb'),
    ('03 • Sky gates',loops,'rings.glb'),('04 • Flight crew',cast,'couriers.glb')]
layout=dict(Airlock=(0,0,0),Badge=(0,0,2.74),Rotor=(0,0,2.23),Burn=(0,0,0),
    Parafoil=(-9,0,0),Rig=(-9,0,1),Solar=(8,-2,2),Gate=(8,2,2),
    Cosmo=(0,-6,2.4),Left=(-.57,-6,2.4),Right=(.57,-6,2.4),
    Comet=(10,10,4),Scout=(-7,10,4))
rebake='rebake' in sys.argv
if not rebake:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    kit.palette=bpy.data.materials.new('Starfall • baked skylight')
    kit.palette.use_nodes=True
    nodes=kit.palette.node_tree.nodes
    links=kit.palette.node_tree.links
    shader=nodes.new('ShaderNodeEmission')
    attr=nodes.new('ShaderNodeVertexColor')
    attr.layer_name='Pigment'
    links.new(attr.outputs[0],shader.inputs[0])
    links.new(shader.outputs[0],nodes.get('Material Output').inputs[0])
    nodes.remove(nodes.get('Principled BSDF'))
    bpy.context.scene.view_settings.view_transform='Standard'
    begin()
    kit.rng=Random(311)
for i,(title,fn,name) in enumerate(groups):
    if not rebake:
        kit.region=i
        kit.collection=c=bpy.data.collections.new(title)
        bpy.context.scene.collection.children.link(c)
        fn()
    else:
        c=bpy.data.collections[title]
        for ob in c.objects:ob.location-=V(layout[ob['art_role']])
    try:export(c,name)
    finally:
        for ob in c.objects:ob.location+=V(layout[ob['art_role']])
if not rebake:
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                vp=area.spaces.active
                vp.shading.color_type='TEXTURE';vp.shading.light='FLAT'
                vp.overlay.show_overlays=False
                vp.region_3d.view_distance=14
                vp.region_3d.view_location=(0,-1,2.6)
                vp.region_3d.view_rotation=Matrix.Rotation(1.23,3,'X').to_quaternion()
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT.parent/'Starfall.blend'),compress=True)
