extends "res://game/interiors/room.gd"

const VET_LAYOUT := preload("res://game/vet/room_layout.tscn")
const CLERK_PROMPT := "Talk to the vet"
const VISIT := preload("res://game/vet/puppy_visit.gd")
const PAW_VISIT := preload("res://game/vet/paw_visit.gd")
const VARIED_VISIT := preload("res://game/vet/varied_visit.gd")
const VISIT_PROMPT := "Help the puppy"
var _pet_species_index := 0
var _visit: Node3D

func setup(room_id: String, room_host: Node3D, body_player: CharacterBody3D, room_hud: CanvasLayer) -> void:
	super.setup(room_id,room_host,body_player,room_hud)
	room_host.camera_tight = true
	if not OS.has_feature("web") and get_tree().get_meta("vet_paw_playtest",false):
		_visit=PAW_VISIT.new()
	elif not OS.has_feature("web") and get_tree().get_meta("vet_wash_fixture",false):
		_visit=VISIT.new()
	else:
		_visit=VARIED_VISIT.new()
	add_child(_visit)
	_visit.configure(host,player,art.get_node("JobStations/StationComfortPet/Puppy"),_account())

func interaction_prompt() -> String:
	if is_instance_valid(_visit) and not is_modal_open() and not seated and _visit.near_station():
		return VISIT_PROMPT
	return super.interaction_prompt()

func is_modal_open() -> bool:
	return (is_instance_valid(_visit) and _visit.focused) or super.is_modal_open()

func close_modal() -> void:
	if is_instance_valid(_visit) and _visit.focused:
		_visit.leave_station()
		return
	super.close_modal()

func handle_vet_visit_input(event: InputEvent) -> bool:
	if is_instance_valid(_visit):
		if _visit.handle(event): return true
		if not seated and not is_modal_open() and _visit.try_open_pointer(event): return true
	if active_panel!="vet" or not event is InputEventJoypadButton or not event.pressed: return false
	var focused:=get_viewport().gui_get_focus_owner()
	match event.button_index:
		JOY_BUTTON_B:
			close_modal()
			return true
		JOY_BUTTON_A:
			if focused is Button and not focused is OptionButton and panel.is_ancestor_of(focused) and not focused.disabled:
				focused.pressed.emit()
				return true
		JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN:
			var buttons: Array[Button]=[]
			for child in fields.get_children():
				if child is Button and not child.disabled: buttons.append(child)
			if not buttons.is_empty():
				var index:=buttons.find(focused)
				buttons[clampi(index+(1 if event.button_index==JOY_BUTTON_DPAD_DOWN else -1),0,buttons.size()-1)].grab_focus()
				return true
	return false


func _room_title(key: String) -> String:
	return "Willowbrook Vet" if key == "vet" else ""

func _new_room_art() -> ART:
	return VET_LAYOUT.instantiate() as ART

func _welcomes_visitors() -> bool:
	return true

func _publishes_sitting() -> bool:
	return true

func _clerk_prompt() -> String:
	return CLERK_PROMPT

func _interact_room_specific(prompt: String) -> bool:
	if prompt==VISIT_PROMPT:
		_visit.enter_station()
		return true
	if prompt != CLERK_PROMPT: return false
	_vet_menu()
	return true

func _refresh_hire_menu() -> void:
	if active_panel == "vet": _vet_menu(false)
	else: super._refresh_hire_menu()

func _on_room_pet_success(operation: String) -> void:
	if active_panel == "vet" and operation == "adopt": _vet_menu()

func _vet_menu(reset := true) -> void:
	var account := _account()
	_open_panel("vet","Willowbrook Vet","Care for a puppy on the rug, or adopt a pet for 8 Stars.",reset)
	if is_instance_valid(_visit):
		if _visit.active():
			_button("Keep helping",func(): close_modal()).grab_focus()
			_button("End clinic shift",func():
				var helped: int=_visit.visits
				var earned: int=_visit.paid
				close_modal()
				_visit.end_shift()
				feedback("Clinic shift ended. Helped %d. Earned %d Stars." % [helped,earned])
			)
		else:
			var begin:=_button("Start clinic shift",func():
				close_modal()
				_visit.start_shift()
				feedback("Meet the puppy by the rug on the right. No rush.")
			)
			begin.disabled=account!=null and not account.admitted
			if not begin.disabled: begin.grab_focus()
	var current := _pet_state()
	_label("Owned pets: %d" % current.get("owned",[]).size())
	if account!=null and (not account.has_method("pets_available") or not account.pets_available()):
		_label("Online pet adoption is unavailable on this server.")
		return
	var kinds := OptionButton.new()
	kinds.fit_to_longest_item=false
	fields.add_child(kinds)
	for kind: String in PETS.SPECIES: kinds.add_item(PETS.display(kind))
	kinds.select(_pet_species_index)
	kinds.item_selected.connect(func(index: int): _pet_species_index=index)
	var adopt := _button("Adopt · 8 stars",func():
		var kind: String=PETS.SPECIES[kinds.selected]
		if account!=null:
			_online_pet_action("pets","adopt",kind)
			return
		var next := _snapshot()
		if int(next.get("stars",0))<PETS.COST:
			feedback("You need 8 stars to adopt.")
			return
		var state := PETS.state(next)
		state.owned.append({"id":Crypto.new().generate_random_bytes(12).hex_encode(),"species":kind})
		next.stars-=PETS.COST
		next.pet={}
		next.pets=state
		if _commit(next,"Your %s was adopted!" % PETS.display(kind)): _vet_menu()
	)
	adopt.disabled=(account.saved_stars() if account!=null else int(_snapshot().get("stars",0)))<PETS.COST
