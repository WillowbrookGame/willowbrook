extends "res://game/interiors/room.gd"

const CAFE_LAYOUT := preload("res://game/cafe/room_layout.tscn")
const CLERK_PROMPT := "Talk to the barista"
const SHIFT_BOARD := preload("res://game/cafe/shift_board.gd")
const KITCHEN := preload("res://game/cafe/kitchen.gd")
var _shift: Control
var _shift_layer: CanvasLayer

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
	if prompt != CLERK_PROMPT: return false
	open_cafe_shift()
	return true

func open_cafe_shift(timing_demo := false) -> void:
	if is_instance_valid(_shift): return
	_shift_layer = CanvasLayer.new()
	_shift_layer.layer = 40
	add_child(_shift_layer)
	_shift = SHIFT_BOARD.new() if timing_demo else KITCHEN.new()
	_shift_layer.add_child(_shift)
	_shift.leave_requested.connect(close_modal)
	_shift.regular_job_requested.connect(_show_regular_job)
	if not timing_demo:
		_shift.timing_requested.connect(_show_timing_practice)
	host.set_zone_modal(true)

func _show_timing_practice() -> void:
	close_modal()
	open_cafe_shift(true)

func _show_regular_job() -> void:
	close_modal()
	_work_menu()

func is_modal_open() -> bool:
	return is_instance_valid(_shift) or super.is_modal_open()

func close_modal() -> void:
	if not is_instance_valid(_shift):
		super.close_modal()
		return
	_shift.hide()
	_shift_layer.queue_free()
	_shift = null
	_shift_layer = null
	host.set_zone_modal(false)

func handle_cafe_shift_input(event: InputEvent) -> bool:
	return is_instance_valid(_shift) and _shift.handle(event)
