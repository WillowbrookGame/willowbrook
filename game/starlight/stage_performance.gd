extends Node3D
const RHYTHM := preload("res://game/starlight/rhythm_run.gd")
const GEOM := preload("res://game/starlight/stage_geometry.gd")
const SONG := preload("res://game/starlight/starlight-practice.wav")
const NAMES := ["LEFT","CENTER","RIGHT"]
const HINTS := ["J  /  D-pad Left","K or Space  /  A","L  /  D-pad Right"]
const COLORS := [Color("#79dabb"),Color("#ffd37b"),Color("#c8b4ff")]
var town: Node3D
var camera: Camera3D
var music: AudioStreamPlayer
var hud: CanvasLayer
var heading: Label
var tip: Label
var meter: Label
var pads: Array[Button] = []
var pad_idle: StyleBoxFlat
var pad_ready: Array[StyleBoxFlat] = []
var approach: Array[ProgressBar] = []
var replay: Button
var performance: RHYTHM
var open := false
var elapsed := 0.0
var previous_yaw := 0.0
var receipt := false
var note_flash: Array[float] = [0.0,0.0,0.0]
var cue_lights: Array[OmniLight3D] = []
var feedback_until := 0.0
var feedback := ""
var account: Node
var request_id := ""
var run_id := ""
var pending := ""
var sent_at := 0
var next_send := 0
var song_started := false
var online_start_tick := 0.0

func setup(host: Node3D) -> void:
	town = host
	if OS.has_feature("web"):
		account = get_node_or_null("/root/WillowbrookBrowserSession")
		if account != null: account.starlight_reply.connect(_account_reply)
	camera = Camera3D.new()
	camera.position = Vector3(57.8,3.06,-42.2)
	camera.fov = 49.0
	add_child(camera)
	camera.look_at(Vector3(54,1.4,-49.22))
	music = AudioStreamPlayer.new()
	music.stream = SONG
	music.volume_db = -5.0
	add_child(music)
	for lane in 3:
		var wash := OmniLight3D.new()
		wash.light_color = COLORS[lane]
		# Even a zero-energy light can select omni-light shaders in WebGL.
		# Keep the stage out of Town's lighting pass between performances.
		wash.hide()
		wash.omni_range = 4.6
		wash.position = Vector3(51.8+lane*2.2,3.1,-49.5)
		add_child(wash)
		cue_lights.append(wash)
	_build_hud()

func prompt() -> String:
	if open: return ""
	var at: Vector3 = town.player.position
	if absf(at.y-GEOM.DECK_Y)>.30 or absf(at.x-54)>1.85 or at.z< -50.1 or at.z> -46.05:
		return ""
	if account != null and not account.starlight_available(): return ""
	var memberships: Array = account.job_memberships() if account != null else town.profile.memberships()
	if not memberships.has("singing"): return "Talk to the stage host to get hired"
	if account == null and town.profile.active(): return "Finish the other activity first"
	return "Start stage performance"

func start() -> void:
	if prompt() != "Start stage performance": return
	open = true
	previous_yaw = town.look_yaw
	town._release_look()
	town.set_zone_modal(true)
	town.player.position = GEOM.PERFORMANCE_SPOT
	town.player.velocity = Vector3.ZERO
	town.look_yaw = PI
	town.player.rotation.y = PI
	town.get_node("WorldHUD").hide()
	camera.make_current()
	hud.show()
	_play()

func _play() -> void:
	if not open: return
	for wash in cue_lights:
		wash.show()
	performance = RHYTHM.new()
	elapsed = 0.0
	receipt = false
	feedback = ""
	feedback_until = 0.0
	note_flash = [0.0,0.0,0.0]
	replay.hide()
	heading.text = "Starlight Stage"
	tip.text = "Tap the matching pad when it lights up. Aim for 8 of 12 to earn 2 Stars."
	music.stop()
	song_started = false
	if account != null:
		request_id = Crypto.new().generate_random_bytes(12).hex_encode()
		run_id = ""
		_send("start")
		_refresh()
		meter.text = "Getting the band ready…"
	else:
		music.play()
		song_started = true
		_refresh()

func close() -> void:
	if not open: return
	open = false
	pending = ""
	if account != null and not request_id.is_empty(): account.starlight_command("end",{"request":request_id})
	music.stop()
	for wash in cue_lights: wash.hide()
	hud.hide()
	town.look_yaw = previous_yaw
	town.player.rotation.y = previous_yaw
	town.camera.make_current()
	town.get_node("WorldHUD").show()
	town.set_zone_modal(false)

func _process(delta: float) -> void:
	if not open: return
	if not pending.is_empty():
		if Time.get_ticks_msec() >= next_send: _send(pending)
		return
	if performance.finished: return
	elapsed = (float(Time.get_ticks_msec())-online_start_tick)/1000.0 if account != null else elapsed+delta
	if not song_started and elapsed >= 0.0:
		song_started = true
		music.play(elapsed)
	performance.judge_time(elapsed)
	for lane in 3:
		note_flash[lane] = maxf(0.0,note_flash[lane]-delta)
	if performance.finished:
		if account != null:
			_send("finish")
			meter.text = "Saving your performance…"
		else: _results()
	else: _refresh()

func hit(lane: int) -> void:
	if not open or performance.finished or not pending.is_empty(): return
	var cue := performance.upcoming(elapsed,lane)
	if performance.press(lane,elapsed):
		if account != null and cue >= 0: account.starlight_command("note",{"run":run_id,"index":cue,"lane":lane})
		note_flash[lane] = .31
		feedback = "Nice!"
		feedback_until = elapsed+.46
	_refresh()

func _send(operation: String) -> void:
	pending = operation
	sent_at = Time.get_ticks_msec()
	next_send = sent_at+950
	account.starlight_command(operation,{"request":request_id} if operation=="start" else {"run":run_id})

func _account_reply(reply: Dictionary) -> void:
	if not open or pending.is_empty() or reply.get("operation") != pending: return
	if pending=="start" and reply.get("request") != request_id: return
	if pending=="finish" and reply.get("run") != run_id: return
	if reply.get("ok") != true:
		meter.text = str(reply.get("error","The stage is unavailable."))
		if reply.get("retry") == true:
			next_send = Time.get_ticks_msec()+350
		else:
			pending = ""
			performance.finished = true
			replay.show()
		return
	var operation := pending
	pending = ""
	if operation == "start":
		run_id = str(reply.run)
		var delay := float(reply.startAt)-float(reply.serverTime)
		var one_way := clampf(float(Time.get_ticks_msec()-sent_at)*.5,0,320)
		online_start_tick = float(Time.get_ticks_msec())+delay-one_way
		elapsed = (one_way-delay)/1000.0
		_refresh()
	else: _results(int(reply.hits),int(reply.earned))

func _results(online_hits := -1, online_earned := -1) -> void:
	heading.text = "Show complete!"
	for wash in cue_lights: wash.hide()
	for lane in 3:
		pads[lane].disabled = true
		pads[lane].self_modulate = Color.WHITE
		approach[lane].value = 0
	var hits: int = online_hits if online_hits>=0 else performance.hits
	var score := "%d / %d cues" % [hits,performance.states.size()]
	if hits >= int(performance.chart.goal):
		if account == null and not receipt:
			receipt = town.profile.change_stars(int(performance.chart.reward))
		var saved: String = ("+%d Stars" % online_earned) if account != null else ("+2 Stars" if receipt else "Stars didn't save.")
		tip.text = "%s   •   %s" % [score,saved]
	else:
		tip.text = "%s   •   Give the song another go when you’re ready." % score
	meter.text = "Play again, or head back to Town."
	replay.show()

func _refresh() -> void:
	var window: float = performance.chart.window
	var ahead: float = performance.chart.preview
	var first: float = performance.chart.beats[0].at
	var lead := first-elapsed
	meter.text = "%s   •   %d / %d" % [feedback if elapsed<feedback_until else ("Get ready" if lead>window else "On the beat"),performance.hits,performance.states.size()]
	for lane in 3:
		var note := performance.upcoming(elapsed,lane)
		var until := float(performance.chart.beats[note].at)-elapsed if note>=0 else 99.0
		var now := absf(until)<=window
		var hit_shine := note_flash[lane]>0.0
		pads[lane].disabled = false
		var lit := now or hit_shine
		var pad := pads[lane]
		var style := pad_ready[lane] if lit else pad_idle
		var ink := Color("#172130") if lit else Color("#f0f5ff")
		if pad.get_theme_stylebox("normal") != style:
			for state in ["normal","hover","pressed"]: pad.add_theme_stylebox_override(state,style)
			for color in ["font_color","font_hover_color","font_pressed_color"]: pad.add_theme_color_override(color,ink)
		pads[lane].text = ("%s!\n%s" if now else "%s\n%s") % [NAMES[lane],HINTS[lane]]
		approach[lane].value = clampf(1.0-until/ahead,0,1) if note>=0 else 0.0
		cue_lights[lane].light_energy = .72 if now else (.54 if hit_shine else .09)

func handle(event: InputEvent) -> bool:
	if not open: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: close()
			KEY_J,KEY_LEFT: hit(0)
			KEY_K,KEY_SPACE,KEY_DOWN: hit(1)
			KEY_L,KEY_RIGHT: hit(2)
			KEY_ENTER:
				if performance.finished and pending.is_empty(): _play()
		return true
	if event is InputEventJoypadButton:
		if event.pressed:
			match event.button_index:
				JOY_BUTTON_B: close()
				JOY_BUTTON_DPAD_LEFT: hit(0)
				JOY_BUTTON_A,JOY_BUTTON_DPAD_DOWN:
					if performance.finished and pending.is_empty(): _play()
					else: hit(1)
				JOY_BUTTON_DPAD_RIGHT: hit(2)
		return true
	if event is InputEventJoypadMotion: return true
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		for i in 3:
			if pads[i].get_global_rect().has_point(event.position):
				hit(i)
				return true
	return false

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 20
	add_child(hud)
	var top := PanelContainer.new()
	hud.add_child(top)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_right = -18
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info := VBoxContainer.new()
	top.add_child(info)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading = _label(info,34)
	heading.theme_type_variation = &"MenuTitle"
	tip = _label(info,17)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meter = _label(info,22)
	var bottom := VBoxContainer.new()
	hud.add_child(bottom)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 18
	bottom.offset_right = -18
	bottom.offset_top = -164
	bottom.offset_bottom = -20
	var row := HBoxContainer.new()
	bottom.add_child(row)
	row.add_theme_constant_override("separation",10)
	pad_idle = _pad_style(Color("#293249"))
	for lane in 3:
		pad_ready.append(_pad_style(COLORS[lane]))
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var pace := ProgressBar.new()
		pace.max_value = 1.0
		pace.step = 0.0
		pace.show_percentage = false
		pace.custom_minimum_size.y = 11
		var fill := StyleBoxFlat.new()
		fill.bg_color = COLORS[lane]
		pace.add_theme_stylebox_override("fill",fill)
		column.add_child(pace)
		approach.append(pace)
		var pad := Button.new()
		pad.focus_mode = Control.FOCUS_NONE
		pad.custom_minimum_size.y = 72
		pad.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pad.add_theme_font_size_override("font_size",18)
		pad.button_down.connect(hit.bind(lane))
		column.add_child(pad)
		pads.append(pad)
	var options := HBoxContainer.new()
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(options)
	replay = _command(options,"Play again",_play)
	_command(options,"Leave stage",close)
	hud.hide()

func _pad_style(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(10)
	return box

func _label(root: Control, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	root.add_child(label)
	return label

func _command(row: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(130,43)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)
	return button
