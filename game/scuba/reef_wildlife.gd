extends Node3D
## One continuous circuit for the humpback, three patrols for the wreck shark.
## Only the animals use the shared clock. Each diver can earn their own greeting.
const WHALE := preload("res://game/scuba/reef_kit/humpback.glb")
const SKIN := preload("res://game/scuba/humpback.gdshader")
const PERIOD := 96.0
const SWIM_TIME := 5.0
const PASSAGE := [
	Vector3(-13,-5.4,-13.5),Vector3(2,-5,-14.3),Vector3(18,-5.7,-14.3),
	Vector3(29,-7.5,-28),Vector3(30,-10,-46),Vector3(27,-11,-60),
	Vector3(15,-12,-68),Vector3(1,-10,-65),Vector3(-7,-8,-49),
	Vector3(-6.7,-5.7,-34),Vector3(-17,-4.8,-22),Vector3(-21,-4.9,-16),
]
const PATROL := [
	Vector3(14,-23.8,-60),Vector3(12,-22,-67),Vector3(18,-20,-72),
	Vector3(26,-18.3,-71),Vector3(30,-18.7,-64),Vector3(27,-20,-59),
	Vector3(22,-21.5,-56.5),Vector3(17,-22.3,-55.5),
]
var whale := WHALE.instantiate() as Node3D
var shark: Node3D
var meter := preload("res://game/scuba/turtle_hint.gd").new()
var clock := 0.0
var progress := 0.0
var greetings := 0
var _shared := false
var _cooldown := 0.0
var _pace := false
var _body := ShaderMaterial.new()
var _route := _loop(PASSAGE)
var _patrol := _loop(PATROL)
var _bubbles := MultiMeshInstance3D.new()
var _call := AudioStreamPlayer.new()
var _reef: Node3D

func setup(reef: Node3D) -> void:
	_reef = reef
	name = "OpenWater"
	reef.add_child(self)
	reef.hud.add_child(meter)
	add_child(whale)
	_body.shader = SKIN
	var mesh := whale.get_node("Humpback") as MeshInstance3D
	mesh.material_override = _body
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 2.0
	shark = reef.art._asset(reef.art.FISH+"Shark.glb",PATROL[0],4.65,2.0)
	shark.name = "MailboatPatrol"
	reef.art.encounters.assign([{"node":whale,"species":"Humpback","range":32.0},
		{"node":shark,"species":"Shark","range":16.0}])
	add_child(_call)
	_call.volume_db = -12
	build_bubbles(_bubbles,self)
	pose(0)

# Smooth the authored bends, then move at a fixed distance per second so a
# close pair of points near the mast doesn't make the shark stop and turn.
static func _loop(points: Array) -> Curve3D:
	var path := Curve3D.new()
	path.bake_interval = .24
	for i in points.size()+1:
		var at: Vector3 = points[i%points.size()]
		var before: Vector3 = points[i-1]
		var after: Vector3 = points[(i+1)%points.size()]
		var tangent := before.direction_to(after)*.34
		path.add_point(at,-tangent*at.distance_to(before),tangent*at.distance_to(after))
	return path

func _swim(body: Node3D, path: Curve3D, fraction: float, span: float) -> void:
	var length := path.get_baked_length()
	var dist := fposmod(fraction,1.0)*length
	var at := path.sample_baked(dist,true)
	var before := path.sample_baked(fposmod(dist-span,length),true)
	var after := path.sample_baked(fposmod(dist+span,length),true)
	var bank := before.direction_to(at).cross(at.direction_to(after)).y
	var frame := Basis.looking_at(before.direction_to(after),Vector3.UP,true)
	frame *= Basis(Vector3.FORWARD,clampf(bank*.85,-.37,.37))
	body.transform = Transform3D(frame.scaled(Vector3.ONE*(4.65 if body==shark else 1.0)),at)

func pose(seconds: float) -> void:
	clock = seconds
	_swim(whale,_route,clock/PERIOD,3.5)
	_swim(shark,_patrol,clock*3/PERIOD,1.65)
	_body.set_shader_parameter("phase",fposmod(clock,PERIOD)*TAU*22/PERIOD)

func update(dt: float, blocked: bool, nearby:=true) -> void:
	var session: Node = _reef._presence
	var stamp := -1.0
	if is_instance_valid(session) and session.has_method("reef_seconds"):
		stamp = session.reef_seconds()
	var next := clock+dt
	if stamp>=0:
		# Smooth normal packet jitter. Seek directly after joining or resuming.
		if not _shared or absf(stamp-next)>.65: next = stamp
		else: next = lerpf(next,stamp,1.0-exp(-3*dt))
	_shared = stamp>=0
	if not nearby:
		clock=next
		_cooldown=maxf(_cooldown-dt,0)
		return
	var before := shark.transform
	pose(next)
	_reef.cargo.encounter.update(dt,blocked,shark,before)
	_cooldown = maxf(_cooldown-dt,0)
	_spray()
	meter.hide()
	_pace = false
	if blocked: return
	if _reef.cargo.towing or _reef.cargo.tracking or _reef.rescue.near_rescue() or _reef.kingdom.busy():
		progress = 0
		return
	var diver: CharacterBody3D = _reef.diver
	var p := whale.to_local(diver.position)
	var alongside := absf(p.x)>2.6 and absf(p.x)<10 and absf(p.y)<4 and absf(p.z)<7.3
	_pace = alongside
	if _cooldown>0:
		if _cooldown>25 and p.length()<23:
			meter.display("Whale greeting","The humpback calls back!",1,false)
		return
	var matching := alongside and diver.velocity.dot(whale.basis.z)>1.0 and diver.velocity.normalized().dot(whale.basis.z)>.72
	progress = clampf(progress+dt*(1.0 if matching else -.68),0,SWIM_TIME)
	if progress>=SWIM_TIME:
		progress = 0
		greetings += 1
		_cooldown = 29
		_bubbles.global_position = whale.to_global(Vector3(0,1.63,2.1))
		if DisplayServer.get_name()!="headless":
			if _call.stream==null: _call.stream = _contact_call()
			_call.play()
	elif p.length()<13 and (alongside or progress>0 or _reef.camera.is_position_in_frustum(whale.position)):
		var hint := "Swim beside the whale"
		if alongside: hint = "Keep pace with the whale" if matching else "Swim in the same direction"
		elif absf(p.y)>4: hint = "Swim up to the whale" if p.y<0 else "Dive down to the whale"
		meter.display("Humpback whale",hint,progress/SWIM_TIME,false)

# A full stick can hold pace. Turning, surfacing and swimming away stay free.
func pace(target: Vector3) -> Vector3:
	if not _pace or absf(target.y)>.01: return target
	var forward := whale.basis.z
	if target.normalized().dot(forward)<.82: return target
	var speed := _route.get_baked_length()/PERIOD
	var along := whale.to_local(_reef.diver.position).z
	var horizontal := Vector3(forward.x,0,forward.z).normalized()
	return target-horizontal*maxf(0,target.dot(horizontal)-speed+clampf(along*.28,-1.4,.55))

static func build_bubbles(spray: MultiMeshInstance3D, parent: Node3D) -> void:
	var bubble := SphereMesh.new()
	bubble.radial_segments = 10
	bubble.rings = 5
	var film := StandardMaterial3D.new()
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.albedo_color = Color(.6,1,1,.46)
	film.emission_enabled = true
	film.emission = Color("#3bbdcc")
	film.roughness = .09
	bubble.material = film
	spray.multimesh = MultiMesh.new()
	spray.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	spray.multimesh.mesh = bubble
	spray.multimesh.instance_count = 84
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(spray)
	spray.hide()

func _spray() -> void:
	var age := 29.0-_cooldown
	_bubbles.visible = age<4.3
	if not _bubbles.visible: return
	for i in 84:
		var a := TAU*i/28
		var t := maxf(0,age-floorf(i/28.0)*.58)
		var p := Vector3(cos(a)*t*1.7,t*1.5+.11*sin(a*3+t*4),sin(a)*t*1.7)
		var size := (.22+.08*sin(a*9))*smoothstep(0,.23,t)*(1-smoothstep(1.9,3.1,t))
		if _bubbles.global_position.y+p.y>-.2: size = 0
		_bubbles.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*maxf(.001,size)),p))

# Non-musical contact call. A breathy sliding fundamental with a delayed echo.
static func _contact_call() -> AudioStreamWAV:
	const RATE := 16000
	var raw := PackedByteArray()
	raw.resize(2*RATE*3)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	for i in RATE*3:
		var t := float(i)/RATE
		var sweep := 102+152*smoothstep(0,1.1,t)-127*smoothstep(1.15,2.45,t)
		phase += TAU*(sweep+3*sin(18*t)+1.9*sin(33*t))/RATE
		var air := rng.randf_range(-1,1)*.026
		var sample := (.48*sin(phase)+.22*sin(2*phase)+.13*sin(3*phase)+air)*smoothstep(0,.56,t)*(1-smoothstep(1.45,2.68,t))
		if i>4900: sample += raw.decode_s16(2*(i-4900))*.16/32768
		raw.encode_s16(i*2,roundi(sample*28400))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = raw
	return wave
