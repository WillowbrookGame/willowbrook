extends ColorRect
## The shop can only buy. The wardrobe can only wear. A preview affects neither.
const AV := preload("res://game/avatars/catalog.gd")
const BOOK := AV.WARDROBE.BOOK
const ORIGINAL := AV.WARDROBE.ORIGINAL
const PAINT := preload("res://game/network/paintball/dialog_theme.gd")
const MIRROR := preload("res://game/wearables/mirror.gd")
const GOLD := Color("ffdd87")
const CREAM := Color("fffaf0")
var room: Node
var account: Node
var shop := false
var character := AV.DEFAULT
var kit := ""
var saved := ORIGINAL
var preview := ORIGINAL
var owned: Array = []
var revision := 0
var stars := 0
var slot := 0
var choice := 0
var pending := {}
var retry_at := 0
var mirror := MIRROR.new()
var tabs := GridContainer.new()
var rack := VBoxContainer.new()
var balance: Label
var note: Label
var submit: Button
var reset: Button

static func _allowed(where: Node) -> bool:
	if where.id == "store": return where._near_clerk()
	if where.id != "home" or where._visiting(): return false
	var p: Vector3 = where.player.position
	for piece: Dictionary in where._snapshot().get("furniture",[]):
		if piece.kind != "wardrobe" or not piece.has("x") or not piece.has("z"): continue
		var index := int(piece.get("room",0))
		if roundi(p.x/12) == index and p.y >= -.15 and p.y <= 1.3 and Vector2(p.x-index*12-piece.x,p.z-piece.z).length() <= 2.35:
			return true
	return false

static func open(where: Node) -> void:
	if where.hud.has_node("FittingMirror") or not _allowed(where): return
	var session: Node = where._account()
	if OS.has_feature("web") and (not session or not session.admitted or session.wardrobe.is_empty() or session.wardrobe.get("unavailable",false)):
		where.feedback("Reconnect to open your wardrobe.")
		return
	if where.is_modal_open(): where.close_modal()
	var ui := new()
	ui.name = "FittingMirror"
	ui.room = where
	ui.account = session
	ui.shop = where.id == "store"
	where.host.set_zone_modal(true)
	where.hud.add_child(ui)

func _read() -> void:
	var data: Dictionary
	if account:
		data = account.wardrobe
		character = account.player_avatar_id()
		stars = account.saved_stars()
	else:
		var profile: Dictionary = room._snapshot()
		data = profile.get("wardrobe",{})
		character = AV.sanitize(profile.get("character",AV.DEFAULT))
		stars = int(profile.get("stars",0))
	kit = BOOK.data.defaults[BOOK.data.names.find(AV.player_look(character))]
	saved = AV.WARDROBE.expanded(str(data.get("style",ORIGINAL)))
	owned = data.get("owned",[])
	revision = int(data.get("revision",0))

func _label(parent: Node, value: String, font_size: int, tint := CREAM) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label

func _button(parent: Node, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 46
	b.add_theme_color_override("font_color",CREAM)
	b.add_theme_color_override("font_disabled_color",Color("b6d1c6"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _ready() -> void:
	_read()
	preview = saved
	if account: account.wardrobe_result.connect(_on_result)
	color = Color("081d24aa")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = PAINT.create()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(838,562)
	center.add_child(panel)
	var pad := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: pad.add_theme_constant_override("margin_"+edge,20)
	panel.add_child(pad)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation",14)
	pad.add_child(main)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",20)
	main.add_child(heading)
	var title := _label(heading,"General Store  ·  Clothes" if shop else "My wardrobe",26,GOLD)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	balance = _label(heading,"",19,GOLD)
	_button(heading,"  Back  " if shop else "  Close  ",_close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",18)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	main.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 306
	left.add_theme_constant_override("separation",10)
	body.add_child(left)
	left.add_child(mirror)
	var tools := HBoxContainer.new()
	left.add_child(tools)
	_button(tools,"Turn around",mirror.turn).size_flags_horizontal = SIZE_EXPAND_FILL
	if not shop:
		reset = _button(tools,"Original look",_restore)
		reset.size_flags_horizontal = SIZE_EXPAND_FILL
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",10)
	body.add_child(right)
	right.add_child(tabs)
	tabs.columns = 5 if shop else 3
	for i in BOOK.data.slots.size():
		if shop and BOOK.data.items[i].all(func(item): return int(item[1])==0): continue
		var tab := _button(tabs,BOOK.data.slots[i],_category.bind(i))
		tab.set_meta("slot",i)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	rack.size_flags_horizontal = SIZE_EXPAND_FILL
	rack.add_theme_constant_override("separation",6)
	scroll.add_child(rack)
	note = _label(right,"",16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y = 48
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	submit = _button(right,"",_confirm)
	submit.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed"]:
		var face: StyleBoxFlat = submit.get_theme_stylebox(state).duplicate()
		face.bg_color = {"normal":GOLD,"hover":Color("ffecb8"),"pressed":Color("efbe6d")}[state]
		submit.add_theme_stylebox_override(state,face)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		submit.add_theme_color_override(state,Color("143f3b"))
	_category(0)
	tabs.get_child(0).grab_focus()

func _has(i: int) -> bool:
	return str(i)==kit[slot] or int(BOOK.data.items[slot][i][1])==0 or str(slot)+str(i) in owned

func _current() -> int:
	return int(kit[slot] if preview[slot]=="-" else preview[slot])

func _category(i: int) -> void:
	if not pending.is_empty(): return
	slot = i
	if shop: preview = saved
	var first := _current()
	if shop:
		for j in BOOK.data.items[slot].size():
			if not _has(j):
				first = j
				break
	_select(first)
	rack.get_parent().scroll_vertical = 0

func _select(i: int) -> void:
	if not pending.is_empty() or (not shop and not _has(i)): return
	choice = i
	preview[slot] = "-" if str(i)==kit[slot] else str(i)
	mirror.show_style(character,_wire_style(),slot==3)
	_refresh()

func _wire_style() -> String:
	return preview.left(5) if preview.ends_with("-") else preview


func _restore() -> void:
	if not pending.is_empty(): return
	preview = AV.WARDROBE.expanded(ORIGINAL)
	_select(_current())

func _highlight(button: Button, chosen: bool) -> void:
	if chosen:
		var face: StyleBoxFlat = button.get_theme_stylebox("normal").duplicate()
		face.bg_color = Color("397e6d")
		face.set_border_width_all(2)
		face.border_color = GOLD
		button.add_theme_stylebox_override("normal",face)
		button.add_theme_color_override("font_color",GOLD)
	else:
		button.remove_theme_stylebox_override("normal")
		button.add_theme_color_override("font_color",CREAM)

func _refresh(message := "") -> void:
	balance.text = "%d Stars" % stars if shop else "%s" % AV.player_look(character)
	for tab: Button in tabs.get_children(): _highlight(tab,int(tab.get_meta("slot"))==slot)
	var focus := get_viewport().gui_get_focus_owner()
	var on_rack := focus and rack.is_ancestor_of(focus)
	for old in rack.get_children():
		rack.remove_child(old)
		old.queue_free()
	for i in BOOK.data.items[slot].size():
		var item: Array = BOOK.data.items[slot][i]
		if (shop and (int(item[1])==0 or str(i)==kit[slot])) or (not shop and not _has(i)): continue
		var row := _button(rack,"",_select.bind(i))
		row.name = "Piece%d%d" % [slot,i]
		var line := HBoxContainer.new()
		row.add_child(line)
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		line.offset_left = 14
		line.offset_right = -14
		line.mouse_filter = MOUSE_FILTER_IGNORE
		var caption: String = BOOK.data.cuts[int(BOOK.data.hair[BOOK.data.names.find(AV.player_look(character))][i])] if slot==4 else item[0]
		var label := _label(line,caption,17)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		var badge := "Owned" if _has(i) else "%d Stars" % int(item[1])
		if not shop: badge = "Original" if str(i)==kit[slot] else ""
		if i == choice and not shop: badge = "Selected"
		_label(line,badge,16,GOLD)
		_highlight(row,choice==i)
		if choice==i and on_rack: row.grab_focus()
	if shop:
		var price := int(BOOK.data.items[slot][choice][1])
		submit.disabled = _has(choice) or price > stars
		submit.text = "In your wardrobe" if _has(choice) else "Buy for %d Stars" % price
		note.text = "Try it here. Wear it at your wardrobe at home."
		if not _has(choice) and price>stars: note.text = "Earn %d more Stars for this one." % (price-stars)
	else:
		reset.disabled = _wire_style() == ORIGINAL
		submit.disabled = preview == saved
		submit.text = "Wear this look" if preview != saved else "Wearing this look"
		note.text = "Mix your favorites, then choose Wear this look." if not owned.is_empty() else "Find more clothes at the General Store counter."
	if not message.is_empty(): note.text = message

func _confirm() -> void:
	if submit.disabled: return
	if not _allowed(room):
		note.text = "Move closer to the shopkeeper." if shop else "Stand beside your wardrobe."
		return
	if not account:
		if not OS.has_feature("web"): _local_save()
		return
	if pending.is_empty():
		pending = {"type":"progress","action":"wardrobe","operation":"buy" if shop else "wear",
			"requestId":Crypto.new().generate_random_bytes(16).hex_encode()}
		if shop: pending.item = str(slot)+str(choice)
		else:
			pending.style = _wire_style()
			pending.revision = revision
	if not account.wardrobe_command(pending):
		note.text = "Reconnect to check your wardrobe."
		submit.text = "Try again"
		return
	retry_at = Time.get_ticks_msec()+6000
	submit.disabled = true
	submit.text = "Saving..."
	note.text = "Checking your wardrobe..."

func _process(_delta: float) -> void:
	if not pending.is_empty() and retry_at > 0 and Time.get_ticks_msec() >= retry_at:
		retry_at = 0
		submit.disabled = false
		submit.text = "Try again"
		note.text = "No reply yet. It's safe to try again."

func _on_result(message: Dictionary) -> void:
	if pending.is_empty() or message.get("requestId") != pending.requestId: return
	pending = {}
	_read()
	_refresh(message.get("text",""))

func _local_save() -> void:
	var p: Dictionary = room.host.profile_snapshot()
	var data: Dictionary = p.get("wardrobe",{"owned":[],"style":ORIGINAL,"revision":0})
	if int(data.revision) != revision: return
	if shop:
		var price := int(BOOK.data.items[slot][choice][1])
		if _has(choice) or price > int(p.stars): return
		p.stars -= price
		data.owned.append(str(slot)+str(choice))
	else:
		data.style = _wire_style()
	data.revision += 1
	p.wardrobe = data
	if not room.host.profile_commit(p):
		note.text = "Could not save. Try again."
		return
	_read()
	if not shop: room.host._apply_player_avatar(character)
	_refresh("It's yours! Find it in your wardrobe at home." if shop else "Outfit saved!")

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		_close()
	elif event is InputEventJoypadButton and event.pressed:
		var b := get_viewport().gui_get_focus_owner() as Button
		if not b or not is_ancestor_of(b): b = tabs.get_child(0)
		var sides := {JOY_BUTTON_DPAD_LEFT:SIDE_LEFT,JOY_BUTTON_DPAD_RIGHT:SIDE_RIGHT,JOY_BUTTON_DPAD_UP:SIDE_TOP,JOY_BUTTON_DPAD_DOWN:SIDE_BOTTOM}
		if sides.has(event.button_index):
			var next := b.find_valid_focus_neighbor(sides[event.button_index])
			if next and is_ancestor_of(next): next.grab_focus()
		elif event.button_index==JOY_BUTTON_A and not b.disabled: b.pressed.emit()
		get_viewport().set_input_as_handled()

func _close() -> void:
	hide()
	queue_free()
	room.host.set_zone_modal(false)
	if shop and _allowed(room): room._store_menu()
