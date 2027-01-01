extends Node
## Town adapter for the same movement and full-body presentation used in the park.
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const MOTION := preload("res://game/skatepark/skate_motion.gd")
const CAMERA := preload("res://game/skatepark/skate_camera.gd")
const RIDER := preload("res://game/skatepark/skate_rider.gd")
const WIPEOUT := preload("res://game/skatepark/skate_wipeout.gd")
const LOOSE_BOARD := preload("res://game/skatepark/skate_loose_board.gd")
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
var wipeout := WIPEOUT.new()
var dropped_board: LOOSE_BOARD
var _wipeout_first_person := false
var _has_permit := false
var _has_board := false
var _next_refresh := 0
var _notice: Label
var _meter: Control
var _action: Button
var _tricks: HBoxContainer
var _notice_timer := 0.0
var _yaw_pending := 0.0
var camera_follow := CAMERA.FollowYaw.new()
var _last_grounded := Vector3.ZERO
var park
var _invert: Button

func in_park() -> bool:
	return park != null and park.inside(player.global_position)

func _permit_reminder() -> void:
	show_notice("Practice in the park. See Sam for a Town permit." if park else "Ask Sam about a Town skating permit.")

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
	for entry in [["Kick",1],["Heel",2],["Shove",3],["Indy",4],["Melon",5],["Grind",0]]:
		var button := Button.new()
		button.text = entry[0]
		button.focus_mode = Control.FOCUS_NONE
		if entry[1] == 0:
			button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.pressed.connect(_touch_trick.bind(entry[1]))
		_tricks.add_child(button)
	_tricks.hide()
	refresh()

func link_park(courts: Node3D) -> void:
	park = courts
	_invert = Button.new()
	_invert.text = "Invert"
	_invert.focus_mode = Control.FOCUS_NONE
	_invert.pressed.connect(request_invert)
	_tricks.add_child(_invert)

func _touch_trick(id: int) -> void:
	if riding and not world._world_input_blocked():
		if id == 0:
			request_grind()
		else:
			motion.request_trick(id)

func _ensure_rider() -> void:
	var character := str(world.arena_avatar.get_meta("avatar_id", "male-a"))
	var style := str(world.arena_avatar.get_meta("style", "-----"))
	if is_instance_valid(rider):
		if rider.avatar_id == character and rider.style == style:
			return
		player.remove_child(rider)
		rider.queue_free()
	rider = RIDER.new()
	rider.avatar_id = character
	rider.style = style
	rider.name = "TownSkateRider"
	player.add_child(rider)
	rider.hide()

func refresh() -> void:
	var state := QUEST.state(world)
	_has_board = state.claimed
	_has_permit = state.permit

func fit_controls(blocked: bool) -> void:
	if park and world.mainland.coast.active:
		_action.hide()
		_tricks.hide()
		_notice_timer = 0.
		_notice.hide()
		return
	var touch: bool = world.movement_thumbstick != null and world.movement_thumbstick.visible
	var driving: bool = world.vehicles != null and world.vehicles.is_driving()
	_action.visible = _has_board and (touch or _has_permit or in_park()) and not blocked and not driving
	var action_title := "Step off" if riding else ("Pick up board" if is_instance_valid(dropped_board) else "Skateboard")
	_action.text = action_title + ("" if touch else " [T]")
	_tricks.visible = touch and riding and not blocked
	if _tricks.visible:
		for button: Button in _tricks.get_children():
			if button==_invert:
				button.visible = in_park() and (not motion.trick_air or motion.vert_air)
				button.disabled = motion.invert.active
				continue
			var is_grind := button.action_mode == BaseButton.ACTION_MODE_BUTTON_PRESS
			button.visible = is_grind or motion.trick_air
			button.disabled = is_grind and is_instance_valid(motion.grind.rail)
	if world.jump_button != null:
		world.jump_button.text = "Ollie" if riding else "Jump"

func toggle(from_pad := false) -> void:
	if world._world_input_blocked() or (park and world.mainland.coast.active):
		return
	if riding:
		if player.is_on_floor() and not is_instance_valid(motion.grind.rail):
			dismount()
		return
	refresh()
	if not _has_board:
		return
	if is_instance_valid(dropped_board):
		if not try_recover_board():
			show_notice("Walk to your board to pick it up.")
		return
	if not _has_permit and not in_park():
		_permit_reminder()
		return
	if not player.is_on_floor() or not player.is_physics_processing() or (world.vehicles != null and world.vehicles.is_driving()) or (world.playground != null and not world.playground.ride.is_empty()):
		return
	if park and park.surface(player) in [MOTION.WATER,MOTION.SAND]:
		show_notice("Walk to firmer ground to ride.")
		return
	_ensure_rider()
	riding = true
	_last_grounded = player.position
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.jump_buffer = 0.0
	_yaw_pending = 0.0
	camera_follow.note_look()
	motion.begin(world.look_yaw)
	rider.reset_push()
	rider._board.show()
	rider.global_basis = Basis(Vector3.UP, motion.heading)
	rider.show()
	world.arena_avatar.hide()
	if from_pad:
		show_notice("Left-stick click: step off | A: ollie | X: flip | B: grab | RT: grind", 3.6)
	else:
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
		KEY_G: request_grind()
		KEY_H:
			if not in_park(): return false
			request_invert()
		KEY_E: toggle()
		KEY_Z, KEY_X, KEY_F, KEY_V, KEY_B: motion.request_trick(TRICK_KEYS[event.physical_keycode])
		_: return false
	return true

func request_invert() -> void:
	if riding and in_park() and not world._world_input_blocked():
		motion.request_invert()

func request_grind() -> void:
	if riding:
		motion.request_grind()

func can_recover_board() -> bool:
	return is_instance_valid(dropped_board) and not wipeout.active() and dropped_board.can_pick_up(player)

func try_recover_board() -> bool:
	if not can_recover_board() or not dropped_board.try_pick_up(player):
		return false
	dropped_board = null
	show_notice("Board recovered. Press T or tap Skateboard to ride.")
	return true

func _start_wipeout() -> void:
	wipeout.start(player, rider, motion.bail_impact, motion.bail_surface_normal, motion.bail_spin, true)
	dropped_board = LOOSE_BOARD.new()
	dropped_board.drop_from_impact(world, player, rider._board.global_transform, motion.bail_impact,
		motion.bail_surface_normal, motion.bail_spin, wipeout.direction)
	rider._board.hide()
	riding = false
	player.floor_max_angle = MOTION.NORMAL_FLOOR_ANGLE
	player.velocity = Vector3.ZERO
	player.held.clear()
	player.jump_buffer = 0.0
	_meter.hide()
	_wipeout_first_person = world.first_person
	world.first_person = false
	world.arena_avatar.hide()
	rider.show()
	show_notice("Wipeout! Getting back up...")

func _advance_wipeout(delta: float) -> void:
	wipeout.advance(player, rider, delta)
	world.arena_avatar.hide()
	rider.show()
	var at := player.position
	var off_map: bool = at.y < -5.0 or absf(at.x) > player.world_bounds.x or absf(at.z) > player.world_bounds.y
	if wipeout.active() and not off_map:
		return
	wipeout.finish(rider)
	if off_map:
		player.position = _last_grounded
	rider.hide()
	world.first_person = _wipeout_first_person
	player.velocity = Vector3.ZERO
	player.held.clear()
	player.set_physics_process(true)
	world.arena_avatar.visible = not world.first_person and world.camera_distance >= 1.58
	show_notice("Walk over and pick up your board.")

func _return_lost_board() -> void:
	var pos := dropped_board.global_position
	if park and (pos.distance_to(player.global_position)>28. or (pos.y<-.18 and not park.in_pool(pos))):
		dropped_board.queue_free()
		dropped_board = null
		show_notice("Your board is back in your backpack.")
		return
	if pos.y >= -6 and pos.y <= (80. if park else 10.) and absf(pos.x) <= player.world_bounds.x and absf(pos.z) <= player.world_bounds.y:
		return
	dropped_board.queue_free()
	dropped_board = LOOSE_BOARD.new()
	var safe := _last_grounded + Vector3.UP * 0.18
	dropped_board.drop(world, player, Transform3D(Basis.IDENTITY, safe), Vector3.ZERO, Vector3.ZERO)

func step(delta: float) -> void:
	if Time.get_ticks_msec() >= _next_refresh:
		_next_refresh = Time.get_ticks_msec() + 250
		refresh()
	_notice_timer = maxf(0.0, _notice_timer - delta)
	_notice.visible = _notice_timer > 0
	if is_instance_valid(dropped_board):
		_return_lost_board()
	if wipeout.active():
		_advance_wipeout(delta)
		return
	if not riding:
		return
	# The login overlay resets input. Freeze the board and its trick state
	# until the same session returns, without moving behind the overlay.
	if park and world.zone_modal:
		var account := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
		if account and account.has_method("resuming_ride") and account.resuming_ride(): return
	if not _has_board or world._world_input_blocked():
		dismount()
		return
	if not _has_permit and not in_park() and (player.is_on_floor() or not park):
		dismount()
		_permit_reminder()
		return
	var footing: int = park.surface(player) if park and player.is_on_floor() else MOTION.FIRM
	if footing==MOTION.WATER:
		dismount()
		return
	var command: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") + player.analog_motion()
	for keycode in [[KEY_W,"up",Vector2.UP],[KEY_S,"down",Vector2.DOWN],[KEY_A,"left",Vector2.LEFT],[KEY_D,"right",Vector2.RIGHT]]:
		if Input.is_physical_key_pressed(keycode[0]) or player.held.has(keycode[1]):
			command += keycode[2]
	_yaw_pending += motion.step(player, delta, command.clamp(-Vector2.ONE, Vector2.ONE), footing)
	player.position.x = clampf(player.position.x, -player.world_bounds.x, player.world_bounds.x)
	player.position.z = clampf(player.position.z, -player.world_bounds.y, player.world_bounds.y)
	if park and not motion.bailed and not motion.trick_air and not is_instance_valid(motion.grind.rail):
		if player.global_position.y<-.18 and not park.in_pool(player.global_position):
			dismount()
			return
		if player.is_on_floor() and not _has_permit and not in_park():
			dismount()
			_permit_reminder()
			return
		if footing==MOTION.SAND and absf(motion.rolling_speed())<.05:
			dismount()
			show_notice("Soft sand. Walk to firmer ground to ride.")
			return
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
	if not world.first_person and not world._gamepad_blurred and not motion.bailed and absf(_yaw_pending) < 0.05:
		world.look_yaw = camera_follow.step(world.look_yaw, motion.heading, delta)
	player.rotation.y = world.look_yaw
	var grinding := is_instance_valid(motion.grind.rail)
	var grounded := player.is_on_floor() and not grinding
	var up := player.get_floor_normal() if grounded else Vector3.UP
	if grinding:
		up = Vector3.UP.slide(motion.grind.direction).normalized()
		_meter.show_balance(motion.grind.balance)
	else:
		_meter.hide()
	if motion.bailed:
		_start_wipeout()
		return
	var pose_height := -0.067 if grinding else 0.014
	rider.present(delta, motion.heading, up, pose_height, motion.rolling_speed() if grounded else 0.0, motion.steer, motion.pushing, not grounded,
		motion.trick_basis(), motion.trick_air, motion.switch_stance, motion.air_tricks.board_basis(), motion.air_tricks.pose_weight(),
		motion.air_tricks.active, player.get_real_velocity(), grinding, motion.grind.balance)
	if motion.invert.active:
		rider.present_invert(motion.invert.anchor,motion.invert.outward,motion.trick_basis(),motion.invert.pose_weight())
	if in_park():
		park.visit.record_landing(motion.landed_ollie,motion.landed_spin_degrees,motion.air_tricks.landed)
	world.arena_avatar.hide()
	rider.visible = world.camera_distance >= 1.58
	if motion.trick_air or grinding:
		var live := motion.live_trick_label()
		if not live.is_empty():
			show_notice(live, 0.12)
	elif motion.landed_spin_degrees > 0 or not motion.air_tricks.landed.is_empty():
		show_notice(motion.trick_label(motion.landed_spin_degrees, motion.air_tricks.landed) + " LANDED!")
	elif in_park() and motion.landed_ollie:
		show_notice("Ollie LANDED!")

func show_notice(text: String, duration := 1.7) -> void:
	_notice.text = text
	_notice_timer = duration
	_notice.show()

func award_permit() -> void:
	if not QUEST.issue_permit(world):
		show_notice("Could not save your permit. Talk to Sam again.")
		return
	present_reward("Town Skating Permit earned!", PERMIT)

func present_reward(title: String, document: PackedScene) -> void:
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
	reward.start_reward(player, rider, world.arena_avatar, world.camera, hud, title, document)

func tick_reward(delta: float) -> void:
	reward.update(delta)
	if not reward.active:
		world.set_zone_modal(false)
		if _has_permit: show_notice("Skateboard unlocked in Town. Press T or tap Skateboard.", 4.0)
