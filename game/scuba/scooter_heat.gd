extends RefCounted
## Native solo / LAN host. The browser host implements the same course in reef_race.mjs.
const RULES := preload("res://game/network/browser/reef_race.json")
const LAST := 9
const TOTAL := 19
const GRID := Vector3(51,-3.3,10)
var gates: Array[Transform3D]=[]
var buoy: Vector3
var racers := {}
var group: Array[int]=[]
var _serial := 0

func _init() -> void:
	var points: Array=RULES.data.gates.map(func(p): return Vector3(p[0],p[1],p[2]))
	var at: Array=RULES.data.buoy
	buoy=Vector3(at[0],at[1],at[2])
	for i in points.size():
		var d: Vector3=points[mini(i+1,LAST)]-points[maxi(i-1,0)]
		gates.append(Transform3D(Basis(Vector3.UP,atan2(d.x,d.z)),points[i]))

static func grid(seat: int) -> Vector3:
	return GRID+Vector3.BACK*[0.0,-.66,.66,-1.32,1.32,1.8][seat]

static func gate_index(steps: int) -> int:
	return LAST-absi(steps-LAST)

func leave(id: int) -> void:
	if group.has(id) and racers[id].time>0:
		var finisher: Dictionary=racers[id]
		for other in group:
			racers[other].departed.append({"nick":finisher.nick,"steps":TOTAL,"time":finisher.time,"rank":finisher.rank})
	group.erase(id)
	racers.erase(id)

func command(id: int,action: String,nick: String,at: Vector3,mounted: bool,now: int) -> void:
	if action=="leave":
		leave(id)
		return
	if not mounted or at.distance_to(buoy)>10: return
	if action=="start":
		if group.size()<2 or group[0]!=id or racers[id].phase!="lobby": return
		for i in group.size():
			var row: Dictionary=racers[group[i]]
			row.seat=i
			row.phase="count"
			row.start=now+int(RULES.data.readyMs)
		return
	if action not in ["solo","join"] or racers.has(id): return
	var solo := action=="solo"
	if not solo and (group.size()>=RULES.data.capacity or (not group.is_empty() and racers[group[0]].phase!="lobby")): return
	_serial+=1
	racers[id]={"heat":_serial,"nick":nick,"solo":solo,"phase":"count" if solo else "lobby",
		"seat":0 if solo else group.size(),"start":now+int(RULES.data.readyMs),"seen":now,
		"steps":0,"split":0,"time":0,"point":at,"credit":3.0,"distance":0.0,"competed":false,"rank":0,"departed":[]}
	if not solo: group.append(id)

func tick(now: int) -> void:
	for id in racers.keys():
		var r: Dictionary=racers[id]
		if now-r.seen>3500 or (r.phase=="finish" and now-r.seen_finish>20000) or (r.phase in ["run","count"] and now-r.start>RULES.data.limitMs):
			leave(id)
		elif r.phase=="count" and now>=r.start:
			r.phase="run"

func observe(id: int,at: Vector3,mounted: bool,now: int) -> void:
	if not racers.has(id): return
	var r: Dictionary=racers[id]
	if not mounted:
		leave(id)
		return
	var prev: Vector3=r.point
	var dt: int=maxi(0,now-r.seen)
	r.seen=now
	r.point=at
	if r.phase=="finish": return
	if r.phase=="lobby":
		if at.distance_to(buoy)>10: leave(id)
		return
	if now<r.start:
		if r.start-now<1100 and at.distance_to(grid(r.seat))>1.4: leave(id)
		return
	r.phase="run"
	# Allow packet jitter, never a teleport or a client-supplied finish time.
	var elapsed: int=now-r.start
	r.credit=minf(10,r.credit+dt*.022)-prev.distance_to(at)
	if r.credit<0 or elapsed>RULES.data.limitMs or at.x<38 or at.x>116 or at.z>24 or at.z< -52:
		leave(id)
		return
	var plane := gates[gate_index(r.steps)].affine_inverse()
	var a: Vector3=plane*prev
	var b: Vector3=plane*at
	var signum := 1 if r.steps<=LAST else -1
	if a.z*signum<=0 and b.z*signum>=0 and (b.z-a.z)*signum>.00001 and a.lerp(b,a.z/(a.z-b.z)).length()<=RULES.data.radius:
		r.steps+=1
		if r.steps==LAST+1: r.split=elapsed
		if r.steps==TOTAL:
			r.phase="finish"
			r.time=elapsed
			r.seen_finish=now
			r.rank=1+r.departed.size()
			if not r.solo:
				for other in group:
					if other==id: continue
					if racers[other].time>0: r.rank+=1
					if racers[other].steps>=1: r.competed=true
			return
	r.distance=at.distance_to(gates[gate_index(r.steps)].origin)

func _ahead(a: int,b: int) -> bool:
	var x: Dictionary=racers[a]
	var y: Dictionary=racers[b]
	if x.steps!=y.steps: return x.steps>y.steps
	if x.time>0: return x.rank<y.rank
	return x.distance<y.distance

func view(id: int,now: int) -> Dictionary:
	var open := group.size() if group.is_empty() or racers[group[0]].phase=="lobby" else -1
	if not racers.has(id): return {"phase":"idle","open":open}
	var r: Dictionary=racers[id]
	var order: Array=[id] if r.solo else group.duplicate()
	if r.phase in ["run","finish"]: order.sort_custom(_ahead)
	var rows := []
	for other in order:
		var row: Dictionary=racers[other]
		rows.append({"nick":row.nick,"steps":row.steps,"time":row.time})
	# Keep completed times on the board even after the winner swims away.
	var past: Array=r.departed.duplicate()
	past.sort_custom(func(a,b): return a.rank<b.rank)
	for prior in past:
		rows.insert(mini(prior.rank-1,rows.size()),{"nick":prior.nick,"steps":TOTAL,"time":prior.time})
	return {"phase":r.phase,"heat":r.heat,"solo":r.solo,"seat":r.seat,"open":open,
		"rank":r.rank if r.time>0 else order.find(id)+1+r.departed.size(),"rows":rows,"competed":r.competed,
		"ms":r.time if r.time>0 else absi(now-r.start),"split":r.split,"steps":r.steps}
