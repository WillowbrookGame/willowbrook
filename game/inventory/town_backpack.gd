extends Node3D
## Town's first local backpack UI. Real purchases and gear effects are separate.
const BAG := preload("res://game/inventory/backpack.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const FIT := preload("res://game/hud_fit.gd")
var host: Node3D
var player: CharacterBody3D
var model: BAG
var launcher: Button
var shade: ColorRect
var panel: PanelContainer
var item_list: ItemList
var title: Label
var details: Label
var select_button: Button
var close_button: Button
var item_ids: Array[String] = []
var pickups := {}
var _browser_scope := ""

func setup(world: Node3D, walker: CharacterBody3D, hud: CanvasLayer) -> void:
	host = world
	player = walker
	var profile: RefCounted = host.profile
	if OS.has_feature("web"):
		_browser_scope = _account_scope()
		profile = PROFILE.new("user://backpack-%s.cfg" % _browser_scope.sha256_text()) if not _browser_scope.is_empty() else null
	model = BAG.new(profile)
	if profile == null:
		return
	_build_ui(hud)
	for id: String in BAG.SAMPLES:
		var sample: Dictionary = BAG.SAMPLES[id]
		var prop := Node3D.new()
		add_child(prop)
		prop.position = sample.spot
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(.48,.12,.34) if id == "field_notebook" else Vector3(.30,.16,.24)
		mesh.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = sample.color
		mesh.material_override = material
		prop.add_child(mesh)
		var sign := Label3D.new()
		sign.text = BAG.CATALOG[id].name
		sign.position.y = .48
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.pixel_size = .005
		prop.add_child(sign)
		pickups[id] = prop
	profile.changed.connect(_refresh)
	_refresh()

func _account_scope() -> String:
	var session := get_node_or_null("/root/WillowbrookBrowserSession")
	return str(session.get("skyhill_progress_scope")) if is_instance_valid(session) else ""

func _available() -> bool:
	return model != null and model.profile != null and (not OS.has_feature("web") or _account_scope() == _browser_scope)

func nearest_pickup() -> String:
	if not _available() or not player.is_on_floor() or is_open(): return ""
	var nearest := ""
	var best := 1.7*1.7
	for id: String in pickups:
		var prop: Node3D = pickups[id]
		var distance := prop.global_position.distance_squared_to(player.global_position)
		if prop.visible and distance < best:
			best = distance
			nearest = id
	return nearest

func prompt() -> String:
	var id := nearest_pickup()
	return "" if id.is_empty() else "Pick up "+str(BAG.CATALOG[id].name)

func pickup() -> bool:
	var id := nearest_pickup()
	if id.is_empty(): return false
	if model.collect_sample(id):
		launcher.text = "Backpack  •  New item"
	else:
		launcher.text = "Backpack  •  Try again"
	return true

func is_open() -> bool:
	return is_instance_valid(shade) and shade.visible

func toggle() -> void:
	if is_open():
		close()
	elif _available() and not host._world_input_blocked() and host.can_open_network_menu() and player.is_on_floor() and not host.flight_deck.riding and (host.vehicles == null or not host.vehicles.is_driving()):
		host._release_look()
		host.set_zone_modal(true)
		shade.show()
		_refresh()
		if not item_ids.is_empty(): item_list.grab_focus()
		else: close_button.grab_focus()

func close() -> void:
	if not is_open(): return
	shade.hide()
	host.set_zone_modal(false)

func navigate(direction: int) -> void:
	if item_ids.is_empty(): return
	var current := _index()
	var index := wrapi(current + direction,0,item_ids.size())
	item_list.select(index)
	item_list.ensure_current_is_visible()
	_update_details()

func choose_current() -> void:
	if not is_open() or not _available() or not player.is_on_floor(): return
	var index := _index()
	if index < 0: return
	var id := item_ids[index]
	if not model.choose("" if model.snapshot().selected == id else id):
		details.text = "Could not save that change. Try again."

func _index() -> int:
	var selected := item_list.get_selected_items()
	return -1 if selected.is_empty() else selected[0]

func _refresh() -> void:
	var bag := model.snapshot()
	for id in pickups:
		pickups[id].visible = id not in bag.collected
	launcher.text = "Backpack  •  %d" % bag.items.size() if not bag.items.is_empty() else "Backpack"
	var old := item_ids[_index()] if _index() >= 0 else ""
	item_list.clear()
	item_ids.clear()
	for id: String in BAG.CATALOG:
		if bag.items.has(id):
			item_ids.append(id)
			var label: String = BAG.CATALOG[id].name
			item_list.add_item("%s ×%d%s" % [label,bag.items[id],"  •  Carried" if bag.selected == id else ""])
	if not item_ids.is_empty():
		item_list.select(maxi(0,item_ids.find(old)))
	_update_details()

func _update_details() -> void:
	var index := _index()
	select_button.disabled = index < 0
	if index < 0:
		details.text = "Your backpack is empty. Try the sample pickups near the Town spawn."
		select_button.text = "Carry"
	else:
		var id := item_ids[index]
		details.text = BAG.CATALOG[id].details
		select_button.text = "Put Away" if model.snapshot().selected == id else "Carry"

func _build_ui(hud: CanvasLayer) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	launcher = Button.new()
	launcher.name = "BackpackButton"
	launcher.focus_mode = Control.FOCUS_NONE
	hud.add_child(launcher)
	launcher.pressed.connect(toggle)
	shade = ColorRect.new()
	shade.name = "BackpackPanel"
	shade.color = Color(.04,.09,.115,.67)
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	center.add_child(panel)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#193544")
	skin.border_color = Color("#527d83")
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel",skin)
	var cols := VBoxContainer.new()
	panel.add_child(cols)
	cols.add_theme_constant_override("separation",8)
	title = Label.new()
	title.text = "Backpack"
	cols.add_child(title)
	item_list = ItemList.new()
	cols.add_child(item_list)
	item_list.item_selected.connect(func(_i: int): _update_details())
	item_list.item_activated.connect(func(_i: int): choose_current())
	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cols.add_child(details)
	var actions := HBoxContainer.new()
	cols.add_child(actions)
	select_button = Button.new()
	close_button = Button.new()
	close_button.text = "Close"
	for button: Button in [select_button,close_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
	select_button.pressed.connect(choose_current)
	close_button.pressed.connect(close)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var scale_hint := FIT.touch_scale(get_viewport()) if FIT.touch_available() else FIT.physical_scale(get_viewport())
	var s := clampf(minf(scale_hint,view.y/290.0),.8,5.0)
	launcher.position = Vector2(12,108)*s
	launcher.custom_minimum_size = Vector2(155,44)*s
	var style := panel.get_theme_stylebox("panel")
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side,12*s)
	panel.custom_minimum_size.x = minf(390*s,view.x-24*s)
	item_list.custom_minimum_size.y = minf(116*s,view.y*.34)
	for button: Button in [launcher,select_button,close_button]:
		button.add_theme_font_size_override("font_size",roundi(15*s))
		button.custom_minimum_size.y = 44*s
	title.add_theme_font_size_override("font_size",roundi(24*s))
	details.add_theme_font_size_override("font_size",roundi(15*s))
	item_list.add_theme_font_size_override("font_size",roundi(16*s))
