extends "res://game/map.gd"
## Firefly Woods uses the same walking, camera, jump and interact paths as Town.
const TRAIL := preload("res://game/firefly/trail.gd")
const REPAIR := preload("res://game/firefly/repair.gd")
const BADGE := preload("res://game/firefly/trail_badge.gd")
const ZIPLINE := preload("res://game/firefly/zipline.gd")
const SOUND := preload("res://game/firefly/soundscape.gd")
const CLUES := ["the tents","behind the waterfall","the pink willow","the treehouse deck"]
const FOREST := preload("res://game/firefly/forest.gd")
@onready var forest: FOREST = $Forest
var camp := preload("res://game/firefly/camping.gd").new()
const HUNT := preload("res://game/firefly/bugs/hunt.gd")
var bugs: HUNT
var badge := BADGE.new()
var sound: SOUND
var _synced := false
var _slots := [0,0,0,0]
var _held := -1
var _session: Node
var _save_failed := false
var _parts: Array[Node3D] = []
var _fitted: Array[Node3D] = []
var _trolley: ZIPLINE
var _time := 0.
var _festival := 0.
var _riding := false
var _hint := -1
var _wish_cooldown := 0.
var _bounced := false
var _shadow: MeshInstance3D
var _framing := false


# When streamed the Town map continues to own input, physics and replication.
# All activity coordinates remain relative to this rotated forest.
var town_host: Node3D
var stream_hud: CanvasLayer
var guide: Control
var _latest_bugs := {}
var _latest_camp := {}
const VALLEY := preload("res://game/firefly/valley_layout.gd")


func _ready() -> void:
	if town_host == null:
		bugs = HUNT.new()
		super._ready()
		return
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)
	player = town_host.player
	camera = town_host.camera
	camera_thumbstick = town_host.camera_thumbstick
	profile = town_host.profile
	arena_avatar = town_host.arena_avatar
	arena_animation = town_host.arena_animation
	_session = get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	camp.net = _session
	stream_hud = CanvasLayer.new()
	stream_hud.name = "WorldHUD"
	add_child(stream_hud)
	stream_hud.hide()
	_build_zone_overlay(stream_hud)
	_build_zone_buttons(stream_hud)


func build_guide() -> void:
	guide=preload("res://game/firefly/valley_map.gd").new()
	guide.setup(self,stream_hud)
	var width := get_viewport().get_visible_rect().size.x
	_fit_zone_hud(width,clampf(width/1280.,.66,1.2))


func finish_stream() -> void:
	bugs = HUNT.new()
	_setup_hunt(stream_hud)
	bugs.pack.separate_launcher=false
	if guide: stream_hud.move_child(guide,-1)
	if not _latest_bugs.is_empty():
		bugs.sync(_latest_bugs.data,_latest_bugs.id)
		_latest_bugs.clear()
	var width := get_viewport().get_visible_rect().size.x
	_fit_zone_hud(width,clampf(width/1280.,.66,1.2))
	if not town_host.crossing.inside: stream_hud.process_mode = Node.PROCESS_MODE_DISABLED


func local_walker() -> Vector3:
	return to_local(player.global_position)


func _exit_tree() -> void:
	if town_host == null:
		super._exit_tree()
	elif not camp.view.get_parent():
		# Cancelled before camp.setup attached these nodes to the forest.
		camp.view.free()
		camp.tracks.free()


func leave_stream() -> void:
	_show_paddle(arena_avatar,false)
	player.world_walk_scale = 1.
	var rig := arena_avatar.get_node_or_null("TrailWalker/Skeleton3D")
	if rig and rig.has_node("BugNet"):
		# The skeleton modifier and its visible prop are siblings. Town
		# keeps this avatar, so removing just the modifier leaks a net per trip.
		var modifier := rig.get_node("BugNet")
		if is_instance_valid(modifier.prop): modifier.prop.queue_free()
		modifier.queue_free()
		arena_avatar.get_node("TrailWalker").rotation.y = 0.
	if bugs: bugs.out = false
	_latest_bugs.clear()
	_latest_camp.clear()
	if forest.crackle: forest.crackle.volume_db = -64
	if OS.has_feature("web"):
		_synced = false
		_held = -1


func stream_tick(delta: float) -> void:
	arena_avatar = town_host.arena_avatar
	arena_animation = town_host.arena_animation
	first_person = town_host.first_person
	if not _riding:
		look_yaw = town_host.look_yaw-global_rotation.y
		look_pitch = town_host.look_pitch
	_tick_zone(delta)
	town_host.look_yaw = look_yaw+global_rotation.y
	town_host.look_pitch = look_pitch


func current_zone_id() -> String:
	return "woods"


func _build_town(env: Environment, sun: DirectionalLight3D) -> void:
	playground = null
	$Forest.grow(env,sun)


func _setup_zone_player() -> void:
	player.world_bounds = $Forest.BOUNDS
	player.global_position = $Spawn.global_position
	if get_tree().has_meta("river_return"):
		get_tree().remove_meta("river_return")
		player.position = Vector3(13,.09,8.1)
		look_yaw = PI
		player.global_rotation.y = look_yaw+global_rotation.y
	look_pitch = -.075


func _build_zone_overlay(hud: CanvasLayer) -> void:
	badge.name = "TrailBadge"
	hud.add_child(badge)


func _build_zone_buttons(hud: CanvasLayer) -> void:
	camp.build(hud,town_host!=null)


func set_zone_modal(open: bool) -> void:
	if town_host != null:
		town_host.set_zone_modal(open)
		zone_modal = open
	else:
		super.set_zone_modal(open)


func _input(event: InputEvent) -> void:
	if bugs.pack.input(event) or (not bugs.room and camp.input(event)):
		get_viewport().set_input_as_handled()
		return
	super._input(event)


func _world_primary_action() -> bool:
	if not bugs or bugs.room: return false
	if bugs.out and camp.pose()=="":
		bugs.sweep()
		return true
	return camp.primary()


func sync_bugs(data: Dictionary, id: int) -> void:
	if bugs: bugs.sync(data,id)
	else: _latest_bugs = {"data":data,"id":id}


func woods_yaw() -> float:
	return bugs.angle if bugs and bugs.out and not bugs.room else player.global_rotation.y-global_rotation.y


func pose_camper(id: int, peer: Dictionary) -> bool:
	var resting := camp.host!=null and camp.view.remote(peer,camp.rows.get(id,[]))
	if bugs: bugs.peer(id,peer,resting,get_process_delta_time())
	return resting


func sync_camp(data: Dictionary, id: int) -> void:
	if camp.host: camp.sync(data,id)
	else: _latest_camp = {"data":data,"id":id}


func camp_notice(text: String) -> void:
	badge.say(text)


func _fit_zone_hud(physical_width: float, s: float) -> void:
	badge.fit(physical_width,s)
	if guide:
		guide.fit(s)
		if physical_width>775 and OS.has_feature("web"):
			# The browser's quest buttons occupy the upper left. Keep the
			# compass just left of Multiplayer without moving the toast.
			var right_x := get_viewport().get_visible_rect().size.x - (224+176)*s
			badge.toast.position.x-=(right_x-badge.position.x)/s
			badge.position.x=right_x
	if physical_width<960:
		# Keep toast text clear of both the Woods controls and the two-line clue.
		badge.toast.position.y=164 if physical_width<=775 else 115
	camp.fit(physical_width,s)
	if bugs: bugs.pack.fit(physical_width,s)


func _bind_world_session(session: Node) -> void:
	_session = session
	camp.net = session
	super._bind_world_session(session)


func _setup_zone(_hud: CanvasLayer) -> void:
	_setup_audio()
	_setup_landmarks()
	_setup_camp()
	_setup_hunt(_hud)


func _setup_audio() -> void:
	sound = SOUND.new()
	add_child(sound)
	if town_host != null: sound.brook.stop()


func _setup_landmarks() -> void:
	if town_host == null: camera.far = 105
	if town_host == null: preload("res://game/rapids/reserve.gd").launch($Forest)
	var scenery: FOREST = $Forest
	for i in 4:
		var marker: Marker3D = $Pieces.get_child(i)
		if town_host!=null: marker.position=REPAIR.target(i,true)
		var part := scenery.piece("Paddle",Vector3.UP*1.08,marker)
		part.position.x = 1.01 if i==3 else 0.
		part.rotation.x = PI*.5
		part.rotation.z = -.33
		var star := scenery.piece("Star",Vector3(part.position.x,2.12,0),marker)
		star.scale = Vector3.ONE*.84
		marker.hide()
		_parts.append(marker)
		var a := i*PI*.5
		var mounted := scenery.piece("Paddle",Vector3(cos(a),sin(a),0)*2.09,$Forest/Mill/Wheel)
		mounted.rotation.z = a
		mounted.hide()
		_fitted.append(mounted)
	if not OS.has_feature("web"):
		sync_wheel(REPAIR.local_slots(profile.woods_paddles(),-1),1)
	_shadow = MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.height = .009
	disk.top_radius = .48
	disk.bottom_radius = .48
	disk.radial_segments = 14
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("16122f73")
	disk.material = mat
	_shadow.mesh = disk
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


func _setup_camp() -> void:
	camp.setup(self)
	if not _latest_camp.is_empty():
		camp.sync(_latest_camp.data,_latest_camp.id)
		_latest_camp.clear()


func _setup_hunt(_hud: CanvasLayer) -> void:
	add_child(bugs)
	bugs.setup(self,_hud)


func _pack_depth(model: Node3D) -> float:
	# Wardrobe slot 3 defaults to the chosen character's own bag.
	var book: Dictionary = AVATAR_CATALOG.WARDROBE.BOOK.data
	var style: String = model.get_meta("style","-----")
	var bag := style[3]
	if bag=="-":
		var index: int = book.names.find(model.get_meta("player_look"))
		bag = book.defaults[index][3]
	match bag:
		"0": return .086 # Jacket only
		"4","5": return .20 # Raised rocket or ladybug
		_: return .176


func _show_paddle(model: Node3D, carrying: bool) -> void:
	# A visual attachment only. The wheel is the single source of ownership.
	var anchor := model.get_node_or_null("TrailWalker/Skeleton3D/Paddle")
	if anchor:
		anchor.visible = carrying
	elif carrying:
		var rig := model.get_node_or_null("TrailWalker/Skeleton3D")
		if not rig: return
		var strap := BoneAttachment3D.new()
		strap.name = "Paddle"
		strap.bone_name = "torso"
		rig.add_child(strap)
		var pack := forest.piece("PackedPaddle",Vector3(0,.077,-_pack_depth(model)),strap)
		pack.basis = Basis(Vector3.UP,PI)*Basis(Vector3.FORWARD,1.06)*Basis(Vector3.RIGHT,PI*.5)
		pack.scale = Vector3.ONE*.215


func _mount(model: Node3D, animator: AnimationPlayer) -> ZIPLINE:
	var trolley := ZIPLINE.new()
	var start: Vector3 = $Forest/Treehouse/Zipline.global_position
	var end: Vector3 = $Forest/Landing.global_position
	trolley.mount(model,animator,forest.meshes["Trolley"],end,start.distance_to(end))
	return trolley


func carrying_paddle() -> bool:
	return _held>=0


func draw_woods_peer(peer: Dictionary, carrying: bool) -> void:
	_show_paddle(peer.model,carrying)
	# Interpolated positions stay on the straight cable. Exclude the deck
	# and landing so standing by a post never leaves a friend hanging.
	var start: Vector3 = $Forest/Treehouse/Zipline.global_position
	var end: Vector3 = $Forest/Landing.global_position
	var at: Vector3 = peer.node.global_position
	var progress := (at-start).dot(end-start)/start.distance_squared_to(end)
	var riding := progress>.025 and progress<.975 and at.distance_to(start.lerp(end,progress))<.08
	var trolley: ZIPLINE = peer.node.get_node_or_null("Trolley")
	if riding and not trolley:
		_mount(peer.model,peer.animation)
	elif not riding and trolley:
		trolley.release()


func _close(at: Vector3, radius := 2.5) -> bool:
	return local_walker().distance_squared_to(at)<=radius*radius


func _town_extra_prompt() -> String:
	if _riding or not bugs or not camp.host: return ""
	if camp.pose()!="": return camp.prompt()
	var hunt := bugs.prompt()
	if bugs.room or not hunt.is_empty(): return hunt
	if town_host!=null and forest.get("village"):
		var action: String = forest.village.prompt(local_walker())
		if not action.is_empty(): return action
	if town_host==null and _close(Vector3(13,0,4.8),2.55): return "Wildwater Rapids"
	if town_host == null and _close($Forest/TownGate.position,3.15): return "Back to Town"
	if _synced and _close(REPAIR.target(4,town_host!=null),2.7):
		if _held>=0: return "Fit paddle"
		if _slots.count(-1)==4: return "Lantern show" if _wish_cooldown<=0 else ""
		return "Find a paddle"
	if _synced and _held<0:
		for i in 4:
			if _slots[i]==0 and _close(_parts[i].position): return "Take paddle"
	if _close(to_local($Forest/Treehouse/Ladder.global_position),2.45): return "Climb ladder"
	if _close(to_local($Forest/Treehouse/Zipline.global_position),2.55): return "Ride zipline"
	if _close($Forest/WishingTree.position,5.4) and _wish_cooldown<=0: return "Make a wish"
	if _close($Forest/Camp.position+Vector3(0,0,2),3.7): return "Campfire song"
	for cap in forest.springs:
		if _close(cap,2.23): return "Bounce"
	if camp.seek_index()>=0 or camp.answer_index()>=0: return camp.prompt()
	for fox in forest.foxes:
		if _close(fox.position,2.27): return "Pet Maple" if fox==forest.foxes[0] else "Pet fox"
	return camp.prompt()


func _town_extra_interact() -> bool:
	var prompt := _town_extra_prompt()
	if prompt.is_empty(): return false
	if bugs.interact(prompt): return true
	if camp.interact(prompt): return true
	if town_host!=null and forest.get("village") and forest.village.interact(prompt): return true
	match prompt:
		"Wildwater Rapids" when town_host==null: _change_zone("res://game/rapids/lodge.tscn")
		"Back to Town":
			var tree := get_tree()
			tree.set_meta("town_room_return",{"at":Vector3(75,.08,-12),"yaw":PI*.5})
			_change_zone(TOWN)
			if not changing: tree.remove_meta("town_room_return")
		"Take paddle", "Fit paddle":
			if not player.is_on_floor(): return true
			if _held>=0:
				_use(4)
			else:
				for i in 4:
					if _slots[i]==0 and _close(_parts[i].position):
						_use(i)
						break
		"Find a paddle":
			for i in 4:
				_hint = (_hint+1)%4
				if _slots[_hint]==0:
					badge.say("Look near %s."%CLUES[_hint] if _hint!=1 else "Walk through the waterfall!")
					return true
		"Climb ladder":
			_ride($Forest/Treehouse.to_global(Vector3(-1.1,4.07,2.95)),true)
		"Ride zipline":
			_ride($Forest/Landing.global_position,false)
		"Bounce":
			_bounce()
		"Pet fox","Pet Maple":
			for fox in forest.foxes:
				if not _close(fox.position,2.27): continue
				if fox==forest.foxes[0]:
					camp.act("pet")
					break
				var hop := fox.create_tween()
				hop.tween_property(fox,"position:y",.58,.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				hop.tween_property(fox,"position:y",0.,.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				sound.play([14,19])
				_lanterns(fox.position,3)
				break
		"Campfire song":
			camp.act("song")
		"Make a wish","Lantern show":
			_wish_cooldown = 2.7
			_lanterns(local_walker(),11)
			sound.play([7,9,12,14,19])
	return true


func _use(index: int) -> void:
	if not _synced or index<0 or index>REPAIR.MILL or not _close(REPAIR.target(index,town_host!=null),3.25): return
	if OS.has_feature("web"):
		_save_failed = false
		_session.woods_action(index)
		return
	if index==REPAIR.MILL:
		if _held<0: return
		if not profile.fit_woods_paddle(_held):
			badge.say("Couldn't save. Try fitting the paddle again.")
			return
		sync_wheel(REPAIR.local_slots(profile.woods_paddles(),-1),1)
	elif _held<0 and _slots[index]==0:
		sync_wheel(REPAIR.local_slots(profile.woods_paddles(),index),1)


func sync_wheel(slots: Array, id: int, failed := false) -> void:
	if failed and not _save_failed:
		badge.say("Couldn't save. Try fitting the paddle again.")
	_save_failed = failed
	# find/count distinguish float from int, including JSON-decoded IDs.
	var owners: Array[int] = []
	owners.assign(slots)
	var held := owners.find(id)
	if _synced and _slots==owners and _held==held: return
	var restoring := not _synced
	_synced = true
	var before := _slots.count(-1)
	_slots = owners
	for i in 4:
		_parts[i].visible = _slots[i]==0
		_fitted[i].visible = _slots[i]==-1
	var pickup := held>=0 and _held!=held
	_held = held
	var count := _slots.count(-1)
	if restoring:
		if count==4:
			_festival = 1.
			badge.say("Your wheel is turning!\nVisit the mill for a lantern show.",5)
		elif count>0:
			badge.say("Welcome back! You've fitted %d of 4 paddles."%count,5)
		else:
			badge.say("Find your four paddles.\nBring them back to the waterwheel!",6)
		return
	if pickup:
		sound.play([4,7,12])
		badge.say("Paddle found! Follow the compass to the mill.")
	if count==4 and before<4:
		_framing = not first_person and _close(REPAIR.target(4,town_host!=null),3.) and absf(look_yaw)<.52
		sound.play([0,4,7,12,9,14,16,19,16,14,12],.18)
		badge.say("Paddle hunt complete!\nLook up above the mill.",5)
		_lanterns($Forest/Mill.position,22)
	elif count>before:
		sound.play([0,4,7+count])
		badge.say("%d of 4 paddles fitted"%count)


func _lanterns(origin: Vector3, count: int) -> void:
	var holder := get_node_or_null("Lanterns")
	if not holder:
		holder = Node3D.new()
		holder.name = "Lanterns"
		add_child(holder)
	for i in mini(count,30-holder.get_child_count()):
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var at := origin+dir*(1.2+i%4*.7)+Vector3.UP*.76
		var lamp := forest.piece("Wish",at,holder)
		lamp.scale = Vector3.ONE*.001
		var rise := lamp.create_tween()
		rise.tween_interval(i*.11)
		rise.tween_property(lamp,"scale",Vector3.ONE*.8,.6)
		rise.tween_property(lamp,"position",at+dir*5+Vector3.UP*16,6.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		rise.parallel().tween_property(lamp,"scale",Vector3.ONE*.001,1.3).set_delay(5)
		rise.tween_callback(lamp.queue_free)


func _zone_jump_active() -> bool:
	return camp.pose()=="" and super._zone_jump_active()


func _request_world_jump() -> void:
	if camp.pose()!="":
		camp.act("stand")
	else:
		super._request_world_jump()


func _zone_local_actions_paused() -> bool:
	return _riding


func _ride(end: Vector3, climb: bool) -> void:
	_riding = true
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.active = false
	var start: Vector3 = $Forest/Treehouse/Zipline.global_position
	look_yaw = 0. if climb else atan2(start.x-end.x,start.z-end.z)-global_rotation.y
	look_pitch = -.1 if climb else -.19
	player.global_rotation.y = look_yaw+global_rotation.y
	sound.play([0,4,7,12] if climb else [19,16,14,12,9,7,4,0],.19)
	var ride := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if climb:
		ride.tween_property(player,"position",$Forest/Treehouse/Ladder.global_position+Vector3.UP*4.28,1.08)
		ride.tween_property(player,"position",end,.38)
	else:
		# Approach from anywhere in the interaction radius, then roll along the wire.
		ride.tween_property(player,"position",start,.19)
		ride.tween_callback(func(): _trolley = _mount(arena_avatar,arena_animation))
		ride.tween_property(player,"position",end,2.32).set_trans(Tween.TRANS_SINE)
	ride.tween_callback(func():
		if _trolley:
			_trolley.release()
			_trolley = null
		player.set_physics_process(true)
		_riding = false
		if climb:
			look_yaw = PI*.51
			player.global_rotation.y = look_yaw+global_rotation.y
			look_pitch = -.19
			if town_host != null:
				town_host.look_yaw = look_yaw+global_rotation.y
				town_host.look_pitch = look_pitch
	)


func _bounce() -> void:
	if not player.is_on_floor() or _bounced: return
	_bounced = true
	player.velocity.y = 15.5
	player.move_and_slide()
	sound.play([2,9,14],.082)


func _turn_arena_view(relative: Vector2, sensitivity: float) -> void:
	_framing = false
	super._turn_arena_view(relative,sensitivity)


func _tick_zone(delta: float) -> void:
	_time += delta
	if town_host == null: sound.brook.volume_db = lerpf(-9,-19,smoothstep(0,15,absf(local_walker().z)))
	_wish_cooldown -= delta
	if not _riding and player.is_on_floor(): _bounced = false
	if OS.has_feature("web") and _synced and not _session.admitted:
		_synced = false
		_held = -1
		_save_failed = false
	if player.position.y < -3:
		player.global_position = $Spawn.global_position
		player.velocity = Vector3.ZERO
	var count := _slots.count(-1)
	var complete := count==4
	_festival = move_toward(_festival,1. if complete else 0.,delta*.47)
	if complete: $Forest/Mill/Wheel.rotate_z(-.62*delta)
	if _framing:
		if player.active or first_person or not complete or _festival>=1:
			_framing = false
		else:
			look_pitch = lerpf(look_pitch,.33,1-exp(-2.4*delta))
	for i in 4:
		var model: Node3D = _parts[i].get_child(0)
		model.position.y = 1.08+.14*sin(_time*2.7+i)
		model.rotation.y = _time*1.7
		var star: Node3D = _parts[i].get_child(1)
		star.position.y = model.position.y+1.08
		star.rotation.y = look_yaw
	_show_paddle(arena_avatar,_held>=0)
	_shadow.visible = player.is_on_floor() and not _riding and player.position.y>-.2
	_shadow.position = local_walker()+Vector3.UP*.028
	var goal: Vector3 = $Forest/TownGate.position if complete else REPAIR.target(4,town_host!=null)
	var local := (goal-local_walker()).rotated(Vector3.UP,-look_yaw)
	if guide:
		guide.guide()
		badge.destination=guide.POINTS[guide.selected][0] if guide.selected>=0 and _held<0 else ""
	badge.point(count,_held>=0,guide.heading if badge.destination!="" else Vector2(local.x,local.z).normalized())
	forest.animate(delta,local_walker(),_festival)
	if camp.host: camp.tick(delta)
	if bugs: bugs.tick(delta)
