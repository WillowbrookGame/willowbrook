
extends RefCounted
## Validate backend packets once, before they reach account views or the arcade relay.
const WEAR := preload("res://game/avatars/wardrobe_mesh.gd")
const JOB_DATA := preload("res://game/progression/web_tasks.json")
const MAX_PACKET_BYTES := 1048576
const MAX_BROWSER_CONNECTIONS := 64
const REEF_PHOTO_IDS := ["clownfish","bluetang","butterflyfish","coralgrouper","parrotfish","tuna","shark","sunfish","humpback"]
const SKYHILL := preload("res://game/skyhill/presence.gd")
const BANK_ELEVATOR := preload("res://game/skyhill/bank_elevator_timetable.gd")
const HOUSE_PAINT_IDS := ["default","sage","sky","peach","butter","slate"]
const PET_CATALOG := preload("res://game/pets/catalog.gd")
const SKATE_PRESENCE := preload("res://game/skatepark/skate_presence.gd")
# Keep the outer seat and dismount margin in sync with the street survey.
const WEST_STREET_LIMIT := preload("res://game/home/neighborhood/street_layout.gd").WEST_LIMIT
const ZONES := ["town","beach","arcade","bank","vet","salon","store","cafe","library","city_hall","dive_shop","reef","skatepark","woods","museum","airfield","rapids","snowbell","neighborhood",SKYHILL.ZONE,"balloon_climb","private"]


const BUG_BOOK = preload("res://game/network/browser/bug_catalog.json")
const BUG_SITES = preload("res://game/network/browser/bug_sites.json")
const CAMP_SITES = preload("res://game/network/browser/camp_sites.json")

static func _specimen(v: Variant) -> bool:
	return v is Dictionary and _text(v.get("id"),40) and _whole(v.get("kind"),0,BUG_BOOK.data.species.size()-1) and _whole(v.get("seed"),1,2147483647) and _whole(v.get("site"),0,BUG_SITES.data.sites.size()-1) and v.get("version")==1 and (not v.has("home") or v.home is bool) and (not v.has("portrait") or v.portrait is bool)


static func _garden_door(d: Variant) -> bool:
	if not d is Dictionary or not _whole(d.get("owner"),1,2147483647) or not _text(d.get("name"),32): return false
	if not _whole(d.get("total"),0,int(BUG_BOOK.data.museum.capacity)): return false
	if not _whole(d.get("rank",0),0,2147483647): return false
	if d.has("caught") and (d.total!=BUG_BOOK.data.museum.capacity or not _whole(d.caught,d.total,2147483647*BUG_BOOK.data.species.size())): return false
	var portrait: Variant=d.get("portrait")
	return portrait==null or (portrait is Dictionary and _whole(portrait.get("kind"),0,BUG_BOOK.data.species.size()-1) and _whole(portrait.get("seed"),1,2147483647))


static func _garden_action(a: Variant) -> bool:
	if not a is Dictionary or not _whole(a.get("actor"),1,2147483647) or not _text(a.get("key"),40): return false
	if a.get("op") not in ["hand","place","cheer"] or not _text(a.get("id"),40): return false
	return (a.id=="")==(a.op=="cheer") and _num(a.get("age"),0,BUG_BOOK.data.museum.actions[a.op]*.001)


static func _bugs(v: Variant) -> bool:
	if not v is Dictionary or not v.get("owned") is bool or not v.get("out") is bool or not v.get("guest") is bool: return false
	if not _whole(v.get("self",1),1,2147483647) or not v.get("visitors",false) is bool: return false
	if not _whole(v.get("room"),0,2147483647) or not _whole(v.get("rev"),0,2147483647) or not _num(v.get("clock"),0,600000): return false
	if not _rows(v.get("visits",[]),64,_garden_action): return false
	if not _num(v.get("showMs",0),0,BUG_BOOK.data.museum.showMs): return false
	if not _whole(v.get("gardenRev",0),0,2147483647) or not _text(v.get("owner",""),32): return false
	if v.has("residents"):
		if not _rows(v.residents,int(BUG_BOOK.data.museum.capacity),_specimen): return false
	elif not v.room or not v.has("gardenRev"): return false
	if v.has("items"):
		var total: int=BUG_BOOK.data.species.size()
		if not _rows(v.items,1000,_specimen) or not _rows(v.get("counts"),total,func(i): return _whole(i,0,2147483647)) or v.counts.size()!=total: return false
	if not _whole(v.get("gardenRank",0),0,2147483647): return false
	if not _rows(v.get("doors"),int(BUG_BOOK.data.museum.directoryLimit),_garden_door): return false
	if not _rows(v.get("wild"),6,func(b): return _specimen(b) and _whole(b.get("scares"),0,2) and b.get("alert") is bool and _num(b.get("flight"),0,1) and _num(b.get("trip",0),0,1) and _num(b.get("yaw"),-7,7) and _num(b.get("x"),-36,36) and _num(b.get("z"),-32,32) and _num(b.get("y"),0,3)): return false
	if not _rows(v.get("hunters"),64,func(h): return h is Dictionary and _whole(h.get("id"),1,2147483647) and h.get("out") is bool and h.get("slow") is bool): return false
	for h in v.hunters:
		var a: Variant=h.get("action")
		if a==null: continue
		if not a is Dictionary or not _text(a.get("key"),40) or a.get("op") not in ["pickup","draw","stow","sweep"] or not _num(a.get("age"),0,2) or not _num(a.get("level"),0,3): return false
		if a.has("verdict") and (not _text(a.verdict,16) or (a.verdict=="caught" and not _specimen(a.get("item")))): return false
	var r: Variant=v.get("reply")
	return r==null or (r is Dictionary and _text(r.get("key"),40) and _text(r.get("verdict"),16) and (r.verdict!="caught" or _specimen(r.get("item"))))


static func _wildlight(v: Variant) -> bool:
	if not v is Dictionary or not v.get("open") is bool: return false
	for key in ["current","round"]:
		if not _whole(v.get(key),0,2147483647): return false
	if not _whole(v.get("album"),0,4095): return false
	if v.round==0: return true
	if not _whole(v.get("mask"),0,7) or not _whole(v.get("team"),0,7): return false
	if (int(v.mask)&int(v.team))!=int(v.mask): return false
	if not _rows(v.get("spots"),3,func(i): return _whole(i,0,CAMP_SITES.data.spots.size()-1)): return false
	if not _rows(v.get("animals"),3,func(i): return _whole(i,0,11)): return false
	if v.animals.size()!=3 or v.spots.size()!=3: return false
	if not v.get("paths") is Array or v.paths.size()!=3: return false
	var families := 0
	for i in 3:
		families|=1<<(int(v.animals[i])>>2)
		if not _rows(v.paths[i],4,func(n): return _whole(n,0,2)) or v.paths[i].size()<2: return false
	return families==7


static func _camp(v: Variant) -> bool:
	if v is Dictionary and v.has("seek") and not _wildlight(v.seek): return false
	if not v is Dictionary or not _num(v.get("phase"),0,1) or not v.get("open") is bool: return false
	for key in ["current","round"]:
		if not _whole(v.get(key),0,2147483647): return false
	if not _whole(v.get("mask"),0,7): return false
	var sites: Dictionary = CAMP_SITES.data
	if not _rows(v.get("spots"),3,func(i): return _whole(i,0,sites.spots.size()-1)): return false
	if v.spots.size() != (3 if v.round>0 else 0): return false
	if not _rows(v.get("order"),3,func(i): return _whole(i,0,2)): return false
	if v.round>0:
		if not v.get("calls") is Array or v.calls.size()!=3: return false
		if not _rows(v.get("ownOrder"),3,func(n): return _whole(n,0,2)): return false
		var team := 0
		for n in v.order:
			if team&(1<<int(n)): return false
			team|=1<<int(n)
		var mine := 0
		for n in v.ownOrder:
			if mine&(1<<int(n)): return false
			mine|=1<<int(n)
		if mine!=int(v.mask) or (mine&team)!=mine: return false
		for i in 3:
			if not _rows(v.calls[i],5,func(n): return _whole(n,0,2)) or v.calls[i].size()!=3+i: return false
	elif not v.order.is_empty() or v.mask!=0: return false
	var f: Variant = v.get("fox")
	if not f is Array or f.size()!=4 or not _num(f[0],-35,35) or not _num(f[1],-31,31) or not _num(f[2],-4,4) or f[3] not in ["idle","walk","run","sleep","sniff","happy","alert"]: return false
	if not v.has("cue"): return false
	var cue: Variant = v.cue
	if cue!=null and (not cue is Array or cue.size()!=4 or not _whole(cue[0],1,2147483647) or cue[1] not in ["reply","pet","share","eat","song"] or not _whole(cue[2],1,2147483647) or not _whole(cue[3],0,4)): return false
	if cue!=null and cue[1]=="reply" and cue[3]>2: return false
	return _rows(v.get("rows"),MAX_BROWSER_CONNECTIONS,func(row):
		if not row is Array or row.size()!=7 or not _whole(row[0],1,2147483647): return false
		if row[1] not in ["","sit","sleep"]: return false
		var count: int = sites.beds.size() if row[1]=="sleep" else sites.seats.size()
		if row[1]=="":
			if row[2]!=-1: return false
		elif not _whole(row[2],0,count-1): return false
		return _whole(row[3],-1,4) and row[4] is bool and _whole(row[5],0,4) and _whole(row[6],0,1)
	)


static func parse(packet: PackedByteArray) -> Dictionary:
	if packet.is_empty() or packet.size() > MAX_PACKET_BYTES:
		return {}
	var parser := JSON.new()
	if parser.parse(packet.get_string_from_utf8()) != OK:
		return {}
	var body: Variant = parser.data
	return body if valid(body) else {}


static func _num(v: Variant, low: float, high: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) >= low and float(v) <= high


static func _whole(v: Variant, low: float, high: float) -> bool:
	return _num(v,low,high) and floorf(float(v)) == float(v)


static func _clock(v: Variant) -> bool:
	if not v is Dictionary or v.get("phase") not in ["Sunrise", "Day", "Sunset", "Night"]:
		return false
	for field in ["serverMs", "startMs", "endMs", "nextEndMs"]:
		if not _whole(v.get(field), 0, 9007199254740991.0): return false
	if v.has("nightMs") and not _whole(v.nightMs,0,9007199254740991.0): return false
	return v.startMs <= v.serverMs and v.serverMs < v.endMs and v.endMs < v.nextEndMs


static func _text(v: Variant, maximum: int) -> bool:
	return v is String and v.length() <= maximum


static func _nullable_num(v: Variant, low: float, high: float) -> bool:
	return v == null or _whole(v,low,high)


static func _rows(v: Variant, maximum: int, predicate: Callable) -> bool:
	if not v is Array or v.size() > maximum:
		return false
	for row: Variant in v:
		if not predicate.call(row):
			return false
	return true


static func _alias_row(v: Variant) -> bool:
	if not v is Dictionary or not _text(v.get("alias"),32) or not _text(v.get("place"),64): return false
	if v.has("gearPrizes") and not _gear_log(v.gearPrizes): return false
	if v.has("stormPrizes") and not _whole(v.stormPrizes,0,15): return false
	if v.has("subPrizes") and not _whole(v.subPrizes,0,15): return false
	if v.has("nightPrizes") and not _whole(v.nightPrizes,0,15): return false
	if v.has("deepPrizes") and not _whole(v.deepPrizes,0,15): return false
	if v.has("nurseryPrizes") and not _whole(v.nurseryPrizes,0,15): return false
	if v.has("cityPrizes") and not _whole(v.cityPrizes,0,15): return false
	if v.has("prismPrizes") and not _whole(v.prismPrizes,0,15): return false
	if v.has("canyonPrizes") and not _whole(v.canyonPrizes,0,15): return false
	if v.has("raceCups") and not _whole(v.raceCups,0,15): return false
	return not v.has("reefWins") or _reef_wins(v.reefWins)

static func _reef_wins(counts: Variant) -> bool:
	if not counts is Array or counts.size()!=4: return false
	for n in counts:
		if not _whole(n,0,9007199254740991): return false
	return true


static func _reef_y(v: Dictionary) -> float:
	if v.get("openOcean",false)==true: return -61
	if not _num(v.get("x"),-240,240) or not _num(v.get("z"),-240,240): return -30
	return preload("res://game/scuba/deep_log.gd").minimum(Vector3(v.x,0,v.z))

static func _shore_pose(v: Variant) -> bool:
	if not _pose(v,true): return false
	if v.zone=="beach": return not v.has("surfaceSwim")
	if v.zone!="reef" or v.get("openOcean")!=true: return false
	if v.has("surfaceSwim"): return v.surfaceSwim==true and not v.has("diveLook") and v.y==0
	return v.has("diveLook")

static func _pose(v: Variant, shore := false) -> bool:
	if v is Dictionary and v.has("woodsPaddle") and (v.get("zone")!="woods" or not v.woodsPaddle is bool): return false
	if not v is Dictionary or v.get("zone") not in ZONES:
		return false
	var skyhill: bool = v.zone == SKYHILL.ZONE
	if v.zone == "balloon_climb":
		if not (_num(v.get("x"),-25,25) and _num(v.get("z"),-3210,12) and _num(v.get("y"),-8,920)):
			return false
		if v.has("vehicleSeat") or v.get("rest","") != "": return false
	if v.has("dive"):
		if v.zone!="town" or v.get("grounded")!=false or v.dive not in ["fall","chute"] or v.has("vehicleSeat") or v.has("jetpack") or v.has("glide") or v.has("skate") or v.get("rest","")!="": return false
		if not (_num(v.get("x"),-40,40) and _num(v.get("z"),0,48) and _num(v.get("y"),0,901 if v.dive=="fall" else 120)): return false
	if v.has("wornSuit") and (v.zone=="reef" or not DIVE_LOG.allowed(v.wornSuit)): return false
	if v.has("diveLook") and (v.zone!="reef" or not DIVE_LOG.allowed(v.diveLook)): return false
	if v.has("seaScooter") and (v.zone!="reef" or v.seaScooter not in ["ride","boost","echo","manta"]): return false
	if v.has("jetpack"):
		if v.zone != "town" or v.has("glide") or v.has("vehicleSeat") or v.has("skate") or v.get("rest","") != "":
			return false
		if v.jetpack != "worn" and (v.jetpack not in ["boost","coast"] or v.get("grounded") != false):
			return false
	if v.has("glide") and ((not skyhill and (v.zone != "town" or v.get("grounded") != false or v.has("vehicleSeat"))) or v.get("rest","") != "" or not SKYHILL.valid_glide(v.glide)):
		return false
	var max_xz := 1200. if v.zone=="reef" and v.get("openOcean",false)==true else SKYHILL.MAX_GLIDE_XZ if skyhill and v.has("glide") else (3210.0 if v.zone=="balloon_climb" else (256.0 if v.zone=="neighborhood" else 240.0))
	# Shore visitors are projected into beach space from the entire ocean chart.
	if shore and v.zone=="beach": max_xz=1200.
	if v.has("coastDepth"):
		if v.get("mainland")!=true or v.get("grounded")!=false or not _num(v.coastDepth,0.,5.): return false
		if v.coastDepth>0 and not v.has("wornSuit"): return false
		if v.has("vehicleSeat") or v.has("glide") or v.has("dive") or v.has("jetpack") or v.has("skate"): return false
	if v.has("mainland"):
		if v.mainland!=true or v.zone not in ["town","woods","airfield","neighborhood","skyhill"]: return false
		if v.zone in ["town","neighborhood"]:
			if not _num(v.get("x"),-2080,720) or not _num(v.get("z"),-1312,410): return false
			max_xz=2080.
	if v.has("skate"):
		var mainland: bool = v.get("mainland",false)==true
		if v.has("glide") or (v.zone not in ["town","skatepark"] and not (mainland and v.zone=="neighborhood")): return false
		if not SKATE_PRESENCE.valid(v.skate,mainland): return false
	return _whole(v.get("id"),1,2147483647) and _text(v.get("alias"),32) and _num(v.get("x"),WEST_STREET_LIMIT if v.zone=="neighborhood" and not v.has("mainland") else -max_xz,max_xz) and _num(v.get("y"),SKYHILL.MIN_Y if skyhill else (_reef_y(v) if v.zone == "reef" else -10),901 if v.has("dive") else SKYHILL.MAX_Y if v.zone in ["town", SKYHILL.ZONE] else (920 if v.zone=="balloon_climb" else 25)) and _num(v.get("z"),-max_xz,max_xz) and _num(v.get("yaw"),-7,7) and v.get("grounded") is bool and (not v.has("character") or _text(v.character,16)) and WEAR.valid(v.get("style","-----")) and v.get("moving") is bool and v.get("rest","") in ["","sit"] and (not v.has("vehicleSeat") or _vehicle_seat(v.vehicleSeat))


static func _marker(v: Variant) -> bool:
	return v is Dictionary and v.get("zone") in ZONES and v.get("zone") != "private" and _num(v.get("x"),-240,240) and _num(v.get("z"),-240,240) and _num(v.get("radius"),0.1,12.0) and _text(v.get("label"),128)


static func _job_marker(v: Variant) -> bool:
	return _marker(v) and _text(v.get("job"),32) and v.get("kind") in ["starter","work","delivery","start","hire"] and v.get("pending") is bool


static func _hunt_marker(v: Variant) -> bool:
	return _marker(v) and _text(v.get("id"),32) and _text(v.get("hint"),180) and _text(v.get("asset"),120)


static func _rank(v: Variant, field: String) -> bool:
	return v is Dictionary and _whole(v.get("rank"),1,50) and _text(v.get("displayName"),32) and _whole(v.get(field),0,9007199254740991.0)


static func _starter_waits(v: Variant) -> bool:
	if v == null:
		return true # Older isolated preview packets show unknown, never a false "ready".
	if not v is Dictionary:
		return false
	var starters: Dictionary = JOB_DATA.data.starterQuests
	for id in starters:
		if not _whole(v.get(id),0,float(starters[id].cooldownMs)):
			return false
	for id in v:
		if not starters.has(id) and (id not in ["store","cafe"] or not _whole(v[id],0,300000)):
			return false
	return true


static func _job_state(v: Variant) -> bool:
	return v is Dictionary and _text(v.get("status"),180) and v.get("eligible") is bool and _starter_waits(v.get("starterWaitMs")) and (v.get("current")==null or _job_marker(v.current)) and _rows(v.get("memberships"),30,func(r): return _text(r,32)) and _rows(v.get("completed"),12,func(r): return _text(r,32)) and _rows(v.get("available"),40,_job_marker) and _rows(v.get("employers"),12,_job_marker)


static func _hunt_state(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	for key in ["startedAt","completedAt","bestMs","elapsedMs"]:
		if not _nullable_num(v.get(key),0,9007199254740991.0):
			return false
	return (v.get("runId")==null or _text(v.runId,64)) and v.get("trophyAwarded") is bool and v.get("rewardClaimed") is bool and _text(v.get("rewardKind"),48) and _rows(v.get("collected"),8,func(r): return _text(r,32)) and _rows(v.get("placements"),8,_hunt_marker)


static func _pet_row(v: Variant) -> bool:
	return v is Dictionary and _text(v.get("id"),64) and not v.id.is_empty() and _text(v.get("species"),16)

static func house_paint_id(v: Variant) -> bool:
	return v is String and v in HOUSE_PAINT_IDS


static func _home_address(home: Dictionary) -> bool:
	var plot: Variant = home.get("plot")
	if not _whole(plot,0,109) or home.get("variant") not in ["starter","cottage","family"]:
		return false
	if home.has("paint") and not house_paint_id(home.paint): return false
	if int(plot) < 6:
		return not home.has("address")
	var address: Variant = home.get("address")
	return address is Dictionary and address.size()==3 and address.get("zone")=="neighborhood" and _whole(address.get("block"),0,12) and _whole(address.get("lot"),0,7) and int(plot)==6+8*int(address.block)+int(address.lot)


static func _pet_payload(progress: Dictionary) -> bool:
	if not progress.has("pets"): return true
	if progress.has("housingBlocks") and not _whole(progress.housingBlocks,0,13): return false
	var ours: Variant = progress.pets
	if not ours is Dictionary or not _rows(ours.get("owned"),20000,_pet_row): return false
	if ours.get("activeId")!=null and not _text(ours.activeId,64): return false
	var home: Variant = progress.get("home")
	if home!=null and (not home is Dictionary or not _home_address(home)): return false
	var mortgage: Variant = progress.get("mortgage")
	if mortgage!=null:
		if not mortgage is Dictionary or not _text(mortgage.get("id"),32) or mortgage.id.length()!=32 or not _whole(mortgage.get("principal"),12,300) or int(mortgage.principal) not in [12,100,200,300]: return false
		if home==null or mortgage.get("homeId")!=home.plot or not _whole(mortgage.get("balance"),0,mortgage.principal): return false
	return progress.get("bankEligible") is bool and _rows(progress.get("homePlots"),6,func(r): return r is Dictionary and _whole(r.get("plot"),0,5) and r.get("available") is bool)

static func _classes(v: Variant, park_mowing := false) -> bool:
	if not v is Dictionary: return false
	var courses: Array = JOB_DATA.data.workDefinitions.keys()
	# Older servers may still advertise a retired tuition course.
	for retired in ["cafe","vet","store"]:
		if v.has(retired): courses.append(retired)
	if v.size()!=courses.size(): return false
	for course in courses:
		var row: Variant = v.get(course)
		if not row is Dictionary or not _whole(row.get("tier"),0,3): return false
		var tier := int(row.tier)
		var reward: int = int(preload("res://game/park/mow_rules.json").data.rewards[tier]) if course=="park" and park_mowing else [3,5,8,10][tier]
		if not _whole(row.get("paid"),0,[49,119,199,0][tier]) or row.get("reward")!=reward: return false
	return true


static func _fish_id(v: Variant) -> bool:
	return _text(v,64) and not v.is_empty()

static func _fish_item(v: Variant) -> bool:
	return v is Dictionary and _fish_id(v.get("id")) and _text(v.get("type"),32) and _text(v.get("name"),40) and _whole(v.get("value"),1,50)

static func _fish_cast(v: Variant) -> bool:
	if v is Dictionary and v.has("reel"):
		var reel: Variant = v.reel
		# Reel snapshot is a bounded fixed-step checkpoint. Bare casts still validate.
		if not (reel is Dictionary and _fish_time(reel.get("start")) and _whole(reel.get("step"),0,560) and _num(reel.get("tension"),0,1) and _num(reel.get("progress"),0,1) and _whole(reel.get("heldUntil"),0,560) and _whole(reel.get("red"),0,8)):
			return false
		if not (_fish_time(v.get("biteAt")) and _fish_time(v.get("expiresAt")) and v.biteAt <= reel.start and reel.start <= v.expiresAt):
			return false
	return v == null or (v is Dictionary and _fish_id(v.get("id")) and (v.get("fishId")==null or _fish_id(v.fishId)) and _num(v.get("x"),-60,60) and _num(v.get("z"),-60,60) and _fish_time(v.get("startedAt")) and _fish_time(v.get("landAt")) and _rows(v.get("nibbles"),3,_fish_time) and (v.get("biteAt")==null or _fish_time(v.biteAt)) and _fish_time(v.get("expiresAt")) and v.startedAt<=v.landAt and v.landAt<=v.expiresAt)

static func _fish_time(v: Variant) -> bool:
	return _whole(v,0,9007199254740991.0)

static func _fish_state(v: Variant) -> bool:
	return v is Dictionary and v.get("equipped") is bool and _fish_cast(v.get("cast")) and _rows(v.get("inventory"),500,_fish_item)

static func _fish_display(v: Variant) -> bool:
	return v is Dictionary and v.get("equipped") is bool and _fish_cast(v.get("cast"))

static func _fish_shadow(v: Variant) -> bool:
	return v is Dictionary and _fish_id(v.get("id")) and _num(v.get("x"),-60,60) and _num(v.get("z"),-60,60) and _num(v.get("size"),.1,3) and _num(v.get("headingX",0),-1,1) and _num(v.get("headingZ",0),-1,1)

static func _papers(v: Variant, limit: int) -> bool:
	return _rows(v,limit,func(k): return k is String and k in ["linen","brook","orchard","honey","starglow","petal"])

static func _home_scene(v: Variant) -> bool:
	if v is Dictionary and v.has("plot") and not _whole(v.plot,0,109): return false
	if not v is Dictionary or v.get("variant") not in ["starter","cottage","family"] or not v.get("owner") is bool: return false
	if not _rows(v.get("visitors"),MAX_BROWSER_CONNECTIONS-1,func(row):
		return row is Dictionary and _whole(row.get("id"),1,2147483647) and _text(row.get("alias"),32) and _text(row.get("character"),16) and WEAR.valid(row.get("style","-----")) and _num(row.get("x"),-6,30) and _num(row.get("y"),-.2,4.3) and _num(row.get("z"),-5,5) and _num(row.get("yaw"),-3.142,3.142) and row.get("moving") is bool and row.get("grounded") is bool): return false
	if v.owner: return v.get("locked") is bool and not v.has("decor") and not v.has("petSpecies")
	if v.has("walls") and not _papers(v.walls,3): return false
	if v.has("petSpecies") and not _rows(v.petSpecies,48,func(kind): return kind is String and kind in PET_CATALOG.SPECIES): return false
	return not v.has("locked") and _rows(v.get("decor"),20,func(row):
		return row is Dictionary and _tank_row(row) and _text(row.get("id"),12) and _text(row.get("kind"),48) and _whole(row.get("room"),0,2) and _num(row.get("x"),-6,6) and _num(row.get("y"),0,4) and _num(row.get("z"),-5,5) and _whole(row.get("rotation"),0,3))

static func _visit_reply(v: Dictionary) -> bool:
	var op: Variant = v.get("action")
	if op in ["eject","readOnly"]: return _text(v.get("text"),120)
	if op not in ["enter","leave","lock","invalid"] or not v.get("ok") is bool: return false
	if not v.ok: return _text(v.get("error"),120)
	if op=="enter": return _whole(v.get("plot"),0,109) and v.get("variant") in ["starter","cottage","family"]
	if op=="lock": return v.get("locked") is bool
	return op=="leave"

static func _maker_barn(v: Variant) -> bool:
	if not v is Dictionary or not _whole(v.get("revision"),0,2147483647) or not _whole(v.get("age"),-1,60000) or not _text(v.get("builder"),32):
		return false
	if not v.get("cells") is Array or v.cells.size() != 35 or v.cells[0] != 0 or v.cells[-1] != 0:
		return false
	for piece: Variant in v.cells:
		if not _whole(piece,0,8): return false
	return true


static func _playground_state(v: Variant) -> bool:
	if not v is Dictionary or v.get("self") not in ["","swing-0","slide","seesaw-0","seesaw-1"]: return false
	return _rows(v.get("active"),4,func(row): return row is Dictionary and row.get("target") in ["swing-0","slide","seesaw-0","seesaw-1"] and _whole(row.get("ageMs"),0,86400000))


static func _fish_world(v: Dictionary) -> bool:
	if v.has("fishPopulation") and (not _fish_time(v.get("serverTime")) or not _rows(v.fishPopulation,10,_fish_shadow)):
		return false
	if v.has("fishingVisual") and not _fish_display(v.fishingVisual):
		return false
	for row: Dictionary in v.players:
		if row.has("fishingEquipped") and not row.fishingEquipped is bool:
			return false
		if row.has("fishingCast") and not _fish_cast(row.fishingCast):
			return false
	return true

static func _fish_reply(m: Dictionary) -> bool:
	if m.action != "fishing":
		return true
	if not _fish_id(m.get("requestId")) or m.get("operation") not in ["equip","putAway","cast","reel","cancel","quote","sell"] or not _fish_state(m.get("fishing")):
		return false
	if m.has("caught") and not _fish_item(m.caught):
		return false
	if m.has("quote"):
		var q: Variant = m.quote
		if not q is Dictionary or not _fish_id(q.get("quoteId")) or not _whole(q.get("total"),0,25000) or not _fish_time(q.get("expiresAt")) or not _rows(q.get("items"),500,_fish_item):
			return false
	return true

static func _tank_row(row: Dictionary) -> bool:
	if row.get("kind")!="aquarium": return not row.has("aquarium")
	return preload("res://game/home/aquarium_collection.gd").valid(row.get("aquarium"))

static func _furniture_row(r: Variant) -> bool:
	return r is Dictionary and _text(r.get("kind"),48) and _whole(r.get("quantity"),1,9007199254740991.0)

static func _furniture_placement(r: Variant) -> bool:
	return r is Dictionary and _tank_row(r) and _text(r.get("id"),24) and _text(r.get("kind"),48) and _whole(r.get("room"),0,2) and _num(r.get("x"),-6,6) and _num(r.get("z"),-5,5) and _num(r.get("y"),0,4) and _whole(r.get("rotation"),0,3) and _whole(r.get("revision"),0,9007199254740991.0) and (r.get("supportId")==null or _text(r.supportId,24)) and (r.get("surfaceId")==null or _text(r.surfaceId,32))

static func _furniture(v: Variant) -> bool:
	if v is Dictionary and v.has("workshop"):
		var w: Variant = v.workshop
		if not w is Dictionary or not w.get("kit") is bool or not _papers(w.get("owned"),6) or not _papers(w.get("walls"),3): return false
	return v is Dictionary and _rows(v.get("stock"),60,_furniture_row) and _rows(v.get("placed"),20,_furniture_placement) and _rows(v.get("deliveries"),50,func(r): return _furniture_row(r) and _text(r.get("id"),24))

static func _neighbor_marker(v: Variant) -> bool:
	return v is Dictionary and _text(v.get("label"),70) and _num(v.get("worldX"),-80,80) and _num(v.get("worldZ"),-62,62) and v.get("radius")==7 and v.get("business") in [null,"library","cafe"]


static func _neighbor_state(v: Variant) -> bool:
	if not v is Dictionary or not v.get("available") is bool or not v.get("routes") is Array:
		return false
	if not v.available:
		return v.get("revision")==null and v.get("current")==null and v.routes.is_empty()
	if not _whole(v.get("revision"),0,9007199254740991.0) or v.routes.size()!=2:
		return false
	for i in range(2):
		var r: Variant = v.routes[i]
		if not r is Dictionary or r.get("route")!=["gardener","librarian"][i] or not _text(r.get("label"),15) or (not _whole(r.get("reward"),3,10) or int(r.get("reward")) not in [3,5,8,10]) or not _neighbor_marker(r.get("marker")) or not _whole(r.get("waitMs"),0,60000) or (r.has("completed") and not r.completed is bool):
			return false
	var c: Variant = v.get("current")
	return c==null or (c is Dictionary and c.get("route") in ["gardener","librarian"] and _whole(c.get("step"),0,2) and _neighbor_marker(c.get("marker")))


static func _neighbor_reply(m: Dictionary) -> bool:
	if m.get("action")!="neighborQuest": return true
	if not m.has("neighborQuests") or m.get("operation") not in ["start","step","cancel","invalid"] or (m.get("requestId")!=null and not _text(m.requestId,64)): return false
	return not m.ok or (_whole(m.get("earned"),0,10) and m.get("replay") is bool)


static func _yard_flags(v: Variant) -> bool:
	return v is Dictionary and v.get("fence") is bool and v.get("trees") is bool and v.get("decor") is bool

static func _yard(v: Variant) -> bool:
	return v is Dictionary and v.get("eligible") is bool and _yard_flags(v.get("flags"))

static func _yard_public(v: Variant) -> bool:
	return _rows(v,6,func(r): return _yard_flags(r) and _whole(r.get("plot"),0,5))

const CARGO_RULES := preload("res://game/network/browser/reef_cargo.json")
static func _shark_vector(v: Variant, low: Array, high: Array) -> bool:
	if not v is Array or v.size()!=3: return false
	for i in 3:
		if not _num(v[i],low[i],high[i]): return false
	return true

static func _reef_guard(v: Variant, rules: Dictionary) -> bool:
	if not v is Dictionary or v.get("mode") not in ["watch","clear","warning","chase","cover","escape","safe","bubbles","bump"]: return false
	if not _shark_vector(v.get("at"),[-2,-31,-70],[19,-8,-40]) or not _shark_vector(v.get("front"),[-1.001,-1.001,-1.001],[1.001,1.001,1.001]): return false
	if not _num(v.get("left"),0,rules.grace) or not _num(v.get("cool"),0,rules.refill): return false
	if v.mode=="bubbles": return _shark_vector(v.get("bait"),rules.min,rules.max)
	return v.get("bait") is Array and v.bait.is_empty()

static func _scooter_heat(v: Variant) -> bool:
	if not v is Dictionary or not _whole(v.get("open"),-1,6): return false
	if v.get("phase")=="idle": return true
	if v.get("phase") not in ["lobby","count","run","finish"]: return false
	if not v.get("solo") is bool or not v.get("competed") is bool or not _whole(v.get("heat"),1,9007199254740991): return false
	if not _whole(v.get("seat"),0,5) or not _whole(v.get("rank"),1,6) or not _whole(v.get("steps"),0,19): return false
	if not _whole(v.get("ms"),0,9007199254740991) or not _whole(v.get("split"),0,180000): return false
	if v.has("reward"):
		var r: Variant=v.reward
		if not r is Dictionary or not _whole(r.get("earned"),0,10) or not _whole(r.get("newCups"),0,15) or not r.get("pb") is bool: return false
	return _rows(v.get("rows"),6,func(row): return row is Dictionary and _text(row.get("nick"),32) and _whole(row.get("steps"),0,19) and _whole(row.get("time"),0,180000)) and not v.rows.is_empty()

static func _reef_cargo(v: Variant) -> bool:
	if not v is Dictionary or v.get("mode") not in ["rest","tow","drift","delivered"]: return false
	for key in ["viewer","lead","helper","round"]:
		if not _whole(v.get(key),1 if key in ["viewer","round"] else 0,2147483647): return false
	if (v.mode == "tow") != (v.lead > 0) or (v.helper and (not v.lead or v.helper == v.lead)): return false
	var rules: Dictionary = CARGO_RULES.data
	var ping: Variant = v.get("ping")
	if not ping is Dictionary: return false
	if not ping.is_empty() and not (_whole(ping.get("id"),1,2147483647) and _num(ping.get("x"),-116,116) \
			and _num(ping.get("y"),_reef_y(ping),1) and _num(ping.get("z"),-234,72) \
			and preload("res://game/scuba/reef_bounds.gd").inside(Vector3(ping.x,ping.y,ping.z))): return false
	var stage: int = (int(v.round)-1)%rules.hauls.size()
	if stage==2 and v.mode!="delivered":
		if not _reef_guard(v.get("guard"),rules.shark): return false
	elif v.has("guard"): return false
	var haul: Dictionary = rules.hauls[stage]
	return v.get("charged") is bool and v.get("replay") is bool and _num(v.get("pulse"),0,rules.surge) \
		and _num(v.get("x"),haul.min[0],haul.max[0]) and _num(v.get("z"),haul.min[1],haul.max[1]) \
		and _num(v.get("y"),haul.bag[1]-.01,haul.net[1]+.01)


static func _reef_photo_ids(v: Variant) -> bool:
	return _rows(v, REEF_PHOTO_IDS.size(), func(id): return id is String and id in REEF_PHOTO_IDS) and v.all(func(id): return v.count(id) == 1)


static func _reef_photo_reply(m: Dictionary) -> bool:
	if m.action != "reefPhotos":
		return true
	if m.operation != "record" or not _fish_id(m.get("requestId")) or not _reef_photo_ids(m.get("reefPhotos")):
		return false
	if not m.ok:
		return true
	return m.get("species") in m.reefPhotos and m.get("newDiscovery") is bool and _whole(m.get("count"),m.reefPhotos.size(),m.reefPhotos.size()) and _whole(m.get("total"),REEF_PHOTO_IDS.size(),REEF_PHOTO_IDS.size())


static func _skate_progress(v: Variant) -> bool:
	if v == null: # The server preserved an unrecognized skate save.
		return true
	if not v is Dictionary or not _whole(v.get("epoch"), 0, 2147483647) or not v.get("progress") is Dictionary:
		return false
	var p: Dictionary = v.progress
	for flag in ["started", "claimed", "lesson", "certificate", "permit"]:
		if not p.get(flag) is bool:
			return false
	return _whole(p.get("parts"), 0, 7) and _whole(p.get("tricks"), 0, 511) and p.get("board") in ["", "maple_starter"]

const ACTIVITY_SAVES := preload("res://game/network/browser/activity_saves.gd")
static func _flight_licenses(value: Variant) -> bool:
	const COURSES := {"skyhill":3, "jetpack":6}
	if not value is Dictionary or value.size() != COURSES.size(): return false
	for course: String in COURSES:
		var record: Variant = value.get(course)
		if not record is Dictionary or record.size() != 2 or not record.get("licensed") is bool: return false
		if not _whole(record.get("passed"), 0, COURSES[course]): return false
		if record.licensed and record.passed != COURSES[course]: return false
	return true

const DIVE_LOG:=preload("res://game/scuba/dive_log.gd")
const OTTER:=preload("res://game/scuba/otter_game.gd")

static func _gear_log(value: Variant) -> bool:
	return _whole(value,0,OTTER.FULL) and OTTER.valid_log(int(value))

static func _event(ev: Variant) -> bool:
	var table: Dictionary=preload("res://game/network/browser/reef_events.json").data
	if not ev is Dictionary or not preload("res://game/scuba/reef_events.gd").known(ev.get("id")): return false
	if ev.size()!=(8 if ev.id=="gear" else 7): return false
	for key in ["cycle","start","next"]:
		if not _whole(ev.get(key),0,9007199254740991): return false
	var interval: float=ev.next-ev.start
	if interval<table.rotation.min or interval>table.rotation.max or not _whole(ev.get("crew"),0,7): return false
	if not ev.get("loads") is Array or not _whole(ev.get("lane"),0,table.storm.lanes.size()-1): return false
	if ev.id=="gear":
		var g: Variant=ev.get("gear")
		if not g is Dictionary or g.size()!=6 or ev.crew!=0 or ev.lane!=0 or not ev.loads.is_empty(): return false
		if not g.get("items") is Array or g.items.size()!=3: return false
		for id in g.items:
			if not _whole(id,0,OTTER.TOTAL) or not OTTER.is_gear(int(id)) or g.items.count(id)!=1: return false
		if not _whole(g.get("seed"),0,119) or not _whole(g.get("found"),0,3): return false
		if not _whole(g.get("turn"),-1,floorf(table.rotation.duration.gear/table.gear.turn)): return false
		if not _whole(g.get("step"),0,g.found+2) or not _whole(g.get("drop"),0,table.rotation.duration.gear*1000): return false
		if g.found==3: return g.step==0 and g.drop==0
		return (g.drop>0)==(g.step==g.found+2)
	if ev.id=="kestrel": return ev.loads.is_empty() and ev.lane==0
	if ev.crew!=0 or ev.loads.size()!=table.storm.capacity.size(): return false
	for i in ev.loads.size():
		var row: Variant=ev.loads[i]
		if not row is Array or row.size()!=5: return false
		var cap: int=table.storm.capacity[i]
		if not _whole(row[0],0,cap) or not _whole(row[1],0,cap) or absf(row[0]-row[1])>1: return false
		if not _whole(row[2],0,table.rotation.duration.storm*1000) or not _whole(row[3],0,1) or not _whole(row[4],0,10000): return false
		if (row[2]>0)!=(row[0]==cap and row[1]==cap): return false
	return true

static func _progress(v: Variant) -> bool:
	if v is Dictionary and (v.has("diveStyle") or v.get("action")=="diveStyle"):
		var style: Variant=v.get("diveStyle")
		if not style is Dictionary or not _whole(style.get("dives"),0,9007199254740991) or not DIVE_LOG.allowed(style.get("look"),int(style.dives)): return false
	if v is Dictionary and (v.has("gearLog") or v.get("action")=="gearPlay"):
		if not _gear_log(v.get("gearLog")): return false
		if v.get("action")=="gearPlay" and v.get("ok")==true:
			if not _whole(v.get("gearStars"),6,12) or not _whole(v.get("prize"),0,OTTER.TOTAL): return false
			if not OTTER.is_gear(int(v.prize)) or not (int(v.gearLog)&(1<<int(v.prize))): return false
	if v is Dictionary and (v.has("stormLog") or v.get("action")=="liftBag"):
		if not _whole(v.get("stormLog"),0,15): return false
		if v.get("action")=="liftBag" and v.get("ok")==true:
			if not _whole(v.get("liftStars"),6,13) or not _whole(v.get("prize"),0,3): return false
	if v is Dictionary and (v.has("subLog") or v.get("action")=="subVisit"):
		if not _whole(v.get("subLog"),0,15): return false
	if v is Dictionary and (v.has("moonStarts") or v.get("action")=="moonStart"):
		if not _whole(v.get("moonStarts"),0,15): return false
	if v is Dictionary and (v.has("nightLog") or v.get("action")=="moonBloom"):
		if not _whole(v.get("nightLog"),0,15): return false
	if v is Dictionary and (v.has("deepLog") or v.get("action")=="deepVisit"):
		if not _whole(v.get("deepLog"),0,8): return false
	if v is Dictionary and (v.has("nurseryLog") or v.get("action")=="mantaRescue"):
		if not _whole(v.get("nurseryLog"),0,243) or not preload("res://game/scuba/nursery_log.gd").valid(int(v.nurseryLog)): return false
	if v is Dictionary and (v.has("cityLog") or v.get("action")=="turnSeal"):
		if not _whole(v.get("cityLog"),0,preload("res://game/scuba/city_log.gd").LIT): return false
	if v is Dictionary and (v.has("prismLog") or v.get("action")=="turnMirror"):
		if not _whole(v.get("prismLog"),0,1536) or not preload("res://game/scuba/prism_path.gd").valid(int(v.prismLog)): return false
	if v is Dictionary and (v.has("canyonLog") or v.get("action")=="canyonVisit"):
		if not _whole(v.get("canyonLog"),0,63) or (v.canyonLog>7 and int(v.canyonLog)%8!=7): return false
	if v is Dictionary and v.get("reefRace")!=null:
		if not v.reefRace is Dictionary or v.reefRace.size()!=6: return false
		for key in ["best","out","back","finishes","wins","cups"]:
			if not _whole(v.reefRace.get(key),0,15 if key=="cups" else 1000000000): return false
	if v is Dictionary and v.get("reefSurvey") != null:
		var s: Variant = v.reefSurvey
		if not s is Dictionary or not _whole(s.get("done"),0,1000000000) or not _whole(s.get("shots"),-1,3): return false
	if v is Dictionary and v.has("flightLicenses") and not _flight_licenses(v.flightLicenses): return false
	if v is Dictionary and v.has("activitySaves") and not ACTIVITY_SAVES.valid(v.activitySaves): return false
	if v is Dictionary and (v.has("coralPrizes") or v.get("action")=="coralRescue"):
		var c: Variant = v.get("coralPrizes")
		if not c is Dictionary or not _whole(c.get("bag"),0,7): return false
		if not _reef_wins(c.get("wins")) or not c.get("spots") is Array or c.spots.size()!=3: return false
		for n in c.spots:
			if not _whole(n,0,17): return false
	if v is Dictionary and (v.has("coralRescues") or v.get("action")=="coralRescue") and not _whole(v.get("coralRescues"),0,15): return false
	if v is Dictionary and (v.has("turtleStep") or v.get("action")=="turtleRescue") and not _whole(v.get("turtleStep"),0,7): return false
	if v is Dictionary and v.has("airMail") and not _whole(v.airMail,0,3): return false
	if v is Dictionary and v.has("flightGear") and not _rows(v.flightGear,2,func(id): return id in ["hang_glider","jetpack"]):
		return false
	if v is Dictionary and v.has("wardrobe"):
		var w: Variant = v.wardrobe
		if not w is Dictionary: return false
		if w.get("unavailable") != true and not (_text(w.get("character"),16) and WEAR.valid(w.get("style")) and _whole(w.get("revision"),0,9007199254740991.0) and _rows(w.get("owned"),48,func(k): return _text(k,2))): return false
	return v is Dictionary and _whole(v.get("stars"),0,9007199254740991.0) and _whole(v.get("serverTime"),0,9007199254740991.0) and _nullable_num(v.get("gardenLastTendedAt"),0,9007199254740991.0) and (not v.has("vehicleOffer") or (v.vehicleOffer is Dictionary and _whole(v.vehicleOffer.get("tier"),-1,2))) and _pet_payload(v) and (not v.has("furniture") or _furniture(v.furniture)) and (not v.has("yard") or _yard(v.yard)) and (not v.has("neighborQuests") or _neighbor_state(v.neighborQuests)) and (not v.has("classes") or _classes(v.classes,v.get("parkMowingWork",false)==true)) and (not v.has("fishing") or _fish_state(v.fishing)) and (not v.has("reefPhotos") or _reef_photo_ids(v.reefPhotos)) and (not v.has("skateQuest") or _skate_progress(v.skateQuest)) and (not v.has("starlightRhythm") or v.starlightRhythm is bool) and (not v.has("parkMowingWork") or v.parkMowingWork is bool) and (not v.has("bankCoinWork") or v.bankCoinWork is bool) and (not v.has("libraryShelving") or v.libraryShelving is bool) and (not v.has("salonStyling") or v.salonStyling is bool) and (not v.has("nurseryPotting") or v.nurseryPotting is bool) and _job_state(v.get("jobs")) and _hunt_state(v.get("scavenger")) and _rows(v.get("scavengerLeaderboard"),50,func(r): return _rank(r,"durationMs"))


static func _vehicle_seat(v: Variant) -> bool:
	return v==null or (v is Dictionary and _text(v.get("car"),16) and v.get("seat") in ["driver","passenger"])


static func _vehicle_row(v: Variant) -> bool:
	return v is Dictionary and _text(v.get("id"),16) and v.get("kind") in ["car","scooter"] and _whole(v.get("tier"),0,2) and _num(v.get("x"),WEST_STREET_LIMIT,256) and _num(v.get("z"),-256,256) and _num(v.get("yaw"),-3.2,3.2) and _num(v.get("speed"),-4,10) and _nullable_num(v.get("driver"),1,9007199254740991.0) and _nullable_num(v.get("passenger"),1,9007199254740991.0) and v.get("canDrive") is bool


static func _home_exteriors(v: Variant) -> bool:
	if not v is Array or v.size() > 6:
		return false
	var plots: Dictionary = {}
	for row in v:
		if not row is Dictionary or not _whole(row.get("plot"),0,5):
			return false
		if row.has("paint"):
			if row.size() != 3 or row.get("variant") not in ["starter","cottage","family"] or not house_paint_id(row.paint):
				return false
		elif row.size() != 2 or row.get("variant") not in ["cottage","family"]:
			return false
		var plot := int(row.plot)
		if plots.has(plot):
			return false
		plots[plot] = true
	return true

static func _vehicle_world(v: Variant) -> bool:
	return v is Dictionary and _rows(v.get("rows"),104,_vehicle_row) and _vehicle_seat(v.get("self")) and v.get("recallHome") is bool and v.get("parkHome") is bool


static func _hoops_run(v: Variant) -> bool:
	return v == null or (v is Dictionary and _text(v.get("id"),64) and _whole(v.get("startedAt"),0,9007199254740991.0) and _whole(v.get("endsAt"),0,9007199254740991.0) and v.get("finished") is bool and _nullable_num(v.get("score"),0,100000))


static func _pb_lobby_row(v: Variant) -> bool:
	return v is Dictionary and _whole(v.get("slot"),1,2147483647) and _text(v.get("alias"),32) and v.get("connected") is bool and v.get("ready") is bool

static func _pb_lobby(v: Dictionary) -> bool:
	if v.get("action") not in ["join","leave","state","ready","invalid"] or not v.get("ok") is bool:return false
	if not v.ok:return _text(v.get("error"),180)
	var room: Variant=v.get("room")
	if room==null:return true
	return room is Dictionary and room.get("phase") in ["lobby","starting"] and _whole(room.get("selfSlot"),1,2147483647) and _whole(room.get("hostSlot"),1,2147483647) and _rows(room.get("humans"),4,_pb_lobby_row) and _rows(room.get("botPreview"),3,func(b):return _text(b,16)) and room.get("arenaBusy") is bool and room.get("workerReady") is bool and _text(room.get("notice"),180)

static func _pb_slot(v: Variant) -> bool:
	return _text(v,24) and not v.is_empty()

static func _pb_xyz(v: Variant) -> bool:
	return v is Array and v.size()==3 and v.all(func(n):return _num(n,-75,75))

static func _pb_pose(v: Variant) -> bool:
	if v is Dictionary and not WEAR.valid(v.get("style","-----")): return false
	return v is Dictionary and _pb_slot(v.get("slot")) and _text(v.get("alias"),32) and v.get("bot") is bool and v.get("connected") is bool and _pb_xyz(v.get("position")) and _num(v.get("yaw"),-7,7) and v.get("moving") is bool and v.get("grounded") is bool and _whole(v.get("points"),0,4000)

static func _pb_rank(v: Variant) -> bool:
	return v is Dictionary and _pb_slot(v.get("slot")) and _text(v.get("alias"),32) and _whole(v.get("rank"),1,8) and _whole(v.get("score"),0,20000) and v.get("left") is bool

static func _pb_event(v: Variant) -> bool:
	if not v is Dictionary or not _whole(v.get("eid"),1,100000):return false
	match v.get("kind"):
		"paint":return _pb_slot(v.get("slot")) and _text(v.get("tagged"),24) and _pb_xyz(v.get("from")) and _pb_xyz(v.get("to"))
		"round","results":return _whole(v.get("round"),1,3)
		"abandoned":return true
	return false

static func _pb_view(v: Variant) -> bool:
	return v is Dictionary and v.get("phase") in ["loading","playing","between","finished","abandoned"] and _pb_slot(v.get("selfSlot")) and _text(v.get("hostSlot"),24) and _whole(v.get("round"),0,3) and _whole(v.get("remainingMs"),0,180000) and _rows(v.get("players"),4,_pb_pose) and _rows(v.get("ranking"),8,_pb_rank) and _rows(v.get("events"),48,_pb_event)

static func _pb_match(v: Dictionary) -> bool:
	if v.get("action") not in ["enter","ended","leave","ready","view","input","next","invalid"] or not v.get("ok") is bool:return false
	if v.has("error") and not _text(v.error,220):return false
	if v.has("text") and not _text(v.text,220):return false
	if v.has("epoch") and (not _text(v.epoch,16) or v.epoch.length()!=16):return false
	if v.get("action")=="enter" and (not v.has("epoch") or not _pb_slot(v.get("selfSlot"))):return false
	if v.has("view") and not _pb_view(v.view):return false
	return true

static func _rapids(m: Dictionary) -> bool:
	match m.get("action"):
		"busy": return true
		"card","result":
			if not _whole(m.get("stars"),0,9007199254740991.0) or not m.get("cave") is bool: return false
			for key in ["day","today","best","mask","milestones"]:
				if not _whole(m.get(key),0,1000000000): return false
			if m.mask>4095 or m.milestones>3: return false
			for field in ["fed","brushed","played","crests"]:
				if not _whole(m.get(field,0),0,4095):return false
			if not _whole(m.get("rider",0),0,12):return false
			if m.has("care") and (not _whole(m.care,-1,47) or not m.get("ok") is bool):return false
			return m.action=="card" or (m.get("ok") is bool and _whole(m.get("earned"),0,10))
		"lobby","start":
			if not _whole(m.get("mode"),0,2) or not _whole(m.get("seed"),1,999999): return false
			if not _whole(m.get("mission",-1),-1,11):return false
			if not m.get("shared") is bool or not m.get("cave") is bool: return false
			if not m.get("people") is Array or m.people.size()>4 or not _whole(m.get("slot"),0,m.people.size()-1): return false
			for p in m.people:
				if not p is Dictionary or not _text(p.get("alias"),32) or not _text(p.get("character"),16): return false
				if not WEAR.valid(p.get("style","-----")) or not _whole(p.get("kit"),0,80): return false
				if not _whole(p.get("friend",-1),-1,11): return false
			return true
		"step":
			if not _whole(m.get("frame"),1,2147483647) or not m.get("inputs") is Array or m.inputs.is_empty() or m.inputs.size()>4: return false
			for cmd in m.inputs:
				if not _whole(cmd,-1,63): return false
			return true
	return false

static func _rally(m: Dictionary) -> bool:
	match m.get("action"):
		"busy": return true
		"lobby","start":
			if not _whole(m.get("track",0),0,3): return false
			if not m.get("cup",false) is bool or not _whole(m.get("level",1),0,2): return false
			if not m.get("people") is Array or m.people.size()>5 or not _whole(m.get("slot"),0,m.people.size()-1): return false
			for p in m.people:
				if not p is Dictionary or not _text(p.get("alias"),32) or not _text(p.get("character"),16) or not WEAR.valid(p.get("style","-----")): return false
				if not _whole(p.get("kit",0),0,80): return false
			return _whole(m.get("seed"),0,2147483647)
		"step":
			if not _whole(m.get("frame"),0,14400) or not m.get("inputs") is Array or m.inputs.is_empty() or m.inputs.size()>5: return false
			for cmd in m.inputs:
				if not _whole(cmd,-1,511) or (cmd>=0 and (int(cmd)&31)>20): return false
			return true
	return false

static func _overhead_hull(hull: Variant) -> bool:
	if hull is Dictionary and hull.has("seats"):
		if not hull.seats is Array or hull.seats.size()>2: return false
		var used := {}
		for seat in hull.seats:
			if not seat is Dictionary or not _whole(seat.get("seat"),1,2) or used.has(seat.seat): return false
			if not _text(seat.get("character"),16) or (seat.has("suit") and not DIVE_LOG.allowed(seat.suit)): return false
			used[seat.seat]=true
	return hull is Dictionary and _whole(hull.get("id"),1,2147483647) and _num(hull.get("x"),-5000,5000) and _num(hull.get("z"),-5000,5000) and _num(hull.get("yaw"),-10,10)

static func valid(message: Variant) -> bool:
	if not message is Dictionary or not message.get("type") is String:
		return false
	var m: Dictionary = message
	match m.type:
		"mailDash":
			if not m.get("ok") is bool or not _whole(m.get("stars"),0,9007199254740991.0): return false
			if not m.ok: return true
			for key in ["day","week","score","total","daily","once","letters","best","weekly"]:
				if not _whole(m.get(key),0,9007199254740991.0): return false
			if not _text(m.get("ghost",""),1200) or not _text(m.get("name",""),64): return false
			if not _whole(m.get("delay",0),0,8000) or not _whole(m.get("team",0),0,1e9) or not _text(m.get("winner",""),64): return false
			if not _whole(m.get("rank",1),1,4) or not _whole(m.get("racers",1),1,4) or not m.get("tied",false) is bool: return false
			if not m.get("leaders",[]) is Array or m.get("leaders",[]).size()>3: return false
			for leader in m.get("leaders",[]):
				if not leader is Array or leader.size()!=2 or not _text(leader[0],64) or not _whole(leader[1],0,1e9): return false
			if not m.get("others",[]) is Array or m.get("others",[]).size()>8: return false
			for peer in m.get("others",[]):
				if not peer is Array or peer.size()!=4 or not _text(peer[0],64) or not _whole(peer[1],0,1e9) or not _whole(peer[2],0,2) or not _whole(peer[3],0,1e9): return false
			return _whole(m.get("earned",0),0,145) and _whole(m.get("id",0),0,2147483646) and _whole(m.get("course",0),0,1000000)
		"balloonStars":
			return m.get("ok") is bool and _whole(m.get("earned"),0,50) and _whole(m.get("stars"),0,9007199254740991.0)
		"rapids": return _rapids(m)
		"worldClock":
			return _whole(m.get("seq"),1,2147483647) and _clock(m.get("worldClock"))
		"islandTravel":
			if m.get("status")=="overhead":
				if not _whole(m.get("tick"),0,9007199254740991.0) or not m.has("hull"): return false
				var hull: Variant=m.hull
				if hull==null: return not m.has("second")
				if not _overhead_hull(hull): return false
				return not m.has("second") or (_overhead_hull(m.second) and m.second.id!=hull.id)
			if m.get("status")=="wet" and m.get("entry")!=null:
				var entry: Variant=m.entry
				return entry is Dictionary and _num(entry.get("x"),-5000,5000) and _num(entry.get("z"),-5000,5000) and _num(entry.get("yaw"),-10,10) and _num(entry.get("speed"),-20,20)
			if m.get("status") in ["wet","dry","blocked","tooFar"]: return true
			if m.get("status")=="introduction": return m.get("ok") is bool
			if m.get("status")=="denied": return true
			if m.get("status")=="exit": return m.get("terminal") in ["airfield","beach"]
			var s: Variant = m.get("state")
			if m.get("status")!="active" or not s is Dictionary or not s.get("air") is Dictionary: return false
			if not _whole(s.get("tick"),0,9007199254740991.0) or not _text(s.get("port"),32): return false
			if not s.get("ships") is Array or not s.get("riders") is Array or s.ships.size()>64 or s.riders.size()>64: return false
			if s.has("swimmer"):
				var diver: Variant=s.swimmer
				if not diver is Dictionary or not _whole(diver.get("id"),1,2147483647) or not diver.get("moving") is bool: return false
				if diver.has("character") or diver.has("diveLook"):
					if not _text(diver.get("character"),16) or not DIVE_LOG.allowed(diver.get("diveLook")): return false
				if not _num(diver.get("x"),-5000,5000) or not _num(diver.get("z"),-5000,5000) or not _num(diver.get("yaw"),-11,11) or not _num(diver.get("depth"),0,8): return false
			for vehicle in [s.get("boat"),s.air.get("plane")]+s.ships:
				if not vehicle is Dictionary: return false
				for key in ["x","z","speed","yaw"]:
					if not _num(vehicle.get(key),-5000,5000): return false
			for row in s.riders:
				if not row is Dictionary or not _whole(row.get("id"),1,2147483647) or not row.get("foot") is Dictionary: return false
				if not _text(row.get("character"),16) or not _text(row.get("pet"),40): return false
				if row.has("suit") and not DIVE_LOG.allowed(row.suit): return false
				if row.has("rest"):
					var rest: Variant = row.rest
					if not rest is Dictionary: return false
					match rest.get("kind"):
						"sit":
							if not _whole(rest.get("seat"),0,1): return false
						"swim":
							for key in ["x","z","yaw"]:
								if not _num(rest.get(key),-5000,5000): return false
						_: return false
			return s.get("pets") is Dictionary and s.get("aboard") is bool and s.get("ashore") is bool
		"rally": return _rally(m)
		"welcome":
			if m.has("worldClock") and not _clock(m.worldClock): return false
			if m.has("campKey") and not _text(m.campKey,32): return false
			if not _whole(m.get("id"),1,2147483647) or not _text(m.get("alias"),32) or m.alias.is_empty() or (m.has("character") and not _text(m.character,16)):
				return false
			if m.has("session") or m.has("progress"):
				return _text(m.get("session"),96) and not m.session.is_empty() and _progress(m.get("progress"))
			return true
		"denied","airHockeyError","makerBarnError","campError":
			return _text(m.get("error"),250)
		"homeVisit":
			return _visit_reply(m)
		"bankElevator":
			return m.get("ok") is bool
		"playground":
			return m.get("ok") is bool and (not m.has("error") or _text(m.error,100))
		"vehicleEvent":
			var exit: Variant = m.get("exit")
			var travel: Variant = m.get("travel")
			var travel_ok: bool = travel == null or (m.get("ok")==true and travel is Dictionary and travel.get("zone") in ["town","neighborhood"] and _num(travel.get("x"),-85,85) and _num(travel.get("z"),-45,45) and _num(travel.get("yaw"),-3.2,3.2) and (travel.zone=="town" or _whole(travel.get("housingBlock"),0,12)))
			return travel_ok and m.get("ok") is bool and _text(m.get("text"),160) and (exit==null or (exit is Dictionary and _num(exit.get("x"),WEST_STREET_LIMIT,256) and _num(exit.get("z"),-256,256)))
		"hideSeekInvite":
			return _text(m.get("id"),16) and m.id.length() == 16 and _text(m.get("host"),32) and (not m.has("remainingMs") or _whole(m.remainingMs,0,60000))
		"hideSeekInviteClosed":
			return _text(m.get("id"),16) and m.id.length()==16
		"hideSeek":
			return m.get("action") in ["join","leave","start","tag","state","accept","decline","invalid"] and m.get("ok") is bool and (not m.has("error") or _text(m.error,180)) and (not m.has("found") or m.found is bool) and _hide_seek_state(m.get("state"))
		"paintballCapability": return m.get("available") is bool
		"paintballLobby": return _pb_lobby(m)
		"paintballMatch": return _pb_match(m)
		"world":
			if m.has("reefEvent"):
				var ev: Variant=m.reefEvent
				if m.get("zone")!="reef" or not _event(ev): return false
			if m.has("reefMeters") and (m.get("zone")!="reef" or not _whole(m.reefMeters,0,DIVE_LOG.RULES.data.meters)): return false
			if m.has("reefElapsedMs") and (m.get("zone")!="reef" or not _whole(m.reefElapsedMs,0,9007199254740991)): return false
			if m.has("reefRace") and (m.get("zone")!="reef" or not _scooter_heat(m.reefRace)): return false
			if m.has("reefCargo") and (m.get("zone") != "reef" or not _reef_cargo(m.reefCargo)): return false
			if m.has("climbRace"):
				var race: Variant = m.climbRace
				if m.get("zone")!="balloon_climb" or not race is Dictionary or not race.get("joined") is bool: return false
				if not _whole(race.get("count"),0,MAX_BROWSER_CONNECTIONS) or not _whole(race.get("ms"),-1,3500) or not _text(race.get("winner"),32): return false
			if m.has("makerBarn") and (m.get("zone") != "town" or not _maker_barn(m.makerBarn)): return false
			if m.has("bankElevator") and (m.get("zone") != "town" or not BANK_ELEVATOR.valid(m.bankElevator)):
				return false
			if m.has("housingBlocks") and not _whole(m.housingBlocks,0,13): return false
			if m.has("bugs") and (m.get("zone") not in ["woods","museum"] or not _bugs(m.bugs)): return false
			if m.get("zone")=="museum" and m.has("bugs") and not m.bugs.has("self"): return false
			if m.has("camp") and (m.get("zone")!="woods" or not m.has("wheel") or not _camp(m.camp)): return false
			if m.has("woodsComplete") and not m.woodsComplete is bool: return false
			if m.has("wheel"):
				var wheel: Variant = m.wheel
				if m.get("zone")!="woods" or not wheel is Dictionary or not _whole(wheel.get("self"),1,2147483647): return false
				if wheel.has("saveFailed") and not wheel.saveFailed is bool: return false
				if not _rows(wheel.get("slots"),4,func(v): return _whole(v,-1,wheel.self) and (v<=0 or v==wheel.self)) or wheel.slots.size()!=4: return false
				if wheel.slots.count(wheel.self)>1: return false
			if m.has("mapleLots") and (not m.has("cedarLots") or not _whole(m.get("housingBlocks"),2,13)): return false
			if m.has("fourStreets"):
				if m.fourStreets!=true or not m.has("cedarLots") or not _whole(m.get("housingBlocks"),1,13): return false
				if m.has("mapleLots")!=(m.housingBlocks>=2) or m.has("fernLots")!=(m.housingBlocks>=3) or m.has("birchLots")!=(m.housingBlocks>=4): return false
			elif m.has("fernLots") or m.has("birchLots"): return false
			if m.has("landFocus") and not m.has("nearbyStreets"): return false
			if m.has("nearbyStreets") and not m.has("fourStreets"): return false
			if m.has("cedarLots"):
				if m.get("zone") not in ["town","neighborhood"]: return false
				var last := 1 if m.has("mapleLots") else 0
				var blocks: Array = [m.cedarLots]
				for key in ["mapleLots","fernLots","birchLots"]:
					if m.has(key): blocks.append(m[key])
				if m.has("fourStreets"): last = 3
				if m.has("nearbyStreets"):
					last = maxi(3,int(m.housingBlocks)-1)
					if not m.nearbyStreets is Array or not _whole(m.get("housingBlock",0),0,last): return false
					if m.has("landFocus") and (m.zone!="town" or not _whole(m.landFocus,0,last)): return false
					var here := int(m.get("landFocus",m.get("housingBlock",0)))
					var count := maxi(0,mini(last+1,here+2)-maxi(4,here-1))
					if m.nearbyStreets.size()!=count: return false
					blocks.append_array(m.nearbyStreets)
				if m.zone=="neighborhood" and not _whole(m.get("housingBlock"),0,last): return false
				for lots in blocks:
					if not _rows(lots,8,func(r): return _yard_flags(r) and _whole(r.get("lot"),0,7) and r.get("occupied") is bool and r.get("variant") in ["starter","cottage","family"] and house_paint_id(r.get("paint"))): return false
					if lots.size()!=8: return false
					for slot in 8:
						if lots[slot].lot!=slot: return false
			if m.get("zone")=="neighborhood":
				if not _whole(m.get("housingBlock"),0,12): return false
				if m.has("neighborhoodLots") and not _rows(m.neighborhoodLots,8,func(r): return _yard_flags(r) and _whole(r.get("lot"),0,7) and r.get("variant") in ["starter","cottage","family"] and (not r.has("paint") or (r.size()==6 and house_paint_id(r.paint)))): return false
			if m.has("yards") and (m.get("zone")!="town" or not _yard_public(m.yards)):
				return false
			if m.has("shorePlayers") and (m.get("zone") not in ["beach","reef","private","snowbell"] or not _rows(m.shorePlayers,MAX_BROWSER_CONNECTIONS-1,_shore_pose)): return false
			return (not m.has("vehicles") or (m.get("zone") in ["town","neighborhood"] and _vehicle_world(m.vehicles))) and m.get("zone") in ZONES and _rows(m.get("players"),MAX_BROWSER_CONNECTIONS-1,_pose) and _rows(m.get("presence"),MAX_BROWSER_CONNECTIONS,_alias_row) and _fish_world(m) and _hide_seek_state(m.get("hideSeek")) and (not m.has("playground") or (m.zone=="town" and _playground_state(m.playground))) and (not m.has("homeScene") or (m.zone=="private" and _home_scene(m.homeScene))) and (not m.has("homeExteriors") or (m.zone=="town" and _home_exteriors(m.homeExteriors)))
		"progress":
			if m.get("action") == "housing" and m.get("operation") == "paint":
				return m.get("ok") is bool and _text(m.get("requestId"),64) and m.requestId.length() >= 8 and _text(m.get("text"),250) and (not m.has("error") or _text(m.error,250)) and _progress(m)
			if m.get("action")=="reefRace":
				return m.get("ok")==true and m.get("reefRace") is Dictionary and _progress(m)
			if m.get("action")=="diveStyle":
				return m.get("operation") in ["return","equip"] and m.get("ok") is bool and _text(m.get("text"),250) and _progress(m)
			if m.get("action")=="reefSurvey":
				return m.get("ok") is bool and _text(m.get("text"),250) and _fish_id(m.get("requestId")) and m.has("reefSurvey") and _progress(m)
			if m.get("action")=="activitySave":
				return m.get("ok") is bool and m.get("retry") is bool and _text(m.get("requestId"),64) and m.requestId.length()>=8 and m.has("activitySaves") and _progress(m)
			if m.get("action") == "flightLicense":
				return m.get("ok") is bool and _text(m.get("text"),250) and m.has("flightLicenses") and _progress(m)
			if m.get("action") == "flightGear":
				return m.get("ok") is bool and _text(m.get("text"),250) and m.has("flightGear") and _progress(m)
			if m.get("action") == "characterChange":
				var choice: Variant = m.get("characterChoice")
				return m.get("ok") is bool and _text(m.get("requestId"),64) and _text(m.get("text"),250) and _progress(m) and (
					(choice==null and not m.ok) or (choice is Dictionary and choice.size()==3 and _text(choice.get("character"),16)
					and _whole(choice.get("price"),0,9007199254740991.0) and _whole(choice.get("revision"),0,9007199254740991.0)))
			if m.get("action") == "paintball":
				return m.get("operation") == "onlineReward" and m.get("ok") is bool and m.ok and _progress(m)
			return m.get("action") in ["wardrobe","tendGarden","jobs","scavenger","pets","housing","fishing","classes","furniture","neighborQuest","vehicles","yard","reefPhotos","coralRescue","gearPlay","liftBag","subVisit","moonStart","moonBloom","deepVisit","mantaRescue","turnSeal","turnMirror","canyonVisit","turtleRescue","airMail","skateQuest","cafe","vetCare","nursery","starlight","salon","libraryShelf","bankCoins","parkMowing","cityHall"] and (m.get("action")!="vehicles" or (m.get("operation") in ["buy","upgrade","unknown"] and (m.get("requestId")==null or _text(m.requestId,64)))) and (m.get("action")!="classes" or (m.get("operation")=="pay" and (m.get("requestId")==null or _text(m.requestId,64)))) and m.get("ok") is bool and (not m.has("text") or _text(m.text,250)) and (not m.has("error") or _text(m.error,250)) and (not m.has("operation") or _text(m.operation,48)) and _progress(m) and _fish_reply(m) and _neighbor_reply(m) and _reef_photo_reply(m) and _cafe_reply(m) and _vet_care_reply(m) and _nursery_reply(m) and _salon_reply(m) and _library_reply(m) and _bank_coins_reply(m) and _park_mowing_reply(m) and _starlight_reply(m)
		"scavengerLeaderboard":
			return _rows(m.get("rows"),50,func(r): return _rank(r,"durationMs"))
		"voice":
			match m.get("action"):
				"availability":
					return m.size()==3 and m.get("available") is bool
				"ok":
					return m.size()==2
				"stop":
					return m.size()==3 and _text(m.get("text"),160)
				"credential":
					var url: Variant=m.get("url")
					var token: Variant=m.get("token")
					return m.size()==4 and _text(url,260) and _text(token,2048) and not token.is_empty() and (url.begins_with("wss://") or url.begins_with("ws://127.0.0.1:") or url.begins_with("ws://localhost:"))
				_:
					return false
		"chat":
			return _text(m.get("from"),32) and _text(m.get("text"),160) and not String(m.text).strip_edges().is_empty()
		"chatStatus":
			return m.get("available") is bool
		"chatError":
			return _text(m.get("code"),48) and _text(m.get("text"),200)
		"airHockeyFrame":
			if not m.has("frame"):
				return false
			var frame: Variant = m.frame
			return frame == null or (frame is Dictionary and frame.get("encoding") in ["text","base64"] and _text(frame.get("data"),24576))
		"hoops88":
			return (not m.has("error") or _text(m.error,250)) and (not m.has("action") or _text(m.action,48)) and _hoops_run(m.get("run")) and (not m.has("serverTime") or _whole(m.serverTime,0,9007199254740991.0)) and _nullable_num(m.get("best"),0,100000) and (not m.has("rows") or _rows(m.rows,50,func(r): return _rank(r,"score")))
		_:
			return false



static func _starlight_reply(m: Dictionary) -> bool:
	if m.get("action") != "starlight": return true
	if m.get("operation") not in ["start","note","finish","end","invalid"] or not _text(m.get("request"),24) or not _text(m.get("run"),24): return false
	if not m.ok: return m.has("error") and m.get("retry",false) is bool
	if m.run.length() != 24: return false
	if m.operation == "start": return _whole(m.get("startAt"),0,9007199254740991.0)
	return m.operation == "finish" and m.get("complete") == true and _whole(m.get("hits"),0,12) and _whole(m.get("earned"),0,2)


static func _park_mowing_reply(m: Dictionary) -> bool:
	if m.get("action") != "parkMowing": return true
	if m.get("operation") not in ["start","cut","finish","end","invalid"] or not _text(m.get("request"),24): return false
	if not m.ok: return m.has("error") and (not m.has("retry") or m.retry is bool)
	return m.request.length()==24 and ((m.operation=="start" and m.get("complete")==false and m.get("earned")==0) or (m.operation=="finish" and m.get("complete")==true and _whole(m.get("earned"),0,15)))


static func _bank_coins_reply(m: Dictionary) -> bool:
	if m.get("action") != "bankCoins": return true
	if m.get("operation") not in ["finish","invalid"] or not _text(m.get("request"),24): return false
	if not m.ok: return m.has("error")
	return m.operation=="finish" and m.request.length()==24 and m.get("complete")==true and _whole(m.get("earned"),0,10)


static func _library_reply(m: Dictionary) -> bool:
	if m.get("action") != "libraryShelf": return true
	if m.get("operation") not in ["pick","shelve","invalid"] or not _text(m.get("request"),24): return false
	if not m.ok: return m.has("error")
	if m.operation == "invalid" or m.request.length()!=24 or not _whole(m.get("index"),0,2): return false
	return m.get("complete") is bool and _whole(m.get("earned"),0,10) and (not m.complete or (m.operation=="shelve" and int(m.index)==2))


static func _salon_reply(m: Dictionary) -> bool:
	if m.get("action") != "salon": return true
	if m.get("operation") not in ["start","step","finish","invalid"] or not _text(m.get("request"),24): return false
	if not m.ok: return m.has("error") and m.get("retry",false) is bool and m.get("restart",false) is bool
	if m.operation == "invalid" or m.request.length()!=24 or not _whole(m.get("step"),0,6): return false
	if m.operation == "finish" or m.get("complete")==true:
		return m.operation in ["start","finish"] and m.get("complete")==true and int(m.step) in [4,6] and _whole(m.get("earned"),0,1)
	return true


static func _nursery_reply(m: Dictionary) -> bool:
	if m.get("action") != "nursery": return true
	if m.get("operation") not in ["start","step","serve","end","invalid"] or not _text(m.get("request"),24) or not _text(m.get("order"),24): return false
	if not m.ok: return m.has("error") and m.get("retry",false) is bool
	if m.operation not in ["start","step","serve"] or m.order.length() != 24 or not _whole(m.get("step"),0,5): return false
	return m.operation != "serve" or (m.get("complete") == true and _whole(m.get("earned"),0,1))


static func _vet_care_reply(m: Dictionary) -> bool:
	if m.get("action")!="vetCare": return true
	if m.get("operation") not in ["start","stroke","finish","end","invalid"] or not _text(m.get("request"),24) or not _text(m.get("visit"),24):
		return false
	if not m.ok: return m.has("error") and m.get("retry",false) is bool
	if m.operation=="end": return true
	if m.visit.length()!=24 or not _whole(m.get("step"),0,11): return false
	return m.operation!="finish" or (m.get("complete")==true and _whole(m.get("earned"),0,2))


static func _cafe_reply(m: Dictionary) -> bool:
	if m.get("action") != "cafe": return true
	if m.get("operation") not in ["start","pause","order","prep","serve","end","invalid"] or not _text(m.get("shift"),24) or not _text(m.get("ticket"),24) or not _whole(m.get("dish"),0,4):
		return false
	if not m.ok: return m.has("error") and m.get("retry",false) is bool
	if m.operation == "order": return _whole(m.get("kind"),1,4) and _whole(m.get("remainingMs"),0,52000)
	if m.operation == "serve": return _whole(m.get("earned"),0,3) and m.get("complete") is bool
	return true


static func _hide_seek_state(state: Variant) -> bool:
	if state == null: return true
	return state is Dictionary and state.get("phase") in ["lobby","hide","seek","results"] and state.get("role") in ["waiting","seeker","hider"] and state.get("host") is bool and _whole(state.get("remainingMs"),0,900000) and _whole(state.get("memberCount"),0,16) and state.get("found") is bool and _whole(state.get("remaining"),0,16) and state.get("result") in [null,"seeker","hiders"] and (not state.has("tagEligible") or state.tagEligible is bool)
