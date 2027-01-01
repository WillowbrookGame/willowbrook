"""Check the real M1 shore and channel, independent of player movement."""
import json
import sys
from pathlib import Path
import numpy as np
import shapely as s

folder = Path(sys.argv[1])
root = Path(__file__).resolve().parents[1]
def read(name):
    return json.loads((root/'island_i1'/name).read_text())
coast = s.Polygon(json.loads((folder/'index.json').read_text())['rim'])
boat = s.Polygon(read('geography.json')['limit'])
island = s.Polygon(read('coast.json'))
jetty = read('connected_routes.json')['fixed']['town_jetty']
x,z,w,d = jetty
pier = s.box(x-w/2,z-d/2,x+w/2,z+d/2)
# Follow the coast around headlands. The real jetty, berth and gangway
# must fit inside this contour with room for a swimmer to pass.
ring = coast.buffer(16,quad_segs=12).boundary
assert ring.is_ring and ring.distance(pier)>4
assert coast.disjoint(boat) and coast.distance(island)>36
n = int(np.ceil(ring.length))
sample = s.get_coordinates(s.line_interpolate_point(ring,np.arange(n)*ring.length/n))
assert s.distance(s.points(sample),coast).min()>15.8
(folder/'circuit.json').write_text(json.dumps(sample.round(4).tolist()))
print(dict(rim_m=coast.length, swim_m=ring.length, probes=n, ferry_gap_m=ring.distance(pier),
           charter_to_land_m=boat.distance(coast), island_gap_m=island.distance(coast)))
