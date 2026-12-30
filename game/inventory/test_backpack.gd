extends SceneTree
const TOWN := preload("res://game/town.tscn")
const BAG := preload("res://game/inventory/backpack.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	if not ok:
		errors += 1
		push_error(why)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	for down: bool in [true,false]:
		event.pressed = down
		root.push_input(event)

func pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 79
	event.button_index = code
	for down: bool in [true,false]:
		event.pressed = down
		root.push_input(event)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	if not OS.get_user_data_dir().contains("backpack-fixture-"):
		push_error("Use an isolated backpack-fixture- profile.")
		quit(1)
		return
	var file := "user://backpack-regression.cfg"
	var legacy := ConfigFile.new()
	legacy.set_value("profile","version",1)
	legacy.set_value("profile","data",{"stars":27,"fish":["tetra"]})
	check(legacy.save(file) == OK,"Can write a legacy fixture without a backpack")
	set_meta("willowbrook_save_override",file)
	change_scene_to_packed(TOWN)
	await scene_changed
	await frames(8)
	var town := current_scene
	var backpack = town.backpack
	check(town.profile.get_stars() == 27 and backpack.model.snapshot().items.is_empty(),"Existing profile preserves wallet and opens with empty backpack")
	# Simulate the account refresh on either side of the ferry crossing.
	var ferry = town.ferry_link
	town.ferry_link = {"on_island": true}
	backpack._bind_profile()
	check(not backpack.launcher.visible,"Reconnecting at the beach leaves room for Fish Book")
	town.ferry_link = ferry
	backpack._bind_profile()
	check(backpack.launcher.visible,"Backpack is available again in Town")
	var tap_zone: Vector2 = backpack.launcher.get_global_rect().get_center()
	for down: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.pressed = down
		event.position = tap_zone
		root.push_input(event,true)
	check(backpack.is_open() and town.player.movement_locked,"Touch opens backpack and suspends world controls")
	check(backpack.slots.size() == BAG.SLOT_COUNT and backpack.grid.columns == 4 and backpack.slots[0].disabled,"Empty backpack renders a four-column grid of empty slots")
	key(KEY_ESCAPE)
	check(not backpack.is_open() and not town.player.movement_locked,"Close releases world controls")
	check(not backpack.model.choose("jetpack"),"Cannot select unowned gear")
	for id: String in BAG.SAMPLES:
		var point: Vector3 = BAG.SAMPLES[id].spot
		town.player.global_position = Vector3(point.x,.04,point.z)
		town.player.velocity = Vector3.ZERO
		await frames(8)
		check(town._interaction_text() == "Pick up "+str(BAG.CATALOG[id].name),"Town exposes the real nearby pickup: "+id)
		key(KEY_E)
		await frames(3)
		check(backpack.model.snapshot().items.get(id,0) == BAG.SAMPLES[id].quantity,"Nearby interaction puts item in the backpack: "+id)
		check(not backpack.model.collect_sample(id),"One-time pickup cannot be duplicated")
	pad(JOY_BUTTON_Y)
	check(backpack.is_open() and backpack.item_ids.size() == 2,"Controller opens the populated backpack grid")
	check(backpack._slot_icons[0].texture != null and backpack._slot_icons[1].texture != null and backpack._slot_icons[0].texture != backpack._slot_icons[1].texture and backpack._slot_counts[1].text.ends_with("3"),"Icon slots show distinct items and the stack quantity")
	var stick := InputEventJoypadMotion.new()
	stick.device = 79
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = .9
	root.push_input(stick)
	stick.axis_value = 0.0
	root.push_input(stick)
	pad(JOY_BUTTON_A)
	check(backpack.model.snapshot().selected == "garden_seeds","Controller selects a second item to carry")
	pad(JOY_BUTTON_B)
	check(not backpack.is_open(),"Controller closes backpack")
	key(KEY_I)
	check(backpack.is_open(),"Keyboard also opens backpack")
	backpack.slots[1].pressed.emit()
	backpack.select_button.pressed.emit()
	check(backpack.model.snapshot().selected.is_empty(),"Put Away clears selection without removing stock")
	key(KEY_LEFT)
	key(KEY_ENTER)
	check(backpack._slot_marks[0].visible,"Keyboard selects and marks the carried item")
	pad(JOY_BUTTON_B)
	remove_meta("willowbrook_profile")
	change_scene_to_packed(TOWN)
	await scene_changed
	await frames(3)
	town = current_scene
	var after: Dictionary = town.backpack.model.snapshot()
	check(after.selected == "field_notebook" and after.items == {"field_notebook":1,"garden_seeds":3} and after.collected.size() == 2,"Items, selection, and pickup flags survive reload")
	check(town.profile.get_stars() == 27 and town.profile.snapshot().fish == ["tetra"],"The Backpack does not alter Stars or fishing storage")
	if errors == 0: print("PASS Town backpack: controls, picking up, stacking, carrying, putting away, reload, legacy profile")
	quit(errors)
