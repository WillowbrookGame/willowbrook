"""Compile the M1 survey to one triangle field. Offline, no Godot import or save data."""
from pathlib import Path
import json
import subprocess
import sys

import numpy as np
import shapely as s

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
g = json.loads(subprocess.check_output(['node', ROOT/'tools/mainland_m1/survey.mjs', '--geometry']))
park = g['source']['park']
coast = s.Polygon(g['rim'])
ocean = '--coast' in sys.argv
districts = ocean or '--districts' in sys.argv
extent = coast.buffer(36 if ocean else 12, quad_segs=2)
town = s.box(-150, -130, 81.7 if districts else 150, 59.8)
# Local X runs south and local Z west. Keep the original ford below the bridge.
valley = s.box(110.7,-84,230.7,60)
if districts:
    stripes = np.array(json.loads((OUT/'valley.json').read_text())).reshape(5,25,145)
    assert np.array_equal(stripes[1:,0],stripes[:-1,-1])
    basin = np.vstack([*(row[:-1] for row in stripes),stripes[-1,-1]])
reserve = s.box(*park['reserve'])
housing = s.box(-1840, -112, -80, 88)
runway = s.box(-72, -340, 18, -90)
east = s.box(80, -96, 420, 86)
grade = s.union_all([town, reserve, housing, runway, east])
# Town retains its notched ground. Keep a separate removable patch where the pool will sit.
# Inside the 28 x 36 m deck, beyond every lip of the original basin.
px, pz = park['origin'][:2]
pool = s.box(px+32, pz-17, px+58, pz+17)
# Convert the existing Woods river centreline from local coordinates.
layout = (ROOT/'game/firefly/valley_layout.gd').read_text()
channel = json.loads(layout.split('const RIVER := ')[1].splitlines()[0])
river = [[174.7-z, x-12] for x,z in channel]
streams = [*g['rivers'], river]
water = s.union_all([s.Polygon(p) for p in g['lakes']] +
                    [s.LineString(p).buffer(1.7 if p is river else 4, quad_segs=3) for p in streams])
# A saddle walk to two viewpoints and a spur up the western shoulder.
ridges = [[[-1260,-488],[-1305,-525],[-1320,-585],[-1305,-670],[-1250,-752],
           [-1150,-804],[-1110,-882],[-1000,-947],[-913,-994],[-831,-1040],
           [-754,-1034],[-678,-970],[-608,-887],[-542,-788],[-537,-650],[-640,-490],
           [-792,-340],[-854,-260],[-856,-150]],
          [[-1728,-269],[-1800,-326],[-1818,-424],[-1746,-546],[-1653,-613],
           [-1545,-696],[-1441,-751],[-1330,-700],[-1305,-670]]]
# Connect to the surveyed (rounded) trail, not its pre-smoothing control points.
lake_walk = s.LineString(g['hike'])
for p in ridges:
    for j in (0,-1):
        if p[j] != [-1305,-670]:
            p[j] = list(lake_walk.interpolate(lake_walk.project(s.Point(p[j]))).coords[0])
paths = [g['hike'], park['access'], park['apron'], *ridges]
path = s.union_all([s.LineString(p) for p in paths])
trail = path.buffer(2, quad_segs=3)
# Streams on a walking route get short, shallow stone fords.
crossings = path.buffer(3,quad_segs=3)
if ocean:
    # The three river mouths cut the shore walk. Leave the ocean edge
    # intact and provide short, visible stone crossings a few metres inland.
    banks = [s.LineString(p) for p in [
        [(167,103.5),(177,101.4),(187,98.6)],
        [(32,-655.5),(43,-653.5),(53,-654)],
        [(-1881,-295),(-1883.6,-284.7),(-1886,-278)]]]
    stones = s.union_all(banks).buffer(2.7,quad_segs=3)
    assert coast.contains(stones)
    crossings = crossings.union(stones)
    trail = trail.union(s.union_all(banks).buffer(2,quad_segs=3))
fords = crossings.intersection(water)
dry = coast.difference(water.difference(crossings))
assert all(s.Polygon(l).distance(path)>2 for l in g['lakes'])
shore = coast.difference(water).boundary
peaks = [(-795,-1040,57,235,176),(-1100,-896,37,169,153),(-557,-808,33,202,195),
         (-1545,-696,42,209,197),(-1800,-532,24,132,180),(-1150,205,16,150,90),
         (370,-555,46,162,192),(529,-172,21,113,120),(-406,-350,17,163,137)]
crags = [(-767,-1130,33,39,33),(-1048,-1030,29,36,28),(-1595,-787,36,36,40),
         (425,-512,23,26,30),(-555,-878,22,30,26)]


def smooth(x):
    u = np.clip(x,0,1)
    return u*u*(3-2*u)


def hills(x,z,peaks):
    total = 0
    for a,b,h,w,d in peaks:
        total += h*np.maximum(0,1-((x-a)/w)**2-((z-b)/d)**2)**2
    return total


def field(points):
    x,z = points.T
    p = s.points(points)
    edge = s.distance(p,shore)
    road = s.distance(p,grade)
    walk = s.distance(p,path)
    meadow = 3.6 + 1.3*np.sin(x/62+z/83) + 1.1*np.cos(z/29) + .65*np.sin(x/19-z/33)
    rock = hills(x,z,crags)
    y = (meadow+hills(x,z,peaks)+rock)*smooth((road-17)/72)
    bank = -.16*smooth(1-edge/6)
    # Give Town and every future road precedence over noise. Only taper at the coast.
    y = np.where(s.covers(dry,p), y*smooth(edge/56)+bank, -.16-np.minimum(3,edge*.18))
    y = np.maximum(y, -.055-.16*s.distance(p,fords))
    y = np.where((s.distance(p,town)<.01) & (z<=59.801), 0., y)
    if districts:
        # Continue each authored edge sample out onto a sloping apron.
        u = np.clip(230.7-x,0,120)
        v = np.clip(z+84,0,144)
        a,b = np.minimum(u.astype(int),119),np.minimum(v.astype(int),143)
        bank = (basin[a,b]*(1-v+b)+basin[a,b+1]*(v-b))*(1-u+a)
        bank += (basin[a+1,b]*(1-v+b)+basin[a+1,b+1]*(v-b))*(u-a)
        blend = (1-smooth(s.distance(p,valley)/16))*smooth(s.distance(p,coast.boundary)/5)
        y += (bank-.035-y)*blend
    return y, edge, walk, road, rock


def triangles(area, step):
    if area.is_empty:
        return np.empty((0,3,2))
    ax,az,bx,bz = area.bounds
    x,z = np.mgrid[np.floor(ax/step)*step:bx:step,np.floor(az/step)*step:bz:step]
    cells = s.box(x.ravel(),z.ravel(),x.ravel()+step,z.ravel()+step)
    s.prepare(area)
    cells = cells[s.intersects(area,cells)]
    parts = s.get_parts(s.intersection(cells,area))
    pieces = s.constrained_delaunay_triangles(parts[s.area(parts)>1e-6])
    parts = s.get_parts(pieces)
    # Discard zero-area collinear triples before decimal rounding can inflate them.
    if ocean: parts = parts[s.area(parts)>1.e-8]
    v = s.get_coordinates(parts).reshape(-1,4,2)[:,:3].copy()
    v = np.round(v,4)
    if districts:
        # The north river bank meets a one-metre edge within 2 mm of a
        # sample. Weld that sliver before constructing the adjoining floor.
        x,z = v[:,:,0],v[:,:,1]
        snap = np.round(x-.7)+.7
        mask = ((z==-84)|(z==60)) & (abs(x-snap)<.002) & (x>110) & (x<231)
        x[mask] = np.round(snap[mask],4)
    # Godot uses clockwise front faces in world space.
    a,b,c = v.transpose(1,0,2)
    area2 = (b[:,0]-a[:,0])*(c[:,1]-a[:,1])-(b[:,1]-a[:,1])*(c[:,0]-a[:,0])
    v[area2<0] = v[area2<0,::-1]
    return v[abs(area2)>.0001]


def bake():
    # Split visible surfaces along the exact edges first, then tessellate them on
    # the same grid. The distant shell never goes away when nearby detail retires.
    outside = (coast if ocean else extent).difference(dry)
    land = dry.difference(town)
    regions = [land.difference(trail).difference(pool), land.intersection(trail),
               outside.difference(town),pool]
    if districts:
        # Run the 1 m Woods grid into the 12 m mainland at matching vertices.
        hole = s.segmentize(valley,1)
        regions = [r.difference(hole) for r in regions]
        regions.append(valley)
    v = [triangles(r,12) for r in regions]
    if ocean:
        # Node the outer rim at both sides of every river mouth as well.
        mouths = s.get_coordinates(outside)
        mouths = mouths[s.distance(s.points(mouths),coast.boundary)<1.e-6]
        seaward = extent.difference(s.snap(coast,s.multipoints(mouths),1.e-6))
        regions.append(seaward.difference(town))
        v.append(triangles(regions[-1],12))
    if districts:
        # Include the extra bank and lattice vertices from the adjoining cells.
        points = np.concatenate(v[:4]).reshape(-1,2)
        rim = points[s.distance(s.points(points),valley.boundary)<.00001]
        inner = np.stack(np.meshgrid(110.7+np.arange(1,120),np.arange(-83,60)),axis=-1)
        seeds = s.multipoints(np.vstack((inner.reshape(-1,2),rim)))
        faces = s.get_coordinates(s.delaunay_triangles(seeds)).reshape(-1,4,2)
        v[4] = faces[:,:3]
    kinds = np.repeat(np.arange(len(v)),[len(a) for a in v])
    v = np.concatenate(v)
    points,ix = np.unique(v.reshape(-1,2),axis=0,return_inverse=True)
    ix = ix.reshape(-1,3)
    y,edge,walk,road,rock = field(points)
    if ocean:
        # A single sand slope. Keep all shared vertices at the original bank.
        distance = s.distance(s.points(points), coast)
        y = np.where(distance>.0001, -.16-.21*distance, y)
        # Town ferry berth. The hull reaches -0.463 m at the quay. Lower
        # only the shelf vertices under the mooring, tapering back into
        # the existing slope. Keep the dry bank, pier and swim limits.
        x,z = points.T
        berth = (abs(x) <= 2.5) & (z >= town.bounds[3]) & (z <= 63.)
        y[berth] = np.minimum(y[berth], -1.0)
    xyz = np.column_stack((points[:,0],y,points[:,1]))[ix]
    normals = np.cross(xyz[:,2]-xyz[:,0],xyz[:,1]-xyz[:,0])
    normals /= np.linalg.norm(normals,axis=1)[:,None]
    assert np.all(normals[:,1]>0)
    x,h,z = xyz.mean(axis=1).T
    # Flat colour facets with broad swathes of meadow, exposed rock and sand.
    tint = .027*np.sin(x*.081+z*.093)+.029*np.sin(z*.059-x*.036)
    shade = np.tile([148,186,119], (len(x),1)).astype(float)
    shade += (tint*smooth(road[ix].mean(axis=1)/35))[:,None]*[260,290,146]
    def mix(dest,f):
        shade[:] += (dest-shade)*f[:,None]
    mix([83,143,100],smooth(h/31))
    mix([126,135,134],np.maximum(smooth((h-32)/22),smooth((.97-normals[:,1])/.15)))
    shade[kinds==1] = [220,181,119]
    if ocean: shade[(kinds==1)&s.contains_xy(stones,x,z)] = [182,177,161]
    shade[kinds==2] = [100,162,153]
    shade[kinds==3] = [148,186,119]
    shade[kinds==4] = [61,122,93]
    shade[kinds==5] = [221,197,142]
    # Vertex colour follows the bank, avoiding saw teeth along the contour.
    colors = np.repeat(shade[:,None,:],3,axis=1)
    beach = smooth(1-edge[ix]/10)
    colors += (np.array([229,204,150])-colors)*beach[:,:,None]*(kinds==0)[:,None,None]
    colors[kinds==2] += (np.array([217,208,152])-colors[kinds==2])*beach[kinds==2,:,None]
    # Pack float32 XYZ and RGB per vertex. Both host probes and Godot read these bytes.
    data = np.column_stack((xyz.reshape(-1,9),colors.reshape(-1,9)/255)).astype('<f4')
    # A summed area check alone misses cracks at fords. Every interior
    # edge must have an exact partner, including Y after float32 rounding.
    vertices, ids = np.unique(data[:,:9].reshape(-1,3),axis=0,return_inverse=True)
    ids = ids.reshape(-1,3)
    pairs = np.stack((ids,np.roll(ids,1,axis=1)),axis=2).reshape(-1,2)
    edges,counts = np.unique(np.sort(pairs,axis=1),axis=0,return_counts=True)
    assert counts.max()==2
    mid = vertices[edges[counts==1]].mean(axis=1)
    outer = extent.difference(town).boundary
    cracks = mid[s.distance(s.points(mid[:,[0,2]]),outer)>.005]
    assert not len(cracks), ('Interior crack',len(cracks),cracks[:6])
    data.tofile(OUT/'ground.bin')
    # Cluster trees outside protected districts. Sample inside faces so there
    # is no second height approximation when a tree streams in.
    rng = np.random.default_rng(2418)
    grove = np.sin(x/45+z/57)+np.sin(z/39-x/61)+.52*np.sin(x/20)
    safe = ((kinds==0)&(normals[:,1]>.93)&(walk[ix].min(axis=1)>6)&
            (road[ix].min(axis=1)>9)&(edge[ix].min(axis=1)>7)&(h<42))
    trees = safe & (grove>.95) & (rng.random(len(x))<.80)
    banks = (edge[ix].mean(axis=1)<39)&(h<8)
    trees |= safe & banks & (rng.random(len(x))<.27)
    trees |= safe & (grove>-.6) & (walk[ix].mean(axis=1)<26)&(rng.random(len(x))<.35)
    boulders = safe & ~trees & (rng.random(len(x))<.047)
    keep = trees|boulders
    props = np.column_stack((x,h,z,np.where(trees,np.where((h<16)&(rng.random(len(x))<.43),3,1),2),rng.uniform(.73,1.31,len(x))))[keep]
    assert s.distance(s.points(props[:,[0,2]]),path).min()>5
    props.astype('<f4').tofile(OUT/'groves.bin')
    areas = np.sum(np.abs(np.linalg.det(v[:,1:]-v[:,:1])))/2
    assert abs(areas-sum(r.area for r in regions))<1
    info = dict(triangles=len(x), paired_edges=int(sum(counts==2)), area_m2=round(areas,2), peak_m=round(float(y.max()),2),
                trees=int(sum(props[:,3]!=2)), boulders=int(sum(props[:,3]==2)), fords_m2=round(fords.area,2),
                park_origin=[px,pz], districts=districts,
                trail_start=int((kinds<1).sum()), trail_end=int((kinds<2).sum()),
                pool_start=int((kinds<3).sum()), pool_end=int((kinds<=3).sum()), grid_m=12, water_y=-.16)
    if ocean:
        info['shelf_start'] = int((kinds<5).sum())
    (OUT/'index.json').write_text(json.dumps(dict(**info,paths=paths,rim=g['rim'],lots=g['lots'])))
    print(json.dumps(info))


if __name__ == '__main__':
    bake()
