extends RefCounted
## Pockets' route, calls and drifting gear use event time on every client.
## The host tracks contributors separately from the public snapshot.
const TABLE:=preload("res://game/network/browser/reef_events.json")
# Slot 3 remains the trophy so earlier collections keep their original bits.
const TROPHY:=3
const TITLES:=["Compass","Dive light","Camera","Pockets",
	"Dive mask","Fins","Snorkel","Air tank",
	"Dive watch","Line reel","Buoy","Dive slate",
	"Binoculars","Gold helm","Pearl lamp","Sun sextant"]
const TOTAL:=15
const FULL:=(1<<(TOTAL+1))-1
var callers: Dictionary={}
var missed: Dictionary={}
var latest: Dictionary={}

func begin() -> Dictionary:
	callers.clear()
	missed.clear()
	latest.clear()
	return {"seed":randi_range(0,119),"items":draw_items(),"found":0,"turn":-1,"step":0,"drop":0}

# Only the host draws. A miss, a late join or streaming back in reuses this trio.
static func draw_items() -> Array:
	var weights: Array=TABLE.data.gear.weights.duplicate()
	var items: Array=[]
	for round_index in 3:
		var ticket:=randi_range(1,int(weights.reduce(func(a,b): return a+b)))
		for i in weights.size():
			ticket-=int(weights[i])
			if ticket<=0:
				items.append(i)
				weights[i]=0
				break
	return items

static func item(g: Dictionary) -> int:
	return int(g.items[int(g.found)])

static func is_gear(i: int) -> bool:
	return i>=0 and i<TITLES.size() and i!=TROPHY

static func rare(i: int) -> bool:
	return TABLE.data.gear.weights[i]==1

static func count(mask: int) -> int:
	var n:=0
	for i in TITLES.size():
		if i!=TROPHY and mask&(1<<i): n+=1
	return n

static func valid_log(mask: int) -> bool:
	return mask>=0 and mask<=FULL and bool(mask&(1<<TROPHY))==(count(mask)>=3)

static func position_at(variant: int,time: float) -> Vector3:
	var cfg: Dictionary=TABLE.data.gear
	var a: float=(-1 if variant%2 else 1)*TAU*time/(cfg.turn*3)
	var p: Array=cfg.center
	var r: Array=cfg.radius
	return Vector3(p[0]+r[0]*cos(a),p[1]+r[1]*sin(2*a+variant),p[2]+r[2]*sin(a))

static func state(g: Dictionary,time: float) -> Dictionary:
	var cfg: Dictionary=TABLE.data.gear
	var turn:=floori(time/cfg.turn)
	var part: float=time-turn*cfg.turn
	var age: float=time-g.drop*.001
	var flying: bool=g.drop>0 and age<cfg.flight
	var waiting: bool=not flying and ((g.drop>0 and turn*cfg.turn<g.drop*.001+cfg.flight) or (g.turn==turn and g.step==0))
	var choices: Array=cfg.calls[int(g.found)]
	var pattern: String=choices[(int(g.seed)+turn*5+floori(turn/3.))%choices.size()]
	var step:=int(g.step) if g.turn==turn else 0
	# The bubble speeds ahead and slows until Pockets catches it again.
	var target:=position_at(g.seed,time+cfg.lead*sin(PI*age/cfg.flight) if flying else time)
	return {"turn":turn,"step":step,"pattern":pattern,"point":target,"flying":flying,"waiting":waiting,
		"age":age,"part":part,"listen":part<pattern.length()*cfg.beat+cfg.repeatDelay}

func play(peer: int,pos: Vector3,event: Dictionary,cycle: int,found: int,turn: int,step: int,move: int) -> Dictionary:
	if event.id!="gear" or event.cycle!=cycle or found>=3 or found!=event.gear.found: return {}
	var g: Dictionary=event.gear
	var cfg: Dictionary=TABLE.data.gear
	var t: float=event.time
	var s:=state(g,t)
	if turn!=s.turn or step!=s.step or s.waiting or t-latest.get(peer,-1.)<cfg.cooldown: return {}
	if s.flying:
		if move!=2 or s.age<cfg.catchDelay or pos.distance_to(s.point)>cfg.catchRange: return {}
		callers[peer]=true
		var reward:={"crew":callers.keys(),"stars":int(cfg.stars[found]),"prize":item(g)}
		g.merge({"found":found+1,"turn":turn,"step":0,"drop":0},true)
		callers.clear()
		return reward
	if s.listen or missed.get(peer)==turn or move not in [0,1] or pos.distance_to(s.point)>cfg.reach: return {}
	latest[peer]=t
	if move!=int(s.pattern[step]):
		missed[peer]=turn
		return {}
	if step==0: callers.clear()
	callers[peer]=true
	g.merge({"turn":turn,"step":step+1,"drop":roundi(t*1000) if step+1==s.pattern.length() else 0},true)
	return {}

static func award(profile: RefCounted,stars: int,prize: int) -> bool:
	if profile==null or stars not in PackedInt32Array(TABLE.data.gear.stars) or not is_gear(prize): return false
	var data: Dictionary=profile.snapshot()
	if data.stars>profile.MAX_STARS-stars: return false
	data.stars+=stars
	data.gear_log|=1<<prize
	if count(data.gear_log)>=3: data.gear_log|=1<<TROPHY
	return profile.commit(data)
