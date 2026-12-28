extends Node3D
## Stream just the nearest public interior. Preserve the original local
## coordinates for interaction markers, job cameras and server presence.
const DOOR := preload("walk_door.gd")
const NAMES := {
	"cafe":"Sunny Cafe","store":"General Store","salon":"Salon","vet":"Willowbrook Vet",
	"bank":"Bank","city_hall":"City Hall","arcade":"Arcade","museum":"Bug Museum",
}
const COLORS := {
	"cafe":"a54c37","store":"306b58","salon":"944b74","vet":"29767b",
	"bank":"324a66","city_hall":"74452e","arcade":"553c85","museum":"286753",
}
var town
var frames := {}
var failed := {}
var id := ""
var space: Node3D
var room
var hud: CanvasLayer
var inner: DOOR
var inside := false
var opening := false
var swing := 0.
var _assets := []
var _paths := PackedStringArray()
var _outside_parent: Node
var _outside_bounds: Vector2
var _boundary: Callable
var _stream: Node
var _lease := 0
var _view: Camera3D
var _window: SubViewport
var _glass: StandardMaterial3D
var _crossed := false


func setup(host: Node3D) -> void:
	town = host
	_stream = town.get_node_or_null("TownLayout/TownStream")
	var doors: Dictionary = town.TOWN_LAYOUT.BUSINESS_DOORS.duplicate()
	doors.museum = town.MUSEUM.DOOR
	for key: String in NAMES:
		var side := -1. if key in ["cafe","store","museum"] else 1.
		var frame := DOOR.new()
		frame.name = key
		add_child(frame)
		frame.position = doors[key]+Vector3.BACK*side*(.28 if key=="museum" else .72)
		frame.rotation.y = PI if side < 0 else 0.
		frame.setup(Color(COLORS[key]),1.)
		frames[key] = frame


func _make_window() -> void:
	_window = SubViewport.new()
	_window.size = Vector2i(384,536)
	_window.world_3d = get_world_3d()
	_window.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_window)
	_view = Camera3D.new()
	_view.cull_mask &= ~DOOR.VIEW_LAYER
	_window.add_child(_view)
	_view.current = true
	_glass = StandardMaterial3D.new()
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.albedo_texture = _window.get_texture()


func _release() -> void:
	if space: space.queue_free()
	space = null
	room = null
	inner = null
	hud = null
	id = ""
	_assets.clear()
	_paths.clear()


func _prepare(key: String) -> void:
	id = key
	var base := "res://game/"
	if key=="museum":
		_paths.append_array([base+"firefly/bugs/hunt.gd",base+"firefly/bugs/lobby.tscn"])
		return
	if key!="arcade":
		for file in ["room_data.json","housing_placement.gd","room_art.gd","room_jobs.gd","room.gd"]:
			_paths.append(base+"interiors/"+file)
	for file in ["room_art.gd","room_layout.tscn","room.gd","room.tscn"]:
		var path: String = base+key+"/"+file
		if ResourceLoader.exists(path): _paths.append(path)


func _step() -> void:
	if _assets.size() < _paths.size():
		var resource := load(_paths[_assets.size()])
		if not resource:
			_fail()
			return
		_assets.append(resource)
		return
	if not room:
		if not _assets.back() is PackedScene:
			_fail()
			return
		space = Node3D.new()
		# Beyond the outdoor far plane. Only the open doorway looks here.
		space.position.z = -6000.
		add_child(space)
		room = _assets.back().instantiate()
		room.set_meta("connected_room",true)
		if id=="museum": room.host_town = town
		space.add_child(room)
		return
	if room.has_method("build_room_art") and not room.art:
		room.build_room_art(id,{})
		return
	hud = CanvasLayer.new()
	hud.hide()
	space.add_child(hud)
	var tight: bool = town.camera_tight
	room.setup(id,town,town.player,hud)
	town.camera_tight = tight
	if "balance" in room and room.balance:
		room.balance.hide()
		room.notice.position.y = 90
	inner = DOOR.new()
	space.add_child(inner)
	inner.position.z = {"museum":11.52,"city_hall":5.85}.get(id,6.06)
	inner.rotation.y = PI
	inner.setup(Color(COLORS[id]),1.1)
	room.process_mode = Node.PROCESS_MODE_DISABLED
	if not _window: _make_window()


func _fail() -> void:
	failed[id] = true
	frames[id].queue_free()
	frames.erase(id)
	_cancel()
	_release()


func _process(_delta: float) -> void:
	if town.changing: return
	if not inside and not opening and swing==0.:
		var nearest := ""
		var distance := 17.
		if not town.indoor:
			for key: String in frames:
				var d: float = frames[key].global_position.distance_to(town.player.global_position)
				if d < distance:
					nearest = key
					distance = d
		if id != nearest:
			if nearest.is_empty() and not id.is_empty() and frames[id].global_position.distance_to(town.player.global_position)<21.: return
			_release()
			if not nearest.is_empty(): _prepare(nearest)
	if id.is_empty(): return
	if not inner:
		_step()
		return
	if swing == 0.: return
	var src := _source()
	var dst: DOOR = frames[id] if inside else inner
	dst.screen.hide()
	dst.hinge.hide()
	src.hinge.show()
	src.screen.material_override = _glass
	src.screen.visible = src.project(_view,town.camera.global_position,dst)
	_window.render_target_update_mode = SubViewport.UPDATE_ONCE if src.screen.visible else SubViewport.UPDATE_DISABLED


func _source() -> DOOR:
	return inner if inside else frames[id]


func _offset() -> Vector3:
	return _source().to_local(town.player.global_position)


func near_exit() -> bool:
	if not inside or town.room_seated or (id=="museum" and room.bugs.room): return false
	var p := _offset()
	return absf(p.x)<1.52 and p.z<2.25 and p.z>-.7 and p.y<2.


func tight_view() -> bool:
	return swing>0. and _offset().length()<1.65


func prompt(key: String) -> String:
	if opening or swing>0.: return ""
	return "Open "+("door to Town" if inside else str(NAMES[key]))


func open(key: String) -> void:
	if key!=id or swing>0. or opening or _offset().length()>3.:
		if key=="city_hall" and not inside and town._pets_account(): town._pets_account().city_hall_command("leave")
		return
	if id=="city_hall" and not inside: _lease = Time.get_ticks_msec()+8000
	opening = true
	_crossed = false


func _cancel() -> void:
	if _lease:
		if town._pets_account(): town._pets_account().city_hall_command("leave")
		_lease = 0
	opening = false


func _physics_process(delta: float) -> void:
	if not opening and swing==0.: return
	var p := _offset()
	if p.length()>3. or (_lease and Time.get_ticks_msec()>_lease): _cancel()
	if not inner: return
	# A player can turn right around while the door is open. City Hall
	# must close on exit so re-entry always gets a new server lease.
	if opening and swing>.82 and p.z<.16 and absf(p.x)<.95 and p.y<2.2 and not town._world_input_blocked():
		_cross(p)
		_crossed = true
		if id=="city_hall" and not inside: opening = false
	elif _crossed and (p.z>1.94 or absf(p.x)>1.18):
		opening = false
	swing = move_toward(swing,1. if opening else 0.,delta/.38)
	inner.swing(swing)
	frames[id].swing(swing)
	if swing==0.:
		_window.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for frame in [inner,frames[id]]:
			frame.screen.hide()
			frame.hinge.show()


func _cross(p: Vector3) -> void:
	var walker: CharacterBody3D = town.player
	var source := _source()
	inside = not inside
	_lease = 0
	var dest := _source()
	var turn := dest.rotation.y+PI-source.rotation.y
	if inside:
		_outside_parent = walker.get_parent()
		_outside_bounds = walker.world_bounds
		_boundary = walker.trail_boundary
		walker.trail_boundary = Callable()
		walker.world_bounds = room.bounds() if room.has_method("bounds") else Vector2(9,7.12)
	else:
		walker.world_bounds = _outside_bounds
		walker.trail_boundary = _boundary
		if id=="city_hall" and town._pets_account(): town._pets_account().city_hall_command("leave")
	room.process_mode = Node.PROCESS_MODE_INHERIT if inside else Node.PROCESS_MODE_DISABLED
	if id=="museum":
		if inside: room.sound.brook.play()
		else: room.sound.brook.stop()
	if _stream: _stream.set_process(not inside)
	walker.reparent(space if inside else _outside_parent,false)
	walker.global_position = dest.to_global(Vector3(-p.x,maxf(p.y,.045),.27))
	walker.velocity = walker.velocity.rotated(Vector3.UP,turn)
	town.look_yaw = wrapf(town.look_yaw+turn,-PI,PI)
	walker.rotation.y = town.look_yaw
	walker.reset_physics_interpolation()
	town.room = room if inside else null
	town.room_id = id if inside else ""
	town.indoor = inside
	hud.visible = inside
	if town.backpack: town.backpack.launcher.visible = not inside and town.backpack._available()
	var net := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	if net:
		net.cross_public_room(town,space if inside else null,id)
		if inside and id=="museum" and OS.has_feature("web"): net.space_room_arrival()
	town._update_walking_camera(0.,true)
	town.camera.reset_physics_interpolation()
