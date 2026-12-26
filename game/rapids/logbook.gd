extends RefCounted
## Browser accounts receive their ledger from rapids.mjs. The same ledger
## is committed with the native wallet in ONE profile transaction.
const River := preload("res://game/rapids/river.gd")
const OPTIONS := [["Sunburst","Lagoon","Orchid"],["Mango","Reef","Berry"],["Amber","Mint","Rose"],["None","Maple","Rescue"]]
const LABELS := ["Raft","Paddle","Helmet","Mascot"]
const LEVEL := [[0,2,8],[0,1,5],[0,3,7],[0,1,4]]
var mask := 0
var day := 0
var today := 0
var best := 0
var milestones := 0
var cave := false
var earned := 0
var kit := 0
var path := ""
var saved_ok := true
var profile: RefCounted

func count() -> int:
	var n := 0
	for i in 12: n += (mask>>i)&1
	return n

func next_friend() -> int:
	for i in 12:
		if mask&(1<<i):return i
	return -1

func part(i: int) -> int:
	return int(kit/[1,3,9,27][i])%3

func cycle(i: int) -> void:
	var option := (part(i)+1)%3
	if count()<LEVEL[i][option]: option = 0
	kit += (option-part(i))*int([1,3,9,27][i])
	if not path.is_empty():
		var cfg := ConfigFile.new()
		cfg.set_value("outfit","kit",kit)
		if cfg.save(path)!=OK: push_warning("Raft outfit could not be saved")

func _outfit() -> void:
	if path.is_empty(): return
	var cfg := ConfigFile.new()
	if cfg.load(path)==OK: kit = clampi(int(cfg.get_value("outfit","kit",0)),0,80)
	for i in 4:
		if count()<LEVEL[i][part(i)]: kit -= part(i)*int([1,3,9,27][i])

func receive(p: Dictionary) -> void:
	mask = int(p.mask)
	today = int(p.today)
	day = int(p.day)
	best = int(p.best)
	milestones = int(p.milestones)
	cave = p.cave
	earned = int(p.get("earned",0))
	saved_ok = p.get("ok",true)
	_outfit()

func load_profile(owner: RefCounted,session: Node) -> void:
	profile = owner
	if OS.has_feature("web"):
		if session.has_method("skate_profile_id") and session.skate_profile_id()>0:
			path = "user://river_web_%s.cfg"%session.skate_profile_id()
		return
	if profile._save_path!="": path = "user://river_native_%s.cfg"%str(profile._save_path).hash()
	today = int(Time.get_unix_time_from_system()/86400)
	cave = profile.woods_hunt_complete()
	var p: Variant = profile.snapshot().get("wildwater",{})
	if p is Dictionary:
		for field in ["mask","day","best","milestones"]:
			if p.get(field) is int and p[field]>=0: set(field,p[field])
		mask &= 4095
		milestones &= 3
	_outfit()

func complete(game: River,seat: int) -> void:
	if OS.has_feature("web") or not game.done: return
	earned = 0
	saved_ok = true
	if game.contributions[seat]<3: return
	var b := game.boats[seat if game.mode==River.RALLY else 0]
	var data := {"day":day,"best":best,"mask":mask|b.mask,"milestones":milestones}
	today = int(Time.get_unix_time_from_system()/86400)
	if game.mode==River.ENDLESS: data.best = maxi(best,int(b.s/100))
	if b.saved>=3 and today>day:
		data.day = today
		earned += 3
	if game.mode==River.EXPEDITION and b.saved>=3 and not milestones&1:
		data.milestones |= 1
		earned += 2
	if data.mask==4095 and not milestones&2:
		data.milestones |= 2
		earned += 5
	var next: Dictionary = profile.snapshot()
	next.wildwater = data
	next.stars += earned
	saved_ok = profile.commit(next)
	if saved_ok:
		for key in data: set(key,data[key])
	else: earned = 0
