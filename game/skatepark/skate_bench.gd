extends Control
## The arrangement is generic: part kind, tray location and compatible socket.
## Art/part variants can be supplied here later without changing quest progress.
signal assembled(count: int)
const DESIGN := Vector2(640, 350)
const DECK := 0
const TRUCK := 1
const WHEEL := 2
const KINDS := [DECK,TRUCK,TRUCK,WHEEL,WHEEL,WHEEL,WHEEL]
const TRAY := [Vector2(139,184),Vector2(75,88),Vector2(208,108),Vector2(63,265),Vector2(111,295),Vector2(172,265),Vector2(222,298)]
const SOCKETS := [Vector2(464,183),Vector2(396,183),Vector2(532,183),Vector2(396,139),Vector2(396,227),Vector2(532,139),Vector2(532,227)]
const SNAP := [46.0,29.0,25.0]
var fitted := {}
var picked := -1
var pointer := -2
var dragged_at := Vector2.ZERO
var hint := "Fit the deck first."

func _ready() -> void:
	resized.connect(queue_redraw)

func stage() -> int:
	return DECK if fitted.is_empty() else (TRUCK if fitted.size() < 3 else WHEEL)

func begin_drag(at: Vector2, id: int) -> bool:
	if pointer != -2 or fitted.size() == KINDS.size():
		return false
	var best := -1
	var distance := INF
	for index in KINDS.size():
		if fitted.has(index):
			continue
		var gap: float = at.distance_to(TRAY[index])
		var area := Rect2(TRAY[index] - Vector2(101,27), Vector2(202,54)) if index == 0 else Rect2(TRAY[index] - Vector2(29,26), Vector2(58,52))
		if area.has_point(at) and gap < distance:
			best = index
			distance = gap
	if best < 0:
		return false
	if KINDS[best] != stage():
		hint = "Fit the deck first." if stage() == DECK else "Fit both trucks before the wheels."
		queue_redraw()
		return true
	pointer = id
	picked = best
	dragged_at = at
	queue_redraw()
	return true

func drop(at: Vector2, id: int) -> bool:
	if pointer != id or picked < 0:
		return false
	var selected := picked
	cancel_drag()
	var best := -1
	var distance: float = SNAP[KINDS[selected]]
	for socket in KINDS.size():
		if KINDS[socket] != KINDS[selected] or fitted.values().has(socket):
			continue
		var gap: float = at.distance_to(SOCKETS[socket])
		if gap <= distance:
			best = socket
			distance = gap
	if best < 0:
		hint = "Try dropping that part over a glowing outline."
		queue_redraw()
		return false
	fitted[selected] = best
	match fitted.size():
		1: hint = "Fit a truck at each end of the deck."
		3: hint = "Snap a wheel onto each axle end."
		7:
			hint = "Starter board assembled!"
			assembled.emit(fitted.size())
	queue_redraw()
	return true

func cancel_drag() -> void:
	picked = -1
	pointer = -2
	queue_redraw()

func _fit() -> float:
	return maxf(0.01,minf(size.x / DESIGN.x,size.y / DESIGN.y))

func _offset() -> Vector2:
	return (size - DESIGN * _fit()) * 0.5

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == -1:
		return
	var id := -1
	var at := Vector2.ZERO
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		id = event.index
		at = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT or event is InputEventMouseMotion:
		at = event.position
	else:
		return
	at = (at - _offset()) / _fit()
	if event is InputEventScreenTouch and event.canceled and pointer == id:
		cancel_drag()
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			begin_drag(at,id)
		else:
			drop(at,id)
	elif pointer == id:
		dragged_at = at
		queue_redraw()
	accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_drag()

func _draw() -> void:
	draw_set_transform(_offset(), 0.0, Vector2.ONE * _fit())
	draw_rect(Rect2(Vector2.ZERO, DESIGN), Color("#815538"))
	for y in [67,120,174,224,278]:
		draw_line(Vector2(0,y),Vector2(640,y),Color("#9b6e49"),2.0)
	_panel(Rect2(20,43,242,270),Color("#543e34"),18)
	_panel(Rect2(298,43,321,270),Color("#163c46"),18)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(23,31),"FOUND PARTS",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#fff2cf"))
	draw_string(font,Vector2(308,31),"BUILD HERE  ·  %d / 7" % fitted.size(),HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#fff2cf"))
	var placed: Array = fitted.values()
	for socket in KINDS.size():
		# Draw the deck first so the axle sockets remain visible on top of it.
		var filled := placed.has(socket)
		var ink := Color("#ffcc70") if KINDS[socket] == stage() and not filled else Color("#6894a0")
		_part(KINDS[socket],SOCKETS[socket],not filled,ink)
	for i in KINDS.size():
		if not fitted.has(i) and i != picked:
			_part(KINDS[i],TRAY[i])
	if picked >= 0:
		_part(KINDS[picked],dragged_at)
	draw_string(font,Vector2(20,338),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("#fff2cf"))

func _panel(rect: Rect2, color: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func _part(kind: int, at: Vector2, ghost := false, ink := Color.WHITE) -> void:
	if kind == DECK:
		_panel(Rect2(at-Vector2(106,31),Vector2(212,62)),ink if ghost else Color("#452e25"),29)
		_panel(Rect2(at-Vector2(102,27),Vector2(204,54)),Color("#163c46") if ghost else Color("#deb07a"),26)
		if not ghost:
			for shift in [-67,67]:
				for y in [-8,8]:
					draw_circle(at+Vector2(shift,y),2.5,Color("#744d33"),true,-1,true)
	elif kind == TRUCK:
		draw_line(at-Vector2(0,33),at+Vector2(0,33),ink if ghost else Color("#d5e0e4"),7.0,true)
		_panel(Rect2(at-Vector2(13,14),Vector2(26,28)),ink if ghost else Color("#9caeb8"),5)
		if not ghost:
			draw_circle(at,5,Color("#344d58"),true,-1,true)
	else:
		draw_circle(at,15,ink if ghost else Color("#f8d9a0"),not ghost,3.0 if ghost else -1.0,true)
		if not ghost:
			draw_circle(at,5,Color("#5f645b"),true,-1,true)
