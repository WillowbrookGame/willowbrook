"""Rebuild original Skyhill low-poly GLBs with Python 3 (no dependencies)."""
import json
import math
from pathlib import Path
import random
import struct
import zlib

OUT = Path(__file__).parent
rng = random.Random(814)
MOSS = ("477547", "568348", "5c894d", "63904e", "558251")
STONE = ("526366", "657776", "6c807b", "758780", "485c62", "607570")
WOOD = ("95643c", "a67649", "b37f51", "be8a58", "9f6c43")
GRASS = ("688f48", "72964b", "72984d", "75984f", "69924d")
MEADOW = ("8ba750", "8eab55", "91ad59", "89a853", "93ab56")

def palette_png(colors):
    def chunk(kind, data):
        return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data))
    return (bytes.fromhex("89504e470d0a1a0a")
            + chunk(b"IHDR",struct.pack(">IIBBBBB",len(colors),1,8,2,0,0,0))
            + chunk(b"IDAT",zlib.compress(bytes(1)+b"".join(bytes.fromhex(c) for c in colors)))
            + chunk(b"IEND",b""))

class Mesh:
    def __init__(self):
        self.p, self.n, self.c = [], [], []

    def tri(self, a, b, c, color, outside):
        ab = tuple(y-x for x, y in zip(a,b))
        ac = tuple(y-x for x, y in zip(a,c))
        n = tuple(ab[i-2]*ac[i-1] - ab[i-1]*ac[i-2] for i in range(3))
        mag = math.sqrt(sum(t*t for t in n))
        if mag < 1e-8:
            return
        n = tuple(t/mag for t in n)
        if sum(u*v for u,v in zip(n,outside)) < 0:
            b,c = c,b
            n = tuple(-t for t in n)
        self.p.extend((a,b,c))
        self.n.extend((n,)*3)
        self.c.extend((color,)*3)

    def quad(self, a, b, c, d, color, outside, color2=None):
        self.tri(a,b,c,color,outside)
        self.tri(a,c,d,color2 or color,outside)

    def save(self, name, *, double=False, emission=None, collision=False):
        palette=sorted(set(self.c))
        uvs={color:(i+.5)/len(palette) for i,color in enumerate(palette)}
        raw = b"".join(struct.pack("<3f",*v) for table in (self.p,self.n) for v in table)
        raw += b"".join(struct.pack("<2f",uvs[color],.5) for color in self.c)
        count=len(self.p)
        png=palette_png(palette)
        mat={"pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.95,"baseColorTexture":{"index":0}}, "doubleSided":double}
        if emission:
            mat["emissiveFactor"]=emission
        doc={
            "asset":{"version":"2.0","generator":"Willowbrook Skyhill scenery"},
            "scene":0, "scenes":[{"nodes":[0]}], "nodes":[{"name":name+("-col" if collision else ""),"mesh":0}],
            "meshes":[{"name":name,"primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"TEXCOORD_0":2},"material":0}]}],
            "materials":[mat],"buffers":[{"byteLength":len(raw)+len(png)}],
            "images":[{"bufferView":3,"mimeType":"image/png"}],
            "textures":[{"source":0,"sampler":0}],
            "samplers":[{"magFilter":9728,"minFilter":9728,"wrapS":33071,"wrapT":33071}],
            "bufferViews":[{"buffer":0,"byteOffset":k*count*12,"byteLength":count*(8 if k==2 else 12),"target":34962} for k in range(3)]
                           + [{"buffer":0,"byteOffset":len(raw),"byteLength":len(png)}],
            "accessors":[{"bufferView":k,"componentType":5126,"count":count,"type":"VEC2" if k==2 else "VEC3"} for k in range(3)]
        }
        for which, fun in (("min",min),("max",max)):
            doc["accessors"][0][which]=[fun(c) for c in zip(*self.p)]
        raw+=png
        raw+=bytes(-len(raw)%4)
        js=json.dumps(doc,separators=(",",":")).encode("ascii")
        js+=b" "*(-len(js)%4)
        (OUT/(name+".glb")).write_bytes(struct.pack("<4sII",b"glTF",2,28+len(js)+len(raw))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(raw),b"BIN\0")+raw)

def ring(m, first, second, colors):
    for i,a in enumerate(first):
        j=(i+1)%len(first)
        b,c,d=first[j],second[j],second[i]
        m.quad(a,b,c,d,rng.choice(colors),(a[0]+b[0],0,a[2]+b[2]),rng.choice(colors))

def cap(m, points, y, colors):
    for i,a in enumerate(points):
        m.tri(a,points[(i+1)%len(points)],(0,y,0),rng.choice(colors),(0,1,0))

def cliff(name,w,h,d,top=True):
    m=Mesh()
    # Near-vertical rock strata preserve the silhouette of the collision proxy.
    profile=[(-1,-.945),(-.91,-1),(-.28,-1),(.33,-1),(.92,-1),(1,-.94),(1,.03),(1,.95),(.91,1),(.17,1),(-.33,1),(-.92,1),(-1,.944),(-1,.03)]
    levels=[]
    for row,(height,taper) in enumerate(((-.5,1),(-.26,1),(-.04,.996),(.20,1),(.427,1),(.5,.982))):
        levels.append([(x*w/2*taper, (height+(rng.uniform(-.065,.065) if 0<row<5 else 0))*h,z*d/2*taper) for x,z in profile])
    for i in range(len(levels)-1):
        ring(m, levels[i],levels[i+1], MOSS if top and i==4 else STONE)
    if top:
        cap(m,levels[-1],h/2,MOSS)
    else:
        cap(m,levels[-1],h/2,STONE)
    m.save(name)

def ground(name,w,d,y,palette,meadow=False, *, save=True):
    m=Mesh()
    x_count, z_count = (12,14) if meadow else (15,16)
    grid=[]
    for row in range(z_count+1):
        grid.append([(w*(i/x_count-.5)+(rng.uniform(-1.6,1.6) if 0<i<x_count else 0),y,d*(row/z_count-.5)+(rng.uniform(-1.7,1.7) if 0<row<z_count else 0)) for i in range(x_count+1)])
    for row in range(z_count):
        for i in range(x_count):
            a,b,c,e=grid[row][i],grid[row][i+1],grid[row+1][i+1],grid[row+1][i]
            m.quad(a,b,c,e,rng.choice(palette),(0,1,0),rng.choice(palette))
    if save:
        m.save(name)

def valley_landscape():
    m = Mesh()
    # Coordinates match the world course; the mesh origin remains on ValleyFloor.
    # Keep the approach, windsock bases, waterfall pool, and touchdown lane level.
    xs = [-132,-112,-94,-77,-63,-52,-46,-39,-30,-20,-10,0,10,20,34.5,39,46,52,63,77,94,112,132,148,160,169,175,190,207,226,250]
    zs = [-225,-204,-190,-178.5,-166,-151,-135,-119,-103,-87,-71.5,-62,-52,-42,-32,-22,-12,0,15,32,54,75]
    palette = ("72994f","72964d","77994f","69924b","6f984b")
    high = ("507a40","5c8243","648947","567d42")
    apron = ("89a753","87a451","89a653","86a451")
    grid, old_grid = [], []
    east_rng = random.Random(1582)
    for z in zs:
        row, old_row = [], []
        for x in xs:
            # Low shoulders give the valley a gradual edge without raising either flight route.
            shoulder = max(0.0, (abs(x)-51)/63)
            fore = .58 + .26*math.sin(z*.030+x*.045) + .18*math.cos(z*.047)
            height = shoulder**1.5 * max(.13,fore)*31
            clearance = max(0.0,abs(x)-47.0, abs(z+125.0)-53.5)
            blend = max(0.0, 1.0-clearance/13.0)
            if abs(x)>59 or not -192<z<-64:
                blend *= min(1.0, max(0.0, 1.0-(abs(x)-47)/16.0))
            height=max(height, blend*.96)
            # Align the creek's landing basin with the existing water level.
            if 19<=x<=43 and -46<=z<=-19:
                height=0.0
            old_row.append(height + 2.5)
            if x > 63:
                # Blend the old valley into an open basin and raise the outer foothills.
                t = min(1.0, (x-63)/28)
                blend_east = t*t*(3-2*t)
                foothill = max(0.0, (x-150)/90)
                basin = 1.15 + .65*math.sin(.043*z+.07*x) + foothill*foothill*22
                height += (basin-height)*blend_east
            # A low shelf for the mountain tarn. The shallow water has a walkable bed.
            if 77 <= x <= 148 and -151 <= z <= -52 and (x,z) != (148,-52):
                height = .8
            # Back the cliff faces with sloping, walkable ridges instead of cut-off walls.
            for crest, peak, span, reach in ((39, 16, 25, 55), (-39, 9, 13, 40), (0, 21, 13, 30)):
                center = 24 if crest == 0 else -32
                if (crest == 0 and z < 15) or (crest > 0 and x < 39) or (crest < 0 and x > -39):
                    continue
                slope = max(0, 1 - ((x-crest)/span)**2) * max(0, 1-((z-center)/reach)**2)
                height = max(height, slope*peak)
            # The west shoulder meets the Town trail at world X 222-242,
            # Z 67-89. Keep these four corners below the trail on descent.
            # The glider and jetpack use this same mesh for landings.
            if x in (-132, -112) and z in (32, 54):
                height = min(height, 10.0 + (x + 132) * .08)
            if x == 10 and 15 <= z <= 32:
                height = 0.0
            row.append((x, 2.5+height, z+63))
        grid.append(row)
        old_grid.append(old_row)
    for j,z in enumerate(zs[:-1]):
        for i,x in enumerate(xs[:-1]):
            corners = (grid[j][i],grid[j+1][i],grid[j+1][i+1],grid[j][i+1])
            if x < 132:
                # Keep the original color stream (including the following creek mesh).
                old_elev = (old_grid[j][i]+old_grid[j+1][i]+old_grid[j+1][i+1]+old_grid[j][i+1])/4
                old_colors = high if old_elev>7 else apron if old_elev>2.95 and abs(x)<59 and z<-65 else palette
                colors = rng.choice(old_colors), rng.choice(old_colors)
            if x >= 63:
                elev = sum(v[1] for v in corners)/4
                basin_colors = high if elev > 7 else palette
                colors = east_rng.choice(basin_colors), east_rng.choice(basin_colors)
            m.quad(*corners,colors[0],(0,1,0),colors[1])
    # Extend terrain beyond all four recovery margins. This apron lets a
    # pilot turn around without seeing the underside of the valley.
    perimeter = (grid[0] + [row[-1] for row in grid[1:]] +
                 list(reversed(grid[-1][:-1])) + [row[0] for row in grid[-2:0:-1]])
    rim = [(46+(x-46)*1.55, 13+abs(7*math.sin(i*.37)), -12+(z+12)*1.55)
           for i,(x,y,z) in enumerate(perimeter)]
    for i,p in enumerate(perimeter):
        j=(i+1)%len(rim)
        m.quad(p,perimeter[j],rim[j],rim[i],high[i%4],(0,1,0),high[j%4])
    m.save("valley-grass",collision=True)
    return grid

def creek_landscape():
    m = Mesh()
    # Flow leaves the existing plunge pool and curves into the near valley.
    # Draw stones and reeds separately in Godot; the water asset remains movable.
    controls=[(28,-28,3.6),(27,-21,2.5),(24,-13,2.2),(19,-5,2.2),
              (16,3,2.0),(18,12,2.5),(20,22,3.4),(27,31,3.7),(33,44,4.2),(38,55,3.7)]
    rows=[]
    for i,(x,z,w) in enumerate(controls):
        before=controls[max(0,i-1)]; after=controls[min(len(controls)-1,i+1)]
        dx,dz=after[0]-before[0],after[1]-before[1]
        length=math.hypot(dx,dz)
        rows.append([(x+dz/length*w*a,y,z-dx/length*w*a)
                     for a,y in [(-1.32,-.972),(-1,-.951),(-.58,-.939),(.56,-.939),(1,-.951),(1.32,-.972)]])
    colors=[("b0a76b","acaa73"),("83bfab","75b6ac"),("62a9ac","68b0b1"),
            ("78b9b0","69adad"),("afa36e","b7ac77")]
    for i in range(len(rows)-1):
        for j,palette in enumerate(colors):
            m.quad(rows[i][j],rows[i][j+1],rows[i+1][j+1],rows[i+1][j],
                   rng.choice(palette),(0,1,0),rng.choice(palette))
    m.save("skyhill-creek")

def box(m,x,y,z,w,h,d,col):
    for k,axis in enumerate(((1,0,0),(0,1,0),(0,0,1))):
        j,l=(k+1)%3,(k+2)%3
        for sign in (-1,1):
            vs=[]
            for j_sign,l_sign in ((-1,-1),(1,-1),(1,1),(-1,1)):
                t=[x,y,z]
                for a,s in ((k,sign),(j,j_sign),(l,l_sign)):
                    t[a]+=(w,h,d)[a]*s/2
                vs.append(tuple(t))
            m.quad(*vs,col,tuple(sign*a for a in axis))

def deck():
    m=Mesh()
    for i in range(19):
        z = -5.7 + i*.632
        for x,w in ((-4.36,4.14),(-.15,4.18),(4.21,4.43)):
            box(m,x,.48,z,w,.18,.604,rng.choice(WOOD))
    for x in (-5.6,0,5.6):
        box(m,x,.10,0,.34,.52,11.92,"785135")
    for z in (-5.64,5.64):
        box(m,0,.02,z,12.8,.60,.40,"89603f")
    from alpine import paint_deck
    paint_deck(m,box)
    m.save("cedar-launch-deck")

def tube(m,sections,col,sides=9):
    rings=[[(x, y+radius*math.cos(i*math.tau/sides), z+radius*math.sin(i*math.tau/sides)) for i in range(sides)] for x,y,z,radius in sections]
    for row in range(len(rings)-1):
        for i in range(sides):
            j=(i+1)%sides
            theta=(i+.5)*math.tau/sides
            m.quad(rings[row][i],rings[row][j],rings[row+1][j],rings[row+1][i],col[row],(0,math.cos(theta),math.sin(theta)))

def cues():
    m=Mesh()
    box(m,0,2.75,0,.15,5.5,.15,"785b49")
    box(m,0,5.46,0,.27,.16,.27,"e2c67e")
    tube(m,[(.12,5.28,0,.36),(.47,5.24,0,.32),(.84,5.16,.04,.27),(1.24,5.03,.06,.20),(1.58,4.87,.05,.13)],
         ["e38b36","fbdf97","e99736","fbdf97"])
    m.save("canvas-windsock",double=True)
    m=Mesh()
    for ribbon in range(2):
        for i in range(10):
            def pt(j,side):
                angle=j*.25+ribbon*math.pi
                return (.34*math.sin(angle)+side*.105*math.sin(j*math.pi/13+.4),j*.37-1.6,.32*math.cos(angle)+side*.04)
            m.quad(pt(i,-1),pt(i,1),pt(i+1,1),pt(i+1,-1),("86d6df","b7eaef","cef4ed")[i%3],(0,0,1))
    m.save("curling-wind-ribbon",double=True,emission=[.08,.19,.21])

def water():
    m=Mesh()
    def water_point(k,l):
        t=k/9
        return (3.12-2.4*t-1.47*t*t+.10*math.sin(l*1.8+k*.9),9.08-17.51*t,(l/8-.5)*(5.1+2*t)+.16*math.sin(k+l))
    for j in range(8):
        a,b=water_point(0,j),water_point(0,j+1)
        m.quad(a,b,(5.75,9.07,b[2]*.92),(5.75,9.07,a[2]*.92),"68b9b9",(0,1,0))
    for i in range(9):
        for j in range(8):
            m.quad(water_point(i,j),water_point(i,j+1),water_point(i+1,j+1),water_point(i+1,j),
                   rng.choice(("57b7bb","8ddce0","a8e6df","73ccd5","65c6ca")),(-1,0,0))
    m.save("cascade-water",double=True,emission=[.035,.11,.12])
    m=Mesh()
    def ellipse(rx,rz,y):
        return [(math.cos(i*math.tau/20)*(rx+rng.uniform(-.3,.3)),y,math.sin(i*math.tau/20)*(rz+rng.uniform(-.35,.35))) for i in range(20)]
    borders=[ellipse(7.8,6,0),ellipse(6.9,5.4,.012),ellipse(4.3,3.35,.018)]
    ring(m,borders[0],borders[1],("83c8bd","8ed3c3","82c3b9"))
    ring(m,borders[1],borders[2],("5eb5b0","66bdb7","58afa9"))
    cap(m,borders[-1],.02,("509da0","52a6a8","57acae"))
    m.save("cascade-pool",double=True)
    m=Mesh()
    for _ in range(25):
        x,z=rng.uniform(-1.9,1.9),rng.uniform(-3.3,3.3)
        y=rng.uniform(-.16,.50)
        size=rng.uniform(.10,.72)
        m.tri((x-size,y,z),(x+size,y+.07,z+.12),(x,y+size*.56,z+.21),rng.choice(("aff1eb","dcf6e9","effbf0")),(0,0,1))
    m.save("cascade-spray",double=True,emission=[.08,.14,.15])

if __name__ == "__main__":
    # Keep the historical random sequence for the cliffs, deck and creek.
    ground("valley-grass",240,271,2.5,GRASS,save=False)
    ground("landing-field",94,107,.35,MEADOW,True,save=False)
    cliff("launch-bluff",27,26,26)
    cliff("west-cliffs",28,13,67)
    cliff("east-cliffs",14,23,72)
    cliff("scenic-ridge",19,13.5,12)
    deck()
    cues()
    water()
    grid = valley_landscape()
    creek_landscape()
    from alpine import build
    build(Mesh, box, grid)
