extends Node3D
## Snowbell uses chart-local metres, including the existing walking floors.
## Only the island art is needed on approach. Town still owns the walker.
const Village = preload("res://voyage_village.gd")
const Actors = preload("res://game/avatars/catalog.gd")
const PIER := Village.PIER
const PILOT := Vector3(8,0,7)
var shore
var village: Village
var festival
var foot := PIER
var heading := PI
var mooring: Vector3
var free_berth := false
var jobs: Array[Callable] = []
var detail_ready := false
var survey_after := 0
var flakes: Node3D
var pilot: Node3D
var floor_index := 0

func mount(host, origin: Vector3) -> void:
	shore=host
	global_position=origin
	rotation.y=-deg_to_rad(shore.field.cfg.snow[2])
	mooring=to_global(Vector3(-35,-4.34,-145))
	village=Village.new()
	village.survey=JSON.parse_string(FileAccess.get_file_as_string("res://survey.json"))
	village.omit=JSON.parse_string(FileAccess.get_file_as_string("res://connected_routes.json")).omit
	add_child(village)
	jobs=village.jobs()
	jobs.append_array([_marina,_ladder,_festival,_pilot,_sign,_flakes])

func _marina() -> void:
	var m=Village.Paint.new()
	var wood := Color("a56642")
	m.box(Vector3(-35,-4.34,-136),Vector3(22,.6,4),wood)
	m.box(Vector3(-35,-4.34,-128),Vector3(4,.6,13),wood)
	for x in [-45,-25]:
		m.cone(Vector3(x,-6,-136),4.2,.37,.37,wood,8)
		m.cone(Vector3(x,-1.8,-136),.55,.39,.39,Color("ffc451"),8)
	for f in village.survey.floes:
		m.cone(Vector3(f[0],-5,f[1]),2.,8.,7.,Color("8dc6e9"),7)
		m.cone(Vector3(f[0],-3,f[1]),.6,7.5,7.,Village.SNOW,7)
	m.put(self,"Marina")

func _ladder() -> void:
	var rails := Node3D.new()
	add_child(rails)
	rails.top_level=true
	rails.global_transform=Transform3D.IDENTITY
	shore.field.add_ladder(shore.safety,rails,"snow")

func _festival() -> void:
	festival=load("res://voyage_festival.gd").new()
	festival.scenery_only=true
	add_child(festival)

func _pilot() -> void:
	pilot=Actors.instantiate_player("female-a")
	add_child(pilot)
	pilot.position=PILOT
	pilot.scale=Vector3.ONE*2.5
	pilot.rotation.y=PI
	Actors.animator(pilot).play("idle")

func _sign() -> void:
	var label := Label3D.new()
	label.text="Sky Pilot"
	label.font_size=44
	label.outline_size=9
	label.position=PILOT+Vector3.UP*2.65
	label.pixel_size=.009
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_begin=5
	label.visibility_range_end=26
	add_child(label)

func _flakes() -> void:
	flakes=Node3D.new()
	add_child(flakes)
	var rng := RandomNumberGenerator.new()
	rng.seed=164
	for j in 3:
		var m=Village.Paint.new()
		for i in 86:
			var p := Vector3(rng.randf_range(-13,13),rng.randf_range(-6,6),rng.randf_range(-13,13))
			for y in [-12,0,12]: m.box(p+Vector3.UP*y,Vector3.ONE*(.034+j*.009),Village.SNOW)
		m.put(flakes,"Snow")
	flakes.hide()

func _verify() -> void:
	# Spread the pier, road and final steps to the festival over several frames.
	var space := get_world_3d().direct_space_state
	var count := village.path.size()
	for i in 16:
		var p := to_global(village.path[floor_index] if floor_index<count else Village.point(Village.TO_GATE[floor_index-count]))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.4,p-Vector3.UP*.35))
		if hit.is_empty() or not is_ancestor_of(hit.collider) or hit.normal.y<.8 or absf(hit.position.y-p.y)>.16: return
		floor_index+=1
		if floor_index==count+Village.TO_GATE.size():
			detail_ready=true
			return

func stream(p: Vector3) -> void:
	if not jobs.is_empty():
		var task: Callable=jobs.pop_front()
		task.call()
		return
	if not festival.prepared:
		festival.advance()
		survey_after=Engine.get_physics_frames()+2
		return
	if not detail_ready:
		if Engine.get_physics_frames()>=survey_after: _verify()
		return
	village.stream_park(to_local(p))
	var gap := p.distance_to(global_position)
	flakes.visible=gap<225. and p.y>shore.SEA-1.
	if flakes.visible:
		for j in flakes.get_child_count():
			var part := flakes.get_child(j) as Node3D
			part.visible=gap<225.-j*36.
			var t := Time.get_ticks_msec()*.001*(1.25+.27*j)
			part.global_position=p+Vector3(sin(t)*.72,7.-fposmod(t,12.),cos(t)*.42)

func walk(dir: Vector3,dt: float) -> void:
	var body: CharacterBody3D=shore.body
	body.collision_mask=shore.restore_mask
	var snap := body.floor_snap_length
	body.floor_snap_length=.48
	body.velocity=dir*7.3+Vector3.UP*maxf(-15.,body.velocity.y-21.*dt)
	body.move_and_slide()
	body.floor_snap_length=snap
	body.collision_mask=0
	foot=to_local(body.global_position)
	if dir.length_squared()>.01: heading=atan2(-dir.x,-dir.z)-global_rotation.y

func prompt() -> String:
	if not detail_ready: return ""
	var art=festival.Art
	for key in ["Race karts","Practice","Garage","Trophy hall"]:
		var spot: Vector3={"Race karts":art.GATE,"Practice":art.SCHOOL,"Garage":art.SHOP,"Trophy hall":art.CUPS}[key]
		if foot.distance_to(spot)<4.1: return key
	if foot.distance_to(PILOT)<3.8: return "Sky Pilot"
	return ""
