extends RefCounted
## Cup scoring is derived from the shared simulation. Garage rewards are
## cosmetics, never account currency or inputs to kart physics.
const Race := preload("res://game/snowbell/race.gd")
const POINTS := [10,7,5,3,1]
const PARTS := [["Comet","Rally GT","Aurora"],["Whitewall","Carbon","Solar"],["Kite","Manta","Phoenix"],["Ice","Cherry","Sunset"]]
const LABELS := ["Body","Tires","Wing","Trail"]
const GOALS := ["Podium in a Cup","Boost from 3 drifts","Land a sky spin","Take 3 shortcuts"]
const FACTORS := [1,3,9,27]
var active := false
var level := 1
var round_id := 0
var total := [0,0,0,0,0]
var standings := [0,1,2,3,4]
var kit := 0
var auto_gas := false
var fx_off := false
var music_off := false
var badges := 0
var records := [0.0,0.0,0.0,0.0]
var cups := 0
var medals := [0,0,0]
var reward := ""
var path := ""
var _account: Node
var _player := 0

func load_garage(tree: SceneTree, session: Node) -> void:
	var key := "local"
	if OS.has_feature("web"):
		bind_account(session)
		return
	else:
		var profile: RefCounted = tree.get_meta("willowbrook_profile",null)
		if not profile or profile._save_path=="": return
		key += str(str(profile._save_path).hash())
	path = "user://snowbell_"+key+".cfg"
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK: return
	kit = clampi(int(cfg.get_value("garage","kit",0)),0,80)
	badges = int(cfg.get_value("garage","badges",0))&15
	level = clampi(int(cfg.get_value("garage","level",1)),0,2)
	auto_gas = cfg.get_value("garage","gas",false)==true
	fx_off = cfg.get_value("audio","fx_off",false)==true
	music_off = cfg.get_value("audio","music_off",false)==true
	cups = maxi(0,int(cfg.get_value("garage","cups",0)))
	for i in 4: records[i] = maxf(0,float(cfg.get_value("laps",str(i),0)))
	for i in 3: medals[i] = maxi(0,int(cfg.get_value("medals",str(i),0)))

func bind_account(session: Node) -> void:
	_account = session
	_player = session.skate_profile_id()
	var data: Dictionary = session.activities.value("snowbell",{})
	if data.is_empty(): return
	for field in ["kit","badges","level","cups"]: set(field,int(data[field]))
	auto_gas = data.gas
	fx_off = data.fx_off
	music_off = data.music_off
	for i in 4: records[i] = float(data.records[i])
	for i in 3: medals[i] = int(data.medals[i])

func save() -> void:
	if _account!=null:
		var data := {"kit":kit,"badges":badges,"level":level,"cups":cups,"gas":auto_gas,
			"fx_off":fx_off,"music_off":music_off,"records":records,"medals":medals}
		if _player!=_account.skate_profile_id() or not _account.activities.submit(_account,"snowbell",data):
			reward = "Garage not saved. Reconnect."
		return
	if path.is_empty(): return
	var cfg := ConfigFile.new()
	for field in ["kit","badges","level","cups"]: cfg.set_value("garage",field,get(field))
	cfg.set_value("garage","gas",auto_gas)
	cfg.set_value("audio","fx_off",fx_off)
	cfg.set_value("audio","music_off",music_off)
	for i in 4: cfg.set_value("laps",str(i),records[i])
	for i in 3: cfg.set_value("medals",str(i),medals[i])
	if cfg.save(path)!=OK: push_warning("Could not save the Snowbell garage.")

func part(i: int) -> int:
	return int(kit/FACTORS[i])%3

func cycle(i: int) -> void:
	var old := part(i)
	var next := (old+1)%(3 if badges&(1<<i) else 2)
	kit += (next-old)*FACTORS[i]
	save()

func begin() -> void:
	round_id = 0
	total.fill(0)
	standings = [0,1,2,3,4]
	reward = ""

func score(race: Race, slot: int) -> void:
	var d := race.grid[slot]
	reward = ""
	round_id += 1
	if active:
		for row in race.grid:
			if row.finish: total[row.slot] += POINTS[row.rank-1]
		# A better finish in the most recent round breaks a points tie.
		standings.sort_custom(func(a,b):
			if total[a]!=total[b]: return total[a]>total[b]
			return race.grid[a].rank<race.grid[b].rank)
	var podium := false
	# A timeout scores zero for that race. It doesn't erase an overall
	# podium earned in earlier rounds.
	var completed: bool = active and round_id==4 and total[slot]>0
	if completed:
		cups += 1
		var place := standings.find(slot)
		if place<3:
			medals[place] += 1
			podium = true
	if d.finish and d.best_lap>0:
		var id := race.course.id
		if not records[id] or d.best_lap<records[id]:
			records[id] = d.best_lap
			reward = "New best lap!"
	if not d.finish and not completed: return
	var earned := [podium,d.finish and d.drift_count>=3,d.finish and d.stunts>=1,d.finish and d.shortcuts>=3]
	for i in 4:
		if earned[i] and not (badges&(1<<i)):
			badges |= 1<<i
			reward = "Unlocked "+PARTS[i][2]+" "+LABELS[i].to_lower()+"!"
	save()
