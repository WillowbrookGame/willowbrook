extends "res://model.gd"
## A replay viewer, not the planned helm or a new entry point for the game.
var camera := Camera3D.new()
var path: Array
var route := 0
var time := 0.
var cursor := 0
var paused := false
var rate := 1.
var hud: Label
var batch := false

func _ready() -> void:
	build()
	add_child(camera)
	camera.current = true
	camera.far = 2500
	camera.near = .12
	camera.fov = 59
	var args := OS.get_cmdline_user_args()
	if "--test" in args:
		batch = true
		_test.call_deferred()
	elif "--profile" in args:
		batch = true
		_profile.call_deferred()
	elif "--capture" in args:
		batch = true
		_capture.call_deferred()
	else:
		hud = Label.new()
		hud.position = Vector2(18,14)
		hud.add_theme_constant_override("outline_size",5)
		add_child(hud)
		_select(routes.paths.keys().find("outbound"))

func _select(i: int) -> void:
	route = posmod(i,routes.paths.size())
	path = routes.paths.values()[route]
	time = 0
	cursor = 0

func _unhandled_key_input(e: InputEvent) -> void:
	if batch or not e.is_pressed(): return
	match e.keycode:
		KEY_RIGHT: _select(route+1)
		KEY_LEFT: _select(route-1)
		KEY_SPACE: paused = not paused
		KEY_UP: rate = minf(8,rate*2)
		KEY_DOWN: rate = maxf(.25,rate*.5)
		KEY_ESCAPE: get_tree().quit()

func _ferry(t: float) -> void:
	var r := 4.65
	var run := 31.69-7.
	var dist := run*smoothstep(0.,.44,t)+PI*r*smoothstep(.44,.79,t)
	var angle := clampf((dist-run)/r,0.,PI)
	ferry.position = Vector3(-.35+r*(cos(angle)-1.),.077,65.58+minf(dist,run)+r*sin(angle)+7.*smoothstep(.79,1.,t))
	ferry.rotation.y = -angle

func _pose(points: Array, i: int, name: String, blend := 0.) -> Vector3:
	var a := at(points[i],-.646)
	var b := at(points[mini(i+1,points.size()-1)],-.646)
	var dir := (b-a).normalized()
	if dir.length_squared()<.1:
		dir = (a-at(points[i-1],-.646)).normalized()
	boat.position = a.lerp(b,blend)
	boat.rotation.y = atan2(dir.x,dir.z)
	# Back out straight without turning the stern through either dock.
	if name=="outbound" and points[i][2]<28.:
		boat.rotation.y = PI
	elif name=="return" and points[i][2]<routes.reverse_distance-.0001:
		boat.rotation.y += PI
	return dir

func _process(dt: float) -> void:
	if batch: return
	if not paused: time += dt*rate
	var name_ := str(routes.paths.keys()[route])
	var speed := 4. if name_ in ["channel_reversal","marina_reversal"] else 14.
	var d := time*speed
	if d>=path[-1][2]:
		_select(route)
		return
	while cursor+1<path.size()-1 and path[cursor+1][2]<d: cursor += 1
	var u := inverse_lerp(path[cursor][2],path[cursor+1][2],d)
	var dir := _pose(path,cursor,name_,u)
	prepare(boat.position)
	_ferry(.5-.5*cos(time*.5))
	camera.look_at_from_position(boat.position-dir*13+Vector3.UP*6,boat.position+dir*8+Vector3.UP*1.3)
	hud.text = "I1    /    "+name_.replace("_"," ")+"    ·    %d m    ·    %.2fx"%[d,rate]+"    |    Left/right   route     Up/down   speed     Space   pause"

func _save(name_: String,data: Dictionary) -> void:
	var file := FileAccess.open("res://"+name_+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"  ",false,true))
	file.close()

# Accelerated scene changes, not a real-time driving benchmark.
func _profile() -> void:
	var frames := []
	var intervals := []
	prepare(boat.position)
	camera.look_at_from_position(Vector3(-14,1.72,141.5),snow.position)
	for i in 10: await RenderingServer.frame_post_draw
	var last := Time.get_ticks_usec()
	for key in ["outbound","return","outbound","return"]:
		var points: Array = routes.paths[key]
		for n in 90:
			var i := roundi((points.size()-2)*n/89.)
			var dir := _pose(points,i,key)
			camera.look_at_from_position(boat.position-dir*13+Vector3.UP*6,boat.position+dir*8+Vector3.UP*1.3)
			var t0 := Time.get_ticks_usec()
			prepare(boat.position)
			var setup := Time.get_ticks_usec()-t0
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var dt := (now-last)*.001
			intervals.append(dt)
			frames.append([key,n,points[i][2],dt,setup*.001,details!=null,pier_art.visible,
				Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
			last = now
	intervals.sort()
	var stats := {"build_ms":builds,"p95_ms":intervals[341],"max_ms":intervals.back(),
		"adapter":RenderingServer.get_video_adapter_name(),"version":survey.version,
		"columns":["leg","sample","path_m","frame_ms","prepare_ms","snow_near","pier_near","static_bytes","nodes"]}
	print(stats)
	stats.frames = frames
	_save("profile",stats)
	get_tree().quit()

func _test() -> void:
	prepare(Vector3.ZERO,true)
	# Query the rendered shore proxy meshes, including the actual charter pier art.
	var triangles := 0
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if part.mesh==null or part.mesh is PlaneMesh or not part.is_visible_in_tree(): continue
		if boat.is_ancestor_of(part) or ferry.is_ancestor_of(part): continue
		if part.get_parent().name.contains("inshore"): continue
		var faces := part.mesh.get_faces()
		triangles += faces.size()/3
		var solid := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(part.global_transform*faces)
		col.shape = shape
		solid.add_child(col)
		add_child(solid)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var hull := BoxShape3D.new()
	hull.size = at([survey.hull_size[0],survey.hull_size[2]],survey.hull_size[1])
	var offset := (Vector3(survey.hull_min[0],survey.hull_min[1],survey.hull_min[2])+Vector3(survey.hull_max[0],survey.hull_max[1],survey.hull_max[2]))*.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hull
	var report := {"routes":{},"triangles":triangles,"engine":ProjectSettings.get_setting("physics/3d/physics_engine")}
	var fails := 0
	for key in routes.paths:
		var points: Array = routes.paths[key]
		var hit := 0
		var view := 0
		var first := []
		for i in points.size():
			var dir := _pose(points,i,key)
			# Survey bounds already include the 1.9x mooring scale.
			query.transform = boat.global_transform.orthonormalized().translated_local(offset)
			var overlap := space.intersect_shape(query,1)
			if not overlap.is_empty():
				hit += 1
				if first.is_empty():
					var part = overlap[0].collider.get_parent()
					first = [boat.position.x,boat.position.y,boat.position.z,str(part.get_path()),str(part.global_position)]
			var eye := boat.position-dir*13+Vector3.UP*6
			var ray := PhysicsRayQueryParameters3D.create(boat.position+Vector3.UP*1.3,eye)
			if not space.intersect_ray(ray).is_empty(): view += 1
		print(key," hull ",hit," camera ",view," first ",first)
		report.routes[key] = {"poses":points.size(),"hull_hits":hit,"camera_obstructions":view,"first_hit":first}
		fails += hit+view
	_save("physics",report)
	get_tree().quit(1 if fails else 0)

func _shot(id: String,eye: Vector3,aim: Vector3,fov := 59.) -> void:
	camera.fov = fov
	camera.look_at_from_position(eye,aim)
	var t0 := Time.get_ticks_usec()
	prepare(eye)
	for i in 4: await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png("res://"+id+".png")
	if err!=OK: push_error("Could not save "+id)
	print(id," ",image.get_size()," ",Time.get_ticks_usec()-t0)

func _capture() -> void:
	var center := snow.position
	var pier := Vector3(-37,0,152.5)
	var gate := snow.to_global(Vector3(-35,-4,-136))
	_ferry(.23)
	await _shot("beach",Vector3(-14,1.72,141.5),center+Vector3.UP*20,52)
	await _shot("pier",pier+Vector3.UP*2.25,center+Vector3.UP*12,52)
	await _shot("channel",Vector3(-57,4.5,81),Vector3(-5,1.1,82))
	for name_ in ["outbound","snowbell_cw","marina_reversal","return"]:
		var points: Array = routes.paths[name_]
		for t in ([.37,.65,.91,.995] if name_=="outbound" else [.42]):
			var dir := _pose(points,roundi(t*(points.size()-2)),name_)
			await _shot(name_+str(roundi(t*100)),boat.position-dir*13+Vector3.UP*6,boat.position+dir*8+Vector3.UP*1.3)
	await _shot("marina",snow.to_global(Vector3(-54,45,-255)),gate,62)
	await _shot("runway",snow.to_global(Vector3(0,82,-162)),center,65)
	await _shot("airfield",Vector3(-26.8,65,-132),center,56)
	_save("render",{"proxy_build_ms":builds,"gpu":RenderingServer.get_video_adapter_name(),"version":survey.version})
	get_tree().quit()
