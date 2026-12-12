extends Node3D
## Town keeps simulating while a second camera looks down at the actual bench.
const Barn := preload("res://game/maker_barn/barn.gd")
const Bench := preload("res://game/maker_barn/workbench.gd")
const Run := preload("res://game/maker_barn/run.gd")

var focused := false
var bench := Bench.new()
var run := Run.new()
var lens := Camera3D.new()
var tool := Run.STRAIGHT
var revision := -1
var _town: Node3D
var _hud: CanvasLayer
var _session: Node
var _arrival := 0
var _started := false
var _launched := 0
var _follow := false
var _previous_age := -1.0
var _confirm_until := 0
var _confirm_action := ""
var _notice_until := 0
var _notice := ""
var _sound := AudioStreamPlayer3D.new()
var _hidden: Array[Node3D] = []
var _touch := -1
var _dragging := false
var _intro: Tween
var _intro_from: Transform3D
var _intro_fov := 0.0
var _intro_ratio := 0.0
var _last_size := Vector2.ZERO

func setup(town: Node3D, hud: CanvasLayer) -> void:
	_town = town
	_hud = hud
	var kit: Dictionary = Run.KIT.data
	position = Vector3(kit.x,0,kit.z)
	rotation.y = PI*.5
	Barn.new().build(self)
	add_child(bench)
	bench.build()
	bench.select_tool(tool)
	bench.add_child(lens)
	bench.add_child(_sound)
	_sound.max_distance = 12
	_sound.unit_size = 4
	_sound.volume_db = -15
	_sound.max_polyphony = 4
	if OS.has_feature("web"):
		_session = get_node("/root/WillowbrookBrowserSession")
		_session.maker_barn_snapshot.connect(sync)
		_session.maker_barn_error.connect(_say)
	_apply(PackedInt32Array(kit.starter),-1)
	_readout()

func nearby() -> bool:
	var p := to_local(_town.player.global_position)
	return absf(p.y) < .55 and p.z > -2.5 and Vector2(p.x,p.z).length() <= Run.KIT.data.reach

func enter() -> void:
	if focused or not nearby(): return
	focused = true
	_town.set_zone_modal(true)
	_hud.hide()
	# Keep heads and nameplates out of the tool tray on the near edge.
	for actor: Node3D in [_town.player,_town.get_node_or_null("OnlineVisitors"),_town.get_node_or_null("OutdoorPets")]:
		if is_instance_valid(actor) and actor.visible:
			_hidden.append(actor)
			actor.hide()
	_intro_from = _town.camera.global_transform
	_intro_fov = _town.camera.fov
	lens.make_current()
	_intro = create_tween()
	_intro.tween_method(_focus,0.0,1.0,.49).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_focus(0.0)
	_hint()
	if _started and _age() >= run.end_time and run.gap > 0: bench.hover(run.gap,0)

func cancel_pointer() -> void:
	_dragging = false
	_touch = -1
	_confirm_until = 0

func leave() -> void:
	if not focused: return
	_follow = false
	focused = false
	if _intro: _intro.kill()
	cancel_pointer()
	_notice_until = 0
	bench.hover(-1,0)
	_town.camera.make_current()
	_hud.show()
	for actor in _hidden:
		if is_instance_valid(actor): actor.show()
	_hidden.clear()
	if _session == null or _session.admitted: _town.set_zone_modal(false)
	_readout()

func _focus(ratio: float) -> void:
	_intro_ratio = ratio
	_last_size = get_viewport().get_visible_rect().size
	var aspect := _last_size.x / maxf(1.0,_last_size.y)
	var target := Vector3(.46,.0,.4)
	var shot := Transform3D(Basis.IDENTITY,Vector3(.46,4.16,2.44)).looking_at(target,Vector3.UP)
	var view := _intro_from.interpolate_with(bench.global_transform * shot,ratio)
	# Pass under the doorway sign before rising toward the rafters.
	var aisle := to_global(Vector3(0,1.93,.42))
	view.origin = _intro_from.origin.bezier_interpolate(aisle,aisle,bench.to_global(shot.origin),ratio)
	lens.global_transform = view
	lens.fov = lerpf(_intro_fov,rad_to_deg(2.0*atan(maxf(.485,.696/aspect))),ratio)

func _apply(cells: PackedInt32Array, age_ms: int) -> void:
	if cells != run.cells:
		var changed := -1
		if focused and not run.cells.is_empty():
			for i in cells.size():
				if cells[i] == run.cells[i]: continue
				if changed >= 0:
					changed = -1
					break
				changed = i
		run.rebuild(cells)
		bench.lay_out(run,changed)
	_started = age_ms >= 0
	_follow = focused and _started and age_ms < 600
	_launched = Time.get_ticks_msec()-age_ms
	if focused and _intro_ratio >= .99: _focus(1.0)
	bench.hover(-1,0)
	_previous_age = -1
	_confirm_until = 0
	_notice_until = 0
	bench.animate(run,age_ms*.001)
	if age_ms >= 0 and age_ms < 350: _ping(.92)
	elif focused: _ping(1.36)
	_readout()

func sync(state: Dictionary) -> void:
	_arrival = Time.get_ticks_msec()
	# A restarted server can reuse a revision. Reconcile the board on reconnect.
	var cells := PackedInt32Array(state.cells)
	if revision == int(state.revision) and cells == run.cells and _started == (state.age >= 0):
		# Correct big stalls (background tabs) without jitter between snapshots.
		if state.age >= 0 and absf(_arrival-_launched-state.age) > 180:
			_launched = _arrival-int(state.age)
		return
	var joined := revision < 0
	revision = int(state.revision)
	_apply(cells,int(state.age))
	if not joined and focused and not state.builder.is_empty() and state.age < 0:
		_say("Last move by " + str(state.builder).left(16),1050)

func _age() -> float:
	return (Time.get_ticks_msec()-_launched)*.001 if _started else -1.0

func _rolling() -> bool:
	return _started and _age() < run.end_time+.57

func action(verb: String, slot := -1, piece := 0) -> void:
	if not focused: return
	if _rolling() and verb != "reset":
		_say("Reset to stop the marble")
		return
	if _session != null:
		if revision < 0 or Time.get_ticks_msec()-_arrival > 3500 or not _session.maker_barn_action(verb,revision,slot,piece):
			_say("Waiting for the shared bench")
		return
	var next := run.cells.duplicate()
	match verb:
		"place": next[slot] = piece
		"clear": next.fill(0)
		"starter": next = PackedInt32Array(Run.KIT.data.starter)
	_apply(next,0 if verb == "go" else -1)

func _clear_or_restore() -> void:
	var empty := run.cells.count(0) == run.cells.size()
	var verb := "starter" if empty else "clear"
	if _confirm_until > Time.get_ticks_msec() and _confirm_action == verb:
		action(verb)
	else:
		_confirm_action = verb
		_confirm_until = Time.get_ticks_msec()+3000
		_say("Tap again for starter track" if empty else "Tap again to clear all pieces",3000)

func _say(message: String, duration := 1750) -> void:
	_notice = message
	_notice_until = Time.get_ticks_msec()+duration
	_readout()

func _hint() -> void:
	if not _started:
		_say("Press GO to test the track" if run.cells == PackedInt32Array(Run.KIT.data.starter) else "Tap a piece to rotate it",2800)

func _readout() -> void:
	var message := "Tap to place  •  Tap again to turn"
	if tool == Run.REMOVE: message = "Tap a piece to remove it"
	var clear := "Starter" if run.cells.count(0) == run.cells.size() else "Clear"
	if not focused: message = "MAKER BARN    •    MARBLE RUN"
	if _started:
		if _age() < run.end_time: message = "Rolling…"
		elif run.won: message = "Finish!  •  You made it!"
		elif run.gap > 0 and run.cells[run.gap] != 0: message = "Try turning the marked piece"
		elif run.gap > 0: message = "Gap!  •  Snap in a piece"
		else: message = "Off the edge!  •  Try a turn"
	if _notice_until > Time.get_ticks_msec(): message = _notice
	if _confirm_until > Time.get_ticks_msec(): clear = "Sure?"
	bench.readout(message,clear,_rolling())

func _process(_delta: float) -> void:
	if focused:
		if not _town.zone_modal or not nearby() or (_session != null and not _session.admitted):
			leave()
			return
		if _last_size != get_viewport().get_visible_rect().size: _focus(_intro_ratio)
		if _notice_until > 0 and _notice_until <= Time.get_ticks_msec():
			_notice_until = 0
			_readout()
	if not _started: return
	var age := _age()
	if _previous_age > run.end_time+1.25: return
	bench.animate(run,age)
	if _follow and focused: _follow_marble(age)
	for i in run.hits.size():
		if _previous_age < run.hits[i] and age >= run.hits[i] and age - run.hits[i] < .16:
			_ping(1.1+.09*(i%4))
	if _previous_age < run.end_time and age >= run.end_time:
		if run.gap > 0: bench.hover(run.gap,0)
		if age-run.end_time < .25: _ping(1.82 if run.won else .55)
		_notice_until = 0
		_readout()
	if _previous_age < run.end_time+.57 and age >= run.end_time+.57: _readout()
	if run.won:
		for i in 2:
			var beat := run.end_time+.16+.16*i
			if _previous_age < beat and age >= beat and age-beat < .15: _ping(2.28+.44*i)
	_previous_age = age

# Dolly in over the track, look slightly ahead, then pull back to the edit view.
# A tap during the shot always returns to the overhead controls.
func _follow_marble(age: float) -> void:
	var pull := smoothstep(0.0,.5,age)*(1.0-smoothstep(run.end_time+.18,run.end_time+.76,age))
	_focus(1.0)
	if age >= run.end_time+.76:
		_follow = false
		return
	var target := (run.ball_at(age-.16)+2*run.ball_at(age)+run.ball_at(age+.23))*.25
	var offset := Vector3(.57-target.x*.41,1.01,1.44)
	var shot := Transform3D(Basis.IDENTITY,target+offset).looking_at(target,Vector3.UP)
	lens.global_transform = lens.global_transform.interpolate_with(bench.global_transform*shot,pull)
	lens.fov = lerpf(lens.fov,51.0,pull)

func _point(screen: Vector2, height: float) -> Vector3:
	var from := bench.to_local(lens.project_ray_origin(screen))
	var dir := bench.global_basis.inverse()*lens.project_ray_normal(screen)
	return from + dir * ((height-from.y)/minf(-.001,dir.y))

func _slot(screen: Vector2) -> int:
	# Pick the visible track before the wood below it, especially on tall ramps.
	var closest := .175
	var best := -1
	for i: int in run.rails:
		var path: Variant = run.rails[i]
		var middle: Vector3 = path[path.size()/2]
		var distance := middle.distance_to(_point(screen,middle.y))
		if distance < closest:
			closest = distance
			best = i
	if best >= 0: return best
	var p := _point(screen,.045)
	var x := roundi(p.x/Run.STEP)+3
	var z := roundi(p.z/Run.STEP)+2
	return x + z*Run.COLS if x >= 0 and x < Run.COLS and z >= 0 and z < Run.ROWS else -1

func _tap(screen: Vector2, remove := false, drop := false) -> void:
	if _intro_ratio < .95: return
	if _follow:
		_follow = false
		_focus(1.0)
		return
	var p := _point(screen,.16)
	if not drop and p.x > 1.84 and p.x < 2.937 and p.z > -1.81 and p.z < 2.13:
		if p.z < -.5: action("go")
		elif p.z < .29: action("reset")
		elif p.z < 1.14: _clear_or_restore()
		else: leave()
		return
	_confirm_until = 0
	if not drop and p.z > 1.315 and p.z < 2.09 and absf(p.x) < 1.795:
		tool = Bench.TOOLS[clampi(roundi(p.x/.89+1.5),0,3)]
		_dragging = true
		bench.select_tool(tool)
		bench.hover(-1,0)
		_ping(1.6)
		_say("Tap a piece to remove it" if tool == Run.REMOVE else "Tap a space  •  Tap again to turn")
		return
	var slot := _slot(screen)
	if slot < 0: return
	if slot == 0:
		if not drop: action("go")
		return
	if slot == Run.FINISH: return
	var piece := run.suggest(slot,tool)
	if remove or tool == Run.REMOVE: piece = 0
	elif run.cells[slot] != 0 and not drop: piece = Run.rotate_piece(run.cells[slot])
	if piece != run.cells[slot]: action("place",slot,piece)

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_E: leave()
			KEY_SPACE, KEY_ENTER: action("go")
			KEY_R: action("reset")
			KEY_1,KEY_2,KEY_3,KEY_4:
				tool = Bench.TOOLS[event.physical_keycode-KEY_1]
				bench.select_tool(tool)
				_readout()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_B: leave()
		elif event.button_index == JOY_BUTTON_A: action("go")
		elif event.button_index == JOY_BUTTON_Y: action("reset")
	elif event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and (_touch < 0 or event.index == _touch):
			_touch = event.index
			_dragging = false
			_tap(event.position)
		elif not event.pressed and event.index == _touch:
			if _dragging and not event.canceled: _tap(event.position,false,true)
			_touch = -1
			_dragging = false
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			_dragging = false
			_tap(event.position,event.button_index == MOUSE_BUTTON_RIGHT)
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _dragging:
			_dragging = false
			_tap(event.position,false,true)
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _intro_ratio >= .95 and not _rolling() and not _follow:
		var slot := _slot(event.position)
		if slot <= 0 or slot == Run.FINISH: slot = run.gap if _started else -1
		var preview := run.suggest(slot,tool) if slot > 0 and run.cells[slot] == 0 else 0
		bench.hover(slot,preview)

static func _note() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(11026)
	for i in 5513:
		var t := float(i)/wave.mix_rate
		var tone := sin(TAU*392*t)+.28*sin(TAU*795*t)*exp(-27*t)
		data.encode_s16(i*2,int(19000*tone*exp(-20*t)*minf(t*500,1)))
	wave.data = data
	return wave

func _ping(pitch: float) -> void:
	if DisplayServer.get_name() == "headless": return
	if _sound.stream == null: _sound.stream = _note()
	_sound.pitch_scale = pitch
	_sound.play()
