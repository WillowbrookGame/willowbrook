extends Node3D
## A shared-world view of the existing voyage stop. The server owns
## arrival, foot position checks, dive credit and permission to descend.
const Art = preload("res://voyage_platform.gd")
const FLOOR := .36
const LOOK := Vector3(.9,.38,21.)
var state := {"ocean":true}
var port: Dictionary
var posts: Array
var foot := Vector3.ZERO
var heading := PI
var looking := false
var blend := 0.
var start := Vector3.ZERO
var elapsed := 0.
var detail_ready := false

func at(pair: Array) -> Vector3:
	return Vector3(pair[0],0.,pair[1])

func setup(ladder: Vector3) -> bool:
	var ports := load("res://voyage_ports.json") as JSON
	if not ports: return false
	for stop in ports.data.islands:
		if stop.id=="reef": port=stop
	if port.is_empty(): return false
	global_position = at(port.dock)
	var center := at(port.center)-global_position
	if (center+global_position+Vector3.BACK*port.radius).distance_to(ladder)>.05: return false
	Art.new().silhouette(self,self,center)
	return true

func add_detail() -> void:
	posts = Art.new().detail(self,self,at(port.center)-global_position,port.deck)
	detail_ready = true

# The shared player uses the server's disk and pier bounds in walk().
# The voyage builder calls this for the standalone physics walker.
func _slab(_parent: Node3D, _width: float, _length: float) -> void:
	pass

func lip() -> Vector3:
	return global_position+at(port.deck.ladder)+Vector3.BACK

func launch() -> Vector3:
	return lip()+Vector3(0,-.16,1.22)

func near_ladder() -> bool:
	return (foot*Vector3(1,0,1)).distance_to(at(port.deck.ladder))<2.2

func near_window() -> bool:
	return foot.distance_to(LOOK)<2.7

func can_climb(p: Vector3) -> bool:
	return detail_ready and p.y>=-2.28 and (p*Vector3(1,0,1)).distance_to(lip())<3.

func begin(from: Vector3) -> void:
	looking = false
	start = from
	elapsed = 0.

func cross(dt: float, climbing: bool) -> Vector3:
	elapsed = minf(1.,elapsed+dt/1.1)
	var rail := lip()+Vector3(0,.36,.37)
	var low := rail-Vector3.UP*1.46
	var end := global_position+foot if climbing else launch()-Vector3.UP*.87
	var a := low if climbing else rail
	var b := rail if climbing else low
	if elapsed<.32: return start.lerp(a,smoothstep(0.,.32,elapsed))
	if elapsed<.72: return a.lerp(b,smoothstep(.32,.72,elapsed))
	return b.lerp(end,smoothstep(.72,1.,elapsed))

func walk(dir: Vector3, dt: float) -> void:
	if dir.length_squared()>.002:
		looking = false
		heading = atan2(dir.x,dir.z)
		var destination := foot+dir.limit_length()*dt*4.3
		if allowed(destination): foot=destination
		else:
			var x := Vector3(destination.x,FLOOR,foot.z)
			var z := Vector3(foot.x,FLOOR,destination.z)
			if allowed(x): foot=x
			elif allowed(z): foot=z

func allowed(p: Vector3) -> bool:
	var offset := p*Vector3(1,0,1)-(at(port.center)-global_position)
	if offset.length()>=float(port.radius)-1.2 and not (absf(p.x)<=2. and p.z>=5.5 and offset.z<=0.): return false
	for post: Vector3 in posts:
		if Vector2(offset.x-post.x,offset.z-post.z).length()<post.y:return false
	return true

func lens(camera: Camera3D, avatar: Node3D, dt: float) -> void:
	blend = move_toward(blend,1. if looking else 0.,dt*2.8)
	if blend<=0.: return
	var target := global_position+LOOK
	var eye := target+Vector3(0,3.45,.35)
	var overhead := Transform3D(Basis.IDENTITY,eye).looking_at(target)
	camera.global_transform = camera.global_transform.interpolate_with(overhead,smoothstep(0.,1.,blend))
	if blend>.55: avatar.hide()
