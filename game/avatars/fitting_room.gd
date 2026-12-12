extends ColorRect
## Local try-on. Only an acknowledged server change affects the world.
const AV := preload("res://game/avatars/catalog.gd")
const BOOK := preload("res://game/network/browser/fashion.json")
const INK := Color("20494a")
const LEAF := Color("216558")
const CREAM := Color("fff6df")
const SUN := Color("ffce74")
const MINT := Color("c4e7d3")
var host: Node
var account: Node
var home := false
var person := 0
const CHARACTER := AV.WARDROBE.SLOT_COUNT
const PER_PAGE := 6
var code := "------"
var page := 0
var pages: HBoxContainer
var page_label: Label
var camera: Camera3D
var center: CenterContainer
var slot := 0
var pending := {}
var due := 0
var choices: GridContainer
var tabs: GridContainer
var balance: Label
var hint: Label
var action: Button
var title: Label
var stage: SubViewport
var preview: Node3D
var frame: PanelContainer
var body: BoxContainer
var mirror: VBoxContainer
var turn := 0.0
var finger := -1


static func open(world: Node, at_home: bool) -> void:
	var ui := new()
	ui.name = "FittingRoom"
	ui.host = world
	ui.account = world.get_node("/root/WillowbrookBrowserSession")
	ui.home = at_home
	world.set_zone_modal(true)
	world.get_node("WorldHUD").add_child(ui)


func _box(tint: Color, radius := 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(radius)
	style.content_margin_left = 11
	style.content_margin_right = 11
	style.content_margin_bottom = 4
	style.content_margin_top = 4
	return style


func _label(parent: Control, text: String, size: int) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",INK)
	node.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(node)
	return node


func _paint(button: Button, tint: Color) -> void:
	button.add_theme_stylebox_override("normal",_box(tint))
	button.add_theme_stylebox_override("hover",_box(tint.lightened(.12)))
	button.add_theme_stylebox_override("pressed",_box(tint.darkened(.1)))
	button.add_theme_stylebox_override("disabled",_box(Color("e9e2ce")))
	var ring := _box(Color.TRANSPARENT)
	ring.set_border_width_all(3)
	ring.border_color = Color("da7543")
	button.add_theme_stylebox_override("focus",ring)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,Color.WHITE if tint == LEAF else INK)
	button.add_theme_color_override("font_disabled_color",Color("6c7264"))


func _button(parent: Control, caption: String, fn: Callable, tint := MINT) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(84,49)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",17)
	_paint(b,tint)
	parent.add_child(b)
	b.pressed.connect(fn)
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(.045,.15,.18,.66)
	mouse_filter = Control.MOUSE_FILTER_STOP
	code = _saved_style()
	person = BOOK.data.names.find(AV.player_look(account.player_avatar_id()))
	center = CenterContainer.new()
	add_child(center)
	frame = PanelContainer.new()
	var paper := _box(CREAM,26)
	paper.set_content_margin_all(20)
	paper.shadow_size = 12
	paper.shadow_color = Color(0,0,0,.26)
	frame.add_theme_stylebox_override("panel",paper)
	center.add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",13)
	frame.add_child(stack)
	var head := HBoxContainer.new()
	stack.add_child(head)
	_label(head,"My wardrobe" if home else "Clover & Co.",28)
	balance = _label(head,"",20)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var close := _button(head,"Done",_close,SUN)
	close.size_flags_horizontal = SIZE_SHRINK_END
	body = BoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",18)
	stack.add_child(body)
	mirror = VBoxContainer.new()
	body.add_child(mirror)
	_build_mirror()
	var shop := VBoxContainer.new()
	shop.size_flags_horizontal = SIZE_EXPAND_FILL
	shop.add_theme_constant_override("separation",9)
	body.add_child(shop)
	tabs = GridContainer.new()
	tabs.columns = 4 if home else 3
	shop.add_child(tabs)
	for i in CHARACTER:
		_button(tabs,str(BOOK.data.slots[i]),_switch.bind(i))
	if home:
		_button(tabs,"Character",_switch.bind(CHARACTER))
		_button(tabs,"Reset",_reset,SUN)
	pages = HBoxContainer.new()
	shop.add_child(pages)
	_button(pages,"Back",_page.bind(-1))
	page_label = _label(pages,"",17)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(pages,"Next",_page.bind(1))
	_button(pages,"Default look",_original,SUN)
	choices = GridContainer.new()
	choices.columns = 2
	choices.size_flags_vertical = SIZE_EXPAND_FILL
	choices.add_theme_constant_override("v_separation",6)
	choices.add_theme_constant_override("h_separation",6)
	shop.add_child(choices)
	hint = _label(shop,"",16)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.y = 46
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var footer := HBoxContainer.new()
	shop.add_child(footer)
	if not home: _button(footer,"Reset",_reset)
	if not home and not account.saved_home().is_empty() and is_instance_valid(host.town_progress):
		_button(footer,"Find home",func():
			if not pending.is_empty(): return
			host.town_progress.guide_home(account.saved_home())
			_close()
		)
	action = _button(footer,"Wear",_confirm,LEAF)
	action.size_flags_stretch_ratio = 2
	account.wardrobe_result.connect(_result)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_switch(CHARACTER if home else 0)
	tabs.get_child(slot).grab_focus()


func _fit() -> void:
	var size_ := get_viewport().get_visible_rect().size
	# The web canvas expands its logical height in portrait. Use the aspect
	# ratio and give the touch controls room before scaling the whole panel.
	body.vertical = size_.y > size_.x
	var panel_size := Vector2(818,1024) if body.vertical else Vector2(912,600)
	var factor := minf((size_.x-28)/panel_size.x,(size_.y-28)/panel_size.y)
	if not body.vertical: factor = minf(factor,1)
	center.scale = Vector2.ONE * factor
	frame.custom_minimum_size = panel_size
	mirror.size_flags_vertical = SIZE_EXPAND_FILL
	mirror.custom_minimum_size = Vector2(0,350) if body.vertical else Vector2(304,0)
	# The container's minimum still reflects the old axis until reflow.
	center.set_deferred("size",size_ / factor)


func _build_mirror() -> void:
	var mat := PanelContainer.new()
	mat.add_theme_stylebox_override("panel",_box(Color("b9e0dc"),22))
	mat.size_flags_vertical = SIZE_EXPAND_FILL
	mirror.add_child(mat)
	var screen := TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	mat.add_child(screen)
	stage = SubViewport.new()
	stage.size = Vector2i(360,456)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	screen.texture = stage.get_texture()
	screen.gui_input.connect(_spin)
	var cam := Camera3D.new()
	camera = cam
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = .92
	stage.add_child(cam)
	cam.position = Vector3(0,.60,2.0)
	cam.look_at(Vector3(0,.34,0))
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1df")
	env.ambient_light_energy = .71
	cam.environment = env
	var lamp := DirectionalLight3D.new()
	stage.add_child(lamp)
	lamp.rotation_degrees = Vector3(-38,-28,0)
	lamp.light_energy = .88
	var plinth := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = .30
	disc.bottom_radius = .31
	disc.height = .035
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("ffcd82")
	disc.material = paint
	plinth.mesh = disc
	plinth.position.y = -.018
	stage.add_child(plinth)
	var row := HBoxContainer.new()
	mirror.add_child(row)
	title = _label(row,"",22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(row,"Turn",func(): turn += PI, SUN)


func _spin(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		finger = event.index if event.pressed else -1
	elif event is InputEventScreenDrag and event.index == finger:
		turn += event.relative.x * .016
	elif event is InputEventMouseMotion and event.device != -1 and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		turn += event.relative.x * .016


func _process(delta: float) -> void:
	if is_instance_valid(preview): preview.rotation.y = lerp_angle(preview.rotation.y,turn,minf(1,delta*12))
	if not pending.is_empty() and Time.get_ticks_msec() >= due:
		action.text = "Retry"
		action.disabled = false
		hint.text = "Still waiting. It's safe to retry."


func _character() -> String:
	# Keep exact legacy IDs even after browsing other characters.
	var current: String = account.player_avatar_id()
	return current if AV.player_look(current) == BOOK.data.names[person] else BOOK.data.characters[person]


func _refresh() -> void:
	if is_instance_valid(preview): preview.free()
	preview = AV.instantiate_player(_character(),AV.Activity.LAND,code)
	stage.add_child(preview)
	preview.rotation.y = turn
	AV.animator(preview).play("idle")
	title.text = BOOK.data.names[person]
	balance.text = "%d Stars" % account.saved_stars()
	var cost := _price(slot,code[slot]) if slot < CHARACTER else 0
	action.disabled = false
	action.text = "Buy for %d Stars" % cost if cost else "Wear"
	if cost:
		hint.text = "Earn %d more Stars on a job." % (cost-account.saved_stars()) if cost > account.saved_stars() else "Try it first. Buy once and keep it for every character."
		action.disabled = cost > account.saved_stars()
	elif home:
		hint.text = "Try any look. Your name, home and Stars stay yours."
	else:
		hint.text = "Wear a look now. Change characters at home."
	if account.wardrobe.get("unavailable",false):
		action.disabled = true
		hint.text = "Wardrobe unavailable. Your saved items are safe."


func _price(group: int, option: String) -> int:
	if option == "-" or account.wardrobe.get("owned",[]).has(str(group)+option): return 0
	return int(BOOK.data.items[group][int(option)][1])


func _saved_style() -> String:
	return AV.WARDROBE.expanded(account.wardrobe.get("style","-----"))


func _original() -> void:
	if not pending.is_empty(): return
	code = AV.WARDROBE.expanded("-----")
	_refresh()


func _page(step: int) -> void:
	if not pending.is_empty(): return
	page = posmod(page+step,ceili(float(BOOK.data.names.size())/PER_PAGE))
	_list()


func _switch(group: int) -> void:
	if not pending.is_empty(): return
	if group != slot and slot < CHARACTER and _price(slot,code[slot]) > 0:
		code[slot] = _saved_style()[slot]
	slot = group
	pages.visible = slot == CHARACTER
	if pages.visible: page = floori(float(person)/PER_PAGE)
	var close_up := slot in [2,4,5]
	camera.size = .61 if close_up else .92
	camera.position.y = .72 if close_up else .60
	for i in (CHARACTER+1 if home else CHARACTER): _paint(tabs.get_child(i), LEAF if i == slot else MINT)
	turn = PI-.32 if slot == 3 else (-.09 if slot == 5 else -.26)
	_list()
	_refresh()


func _list() -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	choices.columns = 3 if slot == CHARACTER else 2
	if slot == CHARACTER:
		page_label.text = "%d / %d" % [page+1,ceili(float(BOOK.data.names.size())/PER_PAGE)]
		for i in range(page*PER_PAGE,mini((page+1)*PER_PAGE,BOOK.data.names.size())):
			_choice(BOOK.data.names[i],str(i),person == i)
		return
	_choice("Original","-",code[slot] == "-")
	for i in BOOK.data.items[slot].size():
		var cost := _price(slot,str(i))
		if home and cost > 0: continue
		var caption: String = BOOK.data.cuts[int(BOOK.data.hair[person][i])] if slot == 4 else BOOK.data.items[slot][i][0]
		if not home:
			caption += "   %d Stars" % cost if cost else ("   Owned" if int(BOOK.data.items[slot][i][1]) > 0 else "   Free")
		_choice(caption,str(i),code[slot] == str(i))


func _choice(caption: String, value: String, selected: bool) -> void:
	var b := _button(choices,caption,_try.bind(value),SUN if selected else Color("f0e4c8"))
	b.set_meta("value",value)
	if slot == CHARACTER:
		var portrait := "%s.webp" % BOOK.data.characters[int(value)]
		for folder in ["res://game/avatars/portraits/", "res://browser-preview/avatar-thumbs/"]:
			if ResourceLoader.exists(folder + portrait):
				b.icon = load(folder + portrait)
				b.expand_icon = true
				b.add_theme_constant_override("icon_max_width",72)
				b.custom_minimum_size = Vector2(144,80)
				break


func _try(value: String) -> void:
	if not pending.is_empty(): return
	if slot == CHARACTER: person = int(value)
	else: code[slot] = value
	for b in choices.get_children():
		_paint(b,SUN if b.get_meta("value") == value else Color("f0e4c8"))
	_refresh()


func _reset() -> void:
	if not pending.is_empty(): return
	person = BOOK.data.names.find(AV.player_look(account.player_avatar_id()))
	code = _saved_style()
	_switch(slot)


func _confirm() -> void:
	if due > Time.get_ticks_msec(): return
	if pending.is_empty():
		pending = {"type":"progress","action":"wardrobe","requestId":Crypto.new().generate_random_bytes(16).hex_encode()}
		if slot < CHARACTER and _price(slot,code[slot]) > 0:
			pending.merge({"operation":"buy","item":str(slot)+code[slot]})
		else:
			pending.merge({"operation":"wear","character":_character(),"style":code.left(5) if code.ends_with("-") else code,"revision":account.wardrobe.revision})
	if account.wardrobe_command(pending):
		due = Time.get_ticks_msec()+5000
		action.disabled = true
		hint.text = "Saving…"
	else:
		pending.clear()
		hint.text = "Reconnect to save this look."


func _result(packet: Dictionary) -> void:
	if pending.is_empty() or packet.get("requestId") != pending.requestId: return
	pending.clear()
	due = 0
	_list()
	_refresh()
	hint.text = packet.text
	action.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	host.set_zone_modal(false)
	queue_free()
