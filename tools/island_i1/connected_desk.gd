extends CanvasLayer
## Keep the current terminal visible while the travel viewport is prepared.
signal picked(action: String)
var choices := {}
var title := Label.new()
var status := Label.new()
var track := ProgressBar.new()
var row := HBoxContainer.new()
var leaving := false
var pier := false

func _ready() -> void:
	layer = 40
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		frame.add_theme_constant_override("margin_"+side,24)
	add_child(frame)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_SHRINK_END
	frame.add_child(center)
	var card := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("103646f8")
	bg.set_corner_radius_all(22)
	bg.content_margin_left = 24
	bg.content_margin_right = 24
	bg.content_margin_top = 16
	bg.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel",bg)
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	card.add_child(col)
	title.text = "Island charter" if pier else "Sky Pilot"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",26)
	col.add_child(title)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size",19)
	col.add_child(status)
	track.show_percentage = false
	track.custom_minimum_size = Vector2(348,8)
	col.add_child(track)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",12)
	col.add_child(row)
	if pier:
		_button("board","Take the helm","ffdb82")
		_button("ride","Join charter","89efd1")
	else:
		_button("fly","Fly the plane","89efd1")
		_button("guideRide","Ask Sky Pilot","ffdb82")
		_button("airRide","Ride along","89efd1")
	_button("exit","Walk away","d6eaf0")

func _button(key: String,caption: String,color: String) -> void:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(176,64)
	b.add_theme_font_size_override("font_size",20)
	for style in ["normal","hover","pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(color).darkened(.14 if style=="pressed" else 0.)
		box.set_corner_radius_all(14)
		b.add_theme_stylebox_override(style,box)
	for suffix in ["","_hover","_pressed","_focus","_hover_pressed"]:
		b.add_theme_color_override("font"+suffix+"_color",Color("103646"))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color.WHITE
	focus.set_border_width_all(4)
	focus.set_corner_radius_all(15)
	focus.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus",focus)
	b.pressed.connect(func(): picked.emit(key))
	choices[key] = b
	row.add_child(b)

func refresh(state: Dictionary,preparing: bool,progress: float,sent: bool) -> void:
	var idle := not preparing and not leaving
	choices.exit.visible = not sent and not leaving
	track.visible = preparing and not leaving
	track.value = 100.*progress
	status.visible = true
	if pier:
		choices.board.visible = idle and not state.busy
		choices.ride.visible = idle and state.invite!=0
		if leaving: status.text = "Returning to the pier..."
		elif sent: status.text = "Boarding..."
		elif preparing: status.text = "Preparing the boat..."
		elif state.invite: status.text = "Charter %d has a seat for you." % int(state.invite)
		elif state.busy: status.text = "Pier busy. Wait for the boat to leave."
		else: status.visible = false
		return
	var air: Dictionary = state.air
	choices.fly.visible = idle and not air.busy and air.license
	choices.guideRide.visible = idle and not air.busy
	choices.airRide.visible = idle and air.invite
	if leaving: status.text = "Returning to the airfield..."
	elif sent: status.text = "Boarding..."
	elif preparing: status.text = "Preparing the plane..."
	elif air.invite: status.text = "A pilot has a seat for you."
	elif air.busy: status.text = "Plane away. Try the charter pier."
	elif not air.license: status.text = "Ask for a guided ride home." if state.port=="snow" else "Ask for a guided ride to Snowbell."
	else: status.visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event.keycode==KEY_ESCAPE and choices.exit.visible: picked.emit("exit")
	if event.keycode==KEY_E:
		for key in (["ride","board"] if pier else ["airRide","fly","guideRide"]):
			if choices[key].visible:
				picked.emit(key)
				return
