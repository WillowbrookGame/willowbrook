extends SceneTree
## Local-only companion playtest. All adoptions and progress stay in memory.
const PETS := preload("res://game/pets/catalog.gd")
const PROFILE := preload("res://game/progression/profile.gd")
var profile := PROFILE.new("")
var panel: PanelContainer
var choice: OptionButton
var follow: Button
var close_up: Button
var portrait: Camera3D
var status: Label

func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	if OS.has_feature("web"):
		quit(1)
		return
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override","")
	set_meta("willowbrook_separate_profile",true)
	set_meta("fishing_save_override","")
	var data := profile.snapshot()
	data.home = {"plot":0,"variant":"family"}
	data.stars = 32
	data.pets = {"owned":[],"activeId":"dog"}
	for kind: String in PETS.SPECIES:
		data.pets.owned.append({"species":kind,"id":kind})
	profile.commit(data)
	root.title = "Willowbrook  •  Pet playtest"
	root.msaa_3d = Viewport.MSAA_4X
	var layer := CanvasLayer.new()
	layer.layer = 12
	root.add_child(layer)
	panel = PanelContainer.new()
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.position.y = 10
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	panel.add_child(row)
	status = Label.new()
	status.theme_type_variation = &"MenuTitle"
	row.add_child(status)
	_button(row,"‹",_cycle.bind(-1),KEY_BRACKETLEFT)
	choice = OptionButton.new()
	row.add_child(choice)
	choice.focus_mode = Control.FOCUS_NONE
	for kind: String in PETS.SPECIES:
		choice.add_item(PETS.display(kind))
	choice.item_selected.connect(_choose)
	_button(row,"›",_cycle.bind(1),KEY_BRACKETRIGHT)
	follow = _button(row,"",_toggle,KEY_P)
	close_up = _button(row,"Pet camera",_toggle_camera,KEY_F)
	close_up.toggle_mode = true
	profile.changed.connect(_refresh)
	_refresh()
	change_scene_to_file("res://game/town.tscn")

func _button(row: Control, caption: String, handler: Callable, key: Key) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(42,40)
	button.pressed.connect(handler)
	var event := InputEventKey.new()
	event.physical_keycode = key
	button.shortcut = Shortcut.new()
	button.shortcut.events = [event]
	row.add_child(button)
	return button

func _refresh() -> void:
	var kind := PETS.active_species(profile.snapshot().pets)
	if not kind.is_empty(): choice.select(PETS.SPECIES.find(kind))
	follow.text = "Follow me" if kind.is_empty() else "Stay home"
	close_up.disabled = kind.is_empty()
	if kind.is_empty():
		close_up.button_pressed = false
		_toggle_camera()
	status.text = "  PET  %02d / %d  " % [choice.selected+1,PETS.SPECIES.size()]

func _cycle(direction: int) -> void:
	_choose(posmod(choice.selected+direction,PETS.SPECIES.size()))

func _choose(index: int) -> void:
	var next := profile.snapshot()
	next.pets.activeId = PETS.SPECIES[index] if index>=0 else null
	profile.commit(next)

func _toggle() -> void:
	_choose(choice.selected if profile.snapshot().pets.activeId==null else -1)

func _toggle_camera() -> void:
	close_up.text = "Player camera" if close_up.button_pressed else "Pet camera"

func _process(delta: float) -> bool:
	if not is_instance_valid(panel): return false
	panel.visible = is_instance_valid(current_scene) and is_instance_valid(current_scene.get("outdoor_pets")) and not current_scene.zone_modal
	if not panel.visible or not close_up.button_pressed or not current_scene.outdoor_pets.following():
		if is_instance_valid(portrait) and portrait.current:
			portrait.clear_current()
			if is_instance_valid(current_scene) and is_instance_valid(current_scene.get("camera")):
				current_scene.camera.make_current()
		return false
	if not is_instance_valid(portrait):
		portrait = Camera3D.new()
		portrait.fov = 39
		current_scene.add_child(portrait)
	portrait.make_current()
	var pet: Node3D = current_scene.outdoor_pets._outside
	var focus := pet.global_position+Vector3.UP*.37
	var arm := pet.global_basis.orthonormalized()*Vector3(-1.29,.52,1.78)
	if portrait.global_position.distance_squared_to(focus)<10.0:
		arm = (portrait.global_position-focus).lerp(arm,1.0-exp(-14.0*delta)).normalized()*arm.length()
	portrait.global_position = focus+arm
	portrait.look_at(focus)
	return false
