"""Author the complete Town road grid as Blender color batches.
Run from this folder in Blender background mode. The Town scene owns layout
and physics; this generator only replaces the render surface.
"""
from pathlib import Path
import json, math, random, re, sys
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
SCENERY=HERE.parents[1]/"town_scenery.tscn"
options = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
MAPLE = "--maple" in options
CEDAR = MAPLE or "--cedar" in options
bpy.ops.wm.read_factory_settings(use_empty=True)
s=SCENERY.read_text(encoding="utf-8")
pattern=r'^\[node name="(Road_(-?\d+)_(-?\d+))"[^\n]+parent="Roads"[^\n]+\]\s+transform = Transform3D\(([^\n]+)\)'
tiles={}
for name, ix, iz, bits in re.findall(pattern,s,re.M):
    data=list(map(float,bits.split(",")))
    ix,iz=int(ix),int(iz)
    assert tuple(data[-3:])==(ix*12,.015,iz*12), name
    tiles[ix,iz]=name
assert len(tiles)>=60 and len(tiles)==len(set(tiles.values()))
if CEDAR:
    # Local to the block. The last tile replaces Town's (-6,-1) T junction.
    tiles={(i,0): f"Cedar_{i}" for i in range(-2,4 if MAPLE else 5)}
CARDINAL=((1,0),(0,1),(-1,0),(0,-1))
BANK_TILES={(-5,-3),(-4,-3),(-3,-3)}
# The already approved three-tile Bank feature is retained verbatim.
COLORS={
    "asphalt": (.104,.118,.149), "variation": (.114,.127,.158),
    "gutter": (.153,.177,.189), "slab": (.39,.339,.265),
    "curb": (.52,.473,.394), "joint": (.265,.241,.20),
    "paint": (.91,.872,.753), "yellow": (.86,.57,.192), "iron": (.076,.10,.12),
}
batches={}
Y=.018
TOP=.094

def polygon(batch,color,points):
    verts,faces,cols=batches.setdefault(batch,([],[],[]))
    pts=[(x,-z,y) for x,y,z in points]
    if (Vector(pts[1])-Vector(pts[0])).cross(Vector(pts[2])-Vector(pts[0])).z<0:
        pts.reverse()
    faces.append(tuple(range(len(verts),len(verts)+len(pts))))
    verts.extend(pts)
    cols.append(COLORS[color])

def box(batch,color,x0,z0,x1,z1,y):
    if x1-x0<.0001 or z1-z0<.0001: return
    polygon(batch,color,[(x0,y,z0),(x0,y,z1),(x1,y,z1),(x1,y,z0)])

def disk(batch,color,x,z,r,y,n=12):
    polygon(batch,color,[(x+r*math.cos(i*math.tau/n),y,z+r*math.sin(i*math.tau/n)) for i in range(n)])

# Intersection of the street edges on the 8.4 m turnaround park circle.
ROUND_X = -34
RADIUS = 8.4
JOIN = ROUND_X + math.sqrt(RADIUS**2 - 4.8**2)

def turnaround(batch):
    angle = math.asin(4.8/RADIUS)
    def section(i):
        # Leave a second chord on the west of Cedar when Maple opens.
        if MAPLE:
            a = angle + (math.pi-2*angle)*(i%25)/24 + (math.pi if i>=25 else 0)
        else:
            a = angle + (math.tau-2*angle)*i/48
        def point(r,h):
            if MAPLE and i in (24,25):
                return (2*ROUND_X-JOIN,h,(1 if i==24 else -1)*(4.8+r-RADIUS))
            if i in (0,49 if MAPLE else 48):
                return (JOIN,h,(1 if i==0 else -1)*(4.8+r-RADIUS))
            return (ROUND_X+r*math.cos(a),h,r*math.sin(a))
        return point
    for i in range(49 if MAPLE else 48):
        if MAPLE and i==24:
            x = 2*ROUND_X-JOIN
            polygon(batch,"asphalt",[(ROUND_X,Y,0),(x,Y,4.8),(x,Y,-4.8)])
            continue
        p,q = section(i),section(i+1)
        polygon(batch,"asphalt",[(ROUND_X,Y,0),p(RADIUS,Y),q(RADIUS,Y)])
        for color,r0,h0,r1,h1 in (
            ("gutter",8.04,Y+.001,8.4,Y+.001),
            ("curb",8.4,Y+.001,8.56,TOP),
            ("slab",8.56,TOP,9.6,TOP)):
            polygon(batch,color,[p(r0,h0),p(r1,h1),q(r1,h1),q(r0,h0)])
    # Close the chord where the two straight lanes meet the circle.
    polygon(batch,"asphalt",[(ROUND_X,Y,0),(JOIN,Y,4.8),(JOIN,Y,-4.8)])

for (ix,iz), label in sorted(tiles.items()):
    if (ix,iz) in BANK_TILES: continue
    x,z=12*ix,12*iz
    batch=(0 if x<-24 else 1 if x<24 else 2,0 if z<0 else 1)
    # Town swaps this tile for the gated Neighborhood Lane at runtime.
    if (ix,iz)==(-6,-1): batch=(-1,-1)
    arms={(dx,dz) for dx,dz in CARDINAL if (ix+dx,iz+dz) in tiles}
    if CEDAR:
        batch = (0,0) if ix>=1 else (1,0)
        arms = set(CARDINAL) if ix==4 else {(-1,0),(1,0)}
    if len(arms)<2: raise ValueError(f"unrecognized road topology: {label}")
    grid=(-6,-4.8,4.8,6)
    xgrid=grid
    if CEDAR and ix==-2:
        xgrid=(JOIN-x, JOIN-x, 4.8, 6)
        turnaround(batch)
    if MAPLE and ix==3:
        xgrid=(-6,-4.8,4.8,82+2*ROUND_X-JOIN-x)
    paved={(1,1)}|{(1+dx,1+dz) for dx,dz in arms}
    straight=arms in ({(-1,0),(1,0)},{(0,-1),(0,1)})
    vertical=arms=={(0,-1),(0,1)}
    rand=random.Random(3081+ix*131+iz*1759)
    # Mark a few good through-crossings instead of blanketing every junction.
    crossing={(2,-3):3.80,(-2,-1):3.80,(1,1):-3.80,(4,3):-3.80,(0,0):3.80}
    if CEDAR: crossing={(3,0):2.2,(0,0):2.2}
    cross=crossing.get((ix,iz))
    for i in range(3):
        for j in range(3):
            a,b=x+xgrid[i],x+xgrid[i+1]
            c,d=z+grid[j],z+grid[j+1]
            if a==b: continue
            if (i,j) in paved:
                box(batch,"asphalt",a,c,b,d,Y)
                continue
            # Every sidewalk rectangle owns its own edges. At a corner one
            # bevel tapers to the next, avoiding overlapping coplanar slabs.
            west=(i-1,j) in paved
            east=(i+1,j) in paved
            north=(i,j-1) in paved
            south=(i,j+1) in paved
            aa,bb=a+.16*west,b-.16*east
            cc,dd=c+.16*north,d-.16*south
            cuts=[aa,bb] if not vertical else [cc,dd]
            length=cuts[-1]-cuts[0]
            if length>1.8:
                start,end=cuts[0],cuts[-1]
                cuts=sorted([start,end]+[t for q in range(1,math.ceil(length/2.4)) for t in (
                    start+q*length/math.ceil(length/2.4)-.013,start+q*length/math.ceil(length/2.4)+.013)])
            for f,g in zip(cuts,cuts[1:]):
                if vertical: box(batch,"slab" if g-f>.03 else "joint",aa,f,bb,g,TOP)
                else: box(batch,"slab" if g-f>.03 else "joint",f,cc,g,dd,TOP)
            for active,side,edge,inner,l,r in (
                (west,"x",a,aa,c,d),(east,"x",b,bb,c,d),
                (north,"z",c,cc,aa,bb),(south,"z",d,dd,aa,bb)):
                if not active: continue
                def bevel(u,v,low0,low1):
                    # Cedar has grass below the road instead of a paved base.
                    # Join the bevel to its gutter so grass cannot show through.
                    if CEDAR:
                        low0 = low1 = Y+.001
                    pts=[(edge,low0,u),(inner,TOP,u),(inner,TOP,v),(edge,low1,v)]
                    if side=="z": pts=[(z,y,x) for x,y,z in pts]
                    polygon(batch,"curb",pts)
                if cross is not None and (side=="x")==vertical:
                    mid=(z if vertical else x)+cross
                    e0,e1=mid-.88,mid+.88
                    bevel(l,e0,.071,.071)
                    bevel(e0,e0+.20,.071,Y+.01)
                    bevel(e0+.20,e1-.20,Y+.01,Y+.01)
                    bevel(e1-.20,e1,Y+.01,.071)
                    bevel(e1,r,.071,.071)
                    for u in range(7):
                        t=mid+(u-3)*.165
                        t2=inner+(inner-edge)*.68
                        disk(batch,"yellow",t2 if vertical else t,t if vertical else t2,.036,TOP+.002,6)
                else: bevel(l,r,.071,.071)
                if side=="x":
                    gl,gr=(edge-.36,edge) if west else (edge,edge+.36)
                    box(batch,"gutter",gl,l,gr,r,Y+.001)
                else:
                    gt,gb=(edge-.36,edge) if north else (edge,edge+.36)
                    box(batch,"gutter",l,gt,r,gb,Y+.001)
    # Restrained color mottling, not a unique texture per road segment.
    for n in range(14):
        u,v=rand.uniform(-4.27,4.27),rand.uniform(-4.27,4.27)
        if CEDAR and x+u<JOIN: continue
        box(batch,"variation",x+u,z+v,x+u+rand.uniform(.045,.24),z+v+.039,Y+.002)
    if straight:
        for a in (-4.75,-1.58,1.59,4.76):
            if CEDAR and (x+a-.57<JOIN or x+a+.57>x+xgrid[-1]): continue
            if cross is not None and abs(a-cross)<1.37: continue
            if vertical: box(batch,"yellow",x-.042,z+a-.57,x+.042,z+a+.57,Y+.004)
            else: box(batch,"yellow",x+a-.57,z-.042,x+a+.57,z+.042,Y+.004)
        if cross is not None:
            for n in range(11):
                t=(n-5)*.77
                if vertical: box(batch,"paint",x+t-.215,z+cross-.455,x+t+.215,z+cross+.455,Y+.004)
                else: box(batch,"paint",x+cross-.455,z+t-.215,x+cross+.455,z+t+.215,Y+.004)
        if (ix+iz)%3==0:
            dx,dz=(4.53,-.95) if vertical else (-.95,-4.53)
            box(batch,"iron",x+dx-.22,z+dz-.13,x+dx+.22,z+dz+.13,Y+.006)
            for n in range(5):
                u=x+dx+(n-2)*.071
                box(batch,"gutter",u-.010,z+dz-.09,u+.010,z+dz+.09,Y+.007)
    elif (ix+iz)%2==0:
        disk(batch,"iron",x+.65,z+1.23,.25,Y+.004)
        disk(batch,"gutter",x+.65,z+1.23,.196,Y+.005)

# The pond is a single opaque batch beside Maple's green. The water,
# lily pads, stones and duck family need only the existing street shader.
if MAPLE:
    batch_id=(2,0)
    COLORS.update(water=(.044,.39,.50), shallow=(.10,.58,.60), shore=(.66,.49,.25),
                  leaf=(.16,.49,.19), lily=(.99,.36,.35), white=(.98,.91,.65),
                  bill=(.99,.35,.03),head=(.02,.23,.16),reed=(.37,.55,.10))
    def oval(color,x,z,w,d,y):
        polygon(batch_id,color,[(x+w*math.cos(i*math.tau/36),y,z+d*math.sin(i*math.tau/36)) for i in range(36)])
    def lump(color,x,y,z,w,h,d):
        def band(level):
            return [(x+w*math.cos(k*math.tau/8)*math.cos(level),y+h*math.sin(level),
                     z+d*math.sin(k*math.tau/8)*math.cos(level)) for k in range(8)]
        bottom=band(-1.23)
        for angle in (0,.86,1.34):
            top=band(angle)
            for j in range(8):
                # Winding faces out for the lower half as well.
                verts,faces,cols=batches.setdefault(batch_id,([],[],[]))
                pts=[bottom[j-1],top[j-1],top[j],bottom[j]]
                faces.append(tuple(range(len(verts),len(verts)+4)))
                verts.extend((a,-c,b) for a,b,c in pts)
                cols.append(COLORS[color])
            bottom=top
        polygon(batch_id,color,bottom)
    oval("shore",0,0,5,3.7,.024)
    oval("shallow",0,0,4.74,3.45,.031)
    oval("water",0,0,4.30,3.14,.036)
    for i in range(3):
        x,z=1.45-i*1.18,.4-i*.32
        k=1 if i==0 else .65
        oval("shallow",x,z,.69*k,.37*k,.042)
        lump("white" if not i else "yellow",x,.20*k,z,.48*k,.29*k,.29*k)
        lump("head" if not i else "yellow",x+.29*k,.53*k,z,.22*k,.23*k,.21*k)
        lump("bill",x+.52*k,.50*k,z,.13*k,.064*k,.13*k)
        for side in [-1,1]: lump("iron",x+.39*k,.60*k,z+side*.184*k,.035*k,.035*k,.035*k)
    for i in range(9):
        a=i*2.41
        x,z=math.cos(a),math.sin(a)
        disk(batch_id,"leaf",3.3*x,2.35*z,.33,.052,9)
        if i%2: lump("lily",3.3*x,.12,2.35*z,.16,.13,.14)
        lump("slab",4.9*x,.07,3.6*z,.41,.24,.33)
        for j in range(3):
            lump("reed",4.67*x+.13*j,.21,3.46*z,.066,.32+.08*j,.06)

    # A single canopy batch frames the horizon behind the lots. Keep the
    # approach clear so the sign, parking pads and front doors stay readable.
    batch_id=(3,0)
    COLORS.update(bark=(.25,.115,.056), amber=(.93,.36,.055), honey=(.99,.58,.095),
                  copper=(.72,.17,.045), lime=(.52,.70,.12), moss=(.19,.48,.14))
    rand=random.Random(146)
    def maple(x,z,h):
        tint=rand.choice(["amber","copper","lime","moss"])
        light="lime" if tint in ("lime","moss") else "honey"
        lump("bark",x,h*.28,z,h*.052,h*.34,h*.052)
        lump(tint,x,h*.65,z,h*.4,h*.32,h*.37)
        lump(light,x-.10*h,h*.82,z+.06*h,h*.29,h*.25,h*.30)
        lump(tint,x+.26*h,h*.62,z-.06*h,h*.24,h*.21,h*.25)
    for side in (-1,1):
        for x in range(-42,40,8):
            maple(x,side*rand.uniform(24,28),rand.uniform(6.8,10))
        for x in (3,21,38):
            maple(x,side*9.1,rand.uniform(4.5,5.7))
    for z in range(-20,22,8):
        maple(-46,z,rand.uniform(7,9))

material=bpy.data.materials.new("Town street palette")
material.use_nodes=True
mat=material.node_tree.nodes.get("Principled BSDF")
mat.inputs["Roughness"].default_value=.94
source=material.node_tree.nodes.new("ShaderNodeVertexColor")
source.layer_name="StreetColor"
material.node_tree.links.new(source.outputs["Color"],mat.inputs["Base Color"])
count=0
for (column,row),(verts,faces,colors) in sorted(batches.items()):
    name="NeighborhoodRoadTile" if (column,row)==(-1,-1) else f"TownRoad_{column}_{row}"
    if CEDAR: name = "Approach" if column==0 else "ParkStreet"
    if MAPLE: name = ("MapleEast","CedarBend","DuckPond","Maples")[column]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    attrs=mesh.color_attributes.new(name="StreetColor",type="FLOAT_COLOR",domain="CORNER")
    mesh.color_attributes.active_color=attrs
    # Match the original Bank variant: Blender's material factors are
    # linear but Godot Compatibility's vertex-color multiplier is RGB.
    def display(c):
        return 12.92*c if c<=.0031308 else 1.055*(c**(1/2.4))-.055
    for p,col in zip(mesh.polygons,colors):
        col=tuple(display(c) for c in col)
        for loop in p.loop_indices: attrs.data[loop].color=(*col,1)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    count+=sum(len(p.vertices)-2 for p in mesh.polygons)
assert count<(16000 if MAPLE else 12000), count
asset = "maple-road-art.glb" if MAPLE else "cedar-road-art.glb" if CEDAR else "town-road-art.glb"
bpy.ops.export_scene.gltf(filepath=str(HERE/asset),export_format="GLB",
                         export_yup=True,export_animations=False)
if not CEDAR:
    (HERE/"road_tiles.json").write_text(json.dumps({"tiles":sorted(tiles.values()),"triangles":count,"chunks":len(batches)},indent=2)+"\n",encoding="utf-8")
print(asset,len(tiles),"tiles;",count,"triangles;",len(batches),"batches")
