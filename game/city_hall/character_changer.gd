extends ColorRect
## Try any of the existing characters. Only the explicit confirmation can save.
const AV := preload("res://game/avatars/catalog.gd")
const BOOK := AV.WARDROBE.BOOK
const MIRROR := preload("res://game/wearables/mirror.gd")
const MENU := preload("res://game/network/paintball/dialog_theme.gd")
const GOLD := Color("ffdd87")
const CREAM := Color("fffaf0")
const PREVIEW_PRICE := 50 # Native preview only; browser quotes the server's price.
const PER_PAGE := 6
var room: Node
var account: Node
var quote := {}
var selected := AV.DEFAULT
var outfit := "-----"
var rendered := []
var stars := 0
var pending := {}
var deadline := 0
var spinner := false
var mirror := MIRROR.new()
var cards: GridContainer
var page := 0
var page_label: Label
var previous: Button
var following: Button
var balance: Label
var hint: Label
var confirm: Button
var back: Button
var mirror_label: Label

static func open(where: Node) -> void:
	if not where._near_mayor() or where.hud.has_node("CharacterChanger"): return
	var ui := new()
	ui.name = "CharacterChanger"
	ui.room = where
	ui.account = where._account()
	where.close_modal()
	where.host.set_zone_modal(true)
	where.hud.add_child(ui)


func _label(parent: Node, caption: String, text_size := 18, tint := CREAM) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",text_size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label


func _button(parent: Node, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 47
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("071923b0")
	theme = MENU.create()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(804,570 if BOOK.data.characters.size()>PER_PAGE else 525)
	center.add_child(panel)
	var pad := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: pad.add_theme_constant_override("margin_"+edge,20)
	panel.add_child(pad)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	pad.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_label(head,"City Hall  ·  Change character",25,GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	balance = _label(head,"",19,GOLD)
	back = _button(head,"  Close  ",_close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",18)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 270
	body.add_child(left)
	left.add_child(mirror)
	mirror_label = _label(left,"Preview",16,GOLD)
	mirror_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(left,"Turn around",mirror.turn)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",10)
	body.add_child(right)
	_label(right,"Pick a kid to try",21)
	var explanation := _label(right,"Your home, jobs and clothes stay with your account.",16)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cards = GridContainer.new()
	cards.columns = 3
	cards.add_theme_constant_override("h_separation",6)
	cards.add_theme_constant_override("v_separation",6)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(cards)
	if BOOK.data.characters.size()>PER_PAGE:
		var pager := HBoxContainer.new()
		right.add_child(pager)
		previous = _button(pager,"<  Previous",_turn_page.bind(-1))
		page_label = _label(pager,"",16,GOLD)
		page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		page_label.size_flags_horizontal = SIZE_EXPAND_FILL
		following = _button(pager,"Next  >",_turn_page.bind(1))
	hint = _label(right,"",16)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.y = 63
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirm = _button(right,"",_confirm_or_quote)
	confirm.add_theme_font_size_override("font_size",19)
	_accent_confirm()
	if account:
		account.character_change_result.connect(_on_result)
		selected = _canonical(account.player_avatar_id())
		_quote_online()
	elif OS.has_feature("web"):
		_refresh("Reconnect to see your saved character.")
	else:
		_read_native()
		selected = _canonical(quote.character)
		_refresh()
	page = floori(float(BOOK.data.characters.find(selected))/PER_PAGE)
	_populate_page()
	var initial := cards.get_node_or_null("Choice_"+selected) as Button
	if initial: initial.grab_focus()


func _accent_confirm() -> void:
	for state: String in ["normal","hover","pressed"]:
		var face: StyleBoxFlat = confirm.get_theme_stylebox(state).duplicate()
		face.bg_color = {"normal":GOLD,"hover":Color("ffecb8"),"pressed":Color("efbe6d")}[state]
		confirm.add_theme_stylebox_override(state,face)
	for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		confirm.add_theme_color_override(state,Color("143f3b"))


func _canonical(id: String) -> String:
	if id in BOOK.data.characters: return id
	return BOOK.data.characters[BOOK.data.names.find(AV.player_look(id))]


func _turn_page(step: int) -> void:
	var pages := ceili(float(BOOK.data.characters.size())/PER_PAGE)
	page = clampi(page+step,0,pages-1)
	_populate_page()


func _populate_page() -> void:
	for button: Node in cards.get_children():
		cards.remove_child(button)
		button.queue_free()
	var start := page*PER_PAGE
	var end := mini(start+PER_PAGE,BOOK.data.characters.size())
	for i in range(start,end):
		var id: String = BOOK.data.characters[i]
		var button := _button(cards,BOOK.data.names[i],_pick.bind(id))
		button.name = "Choice_"+id
		button.set_meta("choice",id)
		button.custom_minimum_size = Vector2(120,98)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		var path := "res://browser-preview/avatar-thumbs/%s.webp" % id
		if ResourceLoader.exists(path): button.icon = load(path)
		button.expand_icon = true
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width",54)
	if page_label:
		page_label.text = "%d–%d of %d" % [start+1,end,BOOK.data.characters.size()]
		previous.disabled = page==0
		following.disabled = end>=BOOK.data.characters.size()
		if get_viewport().gui_get_focus_owner() in [previous,following] and get_viewport().gui_get_focus_owner().disabled:
			(cards.get_child(0) as Button).grab_focus()
	_refresh_cards(_canonical(str(quote.get("character",selected))))


func _pick(id: String) -> void:
	if pending.get("operation")=="confirm": return
	selected = id
	_refresh()


func _read_native() -> void:
	var profile: Dictionary = room.host.profile_snapshot()
	var count := int(profile.get("avatarChange",{}).get("revision",0))
	quote = {"character":AV.sanitize(profile.get("character",AV.DEFAULT)),"revision":count,"price":0 if count==0 else PREVIEW_PRICE}
	stars = int(profile.get("stars",0))
	outfit = str(profile.get("wardrobe",{}).get("style","-----"))


func _refresh(message := "") -> void:
	var canonical := _canonical(str(quote.get("character",selected)))
	var same := selected==canonical
	if account:
		stars = account.saved_stars()
		outfit = str(account.wardrobe.get("style","-----"))
	balance.text = "   %d Stars   " % stars
	if rendered != [selected,outfit]:
		rendered = [selected,outfit]
		mirror.show_style(selected,outfit,false)
	mirror_label.text = "%s  ·  Preview" % AV.player_look(selected)
	_refresh_cards(canonical)
	confirm.disabled = spinner
	back.disabled = spinner and pending.get("operation")=="confirm"
	if spinner:
		confirm.text = "Saving..." if back.disabled else "Checking..."
	elif not pending.is_empty():
		confirm.text = "Check saved change" if pending.operation=="confirm" else "Check price again"
	elif quote.is_empty():
		confirm.text = "Check price"
		confirm.disabled = account==null
	else:
		var price := int(quote.price)
		confirm.text = "Current character" if same else "Confirm free change" if price==0 else "Change for %d Stars" % price
		confirm.disabled = same or price>stars
	hint.text = "Checking with the Mayor..." if quote.is_empty() else (
		"First switch is free. Later switches cost 50 Stars in this preview." if int(quote.price)==0 else
		"You need %d more Stars to confirm." % (int(quote.price)-stars) if int(quote.price)>stars else
		"Future switches cost %d Stars in this preview. Preview as many kids as you like." % int(quote.price))
	if not message.is_empty(): hint.text = message


func _refresh_cards(canonical: String) -> void:
	for card: Button in cards.get_children():
		var id: String = card.get_meta("choice")
		card.text = BOOK.data.names[BOOK.data.characters.find(id)] + ("  ·  Current" if id==canonical else "")
		if id==selected:
			var face: StyleBoxFlat = card.get_theme_stylebox("normal").duplicate()
			face.bg_color = Color("397e6d")
			face.set_border_width_all(2)
			face.border_color = GOLD
			card.add_theme_stylebox_override("normal",face)
		else:
			card.remove_theme_stylebox_override("normal")


func _quote_online() -> void:
	pending = _packet("quote")
	_send()


func _packet(operation: String) -> Dictionary:
	return {"type":"progress","action":"characterChange","operation":operation,
		"requestId":Crypto.new().generate_random_bytes(16).hex_encode()}


func _send() -> void:
	spinner = account.character_change_command(pending)
	deadline = Time.get_ticks_msec()+5000 if spinner else 0
	_refresh("" if spinner else "Could not connect. Check again to see what saved.")


func _confirm_or_quote() -> void:
	if spinner or not room._near_mayor(): return
	if not pending.is_empty():
		if account: _send()
		return
	if quote.is_empty():
		if account: _quote_online()
		return
	if selected==_canonical(str(quote.character)) or stars<int(quote.price): return
	if account:
		pending = _packet("confirm")
		pending.merge({"character":selected,"expectedCharacter":quote.character,
			"revision":int(quote.revision),"expectedPrice":int(quote.price)})
		_send()
	elif not OS.has_feature("web"):
		_save_native()


func _save_native() -> void:
	var profile: Dictionary = room.host.profile_snapshot()
	var expected := quote.duplicate()
	_read_native()
	if expected!=quote or stars<int(quote.price):
		_refresh("Your character or balance changed. Check again before confirming.")
		return
	var amount := int(quote.price)
	profile.character = selected
	profile.stars -= amount
	profile.avatarChange = {"revision":int(quote.revision)+1}
	if not room.host.profile_commit(profile):
		_refresh("Could not save. No Stars spent and no character changed.")
		return
	_read_native()
	room.host._apply_player_avatar(profile.character)
	_refresh("Character changed for free." if amount==0 else "Character changed. %d Stars spent." % amount)


func _process(_delta: float) -> void:
	if spinner and Time.get_ticks_msec()>=deadline:
		spinner = false
		_refresh("No reply yet. Check again to see whether it saved.")


func _on_result(packet: Dictionary) -> void:
	if pending.is_empty() or packet.get("requestId")!=pending.requestId: return
	var closed_quote: bool = pending.operation=="quote"
	spinner = false
	pending.clear()
	var response: Variant = packet.get("characterChoice")
	quote = response if response is Dictionary else {}
	_refresh("" if packet.ok and closed_quote else str(packet.text))


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		_close()
	elif event is InputEventJoypadButton and event.pressed:
		var target := get_viewport().gui_get_focus_owner() as Button
		if not target or not is_ancestor_of(target): target = cards.get_child(0)
		var dirs := {JOY_BUTTON_DPAD_LEFT:SIDE_LEFT,JOY_BUTTON_DPAD_RIGHT:SIDE_RIGHT,JOY_BUTTON_DPAD_UP:SIDE_TOP,JOY_BUTTON_DPAD_DOWN:SIDE_BOTTOM}
		if dirs.has(event.button_index):
			var next := target.find_valid_focus_neighbor(dirs[event.button_index])
			if next and is_ancestor_of(next): next.grab_focus()
		elif event.button_index==JOY_BUTTON_A and not target.disabled: target.pressed.emit()
		get_viewport().set_input_as_handled()


func _close() -> void:
	if back.disabled: return
	hide()
	queue_free()
	room.host.set_zone_modal(false)
