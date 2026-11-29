extends Node
## Town adapter for the same movement and full-body presentation used in the park.
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const MOTION := preload("res://game/skatepark/skate_motion.gd")
const RIDER := preload("res://game/skatepark/skate_rider.gd")
const REWARD := preload("res://game/skatepark/board/board_claim_celebration.gd")
const PERMIT := preload("res://game/skatepark/board/town_skate_permit.tscn")
const METER := preload("res://game/skatepark/skate_grind_meter.gd")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")
const TRICK_KEYS := {KEY_Z: AIR.Trick.KICKFLIP, KEY_X: AIR.Trick.HEELFLIP, KEY_F: AIR.Trick.POP_SHOVE_IT, KEY_V: AIR.Trick.INDY, KEY_B: AIR.Trick.MELON}

var world: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var rider: Node3D
var motion := MOTION.new()
var reward := REWARD.new()
var riding := false
var _has_permit := false
var _has_board := false
var _next_refresh := 0
var _notice: Label
var _meter: Control
var _action: Button
var _tricks: HBoxContainer
var _notice_timer := 0.0
var _yaw_pending := 0.0
var _last_grounded := Vector3.ZERO

func setup(town: Node3D, layer: CanvasLayer) -> void:
	world = town
	player = town.player
	hud = layer
	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_constant_override("outline_size", 7)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 82
	_meter = METER.new()
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_meter)
	_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_meter.offset_left = -76
	_meter.offset_right = 76
	_meter.offset_top = 119
	_meter.offset_bottom = 147
	_meter.hide()
	_action = Button.new()
	_action.focus_mode = Control.FOCUS_NONE
	hud.add_child(_action)
	_action.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_action.offset_left = -68
	_action.offset_right = 68
	_action.offset_top = -61
	_action.offset_bottom = -15
	_action.pressed.connect(toggle)
	_action.hide()
	_tricks = HBoxContainer.new()
	_tricks.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(_tricks)
	_tricks.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tricks.offset_left = -154
	_tricks.offset_right = 154
	_tricks.offset_top = -195
	_tricks.offset_bottom = -149
	for entry in [["Kick",1],["Heel",2],["Shove",3],["Indy",4],["Melon",5],["Grind",0],["Invert",-1]]:
		var button := Button.new()
		button.text = entry[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_touch_trick.bind(entry[1]))
		_tricks.add_child(button)
	_tricks.hide()
	refresh()

func _touch_trick(id: int) -> void:
	if riding and not world._world_input_blocked():
		if id == -1:
			motion.request_invert()
		elif id == 0:
			motion.request_grind()
		else:
			motion.request_trick(id)

func _ensure_rider() -> void:
	if rider != null:
		return
	rider = RIDER.new()
	rider.name = "TownSkateRider"
	player.add_child(rider)
	rider.hide()

func refresh() -> void:
	var state := QUEST.state(world)
	_has_board = state.claimed
	_has_permit = state.permit

func fit_controls(blocked: bool) -> void:
	var touch: bool = world.movement_thumbstick != null and world.movement_thumbstick.visible
	var driving: bool = world.vehicles != null and world.vehicles.is_driving()
	_action.visible = _has_board and (touch or _has_permit) and not blocked and not driving
	_action.text = ("Step off" if riding else "Skateboard") + ("" if touch else " [T]")
	_tricks.visible = touch and riding and not blocked
	for button: Button in _tricks.get_children():
		button.visible = motion.trick_air or button.text == "Invert"
	if world.jump_button != null:
		world.jump_button.text = "Ollie" if riding else "Jump"

func toggle() -> void:
	if world._world_input_blocked():
		return
	if riding:
		if player.is_on_floor() and not is_instance_valid(motion.grind.rail):
			dismount()
		return
	refresh()
	if not _has_board:
		return
	if not _has_permit:
		show_notice("Ask Sam about a Town skating permit.")
		return
	if not player.is_on_floor() or not player.is_physics_processing() or (world.vehicles != null and world.vehicles.is_driving()) or (world.playground != null and not world.playground.ride.is_empty()):
		return
	_ensure_rider()
	riding = true
	_last_grounded = player.position
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.jump_buffer = 0.0
	_yaw_pending = 0.0
	motion.begin(world.look_yaw)
	rider.reset_push()
	rider.global_basis = Basis(Vector3.UP, motion.heading)
	rider.show()
	world.arena_avatar.hide()
	show_notice("T / E: step off  |  Space: ollie  |  G: grind")

func dismount() -> void:
	if not riding:
		return
	riding = false
	motion.begin(world.look_yaw)
	player.floor_max_angle = MOTION.NORMAL_FLOOR_ANGLE
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	player.held.clear()
	rider.hide()
	_meter.hide()
	world.arena_avatar.visible = world.camera_distance >= 1.58

func key(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_T:
		toggle()
		return true
	if not riding:
		return false
	match event.physical_keycode:
		KEY_SPACE: motion.ollie(event.shift_pressed)
		KEY_G: motion.request_grind()
		KEY_H: motion.request_invert()
		KEY_E: toggle()
		KEY_Z, KEY_X, KEY_F, KEY_V, KEY_B: motion.request_trick(TRICK_KEYS[event.physical_keycode])
		_: return false
	return true

func step(delta: float) -> void:
	if Time.get_ticks_msec() >= _next_refresh:
		_next_refresh = Time.get_ticks_msec() + 250
		refresh()
	_notice_timer = maxf(0.0, _notice_timer - delta)
	_notice.visible = _notice_timer > 0
	if not riding:
		return
	if not _has_permit or world._world_input_blocked():
		dismount()
		return
	var command: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") + player.analog_motion()
	for keycode in [[KEY_W,"up",Vector2.UP],[KEY_S,"down",Vector2.DOWN],[KEY_A,"left",Vector2.LEFT],[KEY_D,"right",Vector2.RIGHT]]:
		if Input.is_physical_key_pressed(keycode[0]) or player.held.has(keycode[1]):
			command += keycode[2]
	_yaw_pending += motion.step(player, delta, command.clamp(-Vector2.ONE, Vector2.ONE))
	player.position.x = clampf(player.position.x, -player.world_bounds.x, player.world_bounds.x)
	player.position.z = clampf(player.position.z, -player.world_bounds.y, player.world_bounds.y)
	if player.position.y < -6.0:
		player.position = _last_grounded
		dismount()
		show_notice("Back on solid ground.")
		return
	if player.is_on_floor() and not motion.trick_air:
		_last_grounded = player.position
	var turn := clampf(_yaw_pending, -7.5 * delta, 7.5 * delta)
	_yaw_pending -= turn
	world.look_yaw = wrapf(world.look_yaw + turn, -PI, PI)
	player.rotation.y = world.look_yaw
	var grinding := is_instance_valid(motion.grind.rail)
	var grounded := player.is_on_floor() and not grinding
	var up := player.get_floor_normal() if grounded else Vector3.UP
	if grinding:
		up = Vector3.UP.slide(motion.grind.direction).normalized()
		_meter.show_balance(motion.grind.balance)
	else:
		_meter.hide()
	var pose_height := -0.067 if grinding else 0.014
	rider.present(delta, motion.heading, up, pose_height, motion.speed if grounded else 0.0, motion.steer, motion.pushing, not grounded,
		motion.trick_basis(), motion.trick_air, motion.switch_stance, motion.air_tricks.board_basis(), motion.air_tricks.pose_weight(),
		motion.air_tricks.active, player.get_real_velocity(), grinding, motion.grind.balance)
	if motion.invert.active:
		rider.present_invert(motion.invert.anchor, motion.invert.outward, motion.trick_basis(), motion.invert.pose_weight())
	world.arena_avatar.hide()
	rider.visible = world.camera_distance >= 1.58
	if motion.bailed:
		show_notice("Wipeout! Step back on to skate again.")
		dismount()
	elif motion.trick_air or grinding:
		var live := motion.live_trick_label()
		if not live.is_empty():
			show_notice(live, 0.12)
	elif motion.landed_spin_degrees > 0 or not motion.air_tricks.landed.is_empty():
		show_notice(motion.trick_label(motion.landed_spin_degrees, motion.air_tricks.landed) + " LANDED!")

func show_notice(text: String, duration := 1.7) -> void:
	_notice.text = text
	_notice_timer = duration
	_notice.show()

func award_permit() -> void:
	if not QUEST.issue_permit(world):
		show_notice("Could not save your permit. Talk to Sam again.")
		return
	refresh()
	_ensure_rider()
	world.set_zone_modal(true)
	var aim := player.global_position + Vector3.UP * 1.18
	var behind := Basis(Vector3.UP, world.look_yaw).z
	var best := Vector3.ZERO
	for angle in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var arm := behind.rotated(Vector3.UP, angle) * 4.0 + Vector3.UP * 0.55
		var available: float = world._camera_clear_distance(aim, arm)
		if available > best.length():
			best = arm.normalized() * available
		if available >= 3.85:
			break
	if best.length() < 0.3:
		best = Vector3.UP * 0.55 + behind
	world.camera.global_position = aim + best
	world.camera.look_at(aim)
	reward.start_reward(player, rider, world.arena_avatar, world.camera, hud, "Town Skating Permit earned!", PERMIT)

func tick_reward(delta: float) -> void:
	reward.update(delta)
	if not reward.active:
		world.set_zone_modal(false)
		show_notice("Skateboard unlocked in Town. Press T or tap Skateboard.", 4.0)
