extends RefCounted
## Bits 0–2 are the next rescue site. Bits 3–5 record the three relics.
const RULES:=preload("res://game/network/browser/reef_canyon.json")
const TITLES:=["Echo","Sun Compass","Moon Conch","Star Lantern"]
const TASKS:=["Reunite the pod","Find the compass","Find the conch","Find the lantern"]

static func point(site: int) -> Vector3:
	var p: Array=RULES.data.sites[site]
	return Vector3(p[0],p[1],p[2])

static func prizes(record: int) -> int:
	return 1|((record>>2)&14) if record%8==7 else 0

static func award(site: int,record: int) -> int:
	if site<6: return 0
	if site==6: return int(RULES.data.rescueStars)
	return int(RULES.data.relicStars)+(int(RULES.data.setBonus) if record==63 else 0)

static func save(profile: RefCounted,site: int) -> int:
	if profile==null: return -1
	var data: Dictionary=profile.snapshot()
	var old: int=data.canyon_log
	if site<0 or site>9 or mini(7,site)!=old%8: return -1
	var next: int=old+1 if site<7 else old|(1<<(site-4))
	if old==next: return old
	var earned:=award(site,next)
	if data.stars>profile.MAX_STARS-earned: return -1
	data.canyon_log=next
	data.stars+=earned
	return next if profile.commit(data) else -1
