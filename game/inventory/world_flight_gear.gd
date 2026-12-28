extends Node
## Personal jetpack movement uses the normal walker and swept world collisions.
const BAG := preload("res://game/inventory/backpack.gd")
const ART := preload("res://game/jetpack/academy_art.gd")
const CRASH := preload("res://game/jetpack/impact_ragdoll.gd")
const AIR := preload("res://game/jetpack/air_legs.gd")
const MAX_Y := 87.0
var host: Node3D
var walker: CharacterBody3D
var has_glider := false
var has_jetpack := false
var flying := false
var falling := false
var fuel := 1.0
var own_pack: Node3D
var _last_avatar: Node3D
var _air := AIR.new()
var _crash := CRASH.new()
var _crash_left := 0.0
var _need_release := true
var _mouse_boost := false
var _hint: Label
var _hint_left := 0.0
var _heading := 0.0
var _view_heading := 0.0
var _drive_heading := 0.0
var _flight_blend := 0.0
var _flight_start_arm := Vector3.ZERO
var _flight_start_basis := Basis.IDENTITY
var _steering := false

func setup(world: Node3D, hud: CanvasLayer) -> void:
	host = world
	walker = world.player
	var account := get_node_or_null("/root/WillowbrookBrowserSession") if OS.has_feature("web") else null
	if account != null and account.has_signal("flight_gear_changed"):
		account.flight_gear_changed.connect(_refresh_access)
	_refresh_access()
	walker.flight_step = vertical_step
	walker.flight_horizontal = horizontal_step
	walker.flight_contact = contact
	host.jump_button.button_down.connect(func(): _mouse_boost = enabled() and not host._world_input_blocked())
	host.jump_button.button_up.connect(func(): _mouse_boost = false)
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color",Color("#19323a"))
	_hint.add_theme_constant_override("outline_size",7)
	hud.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = 91
	_hint.hide()

func _refresh_access() -> void:
	var account := get_node_or_null("/root/WillowbrookBrowserSession") if OS.has_feature("web") else null
	if account != null and account.has_method("flight_shop_available") and account.flight_shop_available():
		# Checkout already required the licenses. A reload or new browser may
		# lack the local school records, but the purchase belongs to the account.
		var owned: Array = account.saved_flight_gear()
		has_glider = "hang_glider" in owned
		has_jetpack = "jetpack" in owned
	else:
		has_glider = BAG.licensed(get_tree(),"hang_glider")
		has_jetpack = BAG.licensed(get_tree(),"jetpack")

func enabled() -> bool:
	return has_jetpack and not host.indoor and host.current_zone_id() != "airfield" and host.backpack != null and host.backpack.equipped() == "jetpack"

func network_pose() -> Dictionary:
	if not enabled() or not is_instance_valid(own_pack) or not own_pack.visible:
		return {}
	var state := "worn"
	if flying:
		state = "boost" if own_pack.get_node("ExhaustL").visible else "coast"
	return {"jetpack":state, "position":walker.global_position,
		"yaw":_heading if flying else walker.rotation.y,
		"moving":flying or Vector2(walker.velocity.x,walker.velocity.z).length_squared() > .0225,
		"grounded":not flying and walker.is_on_floor()}

func notice(copy: String) -> void:
	_hint.text = copy
	_hint.show()
	_hint_left = 2.8

func reset_controls() -> void:
	_need_release = true
	_mouse_boost = false

func _process(delta: float) -> void:
	var equipped := enabled()
	if host.current_zone_id()!="airfield": host.jump_button.text = "Boost" if equipped else "Jump"
	if equipped and _last_avatar != host.arena_avatar:
		_last_avatar = host.arena_avatar
		own_pack = ART.worn_pack(_last_avatar)
		_air.bind(_last_avatar)
		_crash.bind(_last_avatar)
	if is_instance_valid(own_pack):
		own_pack.visible = equipped and not host.room_seated and (host.vehicles == null or not host.vehicles.is_driving())
	if _crash_left > 0.0:
		_crash_left = maxf(_crash_left-delta,0.0)
		_crash.step(delta)
		if _crash_left <= 0.0:
			_crash.reset()
			falling = false
			if not host.zone_modal: walker.movement_locked = false
	if flying and _hint_left <= 0.0:
		_hint.text = "Jetpack  %d%%     %s" % [roundi(fuel*100.0),"Pulse boost to brake!" if walker.velocity.y < -4.9 else "Hold Jump to boost"]
		_hint.show()
	elif _hint_left > 0.0:
		_hint_left = maxf(0.0,_hint_left-delta)
	elif not flying:
		_hint.hide()

func recover_from_water() -> void:
	_restore_walk_heading()
	flying = false
	falling = false
	_crash_left = 0.0
	_crash.reset()
	_air.reset()
	reset_controls()
	if is_instance_valid(own_pack):
		for id in ["ExhaustL","ExhaustR"]: own_pack.get_node(id).hide()
	if not host.zone_modal: walker.movement_locked = false
	notice("Splash! Back on shore.")

func horizontal_step(input: Vector2, normal: Vector3) -> Vector3:
	if not flying: return normal
	if input.length_squared() < .012:
		_steering = false
		return Vector3.ZERO
	if not _steering:
		_steering = true
		_drive_heading = _view_heading
	return Vector3(input.x,0,input.y).rotated(Vector3.UP,_drive_heading)*8.25

func animate(delta: float) -> void:
	if flying and is_instance_valid(_last_avatar):
		var planar := walker.velocity.slide(Vector3.UP)
		if planar.length_squared() > .12:
			var direction := atan2(-planar.x,-planar.z)
			_heading = lerp_angle(_heading,direction,1.0-exp(-7.0*delta))
		_last_avatar.global_rotation.y = _heading+PI
		_air.step(delta,_last_avatar.global_basis.orthonormalized().inverse()*walker.velocity)

func flight_camera(camera: Camera3D, delta: float) -> bool:
	if not flying: return false
	var dt := maxf(delta,0.0)
	_flight_blend = minf(1.0,_flight_blend+dt/.52)
	_view_heading = rotate_toward(_view_heading,_heading,deg_to_rad(93.0)*dt)
	var frame := Basis(Vector3.UP,_view_heading)
	var pivot := walker.global_position+Vector3.UP*1.17
	# Ease the boom from its on-foot offset, not the world position. The
	# pivot moves with the pilot at once so it can't lag and spring forward.
	var progress := smoothstep(0.0,1.0,_flight_blend)
	var arm := _flight_start_arm.lerp(frame*Vector3(0,1.05,4.25),progress)
	var clear: float = host._camera_clear_distance(pivot,arm)
	var point := pivot+arm.normalized()*clear
	var focus := pivot-frame.z*.36
	if point.distance_squared_to(focus) > .005:
		var orientation := Transform3D(Basis.IDENTITY,point).looking_at(focus).basis
		camera.global_transform = Transform3D(_flight_start_basis.slerp(orientation,progress),point)
	camera.near = .06
	host.arena_avatar.visible = clear > .8
	return true

func _restore_walk_heading() -> void:
	if not flying: return
	host.look_yaw = _view_heading
	host.look_pitch = 0.0
	walker.rotation.y = _view_heading
	if is_instance_valid(_last_avatar): _last_avatar.rotation.y = PI

func vertical_step(delta: float, normal: float) -> float:
	if not enabled(): return normal
	var allowed: bool = host._can_use_world_controls() and not host._world_input_blocked() and not host._gamepad_blurred and not falling and (host.vehicles == null or not host.vehicles.is_driving())
	var held: bool = Input.is_physical_key_pressed(KEY_SPACE) or host._gamepad.jump_held() or host._touches.jump_held or _mouse_boost
	if not held: _need_release = false
	var burn := held and allowed and not _need_release and fuel > 0.0
	if not flying and burn and walker.is_on_floor():
		flying = true
		_heading = host.look_yaw
		_view_heading = _heading
		_drive_heading = _heading
		_steering = false
		_flight_blend = 0.0
		_flight_start_arm = host.camera.global_position-(walker.global_position+Vector3.UP*1.17)
		_flight_start_basis = host.camera.global_basis.orthonormalized()
		_air.reset()
	if is_instance_valid(own_pack):
		for id in ["ExhaustL","ExhaustR"]: own_pack.get_node(id).visible = flying and burn
	if not flying:
		if walker.is_on_floor() and not falling: fuel = minf(1.0,fuel+delta*.65)
		return normal
	if burn: fuel = maxf(0.0,fuel-delta/19.0)
	var speed := clampf(walker.velocity.y+(12.5 if burn else -9.8)*delta,-9.5,6.25)
	return minf(speed,maxf(0.0,(MAX_Y-walker.global_position.y)/delta))

func contact(impact_velocity: float) -> void:
	if not flying or not walker.is_on_floor() or impact_velocity > 0.0: return
	_restore_walk_heading()
	flying = false
	_air.reset()
	_need_release = true
	if impact_velocity >= -4.9:
		notice("Nice landing!")
		return
	notice("Hard landing! Pulse boost to slow down before touchdown.")
	falling = true
	walker.movement_locked = true
	_crash_left = 1.15
	_crash.begin(walker.global_position.y,Vector3.FORWARD.rotated(Vector3.UP,walker.global_rotation.y),Vector3.UP*impact_velocity)
