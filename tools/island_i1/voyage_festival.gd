extends Node3D
## Snowbell stays walkable without loading the race scene or its interface.
signal entering_activity
signal returned
signal garage_save(data: Dictionary)
const PLAYER := preload("res://game/player.gd")
const PET_ACTORS := preload("res://game/pets/actors.gd")
const AVATAR_CATALOG := preload("res://game/avatars/catalog.gd")
var player: CharacterBody3D
var outdoor_pets: Node3D
var arena_avatar: Node3D
var arena_animation: AnimationPlayer
var camera: Camera3D
var session: Node
var club := preload("res://game/snowbell/club.gd").new()
var course := preload("res://game/snowbell/course.gd").new()
var Art: GDScript
var art
var activity
var pending := ""
var warming := 0
var resources: Array[Resource] = []
const RACE_SCRIPTS := [
	"res://game/snowbell/hud.gd",
	"res://game/snowbell/sound.gd",
	"res://game/snowbell/music.gd",
	"res://voyage_race.gd",
]
var activities = self
var saved := {}
var prepared := false
var scenery_only := false
var visiting := false
var visitor_avatar := AVATAR_CATALOG.DEFAULT
var build_frame := 0
var stage := -1
var rally_environment := Environment.new()
var anchor: Transform3D
var look := 0.
var travel := Vector2.ZERO

# Warm the race HUD's largest glyphs a few at a time after the pier is safe.
# Use the HUD viewport's font scale so the race can use the same glyph atlas.
const RACE_TEXT := [
	["Hold GAS",23,9], [" on 1 for",23,9], [" a boost!",23,9],
	["Practice",17,6], ["Hold a",16,6], [" turn +",16,6], [" drift",16,6],
	["3",75,0], ["21",75,0], ["1st",40,0], ["‹›",46,0], ["GO",68,14], ["!",68,14],
]
var text_step := 0

func prepare_race_text(panel: Control) -> void:
	if text_step>=RACE_TEXT.size(): return
	var part: Array = RACE_TEXT[text_step]
	text_step += 1
	var outside := Vector2(-1024,-256)
	if part[2]:
		panel.draw_string_outline(ThemeDB.fallback_font,outside,part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,part[1],part[2])
	panel.draw_string(ThemeDB.fallback_font,outside,part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,part[1])

func skate_profile_id() -> int:
	return 1

func value(_key: String,_fallback: Dictionary) -> Dictionary:
	return saved

func submit(_session: Node,_key: String,data: Dictionary) -> bool:
	garage_save.emit(data)
	return true

func _ready() -> void:
	set_process(false)
	if scenery_only: return
	camera = Camera3D.new()
	camera.far = 1500
	add_child(camera)
	camera.current = false

func _build_art() -> void:
	Art = load("res://game/snowbell/island_art.gd")
	art = Art.new()
	add_child(art)
	art.course = course
	art.add_child(art.terminal)
	art.terminal.add_child(art.clouds)
	art.village_viaduct = true
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://voyage_basin.json"))
	art.village_rail = Vector3(layout.rail[0],layout.rail[1],layout.rail[2])
	art.cable_z = layout.liftZ
	art.landscape = art.terminal
	art.rng.seed = 783091
	art.env = rally_environment
	rally_environment.sky = Sky.new()
	rally_environment.sky.sky_material = art.sky_colors
	rally_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	rally_environment.ambient_light_energy = .85

func advance() -> void:
	match stage:
		-1: _build_art()
		0:
			art.m.box(Vector3(0,-.42,0),Vector3(50,.81,70),Color("edf6ff"))
			art._airport()
			art.home_label.hide()
		1:
			art.landscape = Node3D.new()
			art.add_child(art.landscape)
			art.rng.seed = 783091
			art.atmosphere(0)
		2:
			art._circuit(build_frame,build_frame+60)
			build_frame += 60
			if build_frame<course.frames.size(): return
		3: art._festival()
		4: art._prizes()
		5:
			if scenery_only:
				prepared=true
				stage+=1
				return
			player = PLAYER.new()
			add_child(player)
			player.set_physics_process(false)
			player.floor_snap_length = .48
			var shape := CapsuleShape3D.new()
			shape.radius = .32
			shape.height = 1.58
			var body := CollisionShape3D.new()
			body.shape = shape
			body.position.y = .79
			player.add_child(body)
			_dress_visitor()
			player.hide()
			outdoor_pets = PET_ACTORS.new()
			add_child(outdoor_pets)
			outdoor_pets.configure(player,0)
			outdoor_pets.hide()
			prepared = true
	stage += 1

func arrive(where: Vector3, data: Dictionary, pets: Dictionary) -> void:
	saved = data.duplicate(true)
	club.bind_account(session if session else self)
	visiting = true
	player.position = where+Vector3.UP*.08
	player.rotation.y = PI
	player.velocity = Vector3.ZERO
	player.show()
	outdoor_pets.synchronize(pets)
	outdoor_pets.show()
	look = 0
	travel = Vector2.ZERO
	camera.make_current()
	walk_view()

func sail() -> void:
	visiting = false
	player.hide()
	outdoor_pets.hide()

func _dress_visitor() -> void:
	var style := "-----"
	if session and session.has_method("wardrobe_command"):
		style = str(session.wardrobe.get("style","-----"))
	arena_avatar = AVATAR_CATALOG.instantiate_player(visitor_avatar,AVATAR_CATALOG.Activity.LAND,style)
	player.add_child(arena_avatar)
	arena_avatar.rotation.y = PI
	arena_avatar.scale = Vector3.ONE*2.5
	arena_animation = AVATAR_CATALOG.animator(arena_avatar)
	for clip in ["idle","walk","fall"]:
		if arena_animation.has_animation(clip):
			arena_animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	arena_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	arena_animation.play("idle")

func open_activity(action: String) -> void:
	if pending!="" or not visiting: return
	pending = action
	travel = Vector2.ZERO
	# Allow the progress panel to draw before the first synchronous Web load.
	warming = Engine.get_process_frames()+1
	set_process(true)

func _process(_dt: float) -> void:
	if pending=="" or Engine.get_process_frames()<warming: return
	if not activity:
		# Hold references until the race script takes ownership of its dependencies.
		if resources.size()<RACE_SCRIPTS.size():
			var script = load(RACE_SCRIPTS[resources.size()])
			if not script:
				resources.clear()
				pending = ""
				set_process(false)
				returned.emit()
				return
			resources.append(script)
			return
		activity = resources.back().new(art)
		add_child(activity)
		resources.clear()
		return
	var action := pending
	pending = ""
	set_process(false)
	entering_activity.emit()
	anchor = transform
	top_level = true
	global_transform = Transform3D.IDENTITY
	camera.environment = rally_environment
	player.hide()
	outdoor_pets.hide()
	activity.open(action)

func close_activity() -> void:
	top_level = false
	transform = anchor
	camera.environment = null
	player.position = Vector3(12,.1,2)
	player.velocity = Vector3.ZERO
	player.show()
	outdoor_pets.show()
	look = PI
	travel = Vector2.ZERO
	art.home_label.hide()
	walk_view()
	returned.emit()

func _physics_process(dt: float) -> void:
	if not prepared or (activity and activity.display.mode!="walk"): return
	art.animate(dt)
	if not visiting: return
	var dir := Vector3(travel.x,0,travel.y).rotated(Vector3.UP,look)
	var speed := 7.3
	player.velocity = global_basis*Vector3(dir.x*speed,maxf(-15.,player.velocity.y-21.*dt),dir.z*speed)
	player.move_and_slide()
	if dir.length()>.1:
		player.rotation.y = atan2(-dir.x,-dir.z)
	var clip := "walk" if dir.length()>.1 else "idle"
	if arena_animation.current_animation!=clip: arena_animation.play(clip,.15)
	arena_animation.advance(dt)
	walk_view()

func walk_view() -> void:
	var center := player.global_position+Vector3.UP*1.38
	var back := Vector3(0,2.28,-6.4).rotated(Vector3.UP,look+global_rotation.y)
	var ray := PhysicsRayQueryParameters3D.create(center,center+back,1,[player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit: back = back.normalized()*maxf(1.35,center.distance_to(hit.position)-.3)
	camera.fov = 65
	camera.look_at_from_position(center+back,center+Vector3.UP*.06)
