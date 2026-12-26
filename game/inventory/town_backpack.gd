extends Node3D
## Outdoor backpack: local samples, owned flight gear, and a single equipped slot.
const BAG := preload("res://game/inventory/backpack.gd")
const FIT := preload("res://game/hud_fit.gd")
var host: Node3D
var player: CharacterBody3D
var model: BAG
var launcher: Button
var shade: ColorRect
var panel: PanelContainer
const COLUMNS := 4
const ICONS := {
	"field_notebook":preload("res://game/inventory/icons/notebook.svg"),
	"garden_seeds":preload("res://game/inventory/icons/seeds.svg"),
	"hang_glider":preload("res://game/inventory/icons/hang-glider.svg"),
	"jetpack":preload("res://game/inventory/icons/jetpack.svg"),
}
var grid: GridContainer
var capacity: Label
var item_name: Label
var slots: Array[Button] = []
var _slot_icons: Array[TextureRect] = []
var _slot_counts: Array[Label] = []
var _slot_marks: Array[Label] = []
var _index_selected := -1
var _slot_base: StyleBoxFlat
var _slot_hover: StyleBoxFlat
var _slot_focus: StyleBoxFlat
var title: Label
var details: Label
var select_button: Button
var close_button: Button
var shrink_button: Button
var item_ids: Array[String] = []
var pickups := {}
var _browser_scope := ""

func setup(world: Node3D, walker: CharacterBody3D, hud: CanvasLayer) -> void:
	host = world
	player = walker
	_build_ui(hud)
	for id: String in (BAG.SAMPLES.keys() if not host.beach else []):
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
	if OS.has_feature("web"):
		var account := get_node_or_null("/root/WillowbrookBrowserSession")
		if account != null and account.has_signal("flight_gear_changed"):
			account.flight_gear_changed.connect(_bind_profile)
	_bind_profile()

func _bind_profile() -> void:
	if model != null and model.profile != null:
		model.profile.changed.disconnect(_refresh)
	if OS.has_feature("web"):
		_browser_scope = _account_scope()
	model = BAG.new(BAG.for_world(get_tree(),host.profile))
	launcher.visible = _available()
	if not launcher.visible:
		close()
	else:
		model.profile.changed.connect(_refresh)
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

func _riding_elevator() -> bool:
	var deck: Variant = host.get("flight_deck") if not host.beach else null
	return deck != null and deck.riding

func equipped() -> String:
	return str(model.snapshot().selected) if _available() else ""

func is_open() -> bool:
	return is_instance_valid(shade) and shade.visible

func toggle() -> void:
	if is_open():
		close()
	elif _available() and not host._world_input_blocked() and host.can_open_network_menu() and player.is_on_floor() and not _riding_elevator() and (host.vehicles == null or not host.vehicles.is_driving()):
		host._release_look()
		host.set_zone_modal(true)
		shade.show()
		if shrink_button:
			shrink_button.visible = preload("res://game/tiny/ray.gd").unlocked(host)
		_refresh()
		if not item_ids.is_empty(): slots[_index_selected].grab_focus()
		else: close_button.grab_focus()

func use_ray() -> bool:
	if not is_open() or not shrink_button or not shrink_button.visible: return false
	shrink_button.pressed.emit()
	return true

func close() -> void:
	if not is_open(): return
	shade.hide()
	host.set_zone_modal(false)

func navigate(direction: Vector2i) -> void:
	if item_ids.is_empty(): return
	var current := maxi(0,_index_selected)
	var row := floori(float(current)/COLUMNS)
	var target := current
	if direction.x != 0:
		var first := row*COLUMNS
		var end := mini(first+COLUMNS,item_ids.size())
		target = wrapi(current+direction.x,first,end)
	elif direction.y != 0:
		var rows := ceili(float(item_ids.size())/COLUMNS)
		target = mini(wrapi(row+direction.y,0,rows)*COLUMNS+current%COLUMNS,item_ids.size()-1)
	_focus_slot(target)

func _focus_slot(index: int) -> void:
	if index < 0 or index >= item_ids.size(): return
	_index_selected = index
	slots[index].grab_focus()
	_update_details()

func choose_current() -> void:
	if not is_open() or not _available() or not player.is_on_floor(): return
	var index := _index_selected
	if index < 0: return
	var id := item_ids[index]
	if not model.choose("" if model.snapshot().selected == id else id):
		details.text = "Could not save that change. Try again."

func _refresh() -> void:
	var bag := model.snapshot()
	for id in pickups:
		pickups[id].visible = model.profile != null and id not in bag.collected
	launcher.text = "Backpack  •  %d" % bag.items.size() if not bag.items.is_empty() else "Backpack"
	var old := item_ids[_index_selected] if _index_selected >= 0 else ""
	item_ids.clear()
	for id: String in BAG.CATALOG:
		if bag.items.has(id): item_ids.append(id)
	_index_selected = -1 if item_ids.is_empty() else maxi(0,item_ids.find(old))
	capacity.text = "%d / %d slots" % [item_ids.size(),BAG.SLOT_COUNT]
	for index in slots.size():
		var id := item_ids[index] if index < item_ids.size() else ""
		slots[index].disabled = id.is_empty()
		slots[index].tooltip_text = "" if id.is_empty() else str(BAG.CATALOG[id].name)
		_slot_icons[index].texture = ICONS.get(id)
		_slot_counts[index].text = "×%d" % bag.items[id] if not id.is_empty() and bag.items[id] > 1 else ""
		_slot_marks[index].visible = not id.is_empty() and bag.selected == id
	_update_details()

func _update_details() -> void:
	var index := _index_selected
	for i in slots.size():
		slots[i].add_theme_stylebox_override("normal",_slot_focus if i == index else _slot_base)
		slots[i].add_theme_stylebox_override("hover",_slot_focus if i == index else _slot_hover)
	item_name.text = "Empty backpack" if index < 0 else BAG.CATALOG[item_ids[index]].name
	select_button.disabled = index < 0
	if index < 0:
		details.text = "Your backpack is empty. Try the sample pickups near the Town spawn."
		select_button.text = "Carry"
	else:
		var id := item_ids[index]
		details.text = ("Carried. " if model.snapshot().selected == id else "") + str(BAG.CATALOG[id].details)
		select_button.text = "Put Away" if model.snapshot().selected == id else ("Equip" if id in BAG.GEAR else "Carry")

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
	var heading := HBoxContainer.new()
	cols.add_child(heading)
	heading.add_child(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capacity = Label.new()
	capacity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	capacity.modulate = Color("#b7d4d2")
	heading.add_child(capacity)
	grid = GridContainer.new()
	grid.name = "BackpackGrid"
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cols.add_child(grid)
	_slot_base = _tile_style("#102835","#365462")
	_slot_hover = _tile_style("#264b54","#78a3a6")
	_slot_focus = _tile_style("#31565e","#ffc976")
	for index in BAG.SLOT_COUNT:
		_add_slot(index)
	item_name = Label.new()
	cols.add_child(item_name)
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
	if host.current_zone_id()=="town":
		shrink_button = Button.new()
		shrink_button.text = "Shrink" if FIT.touch_available() else "Shrink  ·  X"
		shrink_button.hide()
		actions.add_child(shrink_button)
		shrink_button.pressed.connect(func():
			if is_open() and preload("res://game/tiny/ray.gd").unlocked(host):
				close()
				preload("res://game/tiny/ray.gd").enter(host,true))
	close_button.pressed.connect(close)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var scale_hint := FIT.touch_scale(get_viewport()) if FIT.touch_available() else FIT.physical_scale(get_viewport())
	var s := clampf(minf(scale_hint,minf(view.y/435.0,view.x/310.0)),.54,5.0)
	launcher.position = Vector2(12,108)*s
	launcher.custom_minimum_size = Vector2(155,44)*s
	var style := panel.get_theme_stylebox("panel")
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side,12*s)
	panel.custom_minimum_size.x = minf(390*s,view.x-24*s)
	grid.add_theme_constant_override("h_separation",roundi(7*s))
	grid.add_theme_constant_override("v_separation",roundi(7*s))
	for index in slots.size():
		slots[index].custom_minimum_size = Vector2(62,62)*s
		var icon := _slot_icons[index]
		icon.offset_left = -20*s
		icon.offset_right = 20*s
		icon.offset_top = -20*s
		icon.offset_bottom = 20*s
		for label: Label in [_slot_counts[index],_slot_marks[index]]:
			label.add_theme_font_size_override("font_size",roundi(13*s))
			label.add_theme_constant_override("outline_size",roundi(5*s))
	details.custom_minimum_size.y = 39*s
	capacity.add_theme_font_size_override("font_size",roundi(13*s))
	item_name.add_theme_font_size_override("font_size",roundi(16*s))
	for button: Button in [launcher,select_button,close_button]:
		button.add_theme_font_size_override("font_size",roundi(15*s))
		button.custom_minimum_size.y = 44*s
	title.add_theme_font_size_override("font_size",roundi(24*s))
	if shrink_button: shrink_button.add_theme_font_size_override("font_size",roundi(14*s))
	details.add_theme_font_size_override("font_size",roundi(15*s))

func _tile_style(fill: String, border: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(border)
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	return style

func _add_slot(index: int) -> void:
	var button := Button.new()
	button.name = "Slot%02d" % (index+1)
	button.add_theme_stylebox_override("disabled",_slot_base)
	button.add_theme_stylebox_override("pressed",_slot_focus)
	button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	grid.add_child(button)
	button.pressed.connect(_focus_slot.bind(index))
	button.focus_entered.connect(func():
		if index < item_ids.size():
			_index_selected = index
			_update_details())
	slots.append(button)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_slot_icons.append(icon)
	var count := Label.new()
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(count)
	count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	count.offset_right = -5.0
	count.offset_bottom = -1.0
	_slot_counts.append(count)
	var mark := Label.new()
	mark.text = "✓"
	mark.modulate = Color("#b7f5b8")
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(mark)
	mark.position = Vector2(5,2)
	_slot_marks.append(mark)
