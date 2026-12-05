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

func setup(world: Node3D, hud: CanvasLayer) -> void:
	host = world
	walker = world.player
	has_glider = BAG.licensed(get_tree(),"hang_glider")
	has_jetpack = BAG.licensed(get_tree(),"jetpack")
	walker.flight_step = vertical_step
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

func enabled() -> bool:
	return has_jetpack and host.backpack != null and host.backpack.equipped() == "jetpack"

func notice(copy: String) -> void:
	_hint.text = copy
	_hint.show()
	_hint_left = 2.8

func reset_controls() -> void:
	_need_release = true
	_mouse_boost = false

func _process(delta: float) -> void:
	var equipped := enabled()
	host.jump_button.text = "Boost" if equipped else "Jump"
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

func animate(delta: float) -> void:
	if flying and is_instance_valid(_last_avatar):
		_air.step(delta,_last_avatar.global_basis.orthonormalized().inverse()*walker.velocity)

func vertical_step(delta: float, normal: float) -> float:
	if not enabled(): return normal
	var allowed: bool = host._can_use_world_controls() and not host._world_input_blocked() and not host._gamepad_blurred and not falling and (host.vehicles == null or not host.vehicles.is_driving())
	var held: bool = Input.is_physical_key_pressed(KEY_SPACE) or host._gamepad.jump_held() or host._touches.jump_held or _mouse_boost
	if not held: _need_release = false
	var burn := held and allowed and not _need_release and fuel > 0.0
	if not flying and burn and walker.is_on_floor():
		flying = true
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
