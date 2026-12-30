"""Check the offline survey, then write test paths for desktop replay. Run inside the staged directory."""
import csv
import json
import math
from pathlib import Path
import numpy as np


def read(name):
    return json.loads(Path(name + ".json").read_text(encoding="utf8"))


def save(name, data):
    Path(name + ".json").write_text(json.dumps(data, indent=2, allow_nan=False))


def transform(points, pose, inverse=False):
    a = math.radians(pose[2])
    rot = np.array([[math.cos(a),math.sin(a)],[-math.sin(a),math.cos(a)]])
    if inverse:
        return (np.asarray(points) - pose[:2]) @ rot.T
    return np.asarray(points) @ rot + pose[:2]


def dense(points, step=.4):
    """Bound the unsampled distance to half a step on each linear segment."""
    p = np.asarray(points)
    return np.concatenate([np.linspace(a,b,max(1,math.ceil(math.dist(a,b)/step)),endpoint=False)
                           for a,b in zip(p,p[1:])] + [p[-1:]])


def smooth(points, count=4):
    p = np.array(points)
    for _ in range(count):
        a,b = p[:-1],p[1:]
        p = np.vstack([p[0],np.stack([.75*a+.25*b,.25*a+.75*b],axis=1).reshape(-1,2),p[-1]])
    return p


def circle(center, r, start, stop):
    t = np.radians(np.linspace(start,stop,abs(stop-start)+1))
    return center + r*np.column_stack((np.cos(t),np.sin(t)))


def polygon_distance(points, poly):
    """Positive outside. Exact segment distance with even-odd inside sign."""
    a = np.asarray(poly)
    b = np.roll(a,-1,axis=0)
    d = b-a
    result = []
    for i in range(0,len(points),300):
        p = points[i:i+300,None,:]
        q = p-a
        t = np.clip(np.sum(q*d,axis=2)/np.sum(d*d,axis=1),0,1)
        delta = q-d*t[:,:,None]
        crossing = ((a[:,1]>p[:,:,1]) != (b[:,1]>p[:,:,1])) & (q[:,:,0]<d[:,0]*q[:,:,1]/(d[:,1]+1e-24))
        result.extend(np.sqrt(np.min(np.sum(delta**2,axis=2),axis=1))*np.where(crossing.sum(axis=1)%2,-1,1))
    return np.array(result)


def disks(p, features):
    f = np.asarray(features)
    return np.min(np.hypot(p[:,0,None]-f[:,0], p[:,1,None]-f[:,1])-f[:,2],axis=1)


def box_gap(p, rect):
    x,z,w,h = rect
    return np.hypot(np.maximum(abs(p[:,0]-x)-w/2,0),np.maximum(abs(p[:,1]-z)-h/2,0))


chart, survey = read("geography"), read("survey")
coast = np.array(read("coast"))
snow, reef = chart["snow"],chart["reef"]
assert snow == [-321,771,35] and reef == [-48.50362591448959,287.23208146918205,220]
assert np.allclose(survey["reef_center"],[-145,-.16,312])
assert np.allclose(transform([0,14.6],reef),np.array(survey["spawn"])[[0,2]])
assert np.allclose(transform([-6.8,22.4],reef),np.array(survey["launch"])[[0,2]])
assert abs(survey["snow_origin"][1]-4.5-survey["sea"])<1e-5
assert abs(survey["reef_origin"][1]-survey["sea"])<1e-5
extent = np.maximum(np.abs(survey["hull_min"]),survey["hull_max"])[[0,2]]
assert 2.38<extent[0]<2.5 and 4.85<extent[1]<5
radius = float(np.linalg.norm(extent))
# Shore rectangles include the dock ends, ramps and the ferry decks, but not the moving ferry.
fixed = {"town_jetty":[0,60,7,10],"island_jetty":[-5,101.6,6,8.4],
         "fishing_pier":[-5,155,4.6,24.2],"fishing_end":[-5,173,6.6,12],
         "charter":[-37,140,4,20],"charter_end":[-37,152.5,14,5],"side":[-30.5,135,9,6]}
# A trial transverse landing on the outside of the track, with room to reverse.
dock = [-35,-136,22,4]
omit = [1,2]
peaks = [p[:3] for i,p in enumerate(survey["peaks"]) if i not in omit]
# A disk at each segment midpoint encloses its whole strip and either fork.
track = []
for a,b,w,bridge in survey["track"]:
    u,v = np.array(a)[[0,2]],np.array(b)[[0,2]]
    track.append([*((u+v)/2),w+math.dist(u,v)*.5+.4])
supports = [[x,z,2.2] for x,y,z in survey["supports"]]
reef_rects = [[-58,-78,58,72],[58,-108,116,24],[-116,-234,0,-78]]
for table,key in [("reef_deep","bounds"),("reef_events","sound")]:
    l,r,t,b = read("game/network/browser/"+table)[key]
    reef_rects.append([l,t,r,b])


def reef_gap(p):
    q = transform(p,reef,True)
    return np.min([box_gap(q,[(l+r)/2,(t+b)/2,r-l,b-t]) for l,t,r,b in reef_rects],axis=0)


def distances(p, r):
    q = transform(p,snow,True)
    gaps = {"limit":-polygon_distance(p,chart["limit"])-r,
            "Town":p[:,1]-59.8-r,"beach":polygon_distance(p,coast)-r-1.1,
            "peaks":disks(q,peaks)-r,"ice":disks(q,survey["floes"])-r,
            "runway_shelf":np.linalg.norm(q,axis=1)-69-r,
            "track":disks(q,track)-r,"columns":disks(q,supports)-r,
            "marina":box_gap(q,dock)-r}
    for key,rect in fixed.items():
        gaps[key] = box_gap(p,rect)-r
    return gaps


reverse = transform(smooth([[-35,-145],[-35,-152],[-44,-165],[-44,-177]]),snow)


def paths():
    for key,loop in chart["referenceLoops"].items():
        p = np.array(loop+[loop[0]])
        yield key+"_cw",p
        yield key+"_ccw",p[::-1]
    yield "channel_reversal",np.vstack([[-70,72],circle([7,80.5],8.5,-90,90),[-70,89]])
    yield "eastern_detour",smooth([[90,130],[205,201],[235,265],[165,551],[79,700],[-5,762]])
    # The larger charter backs out into open water. Turn clear of the berth before proceeding.
    mouth = transform([[-53,-290],[-49,-222],[-47,-201],[-42,-181],[-35,-164],[-35,-145]],snow)
    departure = circle([-60,179],12,0,-160)
    trip = np.vstack([[-48,151],departure[:-1],smooth([departure[-1],[-95,242],*mouth])])
    yield "outbound",trip
    yield "full_speed_reversal",np.vstack([[-50,175],circle([-140,355],14,27,207),[-68,190]])
    turn = np.vstack([smooth([[-49,-222],[-47,-195],[-44,-175],[-44,-161]]),
                      circle([-35,-161],9,180,0)[1:-1],
                      smooth([[-26,-161],[-26,-166],[-43,-181],[-49,-204],[-49,-222]])])
    yield "marina_reversal",transform(turn,snow)
    # Follow the tested arc back through the gap, then line up on the original berth.
    last = np.argmin(turn[:,0]+.001*abs(turn[:,1]+170))
    leave = transform(turn[last:],snow)
    yield "return",np.vstack([reverse,leave[:-1],smooth([leave[-1],mouth[0],[-64,218],[-48,178],[-48,164]]),[-48,151]])


def test(name,points):
    p = dense(points)
    q = transform(p,snow,True)
    seg = np.linalg.norm(np.diff(p,axis=0),axis=1)
    length = np.r_[0,seg.cumsum()]
    gaps = distances(p,radius)
    # The berth starts 4 m off the deck. Use the full aligned box until 9 m past it.
    straight = (p[:,0]==-48)&(p[:,1]<=164)
    gaps["charter_end"][straight] = box_gap(p[straight],[-37,152.5,14+2*extent[0],5+2*extent[1]])
    water = np.minimum.reduce(list(gaps.values()))
    # .2 m accounts for between-sample motion, with exact straight hull at berth.
    clearance = float(water.min()-.2)
    nearest = min(gaps,key=lambda x:gaps[x].min())
    i = int(water.argmin())
    in_reef = reef_gap(p)==0
    metrics = dict(samples=len(p),metres=float(length[-1]),minimum_m=clearance,nearest=nearest,
                   at=p[i].tolist(),over_reef_m=float(seg[in_reef[:-1]].sum()),
                   original_peak_gap_m=float(disks(q,[x[:3] for x in survey["peaks"]]).min()-radius-.2),
                   min_by_feature_m={k:float(v.min()-.2) for k,v in gaps.items()})
    print(name,len(p),round(length[-1],2),nearest,round(clearance,2),p[i])
    bearing = np.arctan2(*np.gradient(p,axis=0).T)
    with Path(name+".csv").open("w",newline="") as f:
        wr = csv.writer(f)
        wr.writerow(["x","z","path_m","travel_yaw_rad","min_gap_m","over_reef"])
        wr.writerows(zip(p[:,0],p[:,1],length,bearing,water-.2,in_reef))
    return metrics,np.round(np.column_stack([p,length]),5).tolist()


def flight_seconds(metres):
    # Straight level cruise with stunt immediately retriggered on cooldown.
    # Isolate the actual speed law from the lesson's 210 m turn-back.
    dt = 1/120
    speed,boost,x,t = 14.5,0,0,0
    while x<metres:
        if boost<=0:
            boost = 2.4
        boost = max(0,boost-dt)
        speed += (14.5+(8 if boost>1 else 0)-speed)*(1-math.exp(-3*dt))
        x += speed*dt
        t += dt
    return t


def audit_reef():
    # Check the entire zone union, not just its center or launch. No underwater scene is loaded.
    perimeters = np.vstack([dense([[l,t],[r,t],[r,b],[l,b],[l,t]]) for l,t,r,b in reef_rects])
    edges = transform(perimeters,reef)
    gaps = distances(edges,0)
    assert all(v.min()>.2 for v in gaps.values())
    obstacles = np.vstack([coast,[r[:2] for r in fixed.values()],transform(np.array(peaks)[:,:2],snow)])
    assert min(reef_gap(obstacles))>0
    vessel = np.array(survey["kestrel"])
    cargo = read("game/network/browser/reef_cargo")["hauls"]
    envelopes = []
    for c in cargo:
        l,t = c["min"]
        r,b = c["max"]
        envelopes.extend([[l,t],[r,t],[r,b],[l,b]])
    assert max(reef_gap(transform(envelopes,reef)))<.001
    assert max(reef_gap(vessel[:,[0,2]]))<.001
    return {"minimum_m":{k:float(v.min()-.2) for k,v in gaps.items()},
            "kestrel_samples":len(vessel),"kestrel_max_y":float(max(vessel[:,1])),
            "cargo_count":len(cargo),"cargo_highest_net_y":max(c["net"][1] for c in cargo)+survey["sea"],
            "launch":survey["launch"],"spawn":survey["spawn"]}


if __name__=="__main__":
    results, traces = {}, {}
    for name,points in paths():
        results[name],traces[name] = test(name,points)
    direct = math.dist([-26.8,-132],snow[:2])
    trip = results["outbound"]["metres"]
    seconds = {"runway_centers_m":direct,"air_cruise_s":direct/14.5,"air_peak_floor_s":direct/22.5,
               "air_repeat_stunt_s":flight_seconds(direct),
               "boat_10_s":trip/10,"boat_14_s":trip/14,"boat_18_s":trip/18,
               "return_18_s":results["return"]["metres"]/18,
               "channel_turn_at_4_s":math.pi*8.5/4,"mid_turn_at_14_s":math.pi*14/14}
    for key in ["outbound","return"]:
        trace = np.array(traces[key])
        target = snow[:2] if key=="outbound" else [-5,122]
        threshold = 415 if key=="outbound" else 210
        start = trace[np.linalg.norm(trace[:,:2]-target,axis=1)<threshold][0,2]
        seconds[key+"_lead_at_18_s"] = (trace[-1,2]-start)/18
    assert results["outbound"]["original_peak_gap_m"]<0 and results["outbound"]["over_reef_m"]>0
    route_data = {"fixed":fixed,"marina":dock,"omit":omit,"zones":reef_rects,
                  "reverse_distance":float(np.linalg.norm(np.diff(reverse,axis=0),axis=1).sum())}
    save("routes", {"paths":traces, **route_data})
    # The connected game needs the same geometry but never plays back the survey.
    Path("connected_routes.json").write_text(json.dumps(route_data, separators=(",", ":"), allow_nan=False))
    save("results",{"routes":results,"hull_radius_m":radius,"reef":audit_reef(),"ideal_time_bounds":seconds})
    assert all(row["minimum_m"]>0 for row in results.values())
