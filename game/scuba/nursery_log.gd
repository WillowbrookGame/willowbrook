extends RefCounted
## The low nibble is the last safe arch or flight gate. Only the final
## crossing uses the two quarter-turn sluices in bits 4–7.
const RULES:=preload("res://game/network/browser/reef_nursery.json")
const CITY:=preload("res://game/scuba/city_log.gd")
const TITLES:=["Bubble Pearl","Tide Fan","Ripple","Sky Crown"]
const TASKS:=["Cross the vent","Cross twin jets","Reunite Ripple","Fly all four gates"]

static func valid(n: Variant) -> bool:
	return n is int and ((n>=0 and n<=8) or (n>=0 and n<=243 and (n&15)==3))

static func prizes(n: int) -> int:
	var step:=n&15
	return 15 if step==8 else (1<<clampi(step-1,0,3))-1

static func point(kind: String,i: int) -> Vector3:
	var v: Array=RULES.data[kind][i]
	return Vector3(v[0],v[1],v[2])

static func target(n: int,command: int) -> Vector3:
	if command>0: return point("valves",command-1)
	var step:=n&15
	return point("arch",step) if step<4 else point("flight",step-4)

static func turn(n: int,i: int) -> int:
	return (n>>(4+2*i))&3

static func center(n: int,j: int) -> float:
	var cycle:=int(RULES.data.period)
	var start:=int(RULES.data.lanes[(n&15)-1].centers[j])
	if (n&15)==3 and j>0:
		start+=(turn(n,0)+j*turn(n,1))*(cycle>>2)
	return float(start%cycle)

static func clear_at(n: int,j: int,ms: float) -> bool:
	var period:=float(RULES.data.period)
	var delta:=wrapf(ms-center(n,j),-period*.5,period*.5)
	return absf(delta)<=float(RULES.data.lanes[(n&15)-1].half)

static func blocked_vent(n: int,ms: float) -> int:
	for j in (n&15):
		if not clear_at(n,j,ms): return j
	return -1

static func advance(n: int,command: int,ms: float) -> int:
	var step:=n&15
	if not valid(n) or step==8 or command<0 or command>2: return -1
	if command>0:
		if step!=3: return -1
		var shift:=2*command+2
		return (n&~(3<<shift))|(((turn(n,command-1)+1)&3)<<shift)
	if step in [1,2,3] and blocked_vent(n,ms)>=0: return -1
	return step+1

static func save(profile: RefCounted,n: int,command: int,ms: float) -> bool:
	var next:=advance(n,command,ms)
	if profile==null or next<0: return false
	var data: Dictionary=profile.snapshot()
	if data.city_log!=CITY.LIT or data.nursery_log!=n: return false
	var stars:=0 if command else int(RULES.data.stars[n&15])
	if data.stars>profile.MAX_STARS-stars: return false
	data.stars+=stars
	data.nursery_log=next
	return profile.commit(data)
