extends "res://game/rapids/lodge.gd"
## A temporary view owned by the landing. No map swap, second player or
## session bind. The non-spatial parent isolates the camera from Woods space.
var village
var entry := ""
var animal := -1

func _ready() -> void:
	var woods = village.world
	var town = woods.town_host
	book = village.book
	session = woods._session
	arena_avatar = town.arena_avatar
	woods.set_zone_modal(true)
	town.hide()
	town.get_node("WorldHUD").hide()
	woods.stream_hud.hide()
	_old_scale = get_viewport().scaling_3d_scale
	camera = Camera3D.new()
	add_child(camera)
	_sky = Environment.new()
	camera.environment = _sky
	camera.make_current()
	add_child(reserve)
	reserve.build_preview()
	add_child(water)
	var gradient: ShaderMaterial
	if OS.has_feature("web"):
		# Hiding Town also hides its sun. Keep the same shader variants with a
		# local, shadowless sun and a private copy of Town's gradient sky.
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-62,-35,0)
		add_child(sun)
		_sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		TOWN_WEATHER.dress_sky(_sky,sun)
		sun.light_energy = .16
		gradient = _sky.sky.sky_material as ShaderMaterial
	water.setup(_sky,camera,gradient)
	water.hide()
	add_child(fx)
	add_child(waves)
	waves.stream = preload("res://game/beach_audio/gentle_waves_stereo.wav")
	waves.volume_db = -18
	waves.finished.connect(waves.play)
	# Avoid synchronously registering the entire stereo recording at first use.
	if OS.has_feature("web"): waves.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	waves.play()
	display.book = book
	display.embedded = true
	display.target = village.mission
	display.touch = town.camera_thumbstick.visible
	display.pad = town._gamepad.device>=0
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(display)
	if display.touch or OS.has_feature("web"):
		get_viewport().size_changed.connect(_fit_water)
		_fit_water()
	get_window().focus_exited.connect(_on_window_blur)
	get_window().focus_entered.connect(_on_window_focus)
	if entry=="visit": _visit(animal)
	else: _mode(entry)

func _mode(next: String) -> void:
	if next=="walk": _dismiss()
	else: super._mode(next)

func _set_walking(_walk: bool) -> void:
	# The Town controller owns movement for this entire visit.
	pass

func _visit(index: int) -> void:
	reserve.prepare_visit(index,book)
	super._visit(index)

func _command(action: String) -> void:
	if action in ["walk","exit"] or (action=="menu" and (entry!="menu" or display.mode=="run")):
		_dismiss()
		return
	if action=="mission" and entry!="menu":
		village.mission = display.visit.id
		_dismiss()
		village.world.badge.say("Rescue selected! Board the raft under the Wildwater sign.",5.)
		return
	if action=="rescue" and entry=="menu" and village.mission>=0:
		display.selected = River.EXPEDITION
		_request(false,village.mission)
		return
	super._command(action)

func _begin(people: Array,seat: int,course: int,shared: bool,cave: bool,mission:=-1) -> void:
	if mission>=0:
		village.mission = -1
		display.target = -1
	super._begin(people,seat,course,shared,cave,mission)

func _dismiss() -> void:
	if changing: return
	changing = true
	if display.mode=="visit": display.visit.close()
	if _active: session.river_send("leave")
	_active = false
	water.lighting(0)
	var woods = village.world
	var town = woods.town_host
	woods.set_zone_modal(false)
	town.show()
	town.get_node("WorldHUD").show()
	woods.stream_hud.show()
	town.camera.make_current()
	village.screen = null
	queue_free()

func _process(dt: float) -> void:
	if display.mode=="run" and (not display.paused or display.shared): water.present(dt,_cmd)
