extends Node3D
## Playable park shared by Town visits and the standalone F6 walkthrough.
const PARK_ART := preload("res://game/skatepark/art/park_art.gd")
const VISIT := preload("res://game/skatepark/skate_park_visit.gd")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const GAMEPAD := preload("res://game/gamepad_state.gd")
const STICK := preload("res://game/movement_thumbstick.gd")
const TOUCH := preload("res://game/touch_router.gd")
const HUD_FIT := preload("res://game/hud_fit.gd")
const BOARD_DISPLAY := preload("res://game/skatepark/board/board_workbench_display.tscn")
const SKATE_MOTION := preload("res://game/skatepark/skate_motion.gd")
const SKATE_CAMERA := preload("res://game/skatepark/skate_camera.gd")
const AIR_TRICKS := preload("res://game/skatepark/skate_air_tricks.gd")
const GRIND_METER := preload("res://game/skatepark/skate_grind_meter.gd")
const TRICK_KEYS := {
	KEY_Z: AIR_TRICKS.Trick.KICKFLIP, KEY_X: AIR_TRICKS.Trick.HEELFLIP, KEY_F: AIR_TRICKS.Trick.POP_SHOVE_IT,
	KEY_V: AIR_TRICKS.Trick.INDY, KEY_B: AIR_TRICKS.Trick.MELON,
}
const LOOSE_BOARD := preload("res://game/skatepark/skate_loose_board.gd")
const SKATE_WIPEOUT := preload("res://game/skatepark/skate_wipeout.gd")
const SKATE_PRESENCE := preload("res://game/skatepark/skate_presence.gd")
const SKATE_RIDER := preload("res://game/skatepark/skate_rider.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const OAK_SEATS := preload("res://game/park/public_benches.gd")

## Local Y level for void recovery; keep below the lowest playable surface.
@export var void_reset_y := -6.0
## Disable to compare the original animated wipeout.
@export var use_physics_ragdoll := true

@onready var player: CharacterBody3D = $PreviewPlayer
@onready var pivot: Node3D = $PreviewPlayer/Orbit
@onready var camera: Camera3D = $PreviewPlayer/Orbit/Camera3D
@onready var spawn: Marker3D = $SkateParkLayout/Arrival/PlayerSpawn
var visit: VISIT
var _touches := TOUCH.new()
var _gamepad := GAMEPAD.new()
var _using_gamepad := false
var _gamepad_blurred := false
var _touch_hud: CanvasLayer
var zone_modal := false
var _presence: Node
var _touch_stick: STICK
var _look_stick: STICK
var _touch_action: Button
var _touch_jump: Button
var _touch_grind: Button
var _touch_invert: Button
var _touch_tricks: Array[Button] = []
var avatar: Node3D
var animator: AnimationPlayer
var public_benches: OAK_SEATS
var look_pitch := -0.28
var skating := false
var wipeout := SKATE_WIPEOUT.new()
var dropped_board: RigidBody3D
var _interact_requested := false
var _trick_notice_time := 0.0
var _grind_meter: GRIND_METER
var _pending_skate_yaw := 0.0
var skate := SKATE_MOTION.new()
var rider: Node3D
var _previous_msaa: Viewport.MSAA
var _camera_orbit := SKATE_CAMERA.new()
var _camera_follow := SKATE_CAMERA.FollowYaw.new()
@onready var trick_notice: Label = $PreviewHUD/TrickNotice
@onready var controls: Label = $PreviewHUD/Banner/Controls

func _ready() -> void:
	_previous_msaa = get_viewport().msaa_3d
	if OS.has_feature("pc") and _previous_msaa < Viewport.MSAA_4X:
		get_viewport().msaa_3d = Viewport.MSAA_4X
	if OS.has_feature("web"):
		# Reuse Town's exponential fog variants for the standard materials.
		# Depth fog would relink them all at the gate. Keep the park palette.
		var sky: WorldEnvironment = $WorldEnvironment
		sky.environment = sky.environment.duplicate()
		sky.environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		sky.environment.fog_density = .0026
	PARK_ART.apply(self)
	_camera_orbit.path_end = $SkateParkLayout/Boundary/PreviewPathEnd.get_rid()
	_gamepad.follow_connected()
	Input.joy_connection_changed.connect(_on_pad_connection)
	get_window().focus_exited.connect(_suspend_pad)
	get_window().focus_entered.connect(_resume_pad)
	player.world_bounds = Vector2(64, 27)
	player.jump_enabled = true
	player.global_position = spawn.global_position
	var character := AVATARS.DEFAULT
	var style := "-----"
	if get_tree().has_meta(QUEST.ENTER):
		var account := get_node_or_null("/root/WillowbrookBrowserSession")
		if OS.has_feature("web") and is_instance_valid(account):
			character = AVATARS.sanitize(account.player_avatar_id())
			style = str(account.wardrobe.get("style", "-----"))
		elif get_tree().has_meta("willowbrook_profile"):
			var saved: Dictionary = get_tree().get_meta("willowbrook_profile").snapshot()
			character = AVATARS.sanitize(saved.get("character", AVATARS.DEFAULT))
			style = str(saved.get("wardrobe", {}).get("style", "-----"))
	avatar = AVATARS.instantiate_player(character,AVATARS.Activity.LAND,style)
	avatar.scale = Vector3.ONE * 2.8
	avatar.rotation.y = PI
	player.add_child(avatar)
	animator = AVATARS.animator(avatar)
	_setup_public_benches()
	if get_tree().has_meta(QUEST.ENTER):
		get_tree().remove_meta(QUEST.ENTER)
		visit = VISIT.new()
		add_child(visit)
		var quest_hud := CanvasLayer.new()
		quest_hud.name = "QuestHUD"
		quest_hud.layer = 15
		add_child(quest_hud)
		visit.setup(self)
		if DisplayServer.is_touchscreen_available():
			_build_touch_hud()
	else:
		$SkateParkLayout/Arrival/WorkbenchProp.add_child(BOARD_DISPLAY.instantiate())
	rider = SKATE_RIDER.new()
	rider.avatar_id = character
	rider.style = style
	rider.name = "SkateRider"
	player.add_child(rider)
	rider.hide()
	_grind_meter = GRIND_METER.new()
	_grind_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$PreviewHUD.add_child(_grind_meter)
	_grind_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_grind_meter.offset_left = -76.0
	_grind_meter.offset_right = 76.0
	_grind_meter.offset_top = 129.0
	_grind_meter.offset_bottom = 157.0
	_grind_meter.hide()
	if visit != null:
		_presence = get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
		if is_instance_valid(_presence):
			_presence.bind_zone("skatepark", self, player, $PreviewHUD)
			_touches.utility_button = _presence.zone_menu_button()
			controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var banner: Control = $PreviewHUD/Banner
			banner.anchor_right = 1.0
			banner.offset_right = -150.0
	_update_controls()

func _setup_public_benches() -> void:
	var layout := $SkateParkLayout
	var models: Array[Node3D] = [
		layout.get_node("Spectators/Bench1"), layout.get_node("Spectators/Bench2"), layout.get_node("Spectators/Bench3"),
		layout.get_node("StreetAnnex/RestArea/RestBenches/OakBenchNorth"),
		layout.get_node("StreetAnnex/RestArea/RestBenches/OakBenchSouth")
	]
	public_benches=OAK_SEATS.new()
	public_benches.name="SkateParkBenches"
	add_child(public_benches)
	public_benches.setup_models(self,player,avatar,models,_benches_blocked,_bench_pose_changed)

func _benches_blocked() -> bool:
	return skating or wipeout.active() or zone_modal or (visit != null and (visit.modal_open() or visit.celebration.active or (not public_benches.seated and not visit._target().is_empty())))

func _bench_pose_changed(value: bool) -> void:
	if value and animator != null: animator.play("sit",.14)

func _bench_active() -> bool:
	return is_instance_valid(public_benches) and public_benches.seated

func _build_touch_hud() -> void:
	if _touch_hud != null:
		return
	_touch_hud = CanvasLayer.new()
	add_child(_touch_hud)
	_touch_stick = STICK.new()
	_touch_hud.add_child(_touch_stick)
	_touch_stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_look_stick = STICK.new()
	_look_stick.camera_control = true
	_touch_hud.add_child(_look_stick)
	_look_stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_touch_action = _touch_button("Interact", func(): _interact_requested = true)
	_touch_jump = _touch_button("Jump", _jump_action)
	_touch_grind = _touch_button("Grind", func():
		if skating: skate.request_grind())
	_touch_grind.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_touch_grind.hide()
	_touch_invert = _touch_button("Invert", func():
		if skating: skate.request_invert())
	_touch_invert.hide()
	_build_touch_tricks()
	_touches.configure(_touch_hud, player, _touch_jump, _jump_action, _touch_stick, _look_stick)
	get_viewport().size_changed.connect(_fit_touch_hud)
	_fit_touch_hud()
	_update_controls()

func _build_touch_tricks() -> void:
	var names := ["Kick", "Heel", "Shove", "Indy", "Melon"]
	var keys := [KEY_Z, KEY_X, KEY_F, KEY_V, KEY_B]
	for i in names.size():
		var trick: int = TRICK_KEYS[keys[i]]
		var button := _touch_button(names[i], func():
			if skating: skate.request_trick(trick))
		button.hide()
		_touch_tricks.append(button)

func _fit_touch_hud() -> void:
	var viewport := get_viewport()
	var view := viewport.get_visible_rect().size
	var scale := HUD_FIT.touch_scale(viewport)
	var width := view.x / scale
	var height := view.y / scale
	_touch_stick.fit_hud(view.x, scale)
	_look_stick.fit_hud(view.x, scale)
	# Tricks stay left. Jump, grind and board actions stay right. Neither pad
	# reaches into the middle lane, where the third-person rider is framed.
	var columns := 3 if width >= 530.0 and height < 480.0 else 2
	var button_size := Vector2(54, 46) * scale
	var gap := 6.0 * scale
	var margin := 12.0 * scale
	var move_bottom := -_touch_stick.offset_top + gap
	var look_bottom := -_look_stick.offset_top + gap
	for i in _touch_tricks.size():
		_fit_touch_button(_touch_tricks[i], false, i % columns, floori(float(i) / columns), button_size, margin, gap, move_bottom, scale)
	var action_size := Vector2(clampf(width * .15, 55.0, 78.0), 46.0) * scale
	var actions: Array[Button] = [_touch_jump, _touch_grind, _touch_action, _touch_invert]
	for i in actions.size():
		_fit_touch_button(actions[i], true, i % 2, floori(float(i) / 2.0), action_size, margin, gap, look_bottom, scale)
	var compact := height < 530.0
	var gutter := maxf(margin + columns * button_size.x + (columns - 1) * gap, margin + 2.0 * action_size.x + gap)
	# On short landscape screens feedback can use the clear middle lane.
	var notice_inset := gutter + gap if compact and width >= 530.0 else 16.0 * scale
	trick_notice.add_theme_font_size_override("font_size", roundi((17.0 if compact else 27.0) * scale))
	trick_notice.offset_left = notice_inset
	trick_notice.offset_right = -notice_inset
	trick_notice.clip_contents = compact
	if visit != null:
		visit.fit_checklist(compact)
		visit.checklist_notice.offset_left = notice_inset
		visit.checklist_notice.offset_right = -notice_inset

func _fit_touch_button(button: Button, on_right: bool, column: int, row: int, size: Vector2, margin: float, gap: float, bottom: float, scale: float) -> void:
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if on_right else Control.PRESET_BOTTOM_LEFT)
	var side := margin + column * (size.x + gap)
	button.offset_left = -side - size.x if on_right else side
	button.offset_right = -side if on_right else side + size.x
	button.offset_bottom = -bottom - row * (size.y + gap)
	button.offset_top = button.offset_bottom - size.y
	button.add_theme_font_size_override("font_size", roundi(13.0 * scale))

func _touch_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.clip_text = true
	button.focus_mode = Control.FOCUS_NONE
	_touch_hud.add_child(button)
	button.pressed.connect(action)
	return button



func _jump_action() -> void:
	if _bench_active(): return
	if skating:
		skate.ollie()
	else:
		player.request_jump()

func _input(event: InputEvent) -> void:
	if zone_modal:
		return
	if GAMEPAD.accepts(event, true):
		_route_pad(event)
		get_viewport().set_input_as_handled()
		return
	if _using_gamepad and ((event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		_using_gamepad = false
		_update_controls()
	if visit != null and visit.celebration.active:
		get_viewport().set_input_as_handled()
		return
	if visit != null:
		if visit.modal_open():
			if _touch_hud != null:
				_touches.reset()
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
				visit.close()
				get_viewport().set_input_as_handled()
			return
		if event is InputEventScreenTouch and _touch_hud == null:
			_build_touch_hud()
		if _touch_hud != null and _touches.route(event, false):
			get_viewport().set_input_as_handled()
			return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and event.device != -1 and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_release_look()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.device != -1:
		_turn_view(event.screen_relative)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if visit != null and (visit.modal_open() or visit.celebration.active):
		return
	if event is InputEventMouseButton and event.device != -1 and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_toggle_look()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C:
				_toggle_look()
			KEY_ESCAPE:
				_release_look()
			KEY_E:
				if not wipeout.active():
					_interact_requested = true
			KEY_SPACE:
				if skating:
					skate.ollie(event.shift_pressed)
				else:
					_jump_action()
			KEY_Z, KEY_X, KEY_F, KEY_V, KEY_B:
				if skating:
					skate.request_trick(TRICK_KEYS[event.physical_keycode])
					get_viewport().set_input_as_handled()
			KEY_H:
				if skating:
					skate.request_invert()
					get_viewport().set_input_as_handled()
			KEY_G:
				if skating:
					skate.request_grind()
					get_viewport().set_input_as_handled()
			KEY_R:
				_reset_preview()

func _route_pad(event: InputEvent) -> void:
	var dialog := visit != null and visit.modal_open()
	var blocked := _gamepad_blurred or wipeout.active() or (visit != null and visit.celebration.active)
	var action := _gamepad.update(event, blocked, true, skating and not dialog)
	if event.device != _gamepad.device:
		return
	if not blocked and not _using_gamepad and (event is InputEventJoypadButton or absf(event.axis_value) > GAMEPAD.DEADZONE):
		_using_gamepad = true
		_update_controls()
	if dialog:
		_gamepad.suspend()
		player.gamepad_motion = Vector2.ZERO
		if action == "skate_back" or action == "interact":
			visit.close()
		return
	player.gamepad_motion = Vector2.ZERO if blocked else _gamepad.move()
	if blocked:
		return
	if action == "skate_toggle":
		if _bench_active(): return
		if player.is_on_floor() and (not skating or (not skate.trick_air and not is_instance_valid(skate.grind.rail))):
			if is_instance_valid(dropped_board):
				_interact_requested = true
			else:
				_set_skating(not skating)
	elif skating:
		if action == "grind":
			skate.request_grind()
		else:
			skate.skate_pad_action(action)
	elif action == "interact":
		_interact_requested = true
	elif action == "jump":
		_jump_action()

func _suspend_pad() -> void:
	skate.grind.buffer = 0.0
	_gamepad_blurred = true
	_gamepad.suspend()
	if is_instance_valid(player):
		player.gamepad_motion = Vector2.ZERO

func _resume_pad() -> void:
	_gamepad_blurred = false

func _on_pad_connection(id: int, connected: bool) -> void:
	if connected:
		_gamepad.follow_connected()
	elif id == _gamepad.device:
		_gamepad.detach_device(id)
		player.gamepad_motion = Vector2.ZERO
		_using_gamepad = false
		_gamepad.follow_connected()
		_update_controls()

func _turn_view(relative: Vector2) -> void:
	if not relative.is_zero_approx():
		_camera_follow.note_look()
	player.rotation.y = wrapf(player.rotation.y - relative.x * 0.003, -PI, PI)
	look_pitch = clampf(look_pitch - relative.y * 0.003, -1.05, 0.65)
	_apply_pitch()

func _apply_pitch() -> void:
	pivot.rotation.x = clampf(look_pitch, -0.48, 0.14)

func _toggle_look() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_release_look()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _release_look() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touches.reset()
		_release_look()
		_suspend_pad()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_resume_pad()

func network_skate_pose() -> Dictionary:
	return SKATE_PRESENCE.capture(player, rider, skate, skating, dropped_board)

func can_open_network_menu() -> bool:
	return not zone_modal and (visit == null or (not visit.modal_open() and not visit.celebration.active))

func set_zone_modal(open: bool) -> void:
	zone_modal = open
	player.movement_locked = open
	if open:
		_touches.reset()
		_gamepad.suspend()
		player.held.clear()
		player.gamepad_motion = Vector2.ZERO
		_interact_requested = false
		_release_look()

func _exit_tree() -> void:
	get_viewport().msaa_3d = _previous_msaa
	if is_instance_valid(_presence):
		_presence.suspend_zone_for(self)
	_release_look()

func _set_skating(enabled: bool) -> void:
	if enabled and _bench_active(): return
	if skating == enabled or (enabled and (is_instance_valid(dropped_board) or (visit != null and not visit.has_board()))):
		return
	skating = enabled
	_grind_meter.hide()
	_pending_skate_yaw = 0.0
	_camera_follow.note_look()
	player.floor_max_angle = SKATE_MOTION.NORMAL_FLOOR_ANGLE
	player.set_physics_process(not enabled)
	player.velocity = Vector3.ZERO
	player.jump_buffer = 0.0
	if enabled:
		wipeout.finish(rider)
		skate.begin(player.rotation.y)
		rider.reset_push()
		rider._board.show()
		rider.global_basis = Basis(Vector3.UP, skate.heading)
		rider.present(0.0, skate.heading, Vector3.UP, 0.0, 0.0, 0.0, false, false)
	avatar.visible = not enabled
	rider.visible = enabled
	_update_controls()

func _update_controls() -> void:
	var bench_prompt := public_benches.prompt() if is_instance_valid(public_benches) else ""
	if not bench_prompt.is_empty():
		controls.text = "  %s: %s" % ["X" if _using_gamepad else "E",bench_prompt]
	elif skating and _using_gamepad and _touch_hud != null and get_viewport().get_visible_rect().size.x < 520.0:
		controls.text = "Gamepad: A ollie, RT grind, Y invert; LS click to step off."
	elif skating and _using_gamepad:
		controls.text = "  A: ollie | RT: grind | Y: invert | LS click: step off\n  X / LB+X / RB+X: kickflip / heelflip / shove-it\n  B / LB+B: Indy / Melon | RB+A: jump out"
	elif skating and _touch_hud != null:
		controls.text = "  Stick up: push · Down: brake · Left/right: steer, spin, or balance"
	elif skating:
		controls.text = "  E: step off | W: push | A/D: turn | S: brake | Space: ollie | A/D in air: spin\n  Z/X: flip | F: shove-it | V/B: grab | G: grind | A/D on rail: balance\n  Upper wall: Space queues lip ollie | Shift+Space exits | H: invert | C: look | R: reset"
	elif is_instance_valid(dropped_board):
		var close: bool = dropped_board.can_pick_up(player)
		controls.text = "  E: pick up your skateboard | R: reset" if close else "  Walk to your skateboard to pick it up | R: reset"
	elif visit != null:
		controls.text = ("  X: %s | LS click: mount" % visit.prompt()) if _using_gamepad else "  " + visit.prompt() if _touch_hud != null else "  E: %s  |  WASD to walk · Right-click / C to look" % visit.prompt()
	elif _using_gamepad:
		controls.text = "  LS click or X: ride | Left stick: move | Right stick: look"
	else:
		controls.text = "  E: ride starter board | WASD / arrows: walk | Space: hop\n  Right-click / C: mouse look | Esc: release | R: reset"

func _skate_command() -> Vector2:
	var motion: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") + player.analog_motion()
	if Input.is_physical_key_pressed(KEY_A) or player.held.has("left"):
		motion.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or player.held.has("right"):
		motion.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or player.held.has("up"):
		motion.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or player.held.has("down"):
		motion.y += 1.0
	return Vector2(clampf(motion.x, -1.0, 1.0), clampf(motion.y, -1.0, 1.0))

func _physics_process(delta: float) -> void:
	if visit != null and visit.celebration.active:
		_gamepad.suspend()
		player.gamepad_motion = Vector2.ZERO
		if _touch_hud != null:
			_touch_hud.hide()
		visit.celebration.update(delta)
		return
	if zone_modal or (visit != null and visit.modal_open()):
		skate.grind.buffer = 0.0
		_gamepad.suspend()
		player.gamepad_motion = Vector2.ZERO
		_grind_meter.hide()
		if _touch_hud != null:
			_touch_hud.hide()
		return
	if is_instance_valid(public_benches): public_benches.prepare()
	if _touch_hud != null:
		_touch_hud.show()
		var bench_hint := public_benches.prompt()
		_touch_action.text = ("Stand" if _bench_active() else "Sit") if not bench_hint.is_empty() else ("Step off" if skating else "Interact")
		_touch_jump.visible = not _bench_active()
		_touch_jump.text = "Ollie" if skating else "Jump"
		_touch_invert.visible = skating
		_touch_invert.disabled = (skate.trick_air and not skate.vert_air) or skate.invert.active
		_touch_grind.visible = skating
		_touch_grind.disabled = is_instance_valid(skate.grind.rail) or skate.invert.active
		for button in _touch_tricks:
			button.visible = skating
			button.disabled = not skate.trick_air
	if _gamepad.device >= 0 and not _gamepad_blurred and not wipeout.active():
		player.gamepad_motion = _gamepad.walking_motion()
	var pad_look := _gamepad.look() if not _gamepad_blurred and not wipeout.active() else Vector2.ZERO
	var combined_look := (_touches.look_motion + pad_look).limit_length()
	if not combined_look.is_zero_approx():
		_turn_view(combined_look * delta * 650.0)
	if not skating and not wipeout.active():
		_update_controls()
	if _interact_requested:
		_interact_requested = false
		_interact()
		if not is_inside_tree() or (visit != null and (visit.modal_open() or visit.celebration.active)):
			return
	if _trick_notice_time > 0.0:
		_trick_notice_time = maxf(0.0, _trick_notice_time - delta)
		trick_notice.visible = _trick_notice_time > 0.0
	if player.position.y < void_reset_y:
		_reset_preview()
	if wipeout.active():
		wipeout.advance(player, rider, delta)
		if not wipeout.active():
			_finish_wipeout()
	elif skating:
		var yaw_delta := skate.step(player, delta, _skate_command())
		_pending_skate_yaw += yaw_delta
		var camera_turn := clampf(_pending_skate_yaw, -7.5 * delta, 7.5 * delta)
		_pending_skate_yaw -= camera_turn
		player.rotation.y = wrapf(player.rotation.y + camera_turn, -PI, PI)
		if not _gamepad_blurred and not skate.bailed and absf(_pending_skate_yaw) < 0.05:
			player.rotation.y = _camera_follow.step(player.rotation.y, skate.heading, delta)
		var grinding: bool = is_instance_valid(skate.grind.rail)
		if grinding:
			_grind_meter.show_balance(skate.grind.balance)
		else:
			_grind_meter.hide()
		var grounded := player.is_on_floor() and not grinding
		var up := player.get_floor_normal() if grounded else Vector3.UP
		if grinding:
			up = Vector3.UP.slide(skate.grind.direction).normalized()
		if not skate.bailed:
			var height := -0.067 if grinding else 0.014
			rider.present(delta, skate.heading, up, height, skate.rolling_speed() if grounded else 0.0, skate.steer, skate.pushing, not grounded, skate.trick_basis(), skate.trick_air, skate.switch_stance, skate.air_tricks.board_basis(), skate.air_tricks.pose_weight(), skate.air_tricks.active, player.get_real_velocity(), grinding, skate.grind.balance)
			if skate.invert.active:
				rider.present_invert(skate.invert.anchor, skate.invert.outward, skate.trick_basis(), skate.invert.pose_weight())
		if visit != null and not skate.bailed:
			visit.record_landing(skate.landed_ollie, skate.landed_spin_degrees, skate.air_tricks.landed)
		if skate.trick_air or grinding:
			_trick_notice_time = 0.0
			var label: String = skate.live_trick_label()
			trick_notice.visible = not label.is_empty()
			trick_notice.text = label
		elif skate.landed_spin_degrees > 0 or not skate.air_tricks.landed.is_empty():
			_trick_notice_time = 1.4
			trick_notice.text = skate.trick_label(skate.landed_spin_degrees, skate.air_tricks.landed) + " LANDED!"
			trick_notice.show()
		elif visit != null and skate.landed_ollie:
			_trick_notice_time = 1.4
			trick_notice.text = "Ollie LANDED!"
			trick_notice.show()
		elif _trick_notice_time <= 0.0:
			trick_notice.hide()
		if skate.bailed:
			_bail()
	elif _bench_active():
		public_benches.match_avatar()
	else:
		if is_instance_valid(dropped_board):
			_recover_lost_board()
			_update_controls()
		var motion := player.get_real_velocity()
		motion.y = 0.0
		var walking := motion.length_squared() > 0.18
		if walking:
			# The Kenney avatar faces its local positive Z.
			avatar.rotation.y = atan2(motion.x, motion.z) - player.rotation.y
		var clip := "walk" if walking else "idle"
		if not player.is_on_floor():
			clip = "jump" if player.velocity.y > 0.0 else "fall"
		clip = AVATARS.GROUND_MOTION.prepare(avatar, animator, clip, motion, delta)
		if animator != null and animator.has_animation(clip) and animator.current_animation != clip:
			animator.play(clip, 0.14)
	_camera_orbit.update(camera, pivot, player, look_pitch - pivot.rotation.x, delta)

func _bail() -> void:
	wipeout.start(player, rider, skate.bail_impact, skate.bail_surface_normal, skate.bail_spin, use_physics_ragdoll)
	_drop_board()
	_set_skating(false)
	player.set_physics_process(false)
	avatar.hide()
	rider.show()
	_trick_notice_time = 0.0
	trick_notice.hide()
	if skate.grind_balance_bail:
		controls.text = "  Lost your balance! Getting back up..."
		return
	controls.text = "  Sideways landing! Getting back up..." if skate.sideways_bail else ("  Board not ready for landing! Getting back up..." if skate.incomplete_board_bail else "  Wipeout! Getting back up...")

func _interact() -> void:
	if _bench_active():
		public_benches.stand()
		return
	if is_instance_valid(public_benches) and (not is_instance_valid(dropped_board) or not dropped_board.can_pick_up(player)) and public_benches.interact(): return
	if wipeout.active() or not player.is_on_floor():
		return
	if is_instance_valid(dropped_board):
		if dropped_board.try_pick_up(player):
			dropped_board = null
			_update_controls()
		return
	if not skating and visit != null and visit.interact():
		if visit.modal_open() or visit.celebration.active:
			_gamepad.suspend()
			player.gamepad_motion = Vector2.ZERO
		return
	_set_skating(not skating)

func _drop_board() -> void:
	dropped_board = LOOSE_BOARD.new()
	dropped_board.drop_from_impact(self, player, rider._board.global_transform, skate.bail_impact,
		skate.bail_surface_normal, skate.bail_spin, wipeout.direction)
	rider._board.hide()

func _recover_lost_board() -> void:
	var at := dropped_board.global_position
	if at.y > void_reset_y and absf(at.x) <= player.world_bounds.x and absf(at.z) <= player.world_bounds.y:
		return
	dropped_board.queue_free()
	dropped_board = LOOSE_BOARD.new()
	var safe := spawn.global_position + Vector3(1.0, 0.12, -1.0)
	dropped_board.drop(self, player, Transform3D(Basis.IDENTITY, safe), Vector3.ZERO, Vector3.ZERO)

func _finish_wipeout() -> void:
	avatar.rotation.y = atan2(wipeout.direction.x, wipeout.direction.z) - player.rotation.y
	wipeout.finish(rider)
	rider.hide()
	avatar.show()
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	_update_controls()

func _reset_preview() -> void:
	if _bench_active(): public_benches.stand()
	_interact_requested = false
	if is_instance_valid(dropped_board):
		dropped_board.queue_free()
		dropped_board = null
	_trick_notice_time = 0.0
	trick_notice.hide()
	wipeout.finish(rider)
	rider.hide()
	avatar.show()
	player.set_physics_process(true)
	avatar.rotation.z = 0.0
	_update_controls()
	_set_skating(false)
	player.global_position = spawn.global_position
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	look_pitch = -0.28
	_camera_orbit.reset()
	_apply_pitch()
