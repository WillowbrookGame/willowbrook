extends RefCounted
## Host picks a slot once. Every viewer reconstructs the same moving targets
## from reef time, even if they streamed out midway through the storm.
const LOG:=preload("res://game/scuba/reef_events.gd")
const TITLES:=["Signal Buoy","Reef Anchor","Pearl Fan","Golden Bell"]
var current: Dictionary={}
var otter:=preload("res://game/scuba/otter_game.gd").new()
var helpers: Array=[]
var last: Dictionary={}

func advance(seconds: float) -> Dictionary:
	var config: Dictionary=LOG.TABLE.data.rotation
	while current.is_empty() or seconds>=current.next:
		var choices: Array=config.duration.keys()
		choices.erase(current.get("id",""))
		begin(choices.pick_random(),int(current.get("next",0)),int(current.get("cycle",-1))+1)
	return view(current,seconds)

func begin(id: String,start: int,cycle: int) -> void:
	var config: Dictionary=LOG.TABLE.data.rotation
	helpers.clear()
	last.clear()
	current={"id":id,"cycle":cycle,"start":start,"next":start+randi_range(config.min,config.max),
		"crew":0,"lane":0,"loads":[]}
	if id=="gear": current.gear=otter.begin()
	if id=="storm":
		current.lane=randi_range(0,LOG.TABLE.data.storm.lanes.size()-1)
		for cap in LOG.TABLE.data.storm.capacity:
			current.loads.append([0,0,0,0,0])
			helpers.append({})

static func view(slot: Dictionary,seconds: float) -> Dictionary:
	if slot.is_empty(): return {"id":"idle"}
	var time:=maxf(0,seconds-slot.start)
	var duration: float=LOG.TABLE.data.rotation.duration[slot.id]
	if time>=duration: return {"id":"idle"}
	if slot.id=="kestrel":
		var event:=LOG.at(time)
		event.cycle=int(slot.cycle)
		if time>=event.duration:
			event.phase="return"
			event.remaining=maxi(0,ceili(event.duration+LOG.TABLE.data.schedule[0].arrival-time))
		return event
	if slot.id=="gear":
		return {"id":"gear","cycle":int(slot.cycle),"time":time,"remaining":ceili(duration-time),"gear":slot.gear}
	return {"id":"storm","cycle":int(slot.cycle),"time":time,"remaining":ceili(duration-time),
		"lane":int(slot.lane),"loads":slot.loads}

static func age(i: int,t: float) -> float:
	var rules: Dictionary=LOG.TABLE.data.storm
	return t-rules.first-i*rules.gap

static func sinking(lane: int,i: int,t: float) -> Vector3:
	var rules: Dictionary=LOG.TABLE.data.storm
	var row: Array=rules.lanes[lane]
	return Vector3(lerpf(row[1],row[2],i*.5),maxf(rules.bed,-age(i,t)*rules.sink[i]),row[0])

static func point(event: Dictionary,i: int) -> Vector3:
	var start: float=event.loads[i][2]*.001
	var p:=sinking(event.lane,i,start if start>0 else event.time)
	if start>0: p.y=minf(-1.35,p.y+maxf(0,event.time-start)*2.8)
	return p

# Load row = port and starboard fill, launch ms, intercept flag, revision.
# The revision prevents two simultaneous strokes from venting the same bag.
func pump(peer: int,pos: Vector3,seconds: float,cycle: int,i: int,side: int,revision: int) -> Dictionary:
	var rules: Dictionary=LOG.TABLE.data.storm
	var event:=view(current,seconds)
	if event.id!="storm" or cycle!=event.cycle or i<0 or i>=event.loads.size() or side not in [0,1]: return {}
	var t: float=event.time
	var p:=sinking(event.lane,i,t)
	if age(i,t)<0 or pos.distance_to(p)>rules.range or (t-last.get(peer,-1.0))*1000<rules.cooldown: return {}
	var row: Array=event.loads[i]
	var cap:=int(rules.capacity[i])
	if row[2]>0 or revision!=row[4] or row[side]>=cap or row[side]>0 and row[1-side]==0: return {}
	last[peer]=t
	row[side]+=1
	row[4]+=1
	if p.y>rules.bed: row[3]=1
	if row[side]-row[1-side]>1: row[side]-=2
	else: helpers[i][peer]=true
	if row[0]!=cap or row[1]!=cap: return {}
	row[2]=roundi(t*1000)
	return {"crew":helpers[i].keys(),"stars":int(rules.stars[i]+rules.bonus*row[3]),"prize":int(rules.loot.pick_random())}

static func award(profile: RefCounted,stars: int,prize: int) -> bool:
	if profile==null or stars<6 or stars>13 or prize<0 or prize>3: return false
	var data: Dictionary=profile.snapshot()
	if data.stars>profile.MAX_STARS-stars: return false
	data.stars+=stars
	data.storm_log|=1<<prize
	return profile.commit(data)
