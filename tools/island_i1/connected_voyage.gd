extends "res://voyage_islands.gd"
## The signed-in Web session owns transport, recovery and progress.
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

func _panel() -> void:
	super._panel()
	if not state.is_empty() and not failure and state.port=="home" and not state.aboard and not _flying():
		_button("exit","Walk away",835,24,192,62)
