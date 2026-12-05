extends Control
signal leave_requested
signal regular_job_requested
const SHIFT := preload("res://game/cafe/shift_model.gd")
const INK := Color("#183e39")
const GREEN := Color("#286356")
const MINT := Color("#a7ddbc")
const CREAM := Color("#fff4da")
const PAPER := Color("#fffaf0")
const SOUP := Color("#db714d")
const GOLD := Color("#f0bc55")

class FoodBadge extends Control:
	var dish := 0
	func _draw() -> void:
		var c := size * .5
		var k := minf(size.x,size.y) / 88.0
		draw_circle(c,40.0*k,Color("#e8ecd6"),true,-1,true)
		draw_circle(c,31.0*k,Color("#fbf8e9"),true,-1,true)
		if dish == 0:
			draw_colored_polygon(PackedVector2Array([c+Vector2(-25,19)*k,c+Vector2(0,-25)*k,c+Vector2(28,13)*k]),Color("#a75c33"))
			draw_colored_polygon(PackedVector2Array([c+Vector2(-21,12)*k,c+Vector2(1,-21)*k,c+Vector2(23,8)*k]),Color("#efb75a"))
			for offset in [Vector2(-7,1), Vector2(3,-7),Vector2(6,5),Vector2(-4,7)]:
				draw_circle(c+offset*k,2.0*k,Color("#b86e38"),true,-1,true)
			draw_line(c+Vector2(-19,14)*k,c+Vector2(21,10)*k,Color("#f9d04e"),3.2*k,true)
		else:
			draw_circle(c,24.0*k,Color("#c1533d"),true,-1,true)
			draw_circle(c,18.0*k,Color("#e68459"),true,-1,true)
			for j in [-1,1]:
				draw_line(c,c+Vector2(float(j)*8,-6)*k,Color("#f6dc99"),3.0*k,true)
			draw_line(c+Vector2(-3,6)*k,c+Vector2(7,2)*k,Color("#72a263"),2.5*k,true)

var model := SHIFT.new()
var paused := false
var _time_line: Label
var _stage: Label
var _notice: Label
var _recipe_row: BoxContainer
var _help: Label
var _start: Button
var _legacy: Button
var _exit: Button
var _pause: Button
var _tickets: Array[Button] = []
var _patience: Array[ProgressBar] = []
var _station: Array[Button] = []
var _state_line: Array[Label] = []
var _cook: Array[ProgressBar] = []
var _all_controls: Array[Button] = []
var _focus_paint := false
var _pad_device := -1
var _stick := Vector2.ZERO
var _stick_latched := false
var _buttons_down := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("#142d2be8")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_box(INK,20,14))
	add_child(frame)
	frame.resized.connect(func(): _center_frame(frame))
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation",7)
	frame.add_child(shell)
	var name_row := HBoxContainer.new()
	shell.add_child(name_row)
	var title := _label("Sunny Cafe",28,CREAM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(title)
	_pause = _button("Pause", 16, 44, GREEN, _pause_or_leave)
	name_row.add_child(_pause)
	_exit = _button("Close", 16, 44, GREEN, func(): leave_requested.emit())
	name_row.add_child(_exit)
	var divider := ColorRect.new()
	divider.color = Color("#457a68")
	divider.custom_minimum_size.y = 2
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(divider)
	_time_line = _label("",18,CREAM)
	shell.add_child(_time_line)
	_stage = _label("PRACTICE SHIFT  /  NO STARS AT STAKE",13,MINT)
	shell.add_child(_stage)
	var contents := ScrollContainer.new()
	contents.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	contents.follow_focus = true
	shell.add_child(contents)
	var board := VBoxContainer.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation",8)
	contents.add_child(board)
	board.add_child(_label("ORDER RAIL",14,MINT))
	var orders := HBoxContainer.new()
	orders.add_theme_constant_override("separation",6)
	board.add_child(orders)
	for i in 3:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel",_box(Color("#356959"),12,4))
		orders.add_child(card)
		var inside := VBoxContainer.new()
		inside.add_theme_constant_override("separation",3)
		card.add_child(inside)
		var ticket := _button("Open slot",17,62,PAPER,func(): _serve(i),INK)
		ticket.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inside.add_child(ticket)
		_tickets.append(ticket)
		var gauge := _bar(GOLD)
		inside.add_child(gauge)
		_patience.append(gauge)
	board.add_child(_label("COOKING STATIONS",14,MINT))
	_recipe_row = BoxContainer.new()
	_recipe_row.add_theme_constant_override("separation",8)
	board.add_child(_recipe_row)
	for i in 2:
		var recipe := PanelContainer.new()
		recipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		recipe.add_theme_stylebox_override("panel",_box(PAPER,14,8))
		_recipe_row.add_child(recipe)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		recipe.add_child(row)
		var food := FoodBadge.new()
		food.dish = i
		food.mouse_filter = Control.MOUSE_FILTER_IGNORE
		food.custom_minimum_size = Vector2(74,70)
		row.add_child(food)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_theme_constant_override("separation",4)
		row.add_child(details)
		details.add_child(_label(SHIFT.FOOD[i],20,INK))
		var state_label := _label("Station free",14,GREEN)
		details.add_child(state_label)
		_state_line.append(state_label)
		var bar := _bar(SOUP if i == 1 else GOLD)
		details.add_child(bar)
		_cook.append(bar)
		var action := _button("Start cooking",16,44,GREEN,func(): _use_station(i))
		details.add_child(action)
		_station.append(action)
	_notice = _label("",16,CREAM)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size.y = 42
	board.add_child(_notice)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",7)
	board.add_child(footer)
	_start = _button("Start practice",16,44,GOLD,_start_or_resume,INK)
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_start)
	_legacy = _button("Regular job",16,44,GREEN,func(): regular_job_requested.emit())
	footer.add_child(_legacy)
	_help = _label("Tap or click  /  Arrows + Enter  /  D-pad + A  /  Esc or B pauses",13,MINT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board.add_child(_help)
	_all_controls.assign([_start,_legacy,_pause,_exit,_station[0],_station[1],_tickets[0],_tickets[1],_tickets[2]])
	resized.connect(func(): _layout(frame,contents))
	_layout(frame,contents)
	_refresh()

func _layout(frame: Control, contents: Control) -> void:
	# The world's 1152-wide logical canvas is scaled down on phones. Give
	# the counter its own readable UI scale without resizing the 3D viewport.
	var compact := size.x < size.y * 1.04
	var factor := maxf(1.0, size.x / 460.0) if compact else 1.0
	var virtual := size / factor
	_recipe_row.vertical = compact
	frame.scale = Vector2.ONE * factor
	frame.custom_minimum_size.x = clampf(virtual.x - 20.0,280.0,980.0)
	contents.custom_minimum_size.y = clampf(virtual.y - 132.0,180.0,520.0 if compact else 365.0)
	frame.reset_size()
	_center_frame(frame)

func _center_frame(frame: Control) -> void:
	frame.position = (size-frame.size*frame.scale)*.5

func _box(color: Color, radius: int, inset: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var bx := StyleBoxFlat.new()
	bx.bg_color = color
	bx.set_corner_radius_all(radius)
	bx.set_border_width_all(2 if border.a > 0 else 0)
	bx.border_color = border
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		bx.set_content_margin(side,inset)
	return bx

func _label(copy: String, point: int, color: Color) -> Label:
	var out := Label.new()
	out.text = copy
	out.add_theme_font_size_override("font_size",point)
	out.add_theme_color_override("font_color",color)
	return out

func _button(copy: String, point: int, height: int, color: Color, run: Callable, ink := CREAM) -> Button:
	var out := Button.new()
	out.text = copy
	out.custom_minimum_size.y = height
	out.add_theme_font_size_override("font_size",point)
	for style in ["","_hover","_pressed","_focus"]:
		out.add_theme_color_override("font"+style+"_color",ink)
	out.add_theme_color_override("font_disabled_color",Color("#a2c9b4"))
	out.add_theme_stylebox_override("normal",_box(color,9,5))
	out.add_theme_stylebox_override("hover",_box(color.lightened(.1),9,5))
	out.add_theme_stylebox_override("pressed",_box(color.darkened(.12),9,5))
	out.add_theme_stylebox_override("disabled",_box(Color("#295045"),9,5))
	out.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,9,4,Color("#ffd363")))
	out.pressed.connect(run)
	return out

func _bar(color: Color) -> ProgressBar:
	var out := ProgressBar.new()
	out.show_percentage = false
	out.custom_minimum_size.y = 8
	out.add_theme_stylebox_override("background",_box(Color("#b7c5ab"),4,0))
	out.add_theme_stylebox_override("fill",_box(color,4,0))
	return out

func _start_or_resume() -> void:
	if paused:
		paused = false
	else:
		model.start()
	_refresh()
	if _focus_paint: _station[0].grab_focus()

func _use_station(i: int) -> void:
	if paused: return
	model.station(i)
	_refresh()

func _serve(slot: int) -> void:
	if paused: return
	model.serve(slot)
	_refresh()

func _pause_or_leave() -> void:
	if model.started and not model.finished:
		paused = not paused
		_refresh()
		if _focus_paint and paused: _start.grab_focus()
	else:
		leave_requested.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and model.started and not model.finished:
		paused = true
		_stick_latched = true
		_refresh()

func _process(delta: float) -> void:
	if paused or not is_visible_in_tree() or not model.started or model.finished: return
	model.tick(delta)
	_refresh()

func _refresh() -> void:
	var active := model.started and not model.finished and not paused
	_time_line.text = "%ds left   |   %d / %d served" % [ceili(SHIFT.END-model.time),model.served,SHIFT.GOAL]
	_stage.text = ("GOAL MET" if model.served >= SHIFT.GOAL else "SHIFT COMPLETE") if model.finished else ("SHIFT PAUSED" if paused else "PRACTICE SHIFT  /  NO STARS AT STAKE")
	_start.visible = not active
	_start.text = "Resume shift" if paused else ("Play again" if model.finished else "Start practice")
	_legacy.visible = not model.started
	_exit.text = "Close"
	_pause.visible = active
	for i in 3:
		var row: Dictionary = model.tickets[i]
		_tickets[i].disabled = not active or row.is_empty()
		_tickets[i].text = "%s\nServe%s" % [SHIFT.FOOD[row.dish]," now" if model.plated[row.dish] else ""] if not row.is_empty() else "Open slot"
		_patience[i].value = 100.0*maxf(0.0,row.expires-model.time)/SHIFT.PATIENCE if not row.is_empty() else 0.0
	for i in 2:
		var station_state: int = model.state[i]
		var remain: float = maxf(0.0,model.deadline[i]-model.time)
		_station[i].disabled = not active
		var actions := ["Start cooking","Cooking...","Plate dish","Clear station"]
		_station[i].text = "On serving tray" if model.plated[i] else actions[station_state]
		var status := ["Station free","Cooking: %ds" % ceili(remain),"Plate within %ds" % ceili(remain),"Overcooked. Clear it."]
		_state_line[i].text = "Ready to serve" if model.plated[i] else status[station_state]
		var meter := 0.0
		if station_state == SHIFT.COOKING: meter = 1.0-remain/SHIFT.COOK[i]
		elif station_state == SHIFT.READY: meter = remain/SHIFT.PLATE_WINDOW
		elif model.plated[i]: meter = 1.0
		_cook[i].value = meter*100.0
	if model.finished:
		_notice.text = "%d served   /   %d left   /   %d overcooked   /   %d fast-service tips" % [model.served,model.missed,model.burnt,model.tips]
	elif paused:
		_notice.text = "Your orders and cooking timers are paused."
	elif not model.started:
		_notice.text = "Cook a dish, plate it when it's ready, then serve the matching ticket. Both stations can run together."
	else:
		_notice.text = model.notice
	if model.finished and _focus_paint and get_viewport().gui_get_focus_owner() != _start: _start.grab_focus()

func _focus_move(direction: Vector2) -> void:
	var owner := get_viewport().gui_get_focus_owner()
	var options: Array[Button] = []
	for button in _all_controls:
		if button.is_visible_in_tree() and not button.disabled: options.append(button)
	if options.is_empty(): return
	if not options.has(owner):
		options[0].grab_focus()
		return
	var here: Vector2 = owner.get_global_rect().get_center()
	var best: Button
	var rank := INF
	for button in options:
		var delta := button.get_global_rect().get_center()-here
		var forward := delta.dot(direction)
		if forward < 2.0: continue
		var score: float = forward + absf(delta.cross(direction))*3.0
		if score < rank:
			rank = score
			best = button
	if best != null: best.grab_focus()

func handle(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if _pad_device < 0: _pad_device = event.device
		if event.device != _pad_device: return true
		if event.axis == JOY_AXIS_LEFT_X: _stick.x = event.axis_value
		else: _stick.y = event.axis_value
		if _stick.length() < .28: _stick_latched = false
		if _stick.length() > .60 and not _stick_latched:
			_stick_latched = true
			_focus_paint = true
			_focus_move(Vector2(signf(_stick.x),0) if absf(_stick.x)>absf(_stick.y) else Vector2(0,signf(_stick.y)))
		return true
	if event is InputEventJoypadButton:
		if _pad_device < 0: _pad_device = event.device
		if event.device != _pad_device: return true
		var button: int = event.button_index
		var fresh: bool = event.pressed and not bool(_buttons_down.get(button,false))
		_buttons_down[button] = event.pressed
		if not fresh: return true
		_focus_paint = true
		if button == JOY_BUTTON_B: _pause_or_leave()
		elif button in [JOY_BUTTON_A,JOY_BUTTON_X]:
			var focus := get_viewport().gui_get_focus_owner() as Button
			if focus != null and _all_controls.has(focus) and not focus.disabled: focus.pressed.emit()
			elif _start.is_visible_in_tree(): _start.pressed.emit()
			else: _focus_move(Vector2.DOWN)
		else:
			var d: Vector2 = {JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN,JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT}.get(button,Vector2.ZERO)
			if d != Vector2.ZERO: _focus_move(d)
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: _pause_or_leave()
			KEY_1: _use_station(0)
			KEY_2: _use_station(1)
			KEY_3,KEY_4,KEY_5: _serve(event.physical_keycode-KEY_3)
			KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
				_focus_paint = true
				_focus_move({KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN,KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT}[event.physical_keycode])
			_: return false
		return true
	return false
