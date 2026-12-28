extends "res://game/interiors/room.gd"

const SALON_LAYOUT := preload("res://game/salon/room_layout.tscn")
const CLERK_PROMPT := "Talk to the stylist"
const STYLE_PROMPT := "Style the customer's hair"
const STYLE := preload("res://game/salon/styling_shift.gd")
var styling: STYLE

func setup(room_id: String, room_host: Node3D, body_player: CharacterBody3D, room_hud: CanvasLayer) -> void:
	super.setup(room_id,room_host,body_player,room_hud)
	# Start inside the closed doorway before the usual camera probe updates.
	room_host.camera_tight = true
	var account := _account() if OS.has_feature("web") else null
	if OS.has_feature("web") and (account == null or not account.salon_styling_available()): return
	if is_instance_valid(job_art):
		if is_instance_valid(job_art.panel): job_art.panel.queue_free()
		job_art.queue_free()
		job_art = null
	art.get_node("JobStations").queue_free()
	art.get_node("RightStylingChair/Model").hide()
	styling = STYLE.new()
	styling.name = "SalonStyling"
	add_child(styling)
	styling.configure(self,host,player,account)

func interaction_prompt() -> String:
	if is_instance_valid(styling) and not is_modal_open() and not seated:
		styling.set_hired(_memberships().has("salon"))
		if styling.near(): return STYLE_PROMPT
	return super.interaction_prompt()

func is_modal_open() -> bool:
	return (is_instance_valid(styling) and styling.focused) or super.is_modal_open()

func close_modal() -> void:
	if is_instance_valid(styling) and styling.focused:
		styling.close()
		return
	super.close_modal()

func handle_salon_input(event: InputEvent) -> bool:
	return is_instance_valid(styling) and styling.handle(event)

func _work_menu(reset := true) -> void:
	if not is_instance_valid(styling):
		super._work_menu(reset)
		return
	_open_panel("job","Beauty Salon","Brush and style one customer at a time. Use the right-hand chair when you're hired.",reset)
	if _memberships().has("salon"):
		_label("You're hired. Style a customer at the chair for 1 Star.")
	else:
		_hire_button("salon")

func _room_title(key: String) -> String:
	return "Beauty Salon" if key == "salon" else ""

func _new_room_art() -> ART:
	return SALON_LAYOUT.instantiate() as ART

func _publishes_sitting() -> bool:
	return true

func _desk() -> Vector3:
	return Vector3(0,0,-3.5)

func _clerk_prompt() -> String:
	return CLERK_PROMPT

func _interact_room_specific(prompt: String) -> bool:
	if prompt == STYLE_PROMPT and is_instance_valid(styling):
		styling.open()
		return true
	if prompt != CLERK_PROMPT: return false
	_work_menu()
	return true

func _near_clerk() -> bool:
	var actor := art.conversation_actor
	if not is_instance_valid(actor):
		return false
	var at := player.global_position
	var npc_at := actor.global_position
	# Remain on the public side of the desk. Eye-level sight crosses low counters,
	# but not partitions, cabinets, or walls.
	if at.z <= npc_at.z + .45:
		return false
	# Keep the established approach from the public side of reception.
	# The customer aisle can talk across it; keep the rest of the sight checks.
	if absf(at.x) <= 1.6 and player.position.z >= -4.24 and player.position.z <= -1.8:
		return PROX.visible_from(self,at,npc_at,4.3,to_global(Vector3(0,0,-4.24)),[player.get_rid()])
	return PROX.visible_from(self,at,npc_at,4.3,npc_at,[player.get_rid()])
