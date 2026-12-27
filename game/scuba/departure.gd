extends Control

signal cancelled
signal arrived
var homeward := false
var night:=false

const REEF := "res://game/scuba/reef.tscn"
const BOAT := preload("res://game/beach_art/charter_boats/island-reef-dive-boat.glb")
const ISLANDS := preload("res://game/scuba/reef_kit/dive-islands.glb")
const SEA := preload("res://game/scuba/crossing.gdshader")
const WASH := preload("res://game/scuba/dive_wash.gd")
const CAPTION := preload("res://game/scuba/trip_caption.gd")
const UI := preload("res://game/scuba/dive_style.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const FIT := preload("res://game/hud_fit.gd")
const HEADING := Vector3(.8,0,-.6)
const RETURN_HEADING := Vector3(-.48,0,-.8772685)
const RETURN_SECONDS := 4.0
const DIP := .48
const WAVES := preload("res://game/beach_audio/gentle_waves_stereo.wav")
const MIN_VISIBLE := 5.0
const LOAD_ON_FRAME := .35
# The web export runs on one thread. Warm the reef's heaviest dependencies
# one per frame while the boat is moving, then load the small scene wrapper.
const REEF_PARTS := [
	"reef_kit/reef-sand.glb", "reef_kit/reef-wreck.glb", "reef_layout.tscn",
	"reef_art.gd", "reef_rings.gd", "reef_treasures.gd", "reef_geysers.gd",
	"reef_cargo.gd", "cargo_guide.gd", "turtle_rescue.gd", "return_boat.gd",
	"reef_wildlife.gd", "coral_kingdom.gd", "current_valley.gd", "shark_canyon.gd",
	"crystal_caverns.gd", "sunken_city.gd", "manta_nursery.gd", "the_deep.gd",
	"night_dive.gd", "sub_visit.gd", "falling_cargo.gd", "stolen_equipment.gd",
	"reef_sonar.gd", "photo_finder.gd", "diver_presentation.gd", "reef.gd",
]
var _parts: Array[Resource] = []

var _boat: Node3D
var look:="00000"
var _passenger_id := AVATARS.DEFAULT
var _camera: Camera3D
var _caption: CAPTION
var _wash: WASH
var _sea: ShaderMaterial
var _skip: Button
var _skip_requested := false
var _crossing := 0.0
var _back: Button
var _retry: Button
var _visible_seconds := 0.0
var _visible_since := 0
var _attempted := false
var _failed := false
var _done := false
var _ready_scene: PackedScene
var _viewport: SubViewport
var _pose_received := false
var _restore_world:=false
var _waves: AudioStreamPlayer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var world := SubViewportContainer.new()
	world.stretch=true
	world.stretch_shrink=1 if get_viewport_rect().size.x<=1600 and not FIT.touch_available() else 2
	world.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(world)
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport=SubViewport.new()
	_viewport.own_world_3d=true
	_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	world.add_child(_viewport)
	_make_coast()
	_boat=BOAT.instantiate() as Node3D
	_viewport.add_child(_boat)
	_add_passenger()
	_camera=Camera3D.new()
	_viewport.add_child(_camera)
	_camera.current=true
	_camera.fov=52.0
	_pose_boat(0.0)
	_waves=AudioStreamPlayer.new()
	_waves.name="DepartureWaves"
	_waves.stream=WAVES
	_waves.volume_db=-17.0
	add_child(_waves)
	_waves.play()
	_caption = CAPTION.new()
	_caption.homeward = homeward
	_caption.night=night
	add_child(_caption)
	_back = Button.new()
	_back.text = "Back to shop"
	_back.pressed.connect(cancel)
	add_child(_back)
	_retry = Button.new()
	_retry.text = "Try again"
	_retry.pressed.connect(_restart)
	_retry.hide()
	add_child(_retry)
	_skip = Button.new()
	_skip.text = "Dock now" if homeward else "Dive now"
	_skip.visible = homeward
	_back.visible = not homeward
	_skip.pressed.connect(request_skip)
	add_child(_skip)
	_wash = WASH.new()
	add_child(_wash)
	resized.connect(_layout)
	_layout()
	# The crossing fills the display from its own world. Keep the parent
	# simulation and HUD running, but skip drawing the hidden reef or shop.
	var parent_view:=get_viewport()
	_restore_world=not parent_view.disable_3d
	parent_view.disable_3d=true
	_wait_for_draw()

func _restore_view() -> void:
	if _restore_world:
		get_viewport().disable_3d=false
		_restore_world=false

func _exit_tree() -> void:
	_restore_view()


func _make_coast() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#2282da")
	sky.sky_horizon_color = Color("#a7ecfb")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("#69bada")
	sky.sky_curve = .33
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#edf7ff")
	env.ambient_light_energy = .54
	if night:
		var stars:=ShaderMaterial.new()
		stars.shader=preload("res://game/scuba/moonlit_water.gdshader")
		stars.set_shader_parameter("above_water",true)
		stars.set_shader_parameter("moon",Vector3(-.38 if homeward else .4,.087,-1))
		env.sky.sky_material=stars
		env.ambient_light_color=Color("#93b5ff")
		env.ambient_light_energy=.44
	world.environment = env
	_viewport.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,32,0)
	sun.light_color = Color("#fff0d2")
	sun.light_energy = .79
	if night:
		sun.light_color=Color("#b5eaff")
		sun.light_energy=.48
	_viewport.add_child(sun)
	var coast := ISLANDS.instantiate()
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in coast.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = palette
	_viewport.add_child(coast)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(490,490)
	water.mesh = plane
	water.position.y = -.17
	_sea = ShaderMaterial.new()
	_sea.shader = SEA
	_sea.set_shader_parameter("night",night)
	var course := RETURN_HEADING if homeward else HEADING
	_sea.set_shader_parameter("heading",Vector2(course.x,course.z))
	water.material_override = _sea
	_viewport.add_child(water)


func _layout() -> void:
	var s := minf(FIT.touch_scale(get_viewport()), minf(size.x/335.0, size.y/318.0))
	if s <= 0.0: return
	_caption.factor = s
	_caption.queue_redraw()
	var narrow := size.x/s < 560
	var margin := (20.0 if narrow or size.y/s < 450 else 42.0) * s
	for b in [_back, _skip, _retry]:
		UI.button(b, s, b != _back)
		b.size = Vector2(116 if narrow else 132, 44)*s
		b.position = Vector2(margin, 18*s) if b == _back else size - b.size - Vector2.ONE*margin


func _wait_for_draw() -> void:
	if DisplayServer.get_name()=="headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if not _done and is_inside_tree():
		_visible_since=Time.get_ticks_msec()
		_pose_received=true

func _restart() -> void:
	if _done: return
	_parts.clear()
	_attempted=false
	_failed=false
	_pose_received=false
	_visible_since=0
	_visible_seconds=0.0
	_ready_scene=null
	_retry.hide()
	_caption.failed = false
	_caption.progress = 0.0
	_skip_requested = false
	_crossing = 0.0
	_waves.volume_db = -17.0
	_waves.play()
	_wait_for_draw()

func set_passenger(model: Node3D) -> void:
	# Snapshot the current character before the crossing enters the tree.
	look = model.get_meta("dive_look","00000")
	_passenger_id = model.get_meta("avatar_id",AVATARS.DEFAULT)

func _add_passenger() -> void:
	var rider := AVATARS.instantiate_player(_passenger_id,AVATARS.Activity.DIVE)
	# The wetsuit shares the walking skeleton but ships without standing clips.
	var walker := AVATARS.instantiate_player(_passenger_id)
	var animator := AVATARS.animator(walker)
	animator.owner = null
	animator.reparent(rider)
	walker.free()
	rider.name = "Passenger"
	rider.scale = Vector3.ONE*1.84
	# The outbound camera looks across the tank rack from the other side.
	rider.position = Vector3(-.25,.445,-1.55) if homeward else Vector3(.15,.445,-1.98)
	rider.rotation.y = -.91 if homeward else -2.05
	_boat.add_child(rider)
	preload("res://game/scuba/dive_look.gd").suit(rider,look)
	animator.play("idle")
	animator.advance(0.0)

func request_skip() -> void:
	_skip_requested = true

func _process(delta: float) -> void:
	if _done or _failed or not _pose_received: return
	if OS.has_feature("web"):
		var doc := JavaScriptBridge.get_interface("document")
		if doc != null:
			var hidden := bool(doc.hidden)
			if _waves.stream_paused!=hidden:_waves.stream_paused=hidden
			if hidden:return
	# Don't count an import spike or a hidden-tab gap as visible animation.
	_visible_seconds+=minf(delta,.10)
	_pose_boat(_visible_seconds)
	var duration := RETURN_SECONDS if homeward else MIN_VISIBLE
	_caption.progress = minf(_visible_seconds / duration, 1.0)
	_caption.queue_redraw()
	if not homeward and not _attempted and _visible_seconds>=LOAD_ON_FRAME:
		_attempted=true
		call_deferred("_prepare_reef")
	if not homeward and _ready_scene == null: return
	var elapsed := _visible_seconds if homeward else minf(_visible_seconds, (Time.get_ticks_msec()-_visible_since)*.001)
	if _skip_requested or elapsed >= duration - DIP:
		_skip.hide()
		_crossing = minf(_crossing + minf(delta,.1), DIP)
		_wash.amount = _crossing / DIP
		_waves.volume_db = -17.0 - 26.0 * _wash.amount
	if _crossing < DIP or (not _skip_requested and elapsed < duration): return
	_done = true
	if homeward:
		_waves.stop()
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		arrived.emit()
		return
	var tree := get_tree()
	tree.set_meta("scuba_avatar",_passenger_id)
	tree.set_meta("scuba_arrival", true)
	tree.set_meta("scuba_night",night)
	if tree.change_scene_to_packed(_ready_scene) != OK:
		tree.remove_meta("scuba_avatar")
		tree.remove_meta("scuba_arrival")
		tree.remove_meta("scuba_night")
		_done = false
		_fail()

func _prepare_reef(incremental := OS.has_feature("web")) -> void:
	if _done or not is_inside_tree(): return
	if incremental and _parts.size() < REEF_PARTS.size() and not ResourceLoader.has_cached(REEF):
		var path := REEF.get_base_dir().path_join(REEF_PARTS[_parts.size()])
		_parts.append(ResourceLoader.load(path))
		_attempted = false
		return
	_ready_scene=ResourceLoader.load(REEF,"PackedScene") as PackedScene if ResourceLoader.exists(REEF,"PackedScene") else null
	_parts.clear()
	if _ready_scene == null:
		_fail()
	else:
		_skip.show()
		_skip.grab_focus()

func _fail() -> void:
	_failed=true
	_retry.show()
	_caption.failed = true
	_caption.queue_redraw()
	_skip.hide()
	_wash.amount = 0.0
	_waves.stop()
	_retry.grab_focus()

func _pose_boat(t: float) -> void:
	var course := RETURN_HEADING if homeward else HEADING
	var center := course * (t * 5.8)
	_boat.position = center + Vector3.UP * (-.434 + sin(t*3.1)*.095)
	_boat.rotation = Vector3(sin(t*2.4)*.032,atan2(course.x,course.z),sin(t*1.8)*.044)
	var stern := center - course * 2.2
	_sea.set_shader_parameter("stern", Vector2(stern.x,stern.z))
	var aspect := float(_viewport.size.x) / maxf(1.0,float(_viewport.size.y))
	var narrow := clampf((1.22-aspect)/.7,0.0,1.0)
	var arc := smoothstep(0.0, RETURN_SECONDS if homeward else MIN_VISIBLE, t)
	var eye := Vector3(-.7,3.4,9.3).lerp(Vector3(-5.9,2.68,7.8),arc)
	if homeward: eye = Vector3(6,3.1,7.6).lerp(Vector3(2.2,3.5,9.0),arc)
	_camera.position = center + eye * (1.0+.52*narrow)
	_camera.look_at(center + Vector3(-.50, .36 - .92*narrow, 0),Vector3.UP)


func cancel() -> void:
	if _done: return
	_done=true
	_waves.stop()
	_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_restore_view()
	hide()
	cancelled.emit()
	queue_free()
