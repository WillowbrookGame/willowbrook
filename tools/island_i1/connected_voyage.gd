extends "res://voyage_islands.gd"
## The signed-in Web session owns transport, recovery and progress.
var controller
var latest := {}
var staging := false
var left_terminal := false
var exiting := false

func _mainland() -> void:
	if not staging: super._mainland()

func build_mainland() -> void:
	super._mainland()

func _connect_harbor(_port: int) -> void:
	pass

func _receive() -> void:
	if latest.is_empty(): return
	state = latest
	latest = {}
	super._receive()
	if state.port!="home" or state.aboard or _flying():
		left_terminal = true
	elif left_terminal and not exiting:
		exit_terminal()

func _send(m: Dictionary) -> void:
	if not account.admitted or m.op in ["idle","transfer","garage","cast"]: return
	if not state.is_empty():
		m.flight = state.air.flight
		if not m.has("boat"): m.boat = state.craft
	m.type = "islandTravel"
	account._send_packet(m)

func _note(what: String) -> void:
	if what=="festival_constructed": rally.session = account
	super._note(what)

func exit_terminal() -> void:
	if exiting or state.is_empty() or state.port!="home" or state.aboard or _flying(): return
	exiting = true
	_send({"op":"exit"})

func _unhandled_key_input(event: InputEvent) -> void:
	if staging: return
	if event.is_pressed() and event.keycode==KEY_ESCAPE:
		if not in_activity: exit_terminal()
		return
	super._unhandled_key_input(event)

func _action(key: String) -> void:
	if staging: return
	if key=="exit": exit_terminal()
	elif key not in ["cast","transfer"] and not exiting: super._action(key)

func _down(key: String) -> bool:
	return super._down(key) or (not in_activity and controller.pressed(key))

func _rudder() -> float:
	var left := super._down("port")
	var right := super._down("starboard")
	if left or right: return int(left)-int(right)
	if in_activity or controller.context!="helm": return 0.
	# Both axes already have a dead zone. Keep fine corrections near centre
	# without sacrificing the D-pad or full-lock turning rate.
	var x: float = controller.stick.x
	if absf(controller.turn)>absf(x): x = controller.turn
	return -x*(.55+.45*absf(x))

func _walk_input(dt: float) -> void:
	super._walk_input(dt)
	if controller.stick!=Vector2.ZERO or controller.turn!=0.:
		rally.look -= controller.turn*dt*2.5
		rally.travel = -controller.stick

func _button(key: String,title: String,x: int,y: int,w: int,h: int,tint := INK) -> void:
	if controller.show_pad: title = controller.caption(key,title,_flying(),walking or _on_key())
	super._button(key,title,x,y,w,h,tint)

func _panel() -> void:
	super._panel()
	if not state.is_empty() and not failure and state.port=="home" and not state.aboard and not _flying():
		_button("exit","Walk away",835,24,192,62)

# The ferry strip belongs to the paused walking world. Only borrow its art.
var shore_view
func stream_beach(ferry_link) -> void:
	var distance := Vector2(boat.position.x+5.,boat.position.z-122.).length()
	if distance>225.:
		if shore_view:
			shore_view.queue_free()
			shore_view = null
			offshore.show()
		return
	if not shore_view and distance<175.:
		shore_view = load("res://connected_coast.gd").new()
		add_child(shore_view)
		shore_view.begin(ferry_link)
	if shore_view and not shore_view.finished:
		shore_view.advance()
		if shore_view.finished:
			offshore.hide()
			shore_view.show()

func _travel_scenery(enabled: bool) -> void:
	super._travel_scenery(enabled)
	if shore_view: shore_view.visible = enabled and shore_view.finished

func beach_ready() -> bool:
	return shore_view!=null and shore_view.finished
