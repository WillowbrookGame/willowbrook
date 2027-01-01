"""Test waypoints in Town x,z metres. Keep the game walker's normal collision."""
import sys,json
from pathlib import Path
import shapely as s
import numpy as np

dest=Path(sys.argv[1])
data=dest/'data'
area=s.Polygon(json.loads((data/'index.json').read_text())['rim'])
line=area.buffer(-4).exterior.simplify(.13)
rows=np.fromfile(data/'groves.bin',dtype='<f4').reshape(-1,5)
points=s.points(rows[:,[0,2]])
# Steer around the existing trunks and stones rather than disabling them.
def clear(coords):
    path=s.LineString(coords)
    for _ in range(64):
        d=s.distance(points,path)
        i=d.argmin()
        if d[i]>1.7:break
        p=points[i]
        a=path.project(p)
        v=np.array(path.interpolate(a+3).coords[0])-path.interpolate(a-3).coords[0]
        n=np.array([-v[1],v[0]])/np.linalg.norm(v)
        if n@(np.array(path.interpolate(a).coords[0])-p.coords[0])<0:n=-n
        from shapely.ops import substring
        path=s.LineString([*substring(path,0,max(a-4,0)).coords,p.coords[0]+2.2*n,*substring(path,a+4,path.length).coords])
    return list(path.coords)
def post(path):
    p=s.segmentize(s.LineString(path),6)
    print(round(p.length),len(p.coords),round(s.distance(points,p).min(),2))
    return np.round(p.coords,4).tolist()

# Walk just inland of the skate ramp backing on the waterfront.
walk=[]
for x,z in s.segmentize(line,5).coords:
    if -62<x< -37 and z>40: z=55.32
    if 20<x<=70 and z>40: z=58.2
    if 70<x<128 and z>40: z+=2.6*min(1,(128-x)/18)
    walk.append((x,z))
coast=post(walk)
ns=post(clear([(-681,-1246),(-666,-1040),(-709,-850),(-689,-552),(-666,-305),(-672,105),(-680,159)]))
ew=post(clear([(-1884,-283),(-1816,-267),(-1420,-298),(-840,-342),(-650,-305),(-352,-347),(-140,-330),(103,-380),(285,-409),(403,-438),(524,-443)]))
(dest/'routes.json').write_text(json.dumps(dict(coast=coast,north=ns,west=ew,short=coast[:65]+coast[63::-1])))
