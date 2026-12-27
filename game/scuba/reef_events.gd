extends RefCounted
## Absolute reef time keeps an event moving while the scenery is unloaded.
## Each visit has an independent crew. Account discoveries survive visits.
const TABLE:=preload("res://game/network/browser/reef_events.json")
const TITLES:=["Drive Rotor","Power Cell","Echo Dish","Kestrel"]
const TASKS:=["Tune drive","Fix power","Align sonar","Bridge scan"]

static func known(id: Variant) -> bool:
	for slot in TABLE.data.schedule:
		if slot.id==id: return true
	return false

static func at(seconds: float,slots: Array=TABLE.data.schedule) -> Dictionary:
	var period:=0.0
	for slot in slots: period+=slot.duration
	if period<=0: return {}
	var time:=fposmod(seconds,period)
	for slot in slots:
		if time<slot.duration:
			if not slot.has("arrival"):
				return {"id":slot.id,"cycle":floori(seconds/period),"time":time,"duration":slot.duration,
					"phase":"active","remaining":ceili(slot.duration-time)}
			return {"id":slot.id,"cycle":floori(seconds/period),"time":time,"duration":slot.duration,
				"phase":"approach" if time<slot.arrival else "berth" if time<slot.departure else "voyage",
				"remaining":ceili(slot.arrival-time if time<slot.arrival else slot.departure-time if time<slot.departure else slot.duration+slot.arrival-time)}
		time-=slot.duration
	return {}

static func inside(p: Vector3) -> bool:
	var b: Array=TABLE.data.sound
	return p.x>b[0] and p.x<=b[1] and p.z>=b[2] and p.z<=b[3]

static func station(i: int) -> Vector3:
	var v: Array=TABLE.data.stations[i]
	return Vector3(v[0],v[1],v[2])

static func _point(row: Array) -> Vector3:
	return Vector3(row[1],TABLE.data.depth,row[2])

static func _speed(row: Array) -> Vector3:
	return Vector3(row[3],0,row[4])

static func vessel(t: float) -> Transform3D:
	var route: Array=TABLE.data.course
	for i in range(1,route.size()):
		var b: Array=route[i]
		if t>b[0]: continue
		var a: Array=route[i-1]
		var h:=float(b[0]-a[0])
		var u: float=(t-a[0])/h
		var p:=_point(a)
		var d:=_point(b)-p
		var v:=_speed(a)*h
		var w:=_speed(b)*h
		var vel:=6*u*(1-u)*d+(1-u)*(1-3*u)*v+u*(3*u-2)*w
		var pos:=p+d*(u*u*(3-2*u))+v*u*(1-u)*(1-u)-w*u*u*(1-u)
		return Transform3D(Basis(Vector3.UP,atan2(-vel.z,vel.x) if vel.length_squared()>.00001 else 0.0),pos)
	return Transform3D.IDENTITY

static func needle(time: float,i: int) -> float:
	return 1.0-absf(2.0*fposmod(time/TABLE.data.periods[i],1)-1.0)

static func save(profile: RefCounted,mask: int,i: int) -> bool:
	if profile==null or i<0 or i>3 or mask&(1<<i): return false
	var data: Dictionary=profile.snapshot()
	var stars:=int(TABLE.data.stars[i])
	if data.sub_log!=mask or data.stars>profile.MAX_STARS-stars or (i==3 and mask==0): return false
	data.sub_log|=1<<i
	data.stars+=stars
	return profile.commit(data)
