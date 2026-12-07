extends "res://game/interiors/room.gd"

const CAFE_LAYOUT := preload("res://game/cafe/room_layout.tscn")
const CLERK_PROMPT := "Talk to the barista"
const SERVICE := preload("res://game/cafe/kitchen_world.gd")
const PREP_PROMPT := "Use prep station"
var _world: Node3D
var _start_shift_button: Button

func setup(room_id: String, room_host: Node3D, body_player: CharacterBody3D, room_hud: CanvasLayer) -> void:
	super.setup(room_id,room_host,body_player,room_hud)
	# Spawn just inside the solid doors, before the first camera physics query.
	room_host.camera_tight = true
	_world=SERVICE.new()
	add_child(_world)
	_world.configure(host,player,_account())

func interaction_prompt() -> String:
	if is_instance_valid(_world) and not is_modal_open() and not seated and _world.near_station():
		return PREP_PROMPT
	return super.interaction_prompt()

func _room_title(key: String) -> String:
	return "Sunny Cafe" if key == "cafe" else ""

func _new_room_art() -> ART:
	return CAFE_LAYOUT.instantiate() as ART

func _fallback_seats() -> Array:
	return [Vector3(-3.65,0,3.6),Vector3(3.65,0,3.6)]

func _publishes_sitting() -> bool:
	return true

func _desk() -> Vector3:
	return Vector3(4.5,0,-3.7)

func _clerk_prompt() -> String:
	return CLERK_PROMPT

func _interact_room_specific(prompt: String) -> bool:
	if prompt==PREP_PROMPT:
		_world.enter_station()
		return true
	if prompt!=CLERK_PROMPT: return false
	_show_shift_menu()
	return true

func _show_shift_menu() -> void:
	var running: bool=_world.active
	var copy := "Clock in, then walk behind the left counter to the prep station."
	if running: copy="Your shift is running. Use the prep station, or end your shift whenever you're ready."
	else: copy+=" Earn 2 Stars for single orders and 3 for a completed combo. Work as long as you like."
	if _world.save_failed: copy="Your Stars haven't been confirmed. Retry the handoff save."
	if not _world.online_problem.is_empty(): copy=_world.online_problem
	_open_panel("cafe_shift", "Sunny Cafe", copy)
	if _world.save_failed:
		_button("Retry saving Stars",func(): _world._settle(); _show_shift_menu()).grab_focus()
		_button("End shift",_end_world_shift)
		return
	if not _world.online_problem.is_empty():
		_button("End shift",_end_world_shift).grab_focus()
		return
	_start_shift_button=_button("Keep working" if running else "Start kitchen shift", _start_world_shift)
	_start_shift_button.grab_focus()
	if running: _button("End shift",_end_world_shift)

func _start_world_shift() -> void:
	close_modal()
	if not _world.active: _world.start_shift(true)

func _end_world_shift() -> void:
	var stars: int=_world.paid_stars
	var served: int=_world.model.served
	close_modal()
	_world.end_shift()
	feedback("Shift ended. Served %d. Earned %d Stars." % [served,stars])

func is_modal_open() -> bool:
	return (is_instance_valid(_world) and _world.focused) or super.is_modal_open()

func close_modal() -> void:
	if is_instance_valid(_world) and _world.focused:
		_world.leave_station()
		return
	super.close_modal()

func handle_cafe_shift_input(event: InputEvent) -> bool:
	if is_instance_valid(_world) and _world.handle(event): return true
	if active_panel=="cafe_shift" and event is InputEventJoypadButton:
		if event.pressed:
			if event.button_index==JOY_BUTTON_A:
				var focused_button:=get_viewport().gui_get_focus_owner() as Button
				if is_instance_valid(focused_button) and panel.is_ancestor_of(focused_button): focused_button.pressed.emit()
			elif event.button_index==JOY_BUTTON_B: close_modal()
			elif event.button_index in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_UP]:
				var enabled: Array[Button]=[]
				for child in fields.get_children():
					if child is Button and not child.disabled: enabled.append(child)
				if not enabled.is_empty():
					var i:=enabled.find(get_viewport().gui_get_focus_owner())
					i=clampi(i+(1 if event.button_index==JOY_BUTTON_DPAD_DOWN else -1),0,enabled.size()-1)
					enabled[i].grab_focus()
		return true
	return false
