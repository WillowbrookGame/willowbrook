extends Node3D
## Presentation and inputs for the shared wreck. Only the host moves the bag.
const ROUND := preload("res://game/scuba/cargo_round.gd")
const ART := preload("res://game/scuba/cargo_art.gd")
const UI := preload("res://game/scuba/dive_style.gd")
var local := ROUND.new()
var art := ART.new()
var button := Button.new()
var reef: Node3D
var state := {}
var tracking := false
var towing := false
var _online := false
var _touch := false
var _s := 1.0
var _press_time := 0.0
var _celebrate := 0.0
var _target := Vector3.ZERO
var _highlight := false
var net_focus := 0.0

func setup(scene: Node3D) -> void:
	reef = scene
	name = "WreckRecovery"
	reef.add_child(self)
	add_child(art)
	art.build(local)
	state = local.view(1)
	button.name = "CargoAction"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(interact)
	reef.hud.add_child(button)

func layout(s: float, row: float, touch: bool) -> void:
	_s = s
	_touch = touch
	UI.button(button,s,_highlight)
	button.position = Vector2(135 if touch else 12,row+50)*s
	button.size = Vector2(135,44)*s
	_prompt()

func _position() -> Vector3:
	return Vector3(state.x, state.y, state.z)

func _action() -> String:
	if state.is_empty() or state.mode == "delivered": return ""
	if towing: return "release"
	if reef.diver.position.distance_to(_position()) > local.rules.reach: return ""
	if not state.lead: return "attach"
	return "help" if not state.helper else ""

func interact() -> void:
	if _press_time > 0 or reef._changing or reef._network_modal or reef.is_book_open() or state.is_empty(): return
	var action := _action()
	if action.is_empty():
		tracking = not tracking
	else:
		tracking = true
		if _online: reef._presence.cargo_action(action,int(state.round))
		else: local.request(1,reef.diver.position,action,int(state.round))
		_press_time = .18
	_prompt()

func _prompt() -> void:
	button.visible = not reef._changing and not reef._network_modal and not reef.is_book_open() and not state.is_empty() and state.mode != "delivered"
	if not button.visible: return
	var action := _action()
	var title := "Hide trail" if tracking else "Find mail"
	match action:
		"attach": title = "Catch bag" if state.mode=="drift" else "Attach"
		"release": title = "Release"
		"help": title = "Help tow"
	var prefix := "" if _touch else ("B   " if reef._pad_hint else "Q   ")
	if button.text != prefix+title:
		button.text = prefix+title
	var lit := action != "" and action != "release"
	if _highlight != lit:
		_highlight = lit
		UI.button(button,_s,lit)

func update(dt: float, blocked: bool) -> void:
	var session: Node = reef._presence
	var networked := is_instance_valid(session) and bool(session.admitted)
	if networked != _online:
		_online = networked
		local = ROUND.new()
		tracking = false
		_celebrate = 0
		state = {}
	var previous := String(state.get("mode",""))
	if _online:
		state = session.cargo_state
	elif OS.has_feature("web"):
		state = {}
	else:
		if not blocked: local.advance(dt,{1:reef.diver.position})
		state = local.view(1)
	_press_time = maxf(0,_press_time-dt)
	_celebrate = maxf(0,_celebrate-dt)
	art.visible = not state.is_empty()
	if not art.visible:
		towing = false
		net_focus = 0.0
		button.hide()
		return
	var arrived: bool = state.mode == "delivered" and previous != "delivered" and previous != ""
	if arrived and (tracking or towing or reef.diver.position.distance_to(local.net) < 13):
		_celebrate = 4
		tracking = false
	towing = state.viewer == state.lead or state.viewer == state.helper
	_target = _position()
	art.animate(dt,_target,state.mode,arrived)
	for i in 2:
		var id := int(state.lead if i==0 else state.helper)
		var from := Vector3.ZERO
		if id and id == state.viewer:
			from = reef.diver.position
		elif id and is_instance_valid(session) and session.rows.has(id):
			from = session.rows[id].position
		art.rope(i,from,id!=0)
	_prompt()
	# Looking up immediately would put the camera inside the coral garden.
	var focus := smoothstep(-15.8,-12.5,reef.diver.position.y) if towing else 0.0
	net_focus = move_toward(net_focus,focus,dt*2.8)

func tow_velocity(target: Vector3, vertical: float, geyser: float) -> Vector3:
	# Let the balloon lift both ends of the rope. Down still cancels the lift.
	target *= .76
	if is_zero_approx(vertical):
		var headroom: float = local.net.y + .6 - reef.diver.position.y
		target.y = clampf(headroom*1.55, -1.8, maxf(geyser,local.rules.lift))
	target.x += local.current(reef.diver.position.y) * (.22 if state.helper else 1.0)
	return target

func view_offset() -> Vector3:
	if net_focus <= 0.0: return Vector3.ZERO
	var offset: Vector3 = (_target - reef.diver.position).limit_length(2.0)*.32
	return (offset + Vector3.DOWN*.37) * net_focus

func bearing() -> Dictionary:
	if state.is_empty(): return {}
	if _celebrate > 0: return {"label":"Mail recovered!"}
	if state.mode == "delivered": return {}
	if towing:
		return {"label":"Tow to net", "point":local.net}
	if tracking or not _action().is_empty():
		return {"label":"Mailbag", "point":_target}
	return {}
