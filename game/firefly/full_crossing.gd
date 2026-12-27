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


func setup(town: Node3D, gate: Node3D, backdrop: Node3D, env: Environment, sun: DirectionalLight3D) -> void:
	super.setup(town,gate,backdrop,env,sun)
	_town_floor = town.get_node("TownLayout/TownScenery/Ground")
	_old_mesh = _town_floor.mesh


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
	var amount := smoothstep(0.,12.,-p.z) if inside else 0.
	_blend(amount)
	_sun.light_energy = lerpf(_energy,_light.light_energy,amount)
	_env.ambient_light_energy = lerpf(_ambient_energy,_dusk.ambient_light_energy,amount)
	if amount>0:
		_env.fog_light_color = _fog_color.lerp(_dusk.fog_light_color,amount)
		_brook.volume_db = lerpf(-26.,-9.,amount)-minf(10.,absf(p.z+30.)*.7)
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
		world.position = -WOODS_GATE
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
	if _job!="activities":
		world.forest.grow_step(_dusk,_light)
		_job = world.forest.job
		if _job=="terrain": stage = Step.TREES
		if _job=="ready":
			_job = "activities"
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
		p.z = clampf(p.z,-61.,0.)
		return to_global(p)
	if absf(p.x)>=1.86 and p.z<0. and _walking(): p.z = 0.
	next = to_global(p)
	return Vector3(clampf(next.x,-bounds.x,bounds.x),next.y,clampf(next.z,-bounds.y,bounds.y))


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
		_town.player.trail_boundary = Callable()
		_backdrop.show()
		_camp_backdrop.show()
		_town_floor.mesh = _old_mesh
		for part in _floor_parts:
			part.shape = _floor_parts[part][0]
			part.position = _floor_parts[part][1]
		_floor_parts.clear()
		_drops += 1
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
	if stage==Step.READY:
		result["local"] = str(world.local_walker())
		result["held"] = world._held
		result["fitted"] = world._slots.count(-1)
	return result
