extends RefCounted
## Public layout IDs match home_aquarium.mjs. -1 is an empty space.
const GEAR:=preload("res://game/scuba/otter_game.gd")
const SALVAGE:=preload("res://game/scuba/reef_rotation.gd")
const SURVEY:=preload("res://game/network/browser/reef_survey.json")
const STARTERS:=["Sea fan","Pearl shell","Sea star"]
const LIGHTS:=["Lagoon","Sunset","Moonlight","Kelp forest","Starry lagoon"]
const LOGBOOK:=preload("res://game/scuba/dive_log.gd")
const DEFAULT_DECOR:=[0,-1,1,-1,2]

static func earned(done: int,storm: int,gear: int,dives:=0) -> Dictionary:
	var fish: Array=[]
	for i in 5: fish.append(clampi(ceili((done-i)/5.),0,3))
	var pieces: Array=[-1,0,1,2]
	for i in mini(done,5): pieces.append(i+3)
	for i in 4:
		if storm&(1<<i): pieces.append(i+8)
	for i in 16:
		if gear&(1<<i): pieces.append(i+12)
	return {"fish":fish,"pieces":pieces,"light":LOGBOOK.light_limit(dives)}

static func for_owner(profile: Dictionary,account: Node=null) -> Dictionary:
	if account!=null: return earned(int(account.reef_survey.get("done",0)),account.storm_log,account.gear_log,LOGBOOK.read(null,account).get("dives",0))
	return earned(int(profile.get("reef_survey",{}).get("done",0)),profile.get("storm_log",0),profile.get("gear_log",0),profile.get("dive_style",{}).get("dives",0))

static func _in_range(n: Variant,lo: int,hi: int) -> bool:
	return (n is int or n is float) and n>=lo and n<=hi and int(n)==n

static func valid(layout: Variant,limits: Dictionary={}) -> bool:
	if not layout is Dictionary or layout.size()!=3 or not _in_range(layout.get("light"),0,limits.get("light",LIGHTS.size()-1)): return false
	for key in ["fish","decor"]:
		if not layout.get(key) is Array or layout[key].size()!=5: return false
	var seen: Array[int]=[]
	for i in 5:
		var id: Variant=layout.decor[i]
		if not _in_range(layout.fish[i],0,3) or not _in_range(id,-1,27): return false
		if id!=-1:
			if int(id) in seen: return false
			seen.append(int(id))
		if not limits.is_empty() and (int(id) not in limits.pieces or layout.fish[i]>limits.fish[i]): return false
	return true

# JSON arrives as floats. Normalize before comparing choices with integer IDs.
static func from_wire(layout: Dictionary) -> Dictionary:
	return {"fish":layout.fish.map(func(n): return int(n)),"decor":layout.decor.map(func(n): return int(n)),"light":int(layout.light)}

static func initial(profile: Dictionary) -> Dictionary:
	var limits:=for_owner(profile)
	if valid(profile.get("homeAquarium"),limits): return profile.homeAquarium.duplicate(true)
	return {"fish":limits.fish,"decor":DEFAULT_DECOR.duplicate(),"light":0}

static func title(id: int) -> String:
	if id<0: return "Empty"
	if id<3: return STARTERS[id]
	if id<8: return SURVEY.data.sites[id-3].relic
	if id<12: return SALVAGE.TITLES[id-8]
	return GEAR.TITLES[id-12]
