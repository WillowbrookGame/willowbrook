extends "res://game/snowbell/island.gd"
## Only created at a festival interaction. Borrow the existing island, camera and driver.
func _ready() -> void:
	var host = get_parent()
	session = host.session
	club = host.club
	camera = host.camera
	player = host.player
	arena_avatar = host.arena_avatar
	reuse_practice_preview = true
	_old_scale = get_viewport().scaling_3d_scale
	plane = Node3D.new()
	add_child(plane)
	display.club = club
	display.track = course
	display.mode = "walk"
	display.visible = false
	display.touch = OS.has_feature("web") or DisplayServer.is_touchscreen_available()
	var overlay := CanvasLayer.new()
	overlay.layer = 8
	add_child(overlay)
	overlay.add_child(display)
	add_child(fx)
	add_child(music)

func open(action: String) -> void:
	if action=="Practice":
		_start_practice()
	else:
		_garage()
		if action=="Garage": _mode("workshop")
		if action=="Trophy hall": _mode("hall")

func _mode(next: String) -> void:
	display.mode = next
	display.panel_time = 0
	display.quit_prompt = false
	display.choice = 0
	display.message = ""
	display.boxes.clear()
	_reset_zone_inputs()
	elapsed = 0
	display.visible = next!="walk"
	if next=="walk":
		get_parent().close_activity()

func _join() -> void:
	if session:
		super._join()
		return
	display.message = "Friends races are available in the full game."

func _input(event: InputEvent) -> void:
	if display.mode!="walk": super._input(event)

func _process(_dt: float) -> void:
	pass

func _unhandled_input(_event: InputEvent) -> void:
	pass

func _unhandled_key_input(_event: InputEvent) -> void:
	pass

func _physics_process(dt: float) -> void:
	if display.mode!="walk": super._physics_process(dt)
