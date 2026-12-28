extends "res://game/map.gd"
## The guest book and painted doors share the same list of open gardens.
const ART=preload("glasshouse.gd")
const PORTRAIT=preload("insect.gd")
const TRAIL=preload("res://game/firefly/trail.gd")
const RULES=preload("rules.gd")
const EXIT=Vector3(0,0,12.64)
const BOUNDS=Vector2(15,13)
const VACANT="Open gardens"
const NOTES=[0,4,7,9,12,16]
var hall := ART.new()
var badge := preload("res://game/firefly/trail_badge.gd").new()
var sound := preload("res://game/firefly/soundscape.gd").new()
var bugs := preload("hunt.gd").new()
var _session: Node
var _doors: Array[Vector3]=[]
var _signs: Array[Label3D]=[]
var _flowers: Array[Vector3]=[]
var _lights := {}
var _portraits := {}
var _crest_rev := -1
var _glow: Array[MeshInstance3D]=[]
var _played := 0
var _back := 0
var _width := 1024.
var _zoom := 1.


var host_town: Node3D


func _ready() -> void:
	if not host_town:
		super._ready()
		return
	player = host_town.player
	camera = host_town.camera
	profile = host_town.profile
	arena_avatar = host_town.arena_avatar
	_session = get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)


func _exit_tree() -> void:
	if not host_town: super._exit_tree()


func setup(_id: String, _town: Node3D, _walker: CharacterBody3D, hud: CanvasLayer) -> void:
	var light := DirectionalLight3D.new()
	_build_town(Environment.new(),light)
	light.free()
	_build_zone_overlay(hud)
	_setup_zone(hud)
	sound.brook.stop()
	var s: float = host_town._touch_layout_scale
	_fit_zone_hud(get_viewport().get_visible_rect().size.x/s,s)


func bounds() -> Vector2:
	return BOUNDS


func tick(dt: float) -> void:
	look_yaw = host_town.look_yaw
	look_pitch = host_town.look_pitch
	_tick_zone(dt)


func interaction_prompt() -> String:
	return _town_extra_prompt()


func interact() -> bool:
	return _town_extra_interact()


func set_zone_modal(open: bool) -> void:
	if host_town:
		zone_modal = open
		host_town.set_zone_modal(open)
	else: super.set_zone_modal(open)


func _world_input_blocked() -> bool:
	return host_town._world_input_blocked() if host_town else super._world_input_blocked()


func current_zone_id() -> String:
	return "museum"


func _guard(at: Vector3, radius: float, height: float) -> void:
	var obstacle := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius=radius
	shape.height=height
	var col := CollisionShape3D.new()
	col.shape=shape
	obstacle.add_child(col)
	obstacle.position=at+Vector3.UP*height*.5
	hall.add_child(obstacle)


func _build_town(env: Environment, sun: DirectionalLight3D) -> void:
	playground=null
	env.ambient_light_color=Color("fff1e3")
	env.ambient_light_energy=.63
	sun.light_energy=.44
	sun.shadow_enabled=false
	add_child(hall)
	hall.build(false)
	TRAIL.solid(hall,Vector3(0,-.14,0),Vector3(30,.36,26))
	for side in [-1,1]:
		TRAIL.solid(hall,Vector3(14.82*side,3.8,0),Vector3(.7,7.6,26))
		TRAIL.solid(hall,Vector3(0,3.8,12.82*side),Vector3(30,7.6,.7))
		_guard(Vector3(10.81*side,0,7.25),1.59,2.14)
		_guard(Vector3(11.75*side,0,-7.),1.59,2.14)
		_guard(Vector3(4.19*side,0,11.703),.83,1.54)
		for end in [-1,1]: _guard(Vector3(13.703*side,0,4.19*end),.83,1.54)
	_guard(Vector3.ZERO,3.61,1.52)
	for point in RULES.BOOK.data.museum.lobby: _doors.append(RULES.point(point))
	TRAIL.solid(hall,_doors[0]+Vector3.UP*.67,Vector3(1.86,1.34,1.36))
	ART.plaque(hall,Vector3(0,.909,5.06),"Guest book",1.66,0.,.0041)
	ART.plaque(hall,Vector3(0,3.152,12.238),"Town",2.95,PI)
	for i in range(1,_doors.size()):
		var yaw := _direction(i)
		var at := _doors[i]+Vector3.UP*3.152+Vector3.BACK.rotated(Vector3.UP,yaw)*.402
		_signs.append(ART.plaque(hall,at,"My garden" if i==1 else VACANT,2.84,yaw))
	for i in NOTES.size():
		var t := TAU*i/NOTES.size()
		_flowers.append(Vector3(cos(t),0,sin(t))*6.562)
		var halo := MeshInstance3D.new()
		var trim := TorusMesh.new()
		trim.inner_radius=.512
		trim.outer_radius=.576
		trim.rings=24
		trim.ring_segments=5
		halo.mesh=trim
		var warm := StandardMaterial3D.new()
		warm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		warm.albedo_color=Color("fff5a0")
		halo.material_override=warm
		halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hall.add_child(halo)
		halo.position=_flowers[i]+Vector3.UP*.108
		halo.hide()
		_glow.append(halo)


func _direction(i: int) -> float:
	return 0. if i<4 else -signf(_doors[i].x)*PI*.5


func _setup_zone_player() -> void:
	player.world_bounds=BOUNDS
	player.position=Vector3(-1.05,.09,8.64)
	look_yaw=0.
	player.rotation.y=0.
	look_pitch=.081


func _build_zone_overlay(hud: CanvasLayer) -> void:
	hud.add_child(badge)


func _bind_world_session(session: Node) -> void:
	_session=session
	super._bind_world_session(session)
	if OS.has_feature("web"): session.space_room_arrival()


func _setup_zone(hud: CanvasLayer) -> void:
	add_child(sound)
	add_child(bugs)
	bugs.setup_lobby(self,hud)
	bugs.pack.fit(_width,_zoom)
	if not host_town: camera.far=95.


func _fit_zone_hud(width: float,s: float) -> void:
	_width=width
	_zoom=s
	badge.fit(width,s)
	bugs.pack.fit(width,s)


func _input(event: InputEvent) -> void:
	if bugs.pack.input(event):
		get_viewport().set_input_as_handled()
		return
	super._input(event)


func sync_bugs(data: Dictionary, id: int) -> void:
	var prior := bool(bugs.room)
	bugs.sync(data,id)
	if host_town and prior != bool(bugs.room):
		host_town.look_yaw = look_yaw
		host_town.look_pitch = look_pitch
	if bugs.room: return
	for i in _signs.size():
		var title := "My garden" if i==0 else VACANT
		var rank := bugs.garden_rank if i==0 else 0
		if i>0:
			var door: Dictionary=bugs.doors[i-1] if i<=bugs.doors.size() else {}
			title=door.get("name",VACANT)
			rank=int(door.get("rank",0))
			_portrait(i,door.get("portrait"))
		if rank: title="#%d  %s"%[rank,title]
		if _signs[i].text!=title: ART.fit(_signs[i],title,2.84)


# The lobby receives just the colors and kind of each chosen portrait.
# Show a moving copy on a round enamel backing. The resident stays at home.
func _portrait(i: int, item: Variant) -> void:
	if _portraits.has(i):
		var previous: PORTRAIT=_portraits[i]
		if item and item.kind==previous.kind and item.seed==previous.data.seed: return
		previous.get_parent().queue_free()
		_portraits.erase(i)
	if item==null: return
	var frame := Node3D.new()
	hall.add_child(frame)
	frame.rotation.y=_direction(i+1)
	frame.position=_signs[i].position+Vector3.UP*1.744+frame.basis.z*.112
	var backing := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.radial_segments=28
	disk.top_radius=.804
	disk.bottom_radius=.815
	disk.height=.065
	backing.mesh=disk
	backing.rotation.x=PI*.5
	var glaze := StandardMaterial3D.new()
	glaze.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glaze.albedo_color=Color("0e243c")
	backing.material_override=glaze
	frame.add_child(backing)
	var rim := MeshInstance3D.new()
	var gold := glaze.duplicate() as StandardMaterial3D
	gold.albedo_color=Color("ffca67")
	var ring := TorusMesh.new()
	ring.outer_radius=.853
	ring.inner_radius=.784
	ring.rings=36
	ring.ring_segments=6
	rim.mesh=ring
	rim.rotation.x=PI*.5
	rim.position.z=.025
	rim.material_override=gold
	frame.add_child(rim)
	var portrait := PORTRAIT.new()
	frame.add_child(portrait)
	portrait.form(item)
	portrait.scale=Vector3.ONE*(1.19 if item.kind>=3 else 1.42)
	portrait.position=Vector3(0,-.185,.455)
	portrait.rotation.x=.77
	_portraits[i]=portrait


func _portraits_tick(dt: float) -> void:
	if _crest_rev!=bugs.revision:
		_crest_rev=bugs.revision
		var choice: Variant=null
		for item in bugs.items:
			if item.home and (choice==null or item.get("portrait",false)): choice=item
		_portrait(0,choice)
	for i: int in _portraits:
		var star: PORTRAIT=_portraits[i]
		if not _close(_doors[i+1],13.): continue
		star.rotation.y=.46*sin(hall.time*1.47+i)
		star.animate(dt,0.,.21,true)


func _close(at: Vector3,radius := 2.5) -> bool:
	return player.position.distance_squared_to(at)<=radius*radius


func _near_desk() -> int:
	for i in _doors.size():
		if _close(_doors[i],2.64): return i
	return -1


func _town_extra_prompt() -> String:
	if bugs.room: return bugs.prompt()
	if not host_town and _close(EXIT): return "Back to Town"
	if not bugs.online: return ""
	var i := _near_desk()
	if i<0: return ""
	if i==1: return "My garden"
	if i>1 and i-2<bugs.doors.size(): return "Visit "+str(bugs.doors[i-2].name)
	return "Guest book"


func _town_extra_interact() -> bool:
	if bugs.room: return bugs.interact(bugs.prompt())
	if not host_town and _close(EXIT):
		get_tree().set_meta("town_room_return",{"at":ART.RETURN_AT,"yaw":PI})
		_change_zone(TOWN)
		return true
	var i := _near_desk()
	if i<0 or not bugs.online: return false
	_back=i
	if i==1: bugs.request("enter",{"owner":bugs.me})
	elif i>1 and i-2<bugs.doors.size(): bugs.request("enter",{"owner":bugs.doors[i-2].owner})
	else: bugs.pack.doors()
	return true


func leave_lobby() -> void:
	hall.hide()


func return_to_lobby() -> void:
	hall.show()
	player.world_bounds=BOUNDS
	var yaw := _direction(_back)
	player.position=_doors[_back]+Vector3.BACK.rotated(Vector3.UP,yaw)*2.08+Vector3.UP*.1
	look_yaw=yaw if _back==0 else yaw+PI
	player.rotation.y=look_yaw
	look_pitch=.05


func _bloom(i: int) -> void:
	var mini := hall.mobile.duplicate() as Node3D
	hall.add_child(mini)
	mini.position=_flowers[i]+Vector3.UP*.24
	mini.scale=Vector3.ONE*.18
	_lights[i]={"bug":mini,"age":0.}
	hall.flourish=1.
	_played|=1<<i
	if _played==(1<<NOTES.size())-1:
		_played=0
		sound.play([NOTES[i],4,7,12,16,19,24],.105)
	else: sound.play([NOTES[i],NOTES[i]+12],.09)


func _flowers_tick(dt: float) -> void:
	# A second camper can play the other side of the pool.
	var occupied := 0
	for i in _flowers.size():
		if _close(_flowers[i],.79): occupied|=1<<i
		if _session:
			for row in _session.rows.values():
				if to_local(row.position).distance_squared_to(_flowers[i])<.625: occupied|=1<<i
		if occupied&(1<<i) and not _lights.has(i): _bloom(i)
		_glow[i].visible=(_played&(1<<i))!=0 or _lights.has(i)
	for i: int in _lights.keys():
		var state: Dictionary=_lights[i]
		state.age+=dt
		var t := minf(state.age*.42,1.)
		if t>=1.:
			if is_instance_valid(state.bug): state.bug.queue_free()
			if (occupied&(1<<i))==0: _lights.erase(i)
			continue
		var mini: Node3D=state.bug
		var at := _flowers[i].rotated(Vector3.UP,t*1.84)
		mini.position=at.lerp(hall.mobile.position,smoothstep(.11,1.,t))+Vector3.UP*(.24+1.97*sin(PI*t))
		mini.rotation=Vector3(.14*sin(t*9.),1.84*t-TAU*i/6.,.34*sin(t*11.))
		mini.scale=Vector3.ONE*(.018+.27*sin(PI*pow(t,.69)))
		hall.flutter(mini,hall.time*14.,.95)


func _zone_jump_active() -> bool:
	return super._zone_jump_active() and player.world_walk_scale>0.


func _request_world_jump() -> void:
	if player.world_walk_scale>0.: super._request_world_jump()


func _update_camera(delta := 0.) -> void:
	super._update_camera(delta)
	focus_gallery()


func focus_gallery() -> void:
	if not bugs.gallery: return
	var visits := bugs.gallery.visits
	var blend := visits.focus
	if blend<=0.: return
	# Ease around the carrying shoulder without changing the walker's aim.
	var yaw := Basis(Vector3.UP,player.rotation.y)
	var placing: bool=visits.local.get("op")=="place"
	var near := Vector3(.084 if placing else .18,1.028,-.34)
	var pivot := player.global_position+yaw*Vector3(0,1.48,0).lerp(near,blend)
	var rest := camera.global_position-pivot
	var arm := yaw*Vector3(.976 if placing else .897,.35 if placing else .429,-.44 if placing else -.27)
	var path := rest.slerp(arm,blend)
	var allowed: float = host_town._camera_clear_distance(pivot,path) if host_town else _camera_clear_distance(pivot,path)
	var location := pivot+path.normalized()*minf(path.length(),maxf(.53,allowed))
	var rotation := camera.global_basis.slerp(Basis.looking_at(pivot-location),minf(1.,blend*2.))
	camera.global_transform=Transform3D(rotation,location)
	if blend>.32: arena_avatar.show()


# A crowd around the book or bell can put a dozen names on the same line.
# Let the nearer name win a collision. A small bias avoids flickering on ties.
func _visitor_names(tags: Array[Label3D]) -> void:
	var eye := camera.global_position
	tags.sort_custom(func(a,b):
		var da := eye.distance_squared_to(a.global_position) * (0.91 if a.visible else 1.)
		var db := eye.distance_squared_to(b.global_position) * (0.91 if b.visible else 1.)
		return da<db)
	var occupied: Array[Rect2]=[]
	for tag in tags:
		var at := tag.global_position
		if camera.is_position_behind(at):
			tag.hide()
			continue
		var center := camera.unproject_position(at)
		var scale := center.distance_to(camera.unproject_position(at+camera.global_basis.x))*tag.pixel_size
		var font := tag.font if tag.font else ThemeDB.fallback_font
		var size := (font.get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tag.font_size)+Vector2.ONE*tag.outline_size*2)*scale
		var box := Rect2(center-size*.5,size).grow(2.)
		tag.visible=not occupied.any(func(other: Rect2): return other.intersects(box))
		if tag.visible: occupied.append(box)


func _process(dt: float) -> void:
	if not host_town: super._process(dt)
	if not _session or _session.rows.is_empty(): return
	var tags: Array[Label3D]=[]
	for id in _session.rows:
		var model: Node3D=_session.visitor_model(id)
		if model:
			var tag := model.get_node_or_null("../VisitorName") as Label3D
			if tag: tags.append(tag)
	if tags.size()==1: tags[0].show()
	elif tags.size()>1: _visitor_names(tags)


func _tick_zone(dt: float) -> void:
	bugs.tick(dt)
	if bugs.room: return
	_flowers_tick(dt)
	_portraits_tick(dt)
	var heading := (_doors[0]-player.position).rotated(Vector3.UP,-look_yaw)
	badge.garden="Guest book"
	badge.point(-1,true,Vector2(heading.x,heading.z).normalized())
