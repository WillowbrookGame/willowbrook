extends RefCounted
## Only successful handoffs advance the collection. The purchase balance and
## the receipt belong to the same save as the shell pouch.
const DATA := preload("res://game/network/browser/reef_kingdom.json")
const TITLES := ["Sunfin Medal","Rose Spiral","Jade Spire","Sunset Fan"]
const COLORS := [Color("#ffdb62"),Color("#ff82b4"),Color("#6bedd3"),Color("#ffaa64")]
const TIERS := ["Locked","Bronze","Silver","Gold","Pearl"]
const EMPTY := {"wins":[0,0,0,0],"bag":0}

static func tier(wins: int) -> String:
	return TIERS[mini(wins,4)]

static func complete(wins: Array) -> bool:
	return not wins.has(0)

static func amount(wins: Array, site: int) -> int:
	if wins[site]>0: return DATA.data.repeat[site]
	return int(DATA.data.first[site])+(int(DATA.data.setBonus) if wins.count(0)==1 else 0)

static func save(profile: RefCounted, site: int, round_id: int, pickup: bool) -> bool:
	var data: Dictionary = profile.snapshot()
	var prizes: Dictionary = data.coral_prizes
	var wins: Array = prizes.wins
	if site<0 or site>3 or round_id<1: return false
	if not pickup and wins[site]==round_id: return true
	if round_id!=wins[site]+1: return false
	if site>0 and wins[site]!=mini(wins[1],mini(wins[2],wins[3])): return false
	if pickup:
		if site==0: return false
		prizes.bag |= 1<<(site-1)
	else:
		if site>0:
			var bit := 1<<(site-1)
			if (prizes.bag & bit)==0: return false
			prizes.bag &= ~bit
		var earned := amount(wins,site)
		if data.stars>profile.MAX_STARS-earned: return false
		data.stars += earned
		data.coral_rescues |= 1<<site
		wins[site] += 1
	return profile.commit(data)
