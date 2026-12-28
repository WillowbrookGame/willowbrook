extends "res://game/interiors/room.gd"

const LIBRARY_LAYOUT := preload("res://game/library/room_layout.tscn")
const SHELVING := preload("res://game/library/shelving_preview.gd")
var entrance
var shelving: SHELVING
const CLERK_PROMPT := "Talk to the librarian"

func setup(room_id: String, room_host: Node3D, body_player: CharacterBody3D, room_hud: CanvasLayer) -> void:
	super.setup(room_id,room_host,body_player,room_hud)
	# The spawn faces inward. Start inside the doorway before physics can
	# shorten the boom, then let the normal camera open up as space allows.
	if not entrance: room_host.camera_tight = true
	var account := _account()
	if not OS.has_feature("web") or (account != null and account.library_shelving_available()):
		if is_instance_valid(job_art):
			if is_instance_valid(job_art.panel): job_art.panel.queue_free()
			job_art.queue_free()
			job_art = null
		art.get_node("JobStations").queue_free()
		shelving = SHELVING.new()
		shelving.name = "LibraryShelvingPreview"
		add_child(shelving)
		shelving.setup(self,account if OS.has_feature("web") else null)

func _room_title(key: String) -> String:
	return "Willowbrook Library" if key == "library" else ""

func _new_room_art() -> ART:
	var layout = LIBRARY_LAYOUT.instantiate()
	if entrance:
		layout.walk_in = entrance.pieces.front()
		# Town already owns the world lighting.
		layout.get_node("RoomEnvironment").free()
		layout.get_node("RoomLight").free()
	return layout

func _welcomes_visitors() -> bool:
	return true

func _publishes_sitting() -> bool:
	return true

func _clerk_prompt() -> String:
	return CLERK_PROMPT

func _near_exit() -> bool:
	return entrance.can_open() if entrance else super._near_exit()


func interaction_prompt() -> String:
	if entrance and _near_exit() and not is_modal_open() and not seated: return "Open door"
	if is_instance_valid(shelving) and not is_modal_open() and not seated and not _near_exit():
		var task := shelving.prompt()
		if not task.is_empty(): return task
		# Suppress only the retired Library work prompts on builds with the shelving station.
		var legacy := super.interaction_prompt()
		if legacy in ["Sit down","Lie down",CLERK_PROMPT]: return legacy
		return CLERK_PROMPT if _near_clerk() else ""
	return super.interaction_prompt()

func _interact_room_specific(prompt: String) -> bool:
	if entrance and prompt == "Open door":
		entrance.open()
		return true
	if is_instance_valid(shelving) and prompt == shelving.prompt() and shelving.interact(): return true
	if prompt != CLERK_PROMPT: return false
	_library_menu()
	return true

func _refresh_hire_menu() -> void:
	if active_panel == "library": _library_menu(false)
	else: super._refresh_hire_menu()

func _library_menu(reset := true) -> void:
	var hired: bool = _memberships(_snapshot()).has("library")
	_open_panel("library","Willowbrook Library","Return books to the shelves. Start at the book cart by the entrance." if hired else "Want to help shelve books? Ask about a library job.",reset)
	_hire_button("library")
