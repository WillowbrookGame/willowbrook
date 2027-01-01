extends "res://game/firefly/crossing.gd"
## Stream the real forest behind the Town gate. No second map, camera or player.
const WOODS_PATH := "res://game/firefly/valley.tscn"
# Keep the script and its shared dependencies resident across trail visits.
var _scripts: Script
var _trail_state: int
var _firs := []
var world
var _job := "load"
var _light: DirectionalLight3D
var _dusk: Environment
var _town_floor: MeshInstance3D
var _floor_parts := {}
var _old_mesh: Mesh
var _energy: float
var _ambient_energy: float
var _woods_sky := false
const LENGTH := 32.
const REVEAL := [-12., -6., 0.]
var _bands: Array = []
var _next_band := 0
var _town_far: float
var _path: Node3D


func setup(town: Node3D, gate: Node3D, backdrop: Node3D, env: Environment, sun: DirectionalLight3D) -> void:
	super.setup(town,gate,backdrop,env,sun)
	_scripts = load("res://game/firefly/connected_scripts.gd")
	_prepare_firs()
	_town_floor = town.get_node("TownLayout/TownScenery/Ground")
	_old_mesh = _town_floor.mesh
	# These three Town backdrop meshes intersect the playable forest.
	# Hide them at startup so they never pop in or out at the gate.
	var hills := town.get_node("TownLayout/TownScenery/Hills")
	for id in ["Skyline01", "Skyline02", "Skyline13"]:
		var ridge := hills.get_node_or_null(id) as Node3D
		if ridge: ridge.hide()


func _make_room() -> void:
	# The ferry already cut a berth in the floor. Keep its western vertices
	# and the original split collision shapes intact.
	var edge := global_position.x+3.
	var mesh := ArrayMesh.new()
	for i in _old_mesh.get_surface_count():
		var arrays := _old_mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in points.size():
			points[index].x = minf(points[index].x,edge-_town_floor.global_position.x)
		arrays[Mesh.ARRAY_VERTEX] = points
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(i,_old_mesh.surface_get_material(i))
	_town_floor.mesh = mesh
	for part: CollisionShape3D in _town_floor.get_node("SolidBody").get_children():
		if part.disabled or not part.shape is BoxShape3D: continue
		var west: float = part.global_position.x-part.shape.size.x*.5
		if west+part.shape.size.x<=edge: continue
		_floor_parts[part] = [part.shape,part.position]
		var box := part.shape.duplicate() as BoxShape3D
		box.size.x = edge-west
		part.shape = box
		part.global_position.x = (west+edge)*.5


func _process(_delta: float) -> void:
	var p := to_local(_town.player.global_position)
	var open_land: bool = _town.mainland != null
	if open_land:
		# Local X follows the river, -Z points away from the Town arch.
		var point := Vector2(p.x,-p.z)
		var area := Rect2(-72,LENGTH,144,120)
		var approach := Rect2(-6,0,12,LENGTH+.1)
		var distance := minf(point.distance_to(point.clamp(area.position,area.end)),
			point.distance_to(point.clamp(approach.position,approach.end)))
		if not inside and distance>(78. if stage!=Step.EMPTY else 56.):
			if stage!=Step.EMPTY: _release()
			return
	elif not inside:
		if stage == Step.EMPTY and p.length() > START: return
		if p.length() > RELEASE:
			_release()
			return
	if stage == Step.FAILED: return
	if stage != Step.READY:
		var start := Time.get_ticks_usec()
		var label := _job
		_advance()
		var cost := Time.get_ticks_usec()-start
		_timings[label] = maxi(cost,_timings.get(label,0))
		return
	var depth := -p.z
	if open_land:
		var over_valley := absf(p.x)<72 and depth>=LENGTH and depth<=LENGTH+120
		var connector := depth>=0 and depth<LENGTH and absf(p.x-_bend(depth))<4.
		var walking: bool = _walking() and not _town.indoor and not _town._at_field() and not _town._at_island_pier()
		var next: bool = (over_valley or connector) and (walking or inside) and p.y<15.
		if next!=inside:
			if next and not world.forest._tasks.has("hunt"): world.forest.prime(world.local_walker())
			_cross(next)
	_reveal(depth)
	world.forest.stream(world.local_walker(),depth)
	var amount := smoothstep(0.,LENGTH,depth) if inside else 0.
	# Keep a long sightline near the gate. Fog covers distant Town detail.
	if not open_land: _town.camera.far = lerpf(_town_far,minf(46.,_town_far),amount)
	var weather = _town.get("outdoor_weather")
	var shared: bool = weather != null and weather.shared_sky()
	if not shared: _blend(amount)
	if amount>0:
		if not _brook.playing: _brook.play()
		_brook.volume_db = lerpf(-26.,-9.,amount)-minf(10.,absf(world.local_walker().z-preload("res://game/firefly/valley_layout.gd").channel(world.local_walker().x))*.7)
	_env.fog_density = lerpf(_fog.x,_dusk.fog_density,amount)
	if shared:
		# Use the same sky all the way to camp. The camping activity can
		# continue its own timer without replacing the shared daylight.
		weather.paint_outdoors(amount,world.forest)
		_env.fog_sky_affect = lerpf(_fog.y,.16,amount)
		if amount==0 and _brook.playing: _brook.stop()
		return
	_sun.light_energy = lerpf(_energy,_light.light_energy,amount)
	_env.ambient_light_energy = lerpf(_ambient_energy,_dusk.ambient_light_energy,amount)
	if amount>0:
		_env.fog_light_color = _fog_color.lerp(_dusk.fog_light_color,amount)
	# Keep Town's sky through the gate, then use the camp day/night cycle.
	if amount>=1. and not _woods_sky:
		_woods_sky = true
		_town.camera.environment = _dusk
	elif _woods_sky and amount<1.:
		_woods_sky = false
		_town.camera.environment = null


func _advance() -> void:
	if _job=="load":
		var scene := load(WOODS_PATH) as PackedScene
		if scene == null:
			stage = Step.FAILED
			return
		stage = Step.GROUND
		world = scene.instantiate()
		world.town_host = _town
		world.position = -world.get_node("Forest/TownGate").position+Vector3.FORWARD*LENGTH
		world.hide()
		add_child(world)
		world.forest.connected = true
		world.forest.open_banks = _town.mainland!=null
		world.forest.get_node("TownGate").hide()
		_light = DirectionalLight3D.new()
		_light.hide()
		world.add_child(_light)
		_dusk = _env.duplicate() as Environment
		_job = "kit"
		return
	if _job=="kit":
		world.forest.prepare(_dusk,_light)
		stage=Step.TREES
		_job="basin"
		return
	if _job=="basin":
		if world.forest.install_floor(): _job="trail"
		return
	if _job=="trail":
		_build_trail()
		_job="audio"
		return
	if _job=="audio":
		world._setup_audio()
		_job="wheel"
		return
	if _job=="wheel":
		world._setup_landmarks()
		_job="guide"
		return
	if _job=="guide":
		world.build_guide()
		_job="partition"
		return
	if _job=="partition":
		_partition()
		_job="publish"
		return
	_brook = world.sound.brook
	# Remove the part of Town's oversized floor under the ford. Keep the
	# original west edge and a small overlap at the entrance.
	if not _town.mainland: _make_room()
	_backdrop.hide()
	_camp_backdrop.hide()
	_energy = _sun.light_energy
	_ambient_energy = _env.ambient_light_energy
	_town_far = _town.camera.far
	_path.show()
	world.show()
	if not _town.mainland: _town.player.trail_boundary = constrain
	_job = "ready"
	stage = Step.READY
	_builds += 1


func return_to_landing() -> void:
	# The ride still changes scenes. Restore the connected map under that
	# travel cover before handing the same player back to the town controller.
	for i in 24:
		if stage==Step.READY or stage==Step.FAILED: break
		_advance()
	if stage!=Step.READY: return
	var spawn := preload("res://game/firefly/valley_layout.gd").DOCK+Vector3(0,.13,3.5)
	_town.player.global_position=world.to_global(spawn)
	_town.look_yaw=global_rotation.y+PI
	_town.player.global_rotation.y=_town.look_yaw
	_cross(true)
	while _next_band<REVEAL.size(): _reveal(96.)
	world.forest.prime(spawn)
	_process(0.)


func offers_travel() -> bool:
	return not inside and super.offers_travel()


func constrain(previous: Vector3, next: Vector3, bounds: Vector2) -> Vector3:
	var p := to_local(next)
	var old := to_local(previous)
	if not inside and p.z<=0 and p.z<old.z and absf(p.x)<1.86 and _walking():
		_cross(true)
	elif inside and p.z>0 and absf(p.x)<1.86:
		_cross(false)
	if inside:
		p.x = clampf(p.x,-66.,66.)
		p.z = clampf(p.z,-116.-LENGTH,0.)
		if p.z > -LENGTH:
			# Slide along the verge. Do not pull a player walking along
			# the forest edge sideways into the corridor.
			if old.z<=-LENGTH and absf(p.x)>2.2:
				p.z = -LENGTH
			else:
				var mid := _bend(-p.z)
				var radius := 1.72+.48*smoothstep(0.,4.,-p.z)
				p.x = clampf(p.x,mid-radius,mid+radius)
		return to_global(p)
	if absf(p.x)>=1.86 and p.z<0. and _walking(): p.z = 0.
	next = to_global(p)
	return Vector3(clampf(next.x,-bounds.x,bounds.x),next.y,clampf(next.z,-bounds.y,bounds.y))


func to_woods(sample: Dictionary) -> Dictionary:
	sample.river_valley = true
	sample.position = world.to_local(sample.position)
	sample.yaw = wrapf(sample.yaw-global_rotation.y,-PI,PI)
	return sample


func from_woods(peer: Dictionary) -> Dictionary:
	var copy := peer.duplicate()
	copy.position = world.to_global(peer.position)
	copy.yaw = wrapf(peer.yaw+global_rotation.y,-PI,PI)
	return copy


func _cross(entering: bool) -> void:
	super._cross(entering)
	if _town.backpack:
		_town.backpack.launcher.visible=not entering and _town.backpack._available()
	_town._touches.zone_hud = world.stream_hud if entering else null
	world.stream_hud.visible = entering
	world.stream_hud.process_mode = Node.PROCESS_MODE_INHERIT if entering else Node.PROCESS_MODE_DISABLED
	if entering:
		world.look_yaw = _town.look_yaw-global_rotation.y
		world.look_pitch = _town.look_pitch
	else:
		world.leave_stream()


func _release() -> void:
	if stage==Step.READY:
		var weather = _town.get("outdoor_weather")
		if weather and weather.shared_sky():
			weather.paint_outdoors(0.)
			_env.fog_density = _fog.x
			_env.fog_sky_affect = _fog.y
		else:
			_blend(0.)
			_sun.light_energy = _energy
			_env.ambient_light_energy = _ambient_energy
		if not _town.mainland:
			_town.camera.far = _town_far
			_town.player.trail_boundary = Callable()
			_backdrop.show()
			_camp_backdrop.show()
			_town_floor.mesh = _old_mesh
		for part in ([] if _town.mainland else _floor_parts):
			part.shape = _floor_parts[part][0]
			part.position = _floor_parts[part][1]
		if not _town.mainland: _floor_parts.clear()
		_drops += 1
	_bands.clear()
	_next_band = 0
	if is_instance_valid(_path):
		_path.queue_free()
		_path = null
	if is_instance_valid(world):
		world.queue_free()
		world = null
	_dusk = null
	_job = "load"
	stage = Step.EMPTY


func stats() -> Dictionary:
	var result := super.stats()
	result["job"] = _job
	result["bands"] = _next_band
	if stage==Step.READY:
		result["glades"]=[world.forest.tiles.size(),world.forest.loads,world.forest.drops,world.forest.peak]
		result["steps_us"]=world.forest.steps.duplicate()
		result["sights"]=world.forest.sights.keys()
		result["local"] = str(world.local_walker())
		result["held"] = world._held
		result["fitted"] = world._slots.count(-1)
	return result

# Distance from the arch, in metres. Both ends meet the existing path.
static func _bend(d: float) -> float:
	return 4.4*(smoothstep(1.,9.,d)-2.*smoothstep(9.,23.,d)+smoothstep(23.,31.,d))


# Keep the near row in Town. The remaining three strips are attached to
# the connector and become visible independently as the walker approaches.
func _prepare_firs() -> void:
	var kit := (load(KIT) as PackedScene).instantiate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 813
	# Keep the original trail layout. Each ground vertex consumes two draws.
	for i in 34*87:
		rng.randf()
		rng.randf()
	for species in 3:
		var mesh: Mesh = kit.find_child("Fir%d"%species,true,false).mesh
		for band in range(-1,3):
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = 6
			for j in 6:
				var i := (band+1)*6+j
				rng.randf()
				rng.randf()
				var size := rng.randf_range(.48,.94)+.44
				var d := 1.+2.65*floorf(i*.5)+rng.randf()
				var offset := 5.2+species*4.+rng.randf_range(-.5,.5)
				var at := Vector3(_bend(d)+offset*(-1. if i%2 else 1.),.03,-d)
				batch.set_instance_transform(j,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),at))
			if band<0: _plant_strip(self,batch,band)
			else: _firs.append([batch,band])
	_trail_state = rng.state
	kit.free()


func _plant_strip(parent: Node3D, batch: MultiMesh, band: int) -> void:
	var group := MultiMeshInstance3D.new()
	group.multimesh = batch
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if band>=0: group.set_meta("trail_band",band)
	parent.add_child(group)


func _build_trail() -> void:
	_path = Node3D.new()
	_path.hide()
	add_child(_path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 813
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for d in range(34):
		var mid := _bend(d)
		for x in range(-43,44):
			var i := verts.size()
			var offset := x+rng.randf_range(-.18,.18)
			var track := 1.-smoothstep(1.25,2.55,absf(offset-mid))
			var grass := Color("255765").lerp(Color("418477"),rng.randf())
			var shade := grass.lerp(Color("a07879"),track)
			var lip := Color("649e4a").lerp(Color("d7a963"),track)
			colors.append(lip.lerp(shade,smoothstep(0.,9.,d)))
			verts.append(Vector3(offset,.023,-d))
			if x>-43 and d>0: indices.append_array([i-88,i-1,i,i-88,i,i-87])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = ArrayMesh.new()
	floor_mesh.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	floor_mesh.material_override = _paint
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_path.add_child(floor_mesh)
	TRAIL.solid(_path,Vector3(0,-.5,-LENGTH*.5),Vector3(86,1,LENGTH+.2))
	for strip in _firs: _plant_strip(_path,strip[0],strip[1])
	rng.state = _trail_state
	for id in ["Rock","Brush0","Cap1","Gravel","Star"]:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = world.forest.meshes[id]
		batch.instance_count = 56
		for i in batch.instance_count:
			var d := rng.randf_range(1.,LENGTH)
			var side := -1. if i%2 else 1.
			var offset := rng.randf_range(2.5,5.2)
			var size := rng.randf_range(.48,.94)
			var h := .03
			if id=="Gravel": offset *= .29
			elif id=="Cap1": size *= .48
			elif id=="Star":
				h += rng.randf_range(.6,2.2)
				size *= .12
			var at := Vector3(_bend(d)+offset*side,h,-d)
			batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),at))
		_plant_strip(_path,batch,2 if id=="Star" else 1)


func _partition() -> void:
	for i in REVEAL.size(): _bands.append([])
	for item in _path.get_children():
		if item.has_meta("trail_band"): _defer_draw(item,item.get_meta("trail_band"))


func _defer_draw(item: GeometryInstance3D, band: int) -> void:
	# Keep script-controlled visibility (paddles, critters and particles).
	_bands[band].append([item,item.layers])
	item.layers = 0


func _reveal(depth: float) -> void:
	if _next_band>=REVEAL.size() or depth<REVEAL[_next_band]: return
	for entry in _bands[_next_band]:
		if is_instance_valid(entry[0]): entry[0].layers = entry[1]
	_bands[_next_band].clear()
	_next_band += 1
