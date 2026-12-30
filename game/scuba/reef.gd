extends Node3D
const TRAVEL := preload("res://game/travel/transition.gd")
const UI = preload("res://game/scuba/dive_style.gd")
const DIVE_BUTTON = preload("res://game/scuba/dive_button.gd")
const SONAR = preload("res://game/scuba/reef_sonar.gd")
const BUBBLES=preload("res://game/scuba/audio/scuba-bubbles.mp3")
const REEF_RINGS=preload("res://game/scuba/reef_rings.gd")
# The scene retains these dependencies for both entry paths. Keep them out
# of the controller's preload graph so Web can compile each activity once.
@export_storage var fishing_script: Script
@export_storage var photo_book_script: Script
@export_storage var DIVER_VIEW: Script
@export_storage var reef_photos_script: Script
@export_storage var reef_geysers_script: Script
@export_storage var reef_treasures_script: Script
@export_storage var cargo_guide_script: Script
@export_storage var avatars_script: Script
@export_storage var diver_script: Script
@export_storage var wash_script: Script
@export_storage var cargo_script: Script
@export_storage var boarding_script: Script
@export_storage var rescue_script: Script
@export_storage var wildlife_script: Script
@export_storage var kingdom_script: Script
@export_storage var night_script: Script
@export_storage var theft_script: Script
@export_storage var storm_script: Script
@export_storage var sub_script: Script
@export_storage var deep_script: Script
@export_storage var nursery_script: Script
@export_storage var city_script: Script
@export_storage var caverns_script: Script
@export_storage var canyon_script: Script
@export_storage var valley_script: Script
var cargo: Node3D
var boarding: CanvasLayer
var rescue: Node3D
var wildlife: Node3D
var kingdom: Node3D
const STICK=preload("res://game/movement_thumbstick.gd")
const ROUTER=preload("res://game/touch_router.gd")
const GAMEPAD=preload("res://game/gamepad_state.gd")
const FIT=preload("res://game/hud_fit.gd")
var night: Node3D
var reef_event: Dictionary={}
var encounters:=preload("res://game/scuba/reef_rotation.gd").new()
var theft: Node3D
var storm: Node3D
var sub: Node3D
var deep: Node3D
var nursery: Node3D
var city: Node3D
var caverns: Node3D
var canyon: Node3D
var valley: Node3D
const BOUNDS:=preload("res://game/scuba/reef_bounds.gd")
const EXTENT:=BOUNDS.EXTENT
const INLET_Z:=BOUNDS.INLET_Z
const TOP:=-.35
const SPEED:=5.6
var diver: CharacterBody3D
var avatar: Node3D
var swim_player: AnimationPlayer
var _network_modal:=false
var _presence: Node
var camera: Camera3D
var hud: CanvasLayer
var move_stick: Control
var look_stick: Control
var rise: Button
var sink: Button
var back: Button
const FINDER_TYPE := preload("res://game/scuba/photo_finder.gd")
var finder: FINDER_TYPE
var sonar: SONAR
var sonar_button: Button
var photo_button: Button
var book_button: Button
var photo_book: Control
var _flash: ColorRect
var _flash_time:=0.0
var _profile: RefCounted
var _photo_account: Node
var _photo_pending_id:=""
var _reef_photos: Array[String]=[]
var depth: Label
var activity_counts: Label
var treasure_banner: Label
var spawn_position: Vector3
@onready var art: Node3D = $ReefArt
var treasures: Node3D
var rings: Node3D
var geysers: Node3D
var _banner_time:=0.0
var _previous_counts := Vector2i(-1, -1)
var _previous_goal := ""
var _original_scale := 1.0
var _touch=ROUTER.new()
var _pad=GAMEPAD.new()
var _yaw:=0.0
var _pitch:=0.50
var _lock_denied := false
var _drag_look := false
var _pad_hint := false
var _pad_blurred := false
var _rise_held:=false
var _sink_held:=false
var _pad_rise:=false
const LOGBOOK:=preload("res://game/scuba/dive_log.gd")
var _distance:=0.
var _logged:=false
var _changing:=false
var _document: JavaScriptObject
var _visibility: JavaScriptObject
var _lock_error: JavaScriptObject
var _bubbles: AudioStreamPlayer
var _waves: AudioStreamPlayer
var _vertical_touches: Dictionary={}

# A platform visit constructs the same Reef in a disabled, private viewport.
# Only activation can own input, play audio or change multiplayer presence.
var platform: Node
var preparing := false
var deck_character := ""
var _build_index := 0
var _steps: Array[Callable] = [_build_sites, _build_diver, _build_sound, _build_camera,
	_build_wildlife, _build_cargo, _build_rescue, _build_garden,
	_build_kingdom, _build_kingdom_route, _build_kingdom_crown, _build_hermit,
	_build_valley, _build_canyon, _build_caverns,
	_build_city, _build_nursery, _build_deep, _build_sub,
	_build_storm, _build_theft, _build_boarding, _build_night,
	_build_hud, _build_book, _layout]

func _ready() -> void:
	if preparing: return
	TRAVEL.prepare("dive")
	deck_character=get_tree().get_meta("scuba_avatar","male-a")
	if get_tree().has_meta("scuba_avatar"): get_tree().remove_meta("scuba_avatar")
	if get_tree().has_meta("scuba_night"): get_tree().remove_meta("scuba_night")
	while _build_index<_steps.size(): build_next()
	art.stream.update(diver.position,true)
	if OS.has_feature("web"): _prime_water_effects()
	_activate()

func build_next() -> void:
	_steps[_build_index].call()
	_build_index+=1

func next_task() -> String:
	return str(_steps[_build_index].get_method()) if _build_index<_steps.size() else ""

func _build_sites() -> void:
	_original_scale = get_viewport().scaling_3d_scale
	var activities := $ReefArt/ReefLayout/Activities
	var spawn_marker := activities.get_node("DiverSpawn") as Marker3D
	spawn_position=to_local(spawn_marker.global_position)
	treasures=reef_treasures_script.new()
	treasures.name="ReefTreasures"
	treasures.placements=activities.get_node("TreasurePools")
	add_child(treasures)
	treasures.treasure_found.connect(_on_treasure_found)
	rings=REEF_RINGS.new()
	rings.name="ReefRings"
	rings.placements=activities.get_node("MusicalRings")
	add_child(rings)
	rings.ring_passed.connect(_on_ring_passed)
	geysers=reef_geysers_script.new()
	geysers.name="ReefGeysers"
	geysers.placements=activities.get_node("BubbleGeysers")
	add_child(geysers)
	_profile=reef_photos_script.resolve_profile(get_tree())
	var browser_account: Node = reef_photos_script.browser_session(get_tree())
	if browser_account != null:
		use_photo_account(browser_account)
	else:
		_reef_photos=reef_photos_script.load_discovered(_profile)

func _build_diver() -> void:
	var character: Variant=deck_character
	diver=diver_script.new()
	diver.name="Diver"
	diver.collision_layer=0
	diver.collision_mask=1
	add_child(diver)
	diver.position=spawn_position
	var collision:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.12
	collision.shape=capsule
	diver.add_child(collision)
	avatar=DIVER_VIEW.instantiate(character)
	avatar.rotation.y=PI # Kenney avatar faces local +Z; the initial swim view looks -Z.
	diver.add_child(avatar)
	swim_player=DIVER_VIEW.fit(avatar,LOGBOOK.read(_profile,_photo_account).look)
	var avatar_animation: AnimationPlayer = avatars_script.animator(avatar) if swim_player==null else null
	if avatar_animation!=null and avatar_animation.has_animation("idle"):
		avatar_animation.play("idle")

func _build_sound() -> void:
	_bubbles=AudioStreamPlayer.new()
	_bubbles.name="ScubaBubbles"
	if preparing:
		# Reuse the loaded stream rather than decoding a second MP3 on deck.
		# Registering the entire MP3 as a Web Audio sample blocks the
		# first swim frame. Decode as it plays, as in Wildwater.
		if OS.has_feature("web"): _bubbles.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		_bubbles.stream=BUBBLES
		_bubbles.finished.connect(_bubbles.play)
	else:
		var bubble_loop:=BUBBLES.duplicate() as AudioStreamMP3
		bubble_loop.loop=true
		_bubbles.stream=bubble_loop
	_bubbles.volume_db=-12.0
	add_child(_bubbles)
	_waves=AudioStreamPlayer.new()
	if platform and OS.has_feature("web"): _waves.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	_waves.name = "SurfaceWaves"
	_waves.stream = preload("res://game/beach_audio/gentle_waves_stereo.wav")
	add_child(_waves)

func _build_camera() -> void:
	camera=Camera3D.new()
	camera.fov=66.0
	camera.far=72.0
	camera.set_cull_mask_value(19,false)
	add_child(camera)
	camera.make_current()
	hud=CanvasLayer.new()
	add_child(hud)

func refresh_entry_light() -> void:
	art.update_depth_mood(diver.position.y)
	if night: night._sync_sites()
	_yaw=boarding.ladder.rotation.y+PI if platform else (.34 if art.night else 0.)
	_pitch=.34 if art.night else .50
	_update_camera(0.)

# The simulator keeps the quest state and signal connections. Only nearby
# encounters run their controls and actors. A pending rescue or escort stays live.
var _ocean_areas:=false
var _stroke:=false
var wading:=false
var shore_input:=Vector3.ZERO
var _stand:=0.

func swimming_for_credit() -> bool:
	return _ocean_areas and not wading and _stroke and swim_controls_active()

func _register_encounters() -> void:
	if not art.shelf or not art.shelf.has_method("follow"): return
	_ocean_areas=true
	var areas:={"Pebble":Rect2(1,6,47,59),"Kingdom":Rect2(-56,17,45,42),"Patrol":Rect2(-25,-76,60,67)}
	for id in areas:
		art.stream.add(id,areas[id],_wake.bind(id),"",art.stream.LIFE,_sleep.bind(id))
		_sleep(id)

func _wake(_asset: Resource,id: String) -> Node3D:
	_set_encounter(id,true)
	return null # The sector never owns the persistent mission controller.

func _sleep(id: String) -> void:
	_set_encounter(id,false)

func _set_encounter(id: String,on: bool) -> void:
	var actor: Node3D
	match id:
		"Pebble":
			actor=rescue
			if not on:
				rescue.button.hide()
				rescue.meter.hide()
		"Kingdom":
			actor=kingdom
			if not on:
				kingdom.button.hide()
				kingdom.meter.hide()
		"Patrol":
			actor=wildlife
			wildlife.shark.visible=on
			wildlife.shark.process_mode=PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
			if not on:
				wildlife.meter.hide()
				wildlife.progress=0.
				wildlife._pace=false
	actor.visible=on
	actor.process_mode=PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED

func _active_area(id: String,actor: Node3D,pinned: bool) -> bool:
	if not _ocean_areas: return true
	var active: bool=pinned or art.stream.active(id)
	if active==(actor.process_mode==PROCESS_MODE_DISABLED): _set_encounter(id,active)
	return active

func _activate() -> void:
	_register_encounters()
	refresh_entry_light()
	_bubbles.play()
	if not platform and get_tree().has_meta("scuba_arrival"):
		get_tree().remove_meta("scuba_arrival")
		var wash = wash_script.new()
		hud.add_child(wash)
		wash.surface()
		_bubbles.volume_db = -32.0
		create_tween().tween_property(_bubbles, "volume_db", -12.0, .54)
	_presence=get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	theft.bind(_presence)
	storm.bind(_presence)
	if is_instance_valid(_presence) and _presence.has_method("bind_zone"):
		_presence.bind_zone("reef",self,diver,hud)
		if not platform: _layout()
		else: _fit_entry()
	get_viewport().size_changed.connect(_fit_entry)
	get_window().focus_exited.connect(_on_focus_lost)
	get_window().focus_entered.connect(func(): _pad_blurred = false)
	Input.joy_connection_changed.connect(_controller_changed)
	_pad.follow_connected()
	if OS.has_feature("web"):
		_document=JavaScriptBridge.get_interface("document")
		_visibility=JavaScriptBridge.create_callback(_visibility_changed)
		_lock_error = JavaScriptBridge.create_callback(_on_lock_denied)
		if _document != null:
			_document.addEventListener("visibilitychange", _visibility)
			_document.addEventListener("pointerlockerror", _lock_error)

# Both transports read the displayed avatar's facing and three-dimensional motion.
func network_presence_motion() -> Vector2:
	return Vector2(avatar.global_rotation.y, diver.velocity.length_squared())


func night_dive() -> bool:
	return art.night

func network_scooter() -> String:
	return "manta" if nursery.riding else "echo" if canyon.ride.riding else valley.state()

func _button(title: String) -> Button:
	var b := DIVE_BUTTON.new()
	b.text=title
	b.focus_mode=Control.FOCUS_NONE
	hud.add_child(b)
	return b

func _build_cargo() -> void:
	cargo=cargo_script.new()
	cargo.setup(self)

func _build_rescue() -> void:
	rescue=rescue_script.new()
	rescue.begin(self)

func _build_garden() -> void:
	if not rescue.advance_setup(_photo_account): _build_index-=1

func _build_kingdom() -> void:
	kingdom=kingdom_script.new()
	kingdom.begin(self)

func _build_kingdom_route() -> void:
	kingdom.school.build_route()

func _build_kingdom_crown() -> void:
	kingdom.school.build_crown()

func _build_hermit() -> void:
	if not kingdom.add_hermit(_photo_account): _build_index-=1

func _build_wildlife() -> void:
	wildlife=wildlife_script.new()
	wildlife.setup(self)

func _build_hud() -> void:
	var guide = cargo_guide_script.new()
	guide.cargo = cargo
	hud.add_child(guide)
	sonar = SONAR.new()
	sonar.reef = self
	hud.add_child(sonar)
	finder=FINDER_TYPE.new()
	hud.add_child(finder)
	finder.setup(self)
	move_stick=STICK.new()
	look_stick=STICK.new()
	look_stick.camera_control=true
	hud.add_child(move_stick)
	hud.add_child(look_stick)
	move_stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	look_stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	rise=_button("Up")
	sink=_button("Down")
	back=_button("Ladder" if platform else "Dive shop")
	sonar_button=_button("Sonar")
	sonar_button.pressed.connect(_toggle_sonar)
	photo_button=_button("Photo")
	photo_button.name="PhotoButton"
	photo_button.pressed.connect(take_photo)
	book_button=_button("Book")
	book_button.name="BookButton"
	book_button.pressed.connect(open_photo_book)
	back.pressed.connect(return_to_shop)
	rise.button_down.connect(func():_rise_held=true)
	rise.button_up.connect(func():_rise_held=false)
	sink.button_down.connect(func():_sink_held=true)
	sink.button_up.connect(func():_sink_held=false)
	_touch.configure(hud,diver,null,func():pass,move_stick,look_stick)
	depth=Label.new()
	depth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(depth)
	activity_counts = Label.new()
	activity_counts.name = "ActivityCounts"
	activity_counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	activity_counts.add_theme_color_override("font_color", UI.GOLD)
	activity_counts.hide()
	hud.add_child(activity_counts)
	treasure_banner = Label.new()
	treasure_banner.name = "TreasureBanner"
	treasure_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	treasure_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	treasure_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	treasure_banner.hide()
	hud.add_child(treasure_banner)
	var hint:=Label.new()
	hint.name="SwimHint"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color", UI.FOAM)
	hud.add_child(hint)
	_flash=ColorRect.new()
	_flash.name="ShutterFlash"
	_flash.color=Color(1.0,1.0,1.0,0.0)
	_flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.hide()
	hud.add_child(_flash)

func _build_valley() -> void:
	valley=valley_script.new()
	valley.setup(self,$ReefArt/ReefLayout/Activities)

func _build_canyon() -> void:
	canyon=canyon_script.new()
	canyon.setup(self,_photo_account)

func _build_caverns() -> void:
	caverns=caverns_script.new()
	caverns.setup(self,_photo_account)

func _build_city() -> void:
	city=city_script.new()
	city.setup(self,_photo_account)

func _build_nursery() -> void:
	nursery=nursery_script.new()
	nursery.setup(self,_photo_account)

func _build_deep() -> void:
	deep=deep_script.new()
	deep.setup(self,_photo_account)

func _build_sub() -> void:
	sub=sub_script.new()
	sub.setup(self,_photo_account)

func _build_storm() -> void:
	storm=storm_script.new()
	storm.setup(self)

func _build_theft() -> void:
	theft=theft_script.new()
	theft.setup(self)

func _build_boarding() -> void:
	boarding=boarding_script.new()
	boarding.setup(self,$ReefArt/ReefLayout/Activities/ReturnBoat/Ladder)

func _build_night() -> void:
	if art.polyps:
		night=night_script.new()
		night.setup(self,_photo_account)

func _build_book() -> void:
	photo_book=photo_book_script.new()
	hud.add_child(photo_book)
	photo_book.closed.connect(close_photo_book)

func _prime_water_effects(only:=-1) -> void:
	# Draw the specialized materials once while the dive is opening.
	# A tiny offscreen viewport keeps WebGL's first shader compile out of
	# the swim through the tunnel. This does not load any distant models.
	var view:=SubViewport.new()
	view.size=Vector2i(8,8)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	var lens:=Camera3D.new()
	view.add_child(lens)
	lens.position=Vector3(0,-9,-16)
	lens.rotation.y=-PI*.55
	lens.far=72
	lens.cull_mask=1<<18
	var effects:=[preload("res://game/scuba/prism_light.gdshader"),preload("res://game/scuba/canyon_garden.gdshader"),
		preload("res://game/scuba/deep_water.gdshader"),preload("res://game/scuba/octopus.gdshader")]
	# The first metre of swimming brings the wreck kelp into view. Its
	# distance fade needs a separate shader variant on tablet GPUs.
	var materials: Array[Material] = [cargo.encounter.kelp]
	for effect in effects:
		var m:=ShaderMaterial.new()
		m.shader=effect
		materials.append(m)
	for i in materials.size():
		if only>=0 and only!=i: continue
		var probe:=MeshInstance3D.new()
		probe.mesh=QuadMesh.new()
		probe.material_override=materials[i]
		probe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		probe.position=Vector3((i%3-1)*.6,.4 if i<3 else -.4,-1.6)
		probe.layers=1<<18
		lens.add_child(probe)
	await RenderingServer.frame_post_draw
	view.queue_free()

func _toggle_sonar() -> void:
	if _changing or _network_modal or is_book_open(): return
	sonar.enabled = not sonar.enabled
	sonar_button.set_active(sonar.enabled)


func _label_style(label: Label, font_size: int, s: float) -> void:
	var bg := UI.box(UI.GLASS,roundi(12*s))
	bg.content_margin_left = 11*s
	bg.content_margin_right = 11*s
	bg.content_margin_top = 5*s
	bg.content_margin_bottom = 5*s
	label.add_theme_stylebox_override("normal", bg)
	label.add_theme_font_size_override("font_size", roundi(font_size*s))
	label.reset_size()


# The hidden deck viewport prepares at the final logical size. Suppress
# only duplicate resize notifications. Activity and input updates always run.
var _laid_out := Vector2.ZERO
var _window_size := Vector2i.ZERO

func _fit_entry() -> void:
	var size := get_viewport().get_visible_rect().size
	if size.x<=2 or size.y<=2: return
	if size!=_laid_out or get_window().size!=_window_size: _layout()

func _layout(force_touch := false) -> void:
	var screen_size := get_viewport().get_visible_rect().size
	var touch_ui := force_touch or FIT.touch_available()
	var wanted := FIT.touch_scale(get_viewport()) if touch_ui else FIT.physical_scale(get_viewport())
	var s := minf(wanted, minf(screen_size.x/335.0,screen_size.y/318.0))
	if s <= 0.0: return
	_laid_out=screen_size
	_window_size=get_window().size
	# Retina tablets can draw several times as many pixels as their CSS size.
	# Keep text at native resolution and scale only the underwater 3D pass.
	if OS.has_feature("web") and touch_ui:
		var pixels := get_window().size.x * get_window().size.y
		var limit := sqrt(1440.0*900.0 / maxf(pixels, 1.0))
		get_viewport().scaling_3d_scale = minf(_original_scale, maxf(.5, limit))
	var area := screen_size/s
	var narrow := area.x < 540
	var short := area.y < 420
	sonar.factor = s
	move_stick.visible = touch_ui
	look_stick.visible = touch_ui
	move_stick.fit_hud(screen_size.x,s)
	look_stick.fit_hud(screen_size.x,s)
	_label_style(depth, 15 if narrow else 18, s)
	depth.position = Vector2(12,12)*s
	_label_style(activity_counts, 14, s)
	activity_counts.position = Vector2(12,52)*s
	# Keep the action row stable when the first discovery appears.
	var row := 85.0
	if area.x >= 810 and not short:
		activity_counts.position = Vector2(289,15)*s
		row = 58.0
	photo_button.fit(Rect2(12,row,84,44),s)
	book_button.fit(Rect2(102,row,78,44),s)
	sonar_button.fit(Rect2(186,row,86,44),s,sonar.enabled)
	cargo.layout(s,row,touch_ui)
	cargo.encounter.layout(s,area,row,touch_ui)
	boarding.layout(s,area,touch_ui)
	if touch_ui:
		back.fit(Rect2(12,row+50,117,44),s)
	else:
		back.fit(Rect2(12,area.y-60,117,44),s)
	var base := area.y - (maxf(110.0,-look_stick.offset_top/s + 9) if touch_ui else 16.0)
	valley.layout(s,row,touch_ui,base,area)
	canyon.layout(s,area,touch_ui,base,row)
	caverns.layout(s,area,touch_ui,row)
	city.layout(s,area,touch_ui,row)
	nursery.layout(s,area,touch_ui,row)
	deep.layout(s,touch_ui,row)
	sub.layout(s,area,touch_ui,row)
	# Shared event controls sit between the two sticks on small screens.
	var middle:=maxf(112,area.x+2.*look_stick.offset_left/s-8.) if touch_ui else area.x
	storm.meter.fit(s,area,touch_ui,middle)
	theft.meter.fit(s,area,touch_ui,middle)
	rise.fit(Rect2(area.x-105,base-100,93,47),s)
	sink.fit(Rect2(area.x-105,base-47,93,47),s)
	rescue.layout(s,area,touch_ui)
	kingdom.layout(s,area,touch_ui)
	wildlife.meter.layout(s,area)
	var hint := hud.get_node("SwimHint") as Label
	var slim := area.x < 1060
	if _pad_hint:
		hint.text = "LS  Swim    RS  Look    A/RT  Up/down    Y  Sonar    RB  Photo    LB  Book    X  Help / Return"
		if slim:
			hint.text = "LS  Swim    RS  Look    A/RT  Up/down\nY  Sonar    RB  Photo    LB  Book    X  Help / Return"
	else:
		hint.text = "WASD  Swim    Space/Shift  Up/down    Right-click/C  Look    Esc  Cursor    R  Sonar    F  Photo    B  Book    Q  Cargo"
		if narrow:
			hint.text = "WASD  Swim    Space/Shift  Up/down\nRight-click/C  Look    Esc  Cursor\nR  Sonar    F  Photo    B  Book    Q  Cargo"
		elif slim:
			hint.text = "WASD  Swim    Space/Shift  Up/down\nRight-click/C  Look    R  Sonar    F  Photo    B  Book"
	if valley.riding:
		hint.text = "LS  Drive / steer    RS  Aim    A/RT  Up/down    Hold B  Boost    X  Dismount" if _pad_hint else "W/S  Drive    A/D  Turn    Space/Shift  Up/down    Hold Q  Boost    E  Dismount"
		if slim: hint.text=hint.text.replace("    Hold","\nHold")
	if canyon.ride.riding:
		hint.text="LS  Steer    A/RT  Up/down    LS click  Pulse    X  Swim" if _pad_hint else "W/S  Ride    A/D  Turn    Space/Shift  Up/down    G  Pulse    E  Swim"
	if caverns.can_turn():
		hint.text="B / X   Turn mirror     LS   Swim     RS   Look" if _pad_hint else "Q / E   Turn mirror     WASD   Swim     Space/Shift   Up/down     C   Look"
	if city.inside and city._free():
		hint.text="LS   Swim     RS   Look     Y   Sonar" if _pad_hint else "WASD   Swim     Space/Shift   Up/down     C   Look     R   Sonar     F   Photo"
	if city.can_act():
		if city.selected==3: hint.text="X   Use beacon" if _pad_hint else "E   Use beacon"
		else: hint.text="B / X   Outer / Inner     LS   Swim     RS   Look" if _pad_hint else "Q / E   Outer / Inner     WASD   Swim     Space/Shift   Up/down     C   Look"
	if nursery.riding:
		hint.text="LS  Fly / bank    RS  Look    A/RT  Rise / dive    X  Swim" if _pad_hint else "W/S   Glide     A/D   Bank     Space / Shift   Rise / dive     E   Swim"
	if sub.aboard:
		hint.text="LS  Walk     RS  Look     X  Use" if _pad_hint else "WASD   Walk     Right-click / C   Look     E   Use"
	rise.visible=not sub.aboard
	sink.visible=not sub.aboard
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_style(hint, 14, s)
	hint.visible = not touch_ui and (not slim or area.y >= 480)
	var lift := 130.0 if area.x < 2.0*136.0 + hint.size.x/s else 14.0
	hint.position = Vector2((screen_size.x-hint.size.x)*.5,screen_size.y-lift*s-hint.size.y)
	_label_style(treasure_banner,16 if narrow or short else 19,s)
	var width := minf(area.x-36, 408.0 if narrow or not short else area.x-280)
	var banner_y := 87.0 if area.x >= 1000 else 186.0
	if short and not narrow:
		banner_y = 139.0
	treasure_banner.position = Vector2((area.x-width)*.5,banner_y)*s
	treasure_banner.size = Vector2(width*s,0)
	if photo_book!=null:
		photo_book.resize_book()


func _set_pad_hint(active: bool) -> void:
	if _pad_hint != active:
		_pad_hint = active
		_layout()


func _on_focus_lost() -> void:
	_pad_blurred = true
	_reset_input()


func _controller_changed(id: int, connected: bool) -> void:
	if not connected and id == _pad.device:
		_pad_rise = false
		valley.held=false
		_pad.detach_device(id)
		_set_pad_hint(false)
	_pad.follow_connected()


func _visibility_changed(_args: Array) -> void:
	if _document==null:return
	var hidden:=bool(_document.hidden)
	if hidden:_reset_input()
	_bubbles.stream_paused=hidden
	_waves.stream_paused=hidden

func can_open_network_menu() -> bool:
	return swim_controls_active()

func swim_controls_active() -> bool:
	return not preparing and not _changing and not _network_modal and not city._returning and not is_book_open() and not boarding.visible and not valley.race.locked()

func is_book_open() -> bool:
	return photo_book!=null and photo_book.visible

func _photo_save_available() -> bool:
	if _photo_account!=null: return bool(_photo_account.get("admitted"))
	return _profile!=null

func use_photo_account(account: Node) -> void:
	if _photo_account != null and _photo_account.has_signal("reef_photos_reply") and _photo_account.reef_photos_reply.is_connected(_on_reef_photos_reply):
		_photo_account.reef_photos_reply.disconnect(_on_reef_photos_reply)
	_photo_account = account
	_photo_pending_id = ""
	if _photo_account != null and _photo_account.has_signal("reef_photos_reply"):
		_photo_account.reef_photos_reply.connect(_on_reef_photos_reply)
	_reef_photos = reef_photos_script.load_collection_reef(_profile, _photo_account)

func _on_reef_photos_reply(message: Dictionary) -> void:
	if _photo_pending_id.is_empty() or String(message.get("requestId", "")) != _photo_pending_id:
		return
	_photo_pending_id = ""
	_reef_photos = reef_photos_script.load_collection_reef(_profile, _photo_account)
	if not bool(message.get("ok", false)):
		if treasure_banner != null:
			treasure_banner.text = String(message.get("error", message.get("text", "Couldn't save your reef photo.")))
			treasure_banner.add_theme_color_override("font_color", Color("#ffd0c2"))
			_banner_time = 2.4
			treasure_banner.show()
		return
	var entry: Dictionary = reef_photos_script.entry_for_id(String(message.get("species", "")))
	if not entry.is_empty():
		_show_photo_banner(entry, bool(message.get("newDiscovery", false)), int(message.get("count", _reef_photos.size())), int(message.get("total", reef_photos_script.CATALOG.size())))

func _show_photo_banner(entry: Dictionary, is_new: bool, count: int, total: int) -> void:
	if treasure_banner == null:
		return
	if is_new:
		treasure_banner.text = "New Reef Photo: %s!  (%d / %d)" % [entry.name, count, total]
		treasure_banner.add_theme_color_override("font_color", Color("#8dffb0"))
		_banner_time = 3.0
	else:
		treasure_banner.text = "Photographed %s!  (%d / %d)" % [entry.name, count, total]
		treasure_banner.add_theme_color_override("font_color", Color("#7bf1ff"))
		_banner_time = 2.2
	treasure_banner.show()

func open_photo_book() -> void:
	if not swim_controls_active() or photo_book==null or not _photo_pending_id.is_empty():
		return
	if not _photo_save_available():
		if treasure_banner != null:
			treasure_banner.text = "Sign in to view your saved Photo Book."
			treasure_banner.add_theme_color_override("font_color", Color("#d8f3ff"))
			_banner_time = 2.2
			treasure_banner.show()
		return
	_reset_input()
	if is_instance_valid(diver):diver.velocity=Vector3.ZERO
	_reef_photos=reef_photos_script.load_collection_reef(_profile, _photo_account)
	var caught: Array=reef_photos_script.load_collection_fishing(_profile, _photo_account)
	var tabs: Array[Dictionary]=[
		fishing_script.book_tab(caught),
		reef_photos_script.book_tab(_reef_photos),
	]
	photo_book.configure_tabs(tabs)
	photo_book.open("reef")
	rescue.button.hide()
	rescue.meter.hide()
	kingdom.button.hide()
	kingdom.meter.hide()
	wildlife.meter.hide()
	cargo.encounter.meter.hide()
	cargo.encounter.button.hide()
	if is_instance_valid(_presence):
		_presence.set_zone_book_open(self,true)
	sonar_button.hide()
	if photo_button!=null:photo_button.hide()
	if book_button!=null:book_button.hide()

func close_photo_book() -> void:
	if photo_book!=null:
		photo_book.hide()
	if is_instance_valid(_presence):
		_presence.set_zone_book_open(self,false)
	sonar_button.show()
	if photo_button!=null:photo_button.show()
	if book_button!=null:book_button.show()

func take_photo() -> Dictionary:
	if _changing or _network_modal or is_book_open() or not _photo_pending_id.is_empty():
		return {"ok":false}
	if not _photo_save_available():
		if treasure_banner != null:
			treasure_banner.text = "Sign in to save reef photos."
			treasure_banner.add_theme_color_override("font_color", Color("#d8f3ff"))
			_banner_time = 2.2
			treasure_banner.show()
		return {"ok":false,"text":"Sign in to save reef photos."}
	var assignment := finder.shoot()
	if not assignment.is_empty() and not assignment.ok: return assignment
	reef_photos_script.play_shutter(self)
	_flash_time=0.22
	if _flash!=null:
		_flash.color=Color(1.0,1.0,1.0,0.42)
		_flash.show()
	if not assignment.is_empty(): return assignment
	_reef_photos=reef_photos_script.load_collection_reef(_profile, _photo_account)
	var match_entry: Dictionary=reef_photos_script.capture_in_view(camera,art,_reef_photos)
	if match_entry.is_empty():
		if treasure_banner!=null:
			treasure_banner.text="No reef wildlife in frame â€” swim closer!"
			treasure_banner.add_theme_color_override("font_color",Color("#d8f3ff"))
			_banner_time=2.0
			treasure_banner.show()
		return {"ok":false,"text":"No reef wildlife in frame."}
	if _photo_account != null:
		var req_id := Crypto.new().generate_random_bytes(12).hex_encode()
		if not _photo_account.send_reef_photo(String(match_entry.id), req_id):
			if treasure_banner != null:
				treasure_banner.text = "Connection lost. Reconnect to save reef photos."
				treasure_banner.add_theme_color_override("font_color", Color("#ffd0c2"))
				_banner_time = 2.4
				treasure_banner.show()
			return {"ok":false,"text":"Connection lost."}
		_photo_pending_id = req_id
		return {"ok":true,"pending":true,"request_id":req_id,"entry":match_entry}
	var res: Dictionary=reef_photos_script.record_photo(String(match_entry.id),_profile)
	if not bool(res.get("ok",false)):
		return res
	_reef_photos=res.discovered
	_show_photo_banner(res.entry, bool(res.get("new_discovery",false)), int(res.count), int(res.total))
	return res

func set_zone_modal(open: bool) -> void:
	if open and boarding.visible: boarding.cancel()
	_network_modal=open
	_reset_input()
	if is_instance_valid(diver):diver.velocity=Vector3.ZERO

func _exit_tree() -> void:
	if preparing: return
	_release_look()
	if OS.has_feature("web"):
		get_viewport().scaling_3d_scale = _original_scale
	if is_instance_valid(_presence):
		_presence.suspend_zone_for(self)
	if _document != null:
		_document.removeEventListener("visibilitychange", _visibility)
		_document.removeEventListener("pointerlockerror", _lock_error)


func _on_lock_denied(_args: Array) -> void:
	# Some embedded browsers refuse capture. Never orbit on free cursor motion.
	_lock_denied = true
	if _changing or _network_modal or is_book_open():
		return
	treasure_banner.text = "Mouse lock unavailable here. Drag to look."
	treasure_banner.add_theme_color_override("font_color", UI.FOAM)
	_banner_time = 3.5
	treasure_banner.show()


func _release_look() -> void:
	_touch.release_look()
	_drag_look = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _toggle_mouse_look() -> void:
	if _changing or _network_modal or is_book_open():
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_release_look()
	else:
		_touch.release_look()
		_drag_look = false
		_lock_denied = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _reset_input() -> void:
	valley.held=false
	_touch.reset()
	_vertical_touches.clear()
	_rise_held=false
	_sink_held=false
	_pad_rise=false
	_pad.suspend()
	_release_look()

func _route_pad(event: InputEvent) -> void:
	var blocked := _changing or _network_modal or _pad_blurred
	var action: String = _pad.update(event, blocked or is_book_open())
	if blocked or event.device != _pad.device:
		return
	if is_book_open():
		# Leave A and D-pad navigation to the focused book controls.
		if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER]:
			close_photo_book()
			get_viewport().set_input_as_handled()
		return
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > GAMEPAD.DEADZONE):
		_set_pad_hint(true)
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_B and valley.riding:
			valley.held=event.pressed
			return
		if event.button_index == JOY_BUTTON_A and not event.pressed:
			_pad_rise = false
		if event.pressed:
			match event.button_index:
				JOY_BUTTON_Y:
					if valley.race.available(): valley.race.open()
					else: _toggle_sonar()
				JOY_BUTTON_LEFT_STICK: canyon.use_ability()
				JOY_BUTTON_B:
					if theft.active: theft.act(0)
					elif storm.job>=0: storm.pump(0)
					elif city.can_act(): city.act(0)
					elif caverns.can_turn(): caverns.turn(-1)
					elif not canyon.ride.riding and (not city.inside or cargo.towing): cargo.interact()
				JOY_BUTTON_RIGHT_SHOULDER: take_photo()
				JOY_BUTTON_LEFT_SHOULDER: open_photo_book()
	match action:
		"jump": _pad_rise = true
		"interact":
			if theft.active: theft.act(1)
			elif storm.job>=0: storm.pump(1)
			elif sub.can_act(): sub.interact()
			elif deep.can_act(): deep.interact()
			elif nursery.can_act(): nursery.interact()
			elif city.can_act(): city.act(1)
			elif caverns.can_turn(): caverns.turn(1)
			elif canyon.can_act(): canyon.interact()
			elif valley.can_act(): valley.interact()
			elif boarding.in_reach(): boarding.offer()
			elif cargo.encounter.nearby(): cargo.encounter.distract()
			elif rescue.can_act(): rescue.interact()
			elif kingdom.can_act(): kingdom.interact()
			elif not sub.inside and not deep.inside and caverns.current<0 and not city.inside and not canyon._inside and not rescue.near_rescue() and not kingdom.nearby() and not (cargo.towing and cargo.local.stage==2): return_to_shop()


func _input(event: InputEvent) -> void:
	if valley.race.board.handle(event): return
	if boarding.visible:
		boarding.handle_input(event)
		return
	if GAMEPAD.accepts(event) or (event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_B, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]):
		_route_pad(event)
		return
	if _changing or _network_modal:
		return
	if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		_set_pad_hint(false)
	if is_book_open():
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_ESCAPE or event.keycode==KEY_B):
			close_photo_book()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.device != -1:
		if not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_drag_look = false
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_release_look()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and event.device != -1:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_drag_look = false
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _drag_look:
			_look(event.screen_relative, .003)
			get_viewport().set_input_as_handled()
			return
	if valley.riding and event is InputEventKey and (event.physical_keycode==KEY_Q or event.keycode==KEY_Q):
		if not event.echo: valley.held=event.pressed
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if (not event.pressed or event.canceled) and _vertical_touches.has(event.index):
			_vertical_touches.erase(event.index)
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			if valley.boost.visible and valley.boost.get_global_rect().has_point(event.position):_vertical_touches[event.index]=2
			elif rise.visible and rise.get_global_rect().has_point(event.position):_vertical_touches[event.index]=1
			elif sink.visible and sink.get_global_rect().has_point(event.position):_vertical_touches[event.index]=-1
			if _vertical_touches.has(event.index):
				get_viewport().set_input_as_handled()
				return
	if event is InputEventScreenDrag and _vertical_touches.has(event.index):
		get_viewport().set_input_as_handled()
		return
	_touch.extra_button_row=theft.meter if theft.meter.visible else storm.meter
	if _touch.route(event,false):
		get_viewport().set_input_as_handled()
		return

func _unhandled_input(event: InputEvent) -> void:
	if not swim_controls_active():return
	if event is InputEventMouseButton and event.pressed and event.device != -1:
		# Give the HUD first use of the press, just like the town camera.
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_toggle_mouse_look()
		elif event.button_index == MOUSE_BUTTON_LEFT and _lock_denied:
			_drag_look = true
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var focused:=get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit:
			if event.keycode==KEY_ESCAPE:_release_look()
			return
		if event.keycode==KEY_ESCAPE:_reset_input()
		elif platform and event.keycode==KEY_H: return_to_shop()
		elif (event.physical_keycode==KEY_T or event.keycode==KEY_T) and valley.race.available():
			valley.race.open()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_G or event.keycode==KEY_G:
			canyon.use_ability()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_E or event.keycode==KEY_E:
			if theft.active:
				theft.act(1)
				get_viewport().set_input_as_handled()
			elif storm.job>=0:
				storm.pump(1)
				get_viewport().set_input_as_handled()
			elif sub.can_act():
				sub.interact()
				get_viewport().set_input_as_handled()
			elif deep.can_act():
				deep.interact()
				get_viewport().set_input_as_handled()
			elif nursery.can_act():
				nursery.interact()
				get_viewport().set_input_as_handled()
			elif city.can_act():
				city.act(1)
				get_viewport().set_input_as_handled()
			elif caverns.can_turn():
				caverns.turn(1)
				get_viewport().set_input_as_handled()
			elif canyon.can_act():
				canyon.interact()
				get_viewport().set_input_as_handled()
			elif valley.can_act():
				valley.interact()
				get_viewport().set_input_as_handled()
			elif boarding.in_reach():
				boarding.offer()
				get_viewport().set_input_as_handled()
			elif cargo.encounter.nearby():
				cargo.encounter.distract()
				get_viewport().set_input_as_handled()
			elif rescue.can_act():
				rescue.interact()
				get_viewport().set_input_as_handled()
			elif kingdom.can_act():
				kingdom.interact()
				get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_C or event.keycode==KEY_C:
			_toggle_mouse_look()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_Q or event.keycode==KEY_Q:
			if theft.active: theft.act(0)
			elif storm.job>=0: storm.pump(0)
			elif city.can_act(): city.act(0)
			elif caverns.can_turn(): caverns.turn(-1)
			elif not valley.riding and not canyon.ride.riding and (not city.inside or cargo.towing): cargo.interact()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_P or event.keycode==KEY_P:
			cargo.ping()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_R or event.keycode==KEY_R:
			_toggle_sonar()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_F or event.keycode==KEY_F:
			take_photo()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_B or event.keycode==KEY_B:
			open_photo_book()
			get_viewport().set_input_as_handled()

func _look(at: Vector2, gain: float) -> void:
	_yaw=wrapf(_yaw-at.x*gain,-PI,PI)
	_pitch=clampf(_pitch+at.y*gain,-.88,.97)

func _directional_input() -> Vector2:
	# Godot's UI actions include the left stick, which would double its speed
	# and bypass the neutral check when leaving a menu.
	if _pad.device < 0:
		return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var left := Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_RIGHT)
	var up := Input.is_physical_key_pressed(KEY_UP)
	var down := Input.is_physical_key_pressed(KEY_DOWN)
	if not _pad_blurred:
		left = left or Input.is_joy_button_pressed(_pad.device, JOY_BUTTON_DPAD_LEFT)
		right = right or Input.is_joy_button_pressed(_pad.device, JOY_BUTTON_DPAD_RIGHT)
		up = up or Input.is_joy_button_pressed(_pad.device, JOY_BUTTON_DPAD_UP)
		down = down or Input.is_joy_button_pressed(_pad.device, JOY_BUTTON_DPAD_DOWN)
	return Vector2(float(right) - float(left), float(down) - float(up))


func _physics_process(delta: float) -> void:
	if platform and _changing: return
	if _flash_time>0.0:
		_flash_time=maxf(0.0,_flash_time-delta)
		if _flash!=null:
			_flash.color.a=(_flash_time/0.22)*0.42
			if _flash_time<=0.0:_flash.hide()
	if not _photo_save_available():
		if not _reef_photos.is_empty() or not _photo_pending_id.is_empty() or is_book_open():
			_reef_photos.clear()
			_photo_pending_id = ""
			if photo_book != null:
				var empty_tabs: Array[Dictionary] = [fishing_script.book_tab([]), reef_photos_script.book_tab([])]
				photo_book.configure_tabs(empty_tabs)
				if is_book_open():
					close_photo_book()
	art.stream.update(diver.position)
	valley.race.update(delta)
	boarding.update_prompt()
	_stroke=false
	var blocked := not swim_controls_active()
	cargo.update(delta,blocked)
	if _active_area("Pebble",rescue,rescue.near_rescue() or rescue._escorting()):
		rescue.update(delta,blocked)
	if _active_area("Kingdom",kingdom,kingdom.busy()):
		kingdom.update(delta,blocked)
	wildlife.update(delta,blocked,_active_area("Patrol",wildlife,cargo.towing or cargo.tracking))
	valley.update(delta,blocked)
	canyon.update(delta,blocked)
	caverns.update(delta,blocked)
	city.update(delta,blocked)
	deep.update(delta,blocked)
	nursery.update(delta,blocked)
	if night!=null: night.update(delta,blocked)
	if is_instance_valid(_presence) and _presence.admitted:
		reef_event=encounters.view(_presence.reef_event,wildlife.clock)
	elif OS.has_feature("web"):
		reef_event={"id":"idle"}
	else:
		reef_event=encounters.advance(wildlife.clock)
	sub.update(delta,blocked)
	storm.update(delta,blocked)
	theft.update(delta,blocked)
	if blocked:
		finder.update(delta,true)
		return
	var kb := _directional_input()
	kb += Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	var axis:Vector2=(kb+_pad.move()+diver.touch_motion).limit_length()
	var vertical:=float(Input.is_physical_key_pressed(KEY_SPACE) or _rise_held or _pad_rise or 1 in _vertical_touches.values())
	vertical-=float(Input.is_physical_key_pressed(KEY_SHIFT) or _sink_held or _pad.primary_held or -1 in _vertical_touches.values())
	var aim:Vector2=(_pad.look()+_touch.look_motion).limit_length()
	_look(aim,delta*1.65)
	var lift:float=float(geysers.updraft_at(diver.position,vertical<-0.1)) if geysers!=null else 0.0
	if vertical>=0: lift+=caverns.lift(diver.position)+nursery.lift
	_stroke=(axis.length_squared()>.01 or absf(vertical)>.1) and not (sub.aboard or nursery.riding or canyon.ride.riding or valley.riding)
	_swim(axis,vertical,delta,lift)
	art.update_depth_mood(diver.position.y)
	_update_camera(delta)
	finder.update(delta,false)
	if treasures!=null:
		treasures.check_diver(diver.position, camera)
	if rings!=null:
		rings.check_diver(diver.position)
	if _banner_time>0.0:
		_banner_time=maxf(0.0,_banner_time-delta)
		if _banner_time<=0.0 and treasure_banner!=null:
			treasure_banner.hide()
	var heading := "%s   Â·   %d m" % [art.landmark(diver.position),roundi(-diver.position.y)]
	if sub.aboard: heading="Kestrel   Â·   Bridge"
	if diver.position.y>0: heading="Above the waves   Â·   %d m"%roundi(diver.position.y)
	if depth.text != heading:
		depth.text = heading
		depth.reset_size()
	var counts := Vector2i(treasures.found_count, rings.passed_count)
	var goal := finder.goal() if sonar.enabled or counts==Vector2i.ZERO else ""
	if valley.riding: goal=valley.status()
	if canyon._inside or canyon.ride.riding or caverns.current>=0: goal=""
	if caverns.current>=0 and (valley.riding or canyon.ride.riding): goal="Dismount to turn the mirrors"
	if city.inside and not cargo.towing: goal=city.status()
	if nursery.inside or nursery.riding: goal=nursery.status()
	if deep.inside: goal=deep.status()
	if night!=null:
		var bloom: String = night.status()
		if not bloom.is_empty(): goal=bloom
	if sub.inside: goal=sub.status()
	var salvage: String = storm.status()
	if not salvage.is_empty(): goal=salvage
	var missing: String = theft.status()
	if not missing.is_empty(): goal=missing
	if counts != _previous_counts or goal!=_previous_goal:
		_previous_counts = counts
		_previous_goal = goal
		var parts := PackedStringArray()
		if counts.x > 0:
			parts.append("Treasures %d / %d" % [counts.x, treasures.total_count()])
		if counts.y > 0:
			parts.append("Rings %d / %d" % [counts.y, rings.total_count()])
		activity_counts.text = goal if not goal.is_empty() else "  Â·  ".join(parts)
		activity_counts.reset_size()
	var meter: Control = kingdom.meter if kingdom.meter.visible else rescue.meter
	if kingdom.meter.visible: rescue.meter.hide()
	if cargo.encounter.meter.visible:
		meter.hide()
		meter = cargo.encounter.meter
	if canyon.meter.visible:
		meter.hide()
		meter=canyon.meter
	if meter.visible: wildlife.meter.hide()
	elif wildlife.meter.visible: meter = wildlife.meter
	if meter.visible and treasure_banner.visible and meter.get_global_rect().intersects(treasure_banner.get_global_rect()):
		meter.hide()
	activity_counts.visible = not activity_counts.text.is_empty() and not (meter.visible and meter.get_global_rect().intersects(activity_counts.get_global_rect()))


func _on_ring_passed(passed: int, total: int, completed: bool) -> void:
	if treasure_banner==null or not completed:
		return
	treasure_banner.text="Reef melody complete!  (%d / %d)" % [passed,total]
	treasure_banner.add_theme_color_override("font_color",Color("#7bf1ff"))
	_banner_time=3.2
	treasure_banner.show()


func _on_treasure_found(title: String, found: int, total: int) -> void:
	if treasure_banner==null:
		return
	if found>=total:
		treasure_banner.text="All %d sunken reef treasures found!" % total
		treasure_banner.add_theme_color_override("font_color",Color("#8dffb0"))
		_banner_time=3.6
	else:
		treasure_banner.text="Found %s!  (%d / %d)" % [title,found,total]
		treasure_banner.add_theme_color_override("font_color",Color("#fff3b0"))
		_banner_time=2.6
	treasure_banner.show()

func _swim(axis: Vector2, vertical: float, dt: float, lift: float=0.0) -> void:
	if sub.aboard:
		sub.walk(axis,dt)
		return
	var local:=Vector3(axis.x,0,axis.y)
	if _ocean_areas:
		shore_input=art.shelf.frame.basis*(Basis(Vector3.UP,_yaw)*local)
		var bed:float=art.shelf.wade_floor(art.shelf.frame*diver.position)
		wading=bed>(-1.28 if wading else -1.13) and network_scooter().is_empty()
		_stand=move_toward(_stand,1. if wading else 0.,dt*4.5)
		local*=lerpf(1.,.43,_stand)
		if wading: vertical=0.
	var target := (Basis(Vector3.UP,_yaw)*local + Vector3.UP*vertical*.72).limit_length()*SPEED
	# Help with depth only while steering through the highlighted hoop.
	# A manual rise/dive or a vent always wins, even with a partial stick tilt.
	if nursery.riding:
		target=nursery.steer(axis,vertical,dt)
		lift=0
	elif canyon.ride.riding:
		target=canyon.ride.steer(axis,vertical,dt)
		lift=0
	elif valley.riding:
		target=valley.steer(axis,vertical,dt)
	elif cargo.towing:
		target = cargo.tow_velocity(target,vertical,lift)
		lift = 0.0
	elif is_zero_approx(vertical) and is_zero_approx(lift) and rings.lead != null:
		target = _trim_depth(target, rings.lead)
	if not cargo.towing and not valley.riding and not canyon.ride.riding and not nursery.riding:
		target = rescue.velocity(diver.position,target,vertical)
		target = wildlife.pace(target)
		if kingdom.school.active and not kingdom.school.startled and not kingdom.school.split and not kingdom.school.settling:
			# Full keyboard input can pace the school. Leave lateral movement free.
			var offset: Vector3 = kingdom.school.center-diver.position
			var toward := offset.normalized()
			var pace := clampf(3.82+(offset.length()-3.55)*1.25,2.5,SPEED)
			target -= toward*maxf(target.dot(toward)-pace,0.0)
	var before := diver.position
	if wading:
		DIVER_VIEW.wade(avatar,swim_player,axis.length_squared()>.01)
	else:
		DIVER_VIEW.ride(avatar,swim_player,target.length_squared()>.15,network_scooter())
	if canyon.ride.riding and canyon.record==63: avatar.get_node("Echo").gild()
	if canyon.patrol.push.length_squared()>.05: target=canyon.patrol.push
	target.y+=lift
	target+=valley.flow(before)
	if deep.inside: target=deep.flow(before,target,vertical)
	var accel := 18.0 if target.length_squared()>.03 else 26.0
	diver.velocity=diver.velocity.move_toward(target,(49.0 if nursery.riding or valley.riding or canyon.ride.riding or canyon.patrol.push.length_squared()>.05 else accel)*dt)
	diver.move_and_slide()
	var at: Vector3=art.shelf.limit(before,diver.position) if art.shelf else BOUNDS.limit(before,diver.position)
	var floor_y:float=art.floor_at(at)
	# In less than 1.25 m of water the old clearance exceeded TOP.
	# Keep an ordered interval even on a single shallow sample.
	var low:=minf(floor_y+.9,TOP)
	if (at.y>=TOP and diver.velocity.y>0.0) or (at.y<=low and diver.velocity.y<0.0):
		diver.velocity.y=0.0
	diver.position=Vector3(at.x,clampf(at.y,low,TOP),at.z)
	if _ocean_areas:
		var feet:=clampf(floor_y-diver.position.y,-.65,.48)
		avatar.position.y=lerpf(-.5,feet,_stand)
	if canyon.ride.jump>0: diver.position.y=canyon.ride.height()
	if _photo_account==null and not OS.has_feature("web") and _distance<LOGBOOK.RULES.data.meters:
		var step:=before.distance_to(diver.position)
		if step<=LOGBOOK.RULES.data.maxSpeed*dt+1.: set_dive_distance(_distance+step)
	valley.advance(before,diver.position)
	avatar.rotation.z=lerpf(avatar.rotation.z,nursery.bank if nursery.riding else valley.turn*.22,minf(1,dt*6))
	if valley.riding or canyon.ride.riding or nursery.riding:
		avatar.rotation.y=_yaw+PI
	elif Vector2(target.x,target.z).length_squared()>.04:
		avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(target.x,target.z),minf(1.0,dt*11.0))
	avatar.rotation.x=lerpf(avatar.rotation.x,-clampf(diver.velocity.y*.12,-.32,.32),minf(1.0,dt*8.0))

	if canyon.ride.jump>0: avatar.rotation.x=clampf((.82-canyon.ride.jump)*.95,-.69,.69)

func _trim_depth(target: Vector3, hoop: Node3D) -> Vector3:
	var speed := target.length()
	if speed < .1:
		return target
	var direction := target / speed
	var normal := hoop.basis.z
	var facing := direction.dot(normal)
	if absf(facing) < .38:
		return target
	var offset := hoop.position - diver.position
	var ahead := offset.dot(normal) / facing
	if ahead <= 0.0 or ahead > 6.25 or absf(offset.y) > 3.1 or absf(offset.y) < .64:
		return target
	var miss := (offset - direction * ahead).dot(hoop.basis.x)
	if absf(miss) > REEF_RINGS.OPENING_RADIUS:
		return target
	var slope := clampf(offset.y / maxf(ahead, 1.1), -.65, .65)
	return (direction + Vector3.UP * slope).normalized() * speed


func _update_camera(dt: float) -> void:
	if sub.aboard:
		sub.frame(camera)
		return
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var narrow := clampf((1.1 - aspect) / .55, 0.0, 1.0)
	if rescue.is_inside_tree(): rescue.frame_target(dt,_yaw)
	var pivot: Vector3 = diver.position + Vector3.UP * (.36+.8*_stand) + cargo.view_offset() + rescue.view_offset + kingdom.view_offset
	# See the whole loop while circling the coral. Pull back for two swimmers.
	var frame_shrine:=maxf(city.framing,nursery.framing)
	var circle: float = rescue.circle_view
	var wide := maxf(rescue.wide_view,kingdom.wide)
	if night!=null: wide=maxf(wide,night.wide)
	# Rock walls occlude the distant water in the chambers. Keep the full
	# horizon at the surface and draw only the nearby halls on touch screens.
	if FIT.touch_available() and not _ocean_areas: camera.far=lerpf(72,39,caverns.framing)
	if caverns.framing>.001:
		var side:=lerpf(1.58,-1.34,narrow)
		pivot+=Vector3(side,-.42,0).rotated(Vector3.UP,_yaw)*caverns.framing
		wide=maxf(wide,.42*caverns.framing)
	if frame_shrine>.001:
		pivot+=Vector3(3.25-1.8*narrow,-.25,0).rotated(Vector3.UP,_yaw)*frame_shrine
		wide=maxf(wide,.43*frame_shrine)
	if canyon.framing>.001:
		wide=maxf(wide,canyon.framing)
		pivot+=Vector3(1.45-.8*narrow,-.52,0).rotated(Vector3.UP,_yaw)*canyon.framing
	if circle>.001: pivot = pivot.lerp(rescue.points[rescue.LOOP],circle*(.74-.29*narrow))
	var pitch := lerpf(minf(1.12,-_pitch+.64*cargo.net_focus),-1.46,circle)
	pitch = lerpf(pitch,minf(pitch,-.54),kingdom.wide)
	var arm := Basis(Vector3.UP,_yaw+rescue.view_yaw+kingdom.view_yaw)*Basis(Vector3.RIGHT,pitch)*Vector3.BACK
	var rush := smoothstep(SPEED,valley.BOOST,absf(valley.throttle))
	if canyon.ride.riding: rush=1
	if nursery.riding:
		wide=1
		rush=smoothstep(5,16,diver.velocity.length())
	camera.fov = 66+circle*(26+11*narrow)+wide*4+8*rush
	var destination: Vector3 = pivot+arm*(5.2+narrow*1.45+2.25*cargo.net_focus+wide*1.82)
	var focus:=pivot
	if theft.framing>.001:
		var offset: float = theft.shoulder*lerpf(1.85,.88,narrow)
		destination+=Vector3(offset,.08,-1.16).rotated(Vector3.UP,_yaw)*theft.framing
		focus+=Vector3(offset*.63,-.53,-.8).rotated(Vector3.UP,_yaw)*theft.framing
	if frame_shrine>.001:
		# Look past the swimmer's shoulder while keeping free look and collision.
		destination+=Vector3(1.02,-.22,-2.68).rotated(Vector3.UP,_yaw)*frame_shrine
		focus+=Vector3(-3.1+1.6*narrow,-.38,-3.2).rotated(Vector3.UP,_yaw)*frame_shrine
	if city.reveal>.001:
		var altar: Vector3 = city.LOG.site(3)
		destination=destination.lerp(altar+Vector3(-3,4.9,21),city.reveal)
		focus=focus.lerp(altar+Vector3(-2.5,4.1,-1),city.reveal)
	var surfacing := smoothstep(-1.75,-.55,diver.position.y)
	var submerged := clampf(destination.y,minf(art.floor_at(destination)+.38,-.18),-.18)
	# The wide follow camera needs to swim under each lintel with the fish.
	if kingdom.wide>.01:
		for gate in [kingdom.school.path[0],kingdom.school.path[2]]:
			var range_xz := Vector2(destination.x-gate.x,destination.z-gate.z).length()
			var pass_under: float = (1-smoothstep(3.6,7.1,range_xz))*kingdom.wide
			submerged = lerpf(submerged,minf(submerged,-2.55),pass_under)
	destination.y = lerpf(submerged,clampf(destination.y,1.6,3.4),surfacing)
	if platform:
		# Keep the first orbit below the deck and rungs. Blend back into the
		# normal swim camera as the diver clears the platform.
		var local_eye: Vector3=boarding.ladder.to_local(destination)
		var edge:=1.-smoothstep(0.,2.,local_eye.z)
		if edge>0. and absf(local_eye.x)<8. and local_eye.z> -16.:
			destination.y=lerpf(destination.y,minf(destination.y,diver.position.y-.32),edge)
	var at := destination if dt <= 0.0 else camera.position.lerp(destination, 1.0-exp(-13.0*dt))
	# Check the smoothed path too, so orbiting beside the arch can't cut through a post.
	if dt > 0.0:
		var query := PhysicsRayQueryParameters3D.create(pivot, at, 1, [diver.get_rid()])
		if circle>.01: query.exclude = [diver.get_rid(),rescue.trail.post.get_rid()]
		var wall := get_world_3d().direct_space_state.intersect_ray(query)
		if not wall.is_empty():
			at = wall.position - pivot.direction_to(wall.position) * .15
	if art.shelf and art.shelf.has_method("follow"):
		at=art.shelf.clip_eye(diver.position,at)
	camera.position = at
	if _ocean_areas:
		var normal_far:=lerpf(72,39,caverns.framing) if FIT.touch_available() else 72.
		camera.far=art.shelf.coast_range(diver.position) if camera.global_position.y>0 else normal_far
	art.update_waterline(diver.global_position,camera.global_position)
	if surfacing > 0 or _waves.playing:
		_bubbles.volume_db = lerpf(-12,-40,surfacing)
		_waves.volume_db = lerpf(-42,-18,surfacing)
		if surfacing > 0 and not _waves.playing: _waves.play()
		elif surfacing <= 0: _waves.stop()
	if at.distance_squared_to(focus) > .02:
		# Keep the swimmer in the lower third and the next opening in sight.
		camera.look_at(focus, Vector3.UP)
		camera.rotate_object_local(Vector3.RIGHT, (.203-.045*wide)*(1-circle)-.116*absf(kingdom.view_yaw)*(1-narrow))

	if canyon.ride.riding: canyon.ride.frame(camera)
	nursery.frame(camera)
	if deep.inside: deep.frame(camera)

func network_dive_look() -> Dictionary:
	return {"diveLook":avatar.get_meta("dive_look"),"character":avatar.get_meta("avatar_id")}

func set_dive_distance(meters: float) -> void:
	var goal:=float(LOGBOOK.RULES.data.meters)
	var old:=_distance
	_distance=clampf(meters,0,goal)
	if back==null or int(old)==int(_distance): return
	back.set_progress(_distance/goal)
	if _distance==goal and not treasure_banner.visible:
		treasure_banner.text="Dive ready! Board a boat or go ashore to log it." if _ocean_areas else "Dive ready! Climb the ladder to log it." if platform else "Dive ready! Return to the shop to log it."
		treasure_banner.add_theme_color_override("font_color",UI.GOLD)
		_banner_time=3.
		treasure_banner.show()

func dive_status() -> String:
	var left:=ceili(LOGBOOK.RULES.data.meters-_distance)
	return "Dive ready to log!" if left<=0 else "Explore %d m more to log this dive."%left

func _log_return() -> bool:
	if _logged or _distance<LOGBOOK.RULES.data.meters: return true
	if _photo_account==null:
		_logged=LOGBOOK.save(_profile)
	elif _photo_account.has_method("save_dive_style"):
		var reply: Array=[]
		var receive:=func(op: String,ok: bool,_text: String):
			if op=="return": reply.append(ok)
		_photo_account.dive_style_result.connect(receive)
		if _photo_account.save_dive_style():
			var until:=Time.get_ticks_msec()+3500
			while reply.is_empty() and Time.get_ticks_msec()<until:
				await get_tree().process_frame
		if is_instance_valid(_photo_account): _photo_account.dive_style_result.disconnect(receive)
		_logged=not reply.is_empty() and reply[0]
	if _logged: get_tree().set_meta("scuba_unlock",LOGBOOK.read(_profile,_photo_account).dives)
	return _logged

func return_to_shop() -> void:
	if not swim_controls_active():return
	if platform:
		if boarding.in_reach(): boarding.offer()
		else:
			sonar.enabled=true
			boarding.guide()
		return
	_changing=true
	_reset_input()
	finish_return()

func finish_return() -> void:
	var tree:=get_tree()
	if not await _log_return():
		# A lost reply must never trap a player in the reef.
		tree.set_meta("scuba_unlock",-1)
	tree.set_meta("scuba_shop_return","gear" if theft.recovered_gear else "reef")
	tree.set_meta("room_destination","dive_shop")
	if await TRAVEL.change(tree,"res://game/room.tscn","res://game/scuba/shop.tscn")!=OK:
		_changing=false
		tree.remove_meta("scuba_shop_return")
		tree.remove_meta("room_destination")
