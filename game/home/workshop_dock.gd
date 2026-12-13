extends Control
## Screen-space trim around a clear, interactive 3D stage.
const SWATCH := preload("res://game/home/workshop_swatch.gd")
const MENU := preload("res://game/network/paintball/dialog_theme.gd")
const GOLD := Color("ffdd87")
var top: PanelContainer
var stage: PanelContainer
var bar: HBoxContainer
var tools: HBoxContainer
var hint: Label
var title: Label
var scroll: ScrollContainer
var cards: HBoxContainer
var camera_controls: HBoxContainer


func _init() -> void:
	name = "RoomWorkshop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = MENU.create()
	top = PanelContainer.new()
	add_child(top)
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 10
	bar = HBoxContainer.new()
	top.add_child(_inset(bar))
	title = Label.new()
	title.add_theme_color_override("font_color",GOLD)
	title.add_theme_font_size_override("font_size",18)
	bar.add_child(title)
	camera_controls = HBoxContainer.new()
	bar.add_child(camera_controls)
	stage = PanelContainer.new()
	add_child(stage)
	stage.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stage.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stage.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	stage.add_child(_inset(column))
	tools = HBoxContainer.new()
	column.add_child(tools)
	hint = Label.new()
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.max_lines_visible = 2
	hint.add_theme_color_override("font_color",Color("fffaf0"))
	tools.add_child(hint)
	scroll = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 64
	column.add_child(scroll)
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation",6)
	scroll.add_child(cards)


func _inset(row: Container) -> Control:
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,8)
	margin.add_child(row)
	return margin


# Browser voice is an HTML layer above the game canvas. Measure in CSS pixels
# and translate the inset into the same coordinates as the Godot workshop.
static func voice_clearance(view: Vector2) -> float:
	if not OS.has_feature("web"): return 0.0
	var fraction: Variant = JavaScriptBridge.eval("(() => { const voice = document.getElementById('family-voice'); const canvas = document.getElementById('canvas'); if (!canvas || !voice || voice.hidden || !voice.getClientRects().length) return 0; const v = voice.getBoundingClientRect(), c = canvas.getBoundingClientRect(); return c.height > 0 && v.top < c.bottom ? Math.max(0, (v.bottom + 6 - c.top) / c.height) : 0; })()",true)
	return ceilf(float(fraction) * view.y) if fraction is float or fraction is int else 0.0


func layout(view: Vector2, top_clearance := 0.0) -> Rect2:
	var width := minf(1180,view.x-24)
	stage.offset_left = -width*.5
	stage.offset_right = width*.5
	stage.offset_top = -140
	stage.offset_bottom = -10
	title.visible = view.x>=900
	top.offset_left = 0
	top.offset_right = 0
	var bar_y := maxf(10.0,top_clearance)
	top.offset_top = bar_y
	top.offset_bottom = bar_y
	var center := Rect2(10,bar_y+66.0,view.x-20,maxf(1.0,view.y-214.0-bar_y))
	if not stage.visible: center.size.y += 146
	return center


func add_card(kind: String, caption: String, detail: String, action: Callable) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(169,63)
	card.toggle_mode = true
	card.pressed.connect(action)
	card.focus_mode = Control.FOCUS_NONE
	cards.add_child(card)
	var icon := SWATCH.new()
	icon.kind = kind
	icon.position = Vector2(5,10)
	icon.size = Vector2(42,42)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(icon)
	for i in 2:
		var text := Label.new()
		text.position = Vector2(54,9+i*23)
		text.size = Vector2(109,22)
		text.clip_text = true
		text.text = caption if i==0 else detail
		text.add_theme_font_size_override("font_size",15 if i==0 else 13)
		text.add_theme_color_override("font_color",Color("fffaf0") if i==0 else GOLD)
		card.add_child(text)
	return card


func highlight(index: int) -> void:
	for card: Button in cards.get_children():
		var active := card.get_index()==index
		card.set_pressed_no_signal(active)
		if active:
			var face := StyleBoxFlat.new()
			face.bg_color = Color("397c6a")
			face.set_corner_radius_all(10)
			face.set_border_width_all(2)
			face.border_color = GOLD
			card.add_theme_stylebox_override("pressed",face)
			scroll.ensure_control_visible.call_deferred(card)


func over_bar(at: Vector2) -> bool:
	return top.get_global_rect().has_point(at) or (stage.visible and stage.get_global_rect().has_point(at))
