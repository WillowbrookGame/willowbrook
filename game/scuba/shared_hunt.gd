extends "res://game/scuba/stolen_equipment.gd"
## Streamed view of the server's current visit. The beach controller owns
## movement and the only camera. The server owns calls, catches and prizes.
const Rotation := preload("res://game/scuba/reef_rotation.gd")
const Tap := preload("res://game/scuba/glass_tap.gd")
var shore
var sound := AudioStreamPlayer.new()
var notice := Label.new()
var remaining := 0.
var area := Vector2.ZERO
var pad := false

func attach(controller) -> void:
	shore=controller
	bind(shore.net)
	add_child(sound)
	sound.volume_db=-11
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size",21)
	notice.add_theme_color_override("font_outline_color",Color.BLACK)
	notice.add_theme_constant_override("outline_size",5)
	notice.hide()
	meter.hide()
	shore.panel.add_child(notice)
	shore.panel.add_child(meter)
	for i in 2: meter.buttons[i].pressed.connect(act.bind(i))

func _exit_tree() -> void:
	meter.queue_free()
	notice.queue_free()

func _free() -> bool:
	return shore.phase=="swim" and shore.equipped and not shore.town._world_input_blocked()

func _can_play() -> bool:
	return _free() and session.admitted

func _mask() -> int:
	return session.gear_log

func _play(move: int) -> void:
	# Town's regular pose would take the diver out of the server's Reef.
	shore._pose()
	session._send_packet({"type":"gearPlay","cycle":cycle,"found":found,
		"turn":state.turn,"step":state.step,"move":move})

func _chime(pitch: float) -> void:
	if not sound.stream: sound.stream=Tap.make()
	sound.pitch_scale=pitch
	sound.play()

func _banner(text: String) -> void:
	notice.text=text
	remaining=3.
	notice.show()

func _announce() -> void:
	if distance<16.:
		announced=true
		_banner("Pockets has the gear! Swim closer and watch her paws.")

func _focus(_p: Vector3) -> void:
	# Slide the shoulder camera sideways so the swimmer doesn't cover
	# the paws. Never steer or change the player's heading.
	var target: Vector3=to_global(state.point)-shore.body.global_position
	var local:=target.rotated(Vector3.UP,-shore.town.look_yaw)
	if framing<.01: shoulder=-1. if local.x<0 else 1.
	_frame_target=(1.-smoothstep(6.,10.,distance))*smoothstep(-1.5,1.6,-local.z)

func follow(dt: float,here: Vector3,slot: Dictionary,seconds: float) -> void:
	remaining=maxf(0.,remaining-dt)
	if remaining<=0.: notice.hide()
	var size:=get_viewport().get_visible_rect().size
	var gamepad: bool=shore.town._gamepad.device>=0
	if area!=size or pad!=gamepad:
		area=size
		pad=gamepad
		meter.fit(1.,area,not pad and DisplayServer.is_touchscreen_available(),area.x-32.)
		notice.position=Vector2(0.,86.)
		notice.size=Vector2(area.x,62.)
	_advance(dt,not _free(),Rotation.view(slot,seconds),here,shore.town.camera.global_position,pad,false)

func command(input: InputEvent) -> bool:
	if not meter.is_visible_in_tree() or not active: return false
	var side:=-1
	if input is InputEventScreenTouch and input.pressed:
		for i in 2:
			if meter.buttons[i].visible and meter.buttons[i].get_global_rect().has_point(input.position):
				side=i
	elif input is InputEventKey and input.pressed and not input.echo:
		side=[KEY_Q,KEY_E].find(input.physical_keycode)
	elif input is InputEventJoypadButton and input.pressed:
		if shore.town._gamepad.device not in [-1,input.device]: return false
		side=[JOY_BUTTON_B,JOY_BUTTON_X].find(input.button_index)
	if side<0 or not meter.buttons[side].visible: return false
	act(side)
	return true
