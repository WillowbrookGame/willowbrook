extends Node3D
## Presentation and inputs for the shared wreck. Only the host moves the bag.
const ROUND := preload("res://game/scuba/cargo_round.gd")
const ART := preload("res://game/scuba/cargo_art.gd")
const UI := preload("res://game/scuba/dive_style.gd")
var local := ROUND.new()
var art := ART.new()
var encounter := preload("res://game/scuba/shark_encounter.gd").new()
var button := Button.new()
var signal_button := Button.new()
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
# Approach the open end from beyond the rock face, then swim up the slope.
const TRAIL := [Vector3(-10,-25,-69),Vector3(-21,-26,-69),Vector3(-21,-26,-62),
	Vector3(-27,-23,-54),Vector3(-30,-20,-46),Vector3(-26,-17,-38),
	Vector3(-22,-15,-30),Vector3(-21.65,-15.55,-23),Vector3(-21.65,-15,-17)]
var waypoint := 0

func setup(scene: Node3D) -> void:
	reef = scene
	name = "WreckRecovery"
	reef.add_child(self)
	add_child(art)
	art.build(local)
	encounter.setup(self)
	state = local.view(1)
	button.name = "CargoAction"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(interact)
	reef.hud.add_child(button)
	signal_button.name = "ReefPing"
	signal_button.focus_mode = Control.FOCUS_NONE
	signal_button.pressed.connect(ping)
	signal_button.hide()
	reef.hud.add_child(signal_button)

func ping() -> void:
	if not _online or reef._changing or reef._network_modal or reef.is_book_open(): return
	if not state.is_empty() and state.ping.is_empty():
		reef._presence.cargo_action("ping",int(state.round))

func layout(s: float, row: float, touch: bool) -> void:
	_s = s
	_touch = touch
	UI.button(button,s,_highlight)
	button.position = Vector2(135 if touch else 12,row+50)*s
	button.size = Vector2(135,44)*s
	UI.button(signal_button,s,false)
	signal_button.position = Vector2(276 if touch else 152,row+50)*s
	signal_button.size = Vector2(54 if touch else 84,44)*s
	_prompt()

func _position() -> Vector3:
	return Vector3(state.x, state.y, state.z)

func _action() -> String:
	if state.is_empty(): return ""
	if state.mode == "delivered":
		return "replay" if state.replay and reef.diver.position.distance_to(local.net)<=local.rules.reach else ""
	if towing: return "release"
	if reef.diver.position.distance_to(_position()) > local.rules.reach: return ""
	if not state.lead: return "attach"
	return "help" if not state.helper else ""

func interact() -> void:
	if reef.nursery.riding or reef.valley.riding or _press_time > 0 or reef._changing or reef._network_modal or reef.is_book_open() or state.is_empty(): return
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
	signal_button.visible = _online and not reef._changing and not reef._network_modal and not reef.is_book_open() and not state.is_empty()
	if signal_button.visible:
		signal_button.disabled = not state.ping.is_empty()
		var sent: bool = state.ping.get("id")==state.viewer
		signal_button.text = "Sent" if sent else ("Ping" if _touch else "P  Ping")
	button.visible = not reef._changing and not reef._network_modal and not reef.is_book_open() and not state.is_empty() and (state.mode != "delivered" or state.replay)
	if not button.visible: return
	var action := _action()
	var title := "Hide trail" if tracking else "Find mail"
	if state.replay and not tracking:
		title = "Find net" if waypoint == TRAIL.size() else "Find cave"
	match action:
		"attach": title = "Catch" if state.mode=="drift" else "Attach"
		"replay": title = "Replay"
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
		waypoint = 0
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
		signal_button.hide()
		return
	if _online:
		if local.round_id != state.round: local.select_haul(int(state.round))
		local.pos = _position()
		local.charged = state.charged
		local.pulse = state.pulse
	var arrived: bool = state.mode == "delivered" and previous != "delivered" and previous != ""
	if arrived and (tracking or towing or reef.diver.position.distance_to(local.net) < 13):
		_celebrate = 4
		tracking = true
	if not state.replay:
		waypoint = 0
	elif tracking and waypoint < TRAIL.size():
		if reef.diver.position.distance_to(TRAIL[waypoint]) < 3.6:
			waypoint += 1
			if waypoint == TRAIL.size(): tracking = false
	towing = state.viewer == state.lead or state.viewer == state.helper
	_target = _position()
	art.animate(dt,_target,state.mode,arrived,local,reef.art.floor_at(_target))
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
	var focus := smoothstep(local.start.y+.45,local.start.y+3.75,reef.diver.position.y) if towing and local.charged else 0.0
	# Keep the bed and patrol in view until the tube clears the deep water.
	if local.stage==2: focus *= smoothstep(-23,-15,reef.diver.position.y)
	net_focus = move_toward(net_focus,focus,dt*2.8)

func tow_velocity(target: Vector3, vertical: float, geyser: float) -> Vector3:
	# Let the balloon lift both ends of the rope. Down still cancels the lift.
	target *= .76
	if not local.charged:
		# A flooded case pulls the line back down until it reaches the vent.
		target.y = clampf((local.start.y+.6-reef.diver.position.y)*2,-3,1)
		return target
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
	if _celebrate > 0:
		return {"label":["Mail recovered!","Case recovered!","3/3   Mail delivered!"][local.stage],"postcard":local.stage==2}
	if state.mode == "delivered":
		if not state.replay or not tracking: return {}
		if waypoint == TRAIL.size(): return {"label":"Replay","point":local.net}
		var title := "Crystal arch" if waypoint < 3 else "Overhang"
		return {"label":title,"point":TRAIL[waypoint]}
	if towing:
		if not local.charged: return {"label":"Bubble vent","point":local.vent+Vector3.UP*1.35}
		if local.stage == 2:
			var label := "Calm" if _target.x < local.rules.shelterX else ("Lull" if local.pulse<1.25 else "Surge")
			return {"label":label+" · Net","point":local.net}
		return {"label":"Tow to net", "point":local.net}
	if tracking or not _action().is_empty():
		return {"label":"%d/3 %s" % [local.stage+1,local.haul.name], "point":_target}
	return {}
