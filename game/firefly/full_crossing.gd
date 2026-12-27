extends "res://game/firefly/crossing.gd"
## Stream the real forest behind the Town gate. No second map, camera or player.
const WOODS_PATH := "res://game/firefly/woods.tscn"
# Warm independent script subtrees on different frames. Keep these paths
# as strings so loading Town cannot pull the whole forest into memory.
const PARTS := [
	"forest", "camp_view", "wildlight", "wild_tracks", "chorus_show", "camping",
	"bugs/insect", "bugs/net", "bugs/solo", "bugs/museum", "bugs/pack",
	"bugs/hunt", "../rapids/fleet", "../rapids/reserve", "woods"
]
var _prepared: Array[Resource] = []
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
const REVEAL := [-12., -6., 0., 4., 8., 12., 16., 20., 24., 27.]
var _bands: Array = []
var _next_band := 0
var _town_far: float
var _path: Node3D


func setup(town: Node3D, gate: Node3D, backdrop: Node3D, env: Environment, sun: DirectionalLight3D) -> void:
	super.setup(town,gate,backdrop,env,sun)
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
	if not inside:
		if stage == Step.EMPTY and p.length() > START: return
		if p.length() > RELEASE:
			_release()
			return
	if stage == Step.FAILED: return
	if stage != Step.READY:
		var start := Time.get_ticks_usec()
		var label: String = PARTS[_prepared.size()] if _job=="load" and _prepared.size()<PARTS.size() else _job
		_advance()
		var cost := Time.get_ticks_usec()-start
		_timings[label] = maxi(cost,_timings.get(label,0))
		return
	var depth := -p.z
	_reveal(depth)
	var amount := smoothstep(0.,LENGTH,depth) if inside else 0.
	# Keep a long sightline near the gate. Fog covers distant Town detail.
	_town.camera.far = lerpf(_town_far,minf(64.,_town_far),amount)
	_blend(amount)
	_env.fog_density = lerpf(_fog.x,_dusk.fog_density,amount)
	_sun.light_energy = lerpf(_energy,_light.light_energy,amount)
	_env.ambient_light_energy = lerpf(_ambient_energy,_dusk.ambient_light_energy,amount)
	if amount>0:
		_env.fog_light_color = _fog_color.lerp(_dusk.fog_light_color,amount)
		_brook.volume_db = lerpf(-26.,-9.,amount)-minf(10.,absf(p.z+LENGTH+30.)*.7)
	# Keep Town's sky through the gate, then use the camp day/night cycle.
	if amount>=1. and not _woods_sky:
		_woods_sky = true
		_town.camera.environment = _dusk
	elif _woods_sky and amount<1.:
		_woods_sky = false
		_town.camera.environment = null


func _advance() -> void:
	if _job=="load":
		if _prepared.size()<PARTS.size():
			var path := WOODS_PATH.get_base_dir().path_join(PARTS[_prepared.size()]+".gd").simplify_path()
			var part := load(path)
			if part==null:
				stage = Step.FAILED
				return
			_prepared.append(part)
			return
		var scene := load(WOODS_PATH) as PackedScene
		if scene == null:
			stage = Step.FAILED
			return
		_prepared.clear()
		stage = Step.GROUND
		world = scene.instantiate()
		world.town_host = _town
		world.position = -WOODS_GATE+Vector3.FORWARD*LENGTH
		world.hide()
		add_child(world)
		world.forest.connected = true
		world.forest.get_node("TownGate").hide()
		_light = DirectionalLight3D.new()
		_light.hide()
		world.add_child(_light)
		_dusk = _env.duplicate() as Environment
		_job = "kit"
		return
	if _job=="trail":
		_build_trail()
		_job = "activities"
		return
	if _job!="activities":
		world.forest.grow_step(_dusk,_light)
		_job = world.forest.job
		if _job=="terrain": stage = Step.TREES
		if _job=="ready":
			_job = "trail"
			stage = Step.DETAIL
		return
	world.finish_stream()
	_brook = world.sound.brook
	# Remove the part of Town's oversized floor under the ford. Keep the
	# original west edge and a small overlap at the entrance.
	_make_room()
	_backdrop.hide()
	_camp_backdrop.hide()
	_energy = _sun.light_energy
	_ambient_energy = _env.ambient_light_energy
	_town_far = _town.camera.far
	_partition()
	_path.show()
	world.show()
	_town.player.trail_boundary = constrain
	_job = "ready"
	stage = Step.READY
	_builds += 1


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
		p.x = clampf(p.x,-35.,35.)
		p.z = clampf(p.z,-61.-LENGTH,0.)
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
	world.stream_hud.visible = entering
	world.stream_hud.process_mode = Node.PROCESS_MODE_INHERIT if entering else Node.PROCESS_MODE_DISABLED
	if entering:
		world.look_yaw = _town.look_yaw-global_rotation.y
		world.look_pitch = _town.look_pitch
	else:
		world.leave_stream()


func _release() -> void:
	if stage==Step.READY:
		_blend(0.)
		_sun.light_energy = _energy
		_env.ambient_light_energy = _ambient_energy
		_town.camera.far = _town_far
		_town.player.trail_boundary = Callable()
		_backdrop.show()
		_camp_backdrop.show()
		_town_floor.mesh = _old_mesh
		for part in _floor_parts:
			part.shape = _floor_parts[part][0]
			part.position = _floor_parts[part][1]
		_floor_parts.clear()
		_drops += 1
	_bands.clear()
	_next_band = 0
	if is_instance_valid(_path):
		_path.queue_free()
		_path = null
	if is_instance_valid(world):
		world.queue_free()
		world = null
	_prepared.clear()
	_dusk = null
	_job = "load"
	stage = Step.EMPTY


func stats() -> Dictionary:
	var result := super.stats()
	result["job"] = _job
	result["bands"] = _next_band
	if stage==Step.READY:
		result["local"] = str(world.local_walker())
		result["held"] = world._held
		result["fitted"] = world._slots.count(-1)
	return result

# Distance from the arch, in metres. Both ends meet the existing path.
static func _bend(d: float) -> float:
	return 4.4*(smoothstep(1.,9.,d)-2.*smoothstep(9.,23.,d)+smoothstep(23.,31.,d))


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
	for id in ["Fir0","Fir1","Fir2","Rock","Brush0","Cap1","Gravel","Star"]:
		var trees: bool = id.begins_with("Fir")
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = world.forest.meshes[id]
		batch.instance_count = 24 if trees else 56
		for i in batch.instance_count:
			var d := rng.randf_range(1.,LENGTH)
			var side := -1. if i%2 else 1.
			var offset := rng.randf_range(2.5,5.2)
			var size := rng.randf_range(.48,.94)
			var h := .03
			if trees:
				d = 1.+2.65*floorf(i*.5)+rng.randf()
				offset = 5.2+float(id.right(1))*4.+rng.randf_range(-.5,.5)
				size += .44
			elif id=="Gravel": offset *= .29
			elif id=="Cap1": size *= .48
			elif id=="Star":
				h += rng.randf_range(.6,2.2)
				size *= .12
			var at := Vector3(_bend(d)+offset*side,h,-d)
			batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),at))
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.set_meta("trail_band",0 if trees else (2 if id=="Star" else 1))
		_path.add_child(group)


func _partition() -> void:
	for i in REVEAL.size(): _bands.append([])
	for item in _path.get_children():
		if item.has_meta("trail_band"): _defer_draw(item,item.get_meta("trail_band"))
	for item in world.forest.find_children("*","GeometryInstance3D",true,false):
		var pos: Vector3 = world.to_local(item.global_position)
		var band := 3 if pos.z>16 else (6 if pos.z>3 else 8)
		if item.has_meta("band"):
			band = 3+2*int(item.get_meta("band"))
		elif item.name=="Fireflies": band = 4
		elif item is Label3D: band = 9
		elif item.material_override is ShaderMaterial: band = 7 if pos.z>3 else 9
		elif item is MeshInstance3D and item.mesh and item.mesh.get_aabb().size.x>70:
			band = 2
		_defer_draw(item,band)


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
