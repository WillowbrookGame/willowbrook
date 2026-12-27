extends RefCounted
const RULES:=preload("res://game/network/browser/reef_night.json")
const TITLES:=["Moonbell","Rose Veil","Sunburst","Starfall"]
const TASKS:=["Sunbeam Shallows","Coral Kingdom","Shipwreck Bay","The Deep"]
const COLORS:=[Color("#41ffed"),Color("#ff71c9"),Color("#ffbd55"),Color("#ab92ff")]

static func site(i: int) -> Vector3:
	var p: Array=RULES.data.sites[i]
	return Vector3(p[0],p[1],p[2])

static func reward(next: int) -> int:
	return int(RULES.data.stars)+ (int(RULES.data.bonus) if next==15 else 0)

static func save(profile: RefCounted,mask: int,i: int) -> bool:
	if profile==null or i<0 or i>=4 or mask&(1<<i): return false
	var data: Dictionary=profile.snapshot()
	if data.night_log!=mask: return false
	data.night_log|=1<<i
	var stars:=reward(data.night_log)
	if data.stars>profile.MAX_STARS-stars: return false
	data.stars+=stars
	return profile.commit(data)
