extends RefCounted
## Shared route data for the trench and its account checkpoints.
const RULES:=preload("res://game/network/browser/reef_deep.json")
const TITLES:=["Air Pearl","Thermal Spiral","Twin Bells","Inky"]
const TASKS:=["Find the west bell","Ride both thermals","Reach the east bell","Follow Inky home"]

static func prizes(step: int) -> int:
	return 15 if step==8 else 7 if step>=4 else 3 if step>=3 else 1 if step>=1 else 0

static func inside(p: Vector3) -> bool:
	var b: Array=RULES.data.bounds
	return p.x>b[0] and p.x<=b[1] and p.z>=b[2] and (p.z<b[3] or (p.z==b[3] and p.x<58))

static func bed(p: Vector3) -> float:
	return -30-30*smoothstep(12,40,p.x)*smoothstep(132,162,-p.z)*smoothstep(-224,-196,p.z)

static func minimum(p: Vector3) -> float:
	return bed(p) if inside(p) else -30.0

static func point(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

static func pocket(i: int) -> Vector3:
	return point(RULES.data.pockets[i])

static func vent(i: int,j: int) -> Vector3:
	return point(RULES.data.vents[i][j])

static func core(i: int,y: float) -> Vector3:
	var j:=0 if y<vent(i,1).y else 1
	var a:=vent(i,j)
	var b:=vent(i,j+1)
	return a.lerp(b,clampf(inverse_lerp(a.y,b.y,y),0,1))

static func fan(i: int,j: int) -> Vector3:
	return point(RULES.data.fans[i][j])

static func target(step: int) -> Vector3:
	match step:
		0: return pocket(0)
		1,2: return vent(step-1,0)
		3: return pocket(1)
		4: return point(RULES.data.den)
		_: return fan(step-5,RULES.data.answers[step-5])

static func save(profile: RefCounted,step: int) -> bool:
	if profile==null or step<0 or step>=8: return false
	var data: Dictionary=profile.snapshot()
	var stars:=int(RULES.data.stars[step])
	if data.deep_log!=step or data.stars>profile.MAX_STARS-stars: return false
	data.deep_log+=1
	data.stars+=stars
	return profile.commit(data)
