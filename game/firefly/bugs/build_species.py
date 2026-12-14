"""Moonwater collection. Run in Blender 5.3, after build_bugs.py.
One painted surface per hinge. Axes and units match Part in build_bugs.py.
A vertex's fourth channel selects one of the three seeded paints or a lamp.
"""
from pathlib import Path
from math import cos, sin, pi, tau
import sys, json
import bpy
from mathutils import Vector as V

OUT = Path(__file__).parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(OUT))
from build_bugs import Part, xyz, face, palette, angles

species = json.loads((OUT.parents[1]/"network/browser/bug_catalog.json").read_text())["species"]
folder = OUT/"species"
folder.mkdir(exist_ok=True)
palette.update(Fog="bce1fa", Gold="ffc55d", Bronze="ad5837", Rose="ff8ca0",
               Pearl="f4fde7", Moss="45bb71", Night="162343", Lake="358ab0",
               Plum="852d69", Lime="b4ef63", Snow="e7edff", Plumage="623779",
               Ember="f06041", Sky="90fff5", Coal="36234c", ShellPink="ffc9cf")
B, T, S, I, C, L = "Body","Trim","Spot","Ink","Cream","Light"
Y, Z, X = V((0,1,0)), V((0,0,1)), V((1,0,0))
masks = {B:0., T:.25, S:.5, L:.75}


def color(key):
    rgb = palette[key] if key not in masks or key==L else 'ffffff'
    return [((int(rgb[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)]+[masks.get(key,1.)]


class Pivot(Part):
    def __init__(self, name, at=(0,0,0)):
        super().__init__(name,at)
        parts.append(self)

    def oval(self,p,r,c,n=8,rings=5):
        super().oval(p,r,c,n,rings)

    def dot(self,p,r,c):
        self.oval(p,(r,)*3,c,6,4)

    def rod(self,p,q,r,c,end=None,n=5):
        super().rod(p,q,r,c,end,n)

    def finish(self):
        vertices,faces,colors,index=[],[],[],{}
        for row,mat in zip(self.faces,self.paint):
            loop=[]
            for j in row:
                pos=tuple(round(v,5) for v in self.verts[j])
                key=(pos,mat)
                if key not in index:
                    index[key]=len(vertices)
                    vertices.append(pos)
                    colors.extend(color(mat))
                if index[key] not in loop:
                    loop.append(index[key])
            if len(loop)>=3: faces.append(loop)
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(vertices,[],faces)
        mesh.validate()
        mesh.color_attributes.new(name="Paint",type="BYTE_COLOR",domain="POINT").data.foreach_set("color",colors)
        obj=bpy.data.objects.new(self.name,mesh)
        obj.location=xyz(self.at)
        bpy.context.collection.objects.link(obj)


def crescent(m,p,r,thick,c,normal=Y):
    a=normal.orthogonal().normalized()*r
    b=normal.normalized().cross(a)
    m.line([V(p)+a*cos(t)+b*sin(t) for t in angles(14)+[tau]],thick,c,4)


def nut(m,p,r):
    m.oval(p,(r,r*1.19,r),"Honey")
    m.oval(p+Y*r*.62,(r*1.09,r*.57,r*1.09),"Bronze")
    m.rod(p+Y*r,p+Y*r*1.54+X*r*.23,r*.15,"Bark")
    m.leaf(p+Y*r*1.31,p+V((r*1.52,r*1.92,.018)),r*.41,"Moss")


def floret(m,p,r):
    for t in angles(6):
        m.leaf(p,p+(X*cos(t)+Z*sin(t))*r+Y*r*.24,r*.34,"Rose" if cos(t)>0 else "ShellPink",Y)
    m.dot(p+Y*.014,r*.26,"Gold")


def make_signal(k):
    # Origin-local effects. The motion sampler anchors these separately from the torso.
    if k not in (7,9,12,13,15,17,18,19,20,21,22,25,28): return
    for j in range(3 if k in (12,13,15,17,19) else 1):
        m=Pivot("Gift"+str(j))
        p=V((0,0,0))
        if k in (7,19):
            crescent(m,p,.225,.009,"Sky" if k==7 else "Gold",Y if k==7 else Z)
        elif k in (9,13):
            crescent(m,p,.104,.008,"Sky",Z)
            crescent(m,p,.102,.006,"Fog",X)
            m.dot((-.044,.064,.048),.024,L)
            m.dot((.045,-.079,.012),.013,"Sky")
        elif k==12: m.oval(p,(.135-j*.023,.062,.112-j*.017),["Lake","Fog","Gold"][j],7,4)
        elif k==15:
            for s in [-1,1]:
                m.rod(p,Y*.13*s,.053,L,.002)
                m.rod(p,X*.086*s,.033,"Gold",.001)
        elif k==17: floret(m,p,.22)
        elif k==18: m.leaf(X*-.122,X*.13+Y*.046,.083,"Rose",Z)
        elif k==20:
            m.dot(p,.049,"Honey")
            m.rod(p,Y*.31,.015,"Moss")
            for s in (-1,1):m.leaf(Y*.21,Y*.38+X*s*.18,.072,"Lime")
            floret(m,Y*.35,.113)
        elif k==21:
            m.rod(-Z*.49,Z*.49+Y*.27,.07,"Bark",.092,8)
            m.oval((0,.109,.48),(.199,.16,.178),"Bark")
            m.oval((0,.26,.48),(.174,.19,.146),"Bronze")
            nut(m,V((0,.48,.49)),.094)
        elif k==22:
            path=[V((.095*sin(t*pi),.0,t*.97-.49)) for t in [0,.25,.5,.75,1]]
            m.line(path,.078,"Bark",8)
            # Support both ends beyond the beetle's route around the middle.
            for s in [-1,1]:
                foot=V((0,-.414,s*.633))
                m.rod(foot,Z*s*.517,.103,"Bark",.069,7)
                m.rod(Z*s*.517,Z*s*.47,.076,"Bark")
                m.oval(foot,(.173,.11,.146),"Moss",7,4)
                for d in [-1,1]:
                    m.leaf(foot,foot+V((.217*d,.32,0)),.061,"Lime")
            for q in path:
                m.rod(q,q+Z*.025,.082,"Honey")
            m.leaf(path[1],path[1]+V((.26,.29,.04)),.081,"Moss")
        elif k==25:
            m.rod(p,Y*.32,.095,C,.057)
            m.oval(Y*.32,(.24,.13,.24),"Ember")
            for t in angles(6):m.dot((.143*cos(t),.407,.143*sin(t)),.039,C)
        elif k==28:
            for t in angles(8):
                m.leaf(p,p+(X*cos(t)+Z*sin(t))*.24,.041,L,Y)
            m.oval(p,(.143,.009,.143),"Gold")


def body(k,m,r,h,tail):
    if k==21:
        m.oval((0,.04,-.205),(.103,.103,.14),B)
        for i in range(3):
            m.oval((0,.04,-.255+i*.05),(.101,.101,.014),T if i==1 else I)
        m.rod((0,0,-.2),(0,0,.1),.035,I)
    elif k==12:
        # Conical case made of overlapping river pebbles.
        for j in range(5):
            z=-.028-.084*j
            w=.116-.013*j
            m.rod((0,0,z),(0,0,z-.088),w,"Bark",w*.89,8)
            for i,t in enumerate(angles(8)):
                m.oval((w*cos(t+j),w*sin(t+j),z),(.043,.045,.06),
                       ["Fog","Lake",B,"Honey",T,"Snow"][(i*5+j*3)%6],6,4)
    elif k in (7,8,10,11,14,22):
        for j in range(8):
            a,b=j/8,(j+1)/8
            p=V((0,a*a*h,-tail*a))
            q=V((0,b*b*h,-tail*b))
            w=r*(1-.56*a)
            m.rod(p,q,w,B if j%3 else S,w*.91,8)
            m.rod(q,q+Z*.014,w*.98,T if j%2 else C,n=8)
        if k in (8,11):
            m.oval(q,(.048,.042,.074),L if k==11 else T)
        if k in (10,14):
            for s in ([-1,0,1] if k==10 else [-1,1]):
                tip=q+V((s*.171,.027,-(.36 if k==10 else .147)))
                m.line([q,q+V((s*.076,.066,-.139)),tip],.009,C if k==10 else S)
                m.dot(tip,.018,T)
    else:
        m.oval((0,0,-tail*.44),(r,h,tail*.63),B,11,7)
        for j in range(4):
            z=-tail*(.18+.22*j)
            f=(1-((z+tail*.44)/(tail*.63))**2)**.5
            m.oval((0,0,z),(r*f+.005,h*f+.005,.024 if k!=4 else .045),
                   (I if j%2==0 else "Gold") if k==4 else (S if j%2 else T))
    m.oval((0,0,.077),(max(r*.83,.076),max(h*.79,.079),.115),B)
    if k==4:
        for i,t in enumerate(angles(15)):
            m.dot((.127*cos(t),.11*sin(t),.065),.049,"Gold" if i%2 else C)
    if k==6:
        for j in range(7):m.dot((0,.079,-j*.039),.026,L if j%2 else "Sky")
    if k in (17,24):
        top=V((0,.297,-.083))
        if k==24:
            m.rod((0,.052,.047),top,.085,S,.041)
            for s in [-1,0,1]:
                q=top+V((s*.123,.141 if not s else .086,-.046))
                m.rod(top,q,.04,"Gold",.009)
                m.dot(q,.035,L)
        else:
            m.leaf((0,.087,.14),(0,.245,-.33),.125,"Rose",X)
    if k in (5,23,27):
        for s in [-1,1]:
            m.leaf((0,.05,-.16),(.112*s,.137,-tail-.11),.058,S,Y)
    if k==27:
        for j in range(3):
            m.leaf((0,0,-.2),((j-1)*.09,.035,-.53+abs(j-1)*.105),.043,"Gold" if j!=1 else L,Y)

def head(k,r,h):
    y=.121 if k==18 else .041 if k in (24,25,17) else 0.
    p=V((0,y,.192))
    m=Pivot("Face",p)
    m.oval(p,(r,h,.099),B if k not in (3,5,9,28) else I,10,7)
    face(m,.262,y+.021,r*.7)
    if k==4:
        m.oval(p+Y*.091,(.109,.05,.102),"Gold")
        m.dot(p+Y*.14,.032,T)
    if k==18:
        m.rod((0,0,.09),p,.041,"Moss",.063)
        for s in [-1,1]:m.leaf(p,p+V((s*.182,.142,-.02)),.073,"ShellPink")
    if k in (15,20,27):
        a=p+V((0,-.04,.072))
        b=a+V((0,.061 if k==15 else -.035,.186))
        c=b+V((0,.095 if k==15 else -.092,.059))
        m.rod(a,b,.038 if k!=27 else .01,S,.024 if k!=27 else .008)
        m.rod(b,c,.024 if k!=27 else .008,T,.04 if k==15 else .011)
        if k==15:
            glow=Pivot("Glow",c)
            glow.oval(c,(.071,.098,.078),L)
            crescent(glow,c,.082,.012,"Gold")
            for s in [-1,1]:glow.rod(c,c+Y*.139*s,.044,"Gold",.001)
        if k==20:m.dot(c,.029,I)
        if k==27:
            # Extended proboscis is exposed only when drinking.
            straw=Pivot("Straw",c)
            straw.rod(c,c+V((0,-.44,.068)),.009,C,.006)
    if k==21:
        for s in [-1,1]:m.rod(p+V((s*.039,-.025,.059)),p+V((s*.068,-.046,.17)),.019,I,.009)
        nut(Pivot("Acorn",p+Z*.158),p+Z*.158-Y*.054+X*.072,.078)
    for side,s in (("L",1),("R",-1)):
        a=p+V((s*r*.46,h*.71,.017))
        w=Pivot("Feeler"+side,a)
        if k==22:
            def at(u):return a+V((s*(.31*u+.072*sin(pi*u)),.31*sin(2.83*u),.19*sin(u*tau)-.33*u))
            for j in range(13): w.rod(at(j/13),at((j+1)/13),.014-j*.00054,I if j%2 else T)
            w.dot(at(1),.023,C)
        else:
            d=V((s*(.106 if k!=21 else .171),.141 if k not in (7,8,11,10,25) else .069,.065))
            b=a+d*.55+Z*(.116 if k==21 else -.016)
            w.line([a,b,a+d],.011 if k not in (6,23) else .017,I,5)
            if k in (6,23,27,29):
                for j in range(6):
                    t=.21+.13*j
                    end=a+d*t+V((s*.067,.014,-.02))*(1-t*.56)
                    w.leaf(a+d*t,end,.015,T if j%2 else C)
            if k!=22:w.dot(a+d,.021 if k not in (3,13,15,24) else .034,L if k in (10,15,6) else T)


def legs(k,s,side,r,y,teams):
    for j in range(3):
        front=1-j
        p=V((s*min(.095,r*.54),-.025,.093-.09*j))
        m=teams[(j+int(s<0))%2]
        if k==18 and j==0:
            m=Pivot("Arm"+side,p)
            a=p+V((s*.124,.214,.13))
            b=a+V((s*.053,-.177,.101))
            m.rod(p,a,.026,"Moss",.021)
            m.rod(a,b,.045,"Rose",.017)
            m.leaf(a,b+Z*.062,.081,"ShellPink")
            m.rod(b,b+Y*.106+Z*.039,.023,"Gold",.003)
            continue
        if k in (17,24,25) and j==2:
            m=Pivot("Knee"+side,p)
            b=p+V((s*.12,.193 if k==25 else .119,-.156))
            c=V((s*.21,-y,-.38 if k==25 else -.255))
            m.rod(p,b,.047,B,.06)
            m.leaf(p,b,.047,T)
            m.rod(b,c,.019,S,.011)
            for u in (.34,.59,.78):
                q=b.lerp(c,u)
                m.rod(q,q+V((s*.032,.023,-.041)),.013,"Gold",.001)
        else:
            if k==7:
                b=p+V((s*[.119,.276,.226][j],.082,.147*front))
                c=V((s*[.3,.579,.457][j],-y,[.309,.035,-.409][j]))
            else:
                b=p+V((s*(.092+r*.21),.03 if k not in (21,12,22) else .076,front*.075))
                c=V((s*(.16+r*.55),-y,front*.194))
            m.rod(p,b,.016,I,.012)
            m.rod(b,c,.014,"Ink",.009)
            m.dot(b,.021,T)
            if k==4 and j==2:m.oval(b.lerp(c,.62),(.062,.069,.048),"Gold")
            if k in (9,18):m.leaf(b,c,.053,"Sky" if k==9 else "Rose",Z)
        m.rod(c,c+Z*.052,.017,T if k in (7,21) else I,.012)


def wing(m,a,s,outline,fill,inset,marks,edge=.012):
    # A fan of sculpted facets. All the pigment, ribs and spots are geometry.
    def at(x,z,y=0):return a+V((s*x,y+.096*x+.012*sin(9*x+4*z),z))
    rim=[at(*v) for v in outline]
    mid=sum(rim,V())/len(rim)+Y*.041
    inner=[mid.lerp(p,.86) for p in rim]
    m.strip(rim,inner,I)
    for j,p in enumerate(inner):
        m.face([p,inner[j-1],mid],fill[j%len(fill)])
        if inset and j>0 and j%2:
            m.rod(mid+Y*.003,p+Y*.003,edge*.54,inset,.003,4)
    if edge>.01:m.line(rim+[rim[0]],edge,I,4)
    for x,z,r,c in marks:
        p=at(x,z,.04)
        m.oval(p,(r,.014,r*.92),c,9,4)
        if r>.052:
            m.oval(p+Y*.012,(r*.71,.012,r*.68),I,8,4)
            m.oval(p+Y*.023,(r*.346,.009,r*.34),L if c==T else B,7,4)


def wings(k,s,side,r,tail):
    if k in (7,12,18,21,25):return
    a=V((s*.051,.066,.065))
    if k in (3,5,9,20,22,28):
        # Paired domed elytra with different profiles and elevated inlays.
        a=V((s*.024,.093,.088))
        m=Pivot("Shell"+side,a)
        w={3:.117,5:.086,9:.118,20:.097,22:.079,28:.145}[k]
        h=.129 if k in (3,28) else .081
        p=V((s*w*.719,.038,-tail*.41))
        m.oval(p,(w,h,tail*.74),B,12,7)
        for j in range(5):
            t=.6*j-1.2
            q=p+V((s*w*.62*sin(t*4),h*(.92-.185*abs(t)),tail*.44*sin(t)))
            if k==3:m.oval(q,(.038,.011,.035) if j%2==0 else (.031,.009,.028),I,9,4)
            elif k==9:m.leaf(q-Z*.059,q+Z*.045,.033,"Sky",Y)
            elif k==20:m.dot(q,.025,"Rose" if j%2 else T)
            elif k==28:m.leaf(p+Y*h,q+X*s*.064,.029,"Gold",Y)
            else:m.dot(q,.022,T if j%2 else S)
        if k==28:
            for t in angles(12):
                q=p+V((w*cos(t),.022,tail*.732*sin(t)))
                m.dot(q,.037,"Gold" if cos(6*t)>0 else T)
        if k==5:m.dot(p+Y*h,.046,C)
        m=Pivot("Wing"+side,a)
        wing(m,a,s,[(0,.016),(.27,.05),(.401,-.09),(.3,-.21),(.13,-.22),(0,-.145)],["Fog",T,"Pearl"],C,[],.007)
        return
    m=Pivot("Wing"+side,a)
    if k in (4,8,10,11,14,16,19,27):
        length={4:.318,8:.58,10:.357,11:.502,14:.276,16:.457,19:.379,27:.459}[k]
        sweep={4:.164,8:.005,10:.117,11:.231,14:.332,16:.244,19:.296,27:.282}[k]
        width={4:.115,8:.074,10:.142,11:.048,14:.08,16:.139,19:.145,27:.113}[k]
        for j in range(2):
            if j:
                a=a-Z*.098
                m=Pivot("Hind"+side,a)
                length*=.94 if k in (8,11) else .74
                width*=.91
                sweep+=.147 if k in (8,11) else .115
            tip=(length,-sweep)
            pts=[(0,0),(length*.41,-sweep*.32+width*.74),
                 (length*.82,-sweep*.76+width*.85),tip,(length*.86,-sweep*.97-width*.62),
                 (length*.46,-sweep*.55-width),(0,-.061)]
            col={4:C,8:"Sky",10:"Snow",11:T,14:"Fog",16:"ShellPink",19:"Honey",27:S}[k]
            wing(m,a,s,pts,[col,B if k in (11,27) else "Pearl",col,T],I,
                 [(length*.8,-sweep*.82,.034,S if k!=11 else L)],.008)
            if k in (16,19,8,11):
                for i in range(1,6):
                    t=i*.135+.11
                    p=a+V((s*length*t,.018+length*t*.096,-sweep*t))
                    m.rod(p-Z*width*.67,p+Z*width*.62+X*.029*s,.005,I if k==19 else T,n=4)
            if k==19 and j:
                drum=Pivot("Drum"+side,(s*.118,0,-.091))
                drum.oval(drum.at,(.067,.086,.095),"Gold")
        return

    if k in (13,15,17,24):
        width=.147 if k!=15 else .24
        wing(m,a,s,[(0,.02),(width,.037),(width*1.53,-.131),
             (width*1.28,-.284),(.075,-.383),(0,-.23)],
             [B,("Rose" if k==17 else S),B,T],C,[(.12,-.176,.049,C),(.092,-.23,.031,S)])
        return
    if k==29:
        for j in range(6):
            if j:
                m=Pivot("Plume"+str(j)+side,a)
            end=a+V((s*(.56-j*.038),.021,-.045))
            m.rod(a,end,.011,S,.005)
            for i in range(9):
                p=a.lerp(end,i/10)
                for z in (-1,1):
                    tip=p+V((.097*s,.018,.039*z*(1.-.048*i)))
                    m.leaf(p,tip,.017,C if (i+j)%3==0 else (B if j%2 else T),Y)
        return
    if k==23:
        wing(m,a,s,[(0,.078),(.18,.212),(.46,.253),(.623,.164),(.503,.112),(.589,.03),(.464,-.113),(.159,-.217),(.018,-.166)],
             [B,S,"Bronze",B,"Ember",T],C,[(.37,.04,.115,"Gold"),(.521,.14,.026,L),(.177,.065,.047,C)])
        m=Pivot("Hind"+side,a)
        wing(m,a,s,[(0,-.014),(.28,-.074),(.46,-.16),(.414,-.341),(.245,-.418),(.038,-.298)],
             [B,"Ember",S,"Bronze"],T,[(.269,-.242,.075,C)])
    elif k==26:
        wing(m,a,s,[(0,0),(.193,.153),(.525,.234),(.54,.072),(.469,.011),(.483,-.054),(.26,-.171),(0,-.083)],
             [T,"Sky",S,"Rose",B,"Gold",B],I,[(.37,.07,.045,B),(.261,.073,.043,C),(.445,.148,.034,L)])
        m=Pivot("Hind"+side,a)
        wing(m,a,s,[(0,-.02),(.282,-.046),(.43,-.153),(.363,-.218),(.395,-.293),(.298,-.303),(.351,-.527),(.22,-.327),(.064,-.327)],
             [S,B,T,B,"Lake","Gold"],I,[(.25,-.219,.063,T),(.133,-.214,.037,L)])
    elif k==6:
        wing(m,a,s,[(0,.042),(.151,.14),(.439,.176),(.579,.104),(.442,-.088),(.251,-.141),(.04,-.113)],
             [B,"Sky",B,T],C,[(.337,.033,.068,"Gold")])
        m=Pivot("Hind"+side,a)
        wing(m,a,s,[(0,0),(.237,-.042),(.393,-.147),(.31,-.26),(.135,-.359),(.041,-.203)],
             [B,"Sky",T],C,[(.198,-.173,.058,"Sky")])
        p=a+V((s*.156,.014,-.287))
        m=Pivot("Train"+side,p)
        prev=p
        for i in range(7):
            q=p+V((s*(.135*sin(i*.46)+.043*i),.058*sin(i*.88),-(i+1)*.057))
            m.rod(prev,q,.037-.003*i,B if i<5 else T,.034-.003*i)
            prev=q
        m.leaf(prev+Z*.057,prev-Z*.067,.05,L,Y)
    else:
        raise ValueError(k)


# Thorax width, depth and abdomen length are independent of the face and eye spacing.
sizes=[
 (.149,.128,.234),(.144,.123,.292),(.098,.075,.344),(.083,.071,.284),
 (.039,.039,.317),(.052,.038,.54),(.142,.088,.286),(.043,.058,.279),(.038,.092,.484),
 (.075,.055,.38),(.114,.103,.207),(.057,.043,.35),(.085,.076,.242),
 (.052,.053,.3),(.083,.078,.22),(.047,.051,.335),(.093,.094,.281),(.112,.098,.251),
 (.065,.067,.252),(.072,.047,.323),(.091,.087,.308),(.092,.081,.228),
 (.078,.083,.328),(.061,.057,.284),(.086,.089,.364),(.147,.092,.236),(.033,.048,.345)]
assert len(sizes)==len(species)-3
for k,(r,h,tail) in enumerate(sizes,3):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts=[]
    body(k,Pivot("Coat"),r,h,tail)
    head(k,max(.072,min(.119,r*1.14)),max(.065,min(.102,h)))
    teams=[Pivot("StepA"),Pivot("StepB")]
    for side,s in (("L",1),("R",-1)):
        legs(k,s,side,r,min(.209,species[k]["height"]/1.22) if not species[k]["flyer"] else .143,teams)
        wings(k,s,side,r,tail)
    make_signal(k)
    assert len({p.name for p in parts})==len(parts)
    for part in parts:part.finish()
    key=species[k]["model"]
    print("Rig",k,key,len(parts),sum(len(p.faces) for p in parts))
    bpy.ops.export_scene.gltf(filepath=str(folder/(key+".glb")),export_format='GLB',
        export_yup=True,export_materials='NONE',export_vertex_color='ACTIVE',
        export_animations=False,export_cameras=False)
