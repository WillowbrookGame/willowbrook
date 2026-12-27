extends RefCounted
## Each of three carvings has two eight-position rings. Store their offsets
## from the carved starting positions. A lit beacon supersedes the six rings.
const RULES:=preload("res://game/network/browser/reef_city.json")
const LIT:=1<<18
const COLORS:=[Color("#ffce55"),Color("#79f2fc"),Color("#ff85bf"),Color("#57ffdb")]
const TITLES:=["Sun Seal","Moon Seal","Star Seal","Manta Guardian"]
const TASKS:=["Align the sun","Align the moon","Align the star","Light the beacon"]

static func valid(n: Variant) -> bool:
	return n is int and n>=0 and n<=LIT

static func site(i: int) -> Vector3:
	var a: Array=RULES.data.sites[i].at
	return Vector3(a[0],a[1],a[2])

static func rings(logbook: int,i: int) -> Vector2i:
	if logbook==LIT: return Vector2i.ZERO
	var angles: Array=RULES.data.sites[i].start
	var n:=logbook>>(6*i)
	return Vector2i((int(angles[0])+n)&7,(int(angles[1])+(n>>3))&7)

static func prizes(logbook: int) -> int:
	if logbook==LIT: return 15
	var mask:=0
	for i in 3:
		if rings(logbook,i)==Vector2i.ZERO: mask|=1<<i
	return mask

static func advance(old: int,i: int,button: int) -> int:
	if not valid(old) or old==LIT or i<0 or i>3: return -1
	if i==3: return LIT if button==1 and prizes(old)==7 else -1
	if button not in [0,1] or rings(old,i)==Vector2i.ZERO: return -1
	var row: Dictionary=RULES.data.sites[i]
	var d: Array=row.inner if button else row.outer
	var shift:=i*6
	var raw:=old>>shift
	var pair:=((raw+int(d[0]))&7)|((((raw>>3)+int(d[1]))&7)<<3)
	return (old&~(63<<shift))|(pair<<shift)

static func save(profile: RefCounted,old: int,i: int,button: int) -> bool:
	var next:=advance(old,i,button)
	if profile==null or next<0: return false
	var data: Dictionary=profile.snapshot()
	if data.city_log!=old: return false
	if prizes(next)!=prizes(old):
		var award:=int(RULES.data.sites[i].stars)
		if data.stars>profile.MAX_STARS-award: return false
		data.stars+=award
	data.city_log=next
	return profile.commit(data)
