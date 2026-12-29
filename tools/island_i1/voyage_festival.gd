extends "res://game/snowbell/island.gd"
## Keep the same rally, HUD, Club, garage and Cup. Replace just the flight and account shell.
signal returned
signal garage_save(data: Dictionary)
var activities = self
var saved := {}
var prepared := false
var visiting := false
var visitor_avatar := AVATAR_CATALOG.DEFAULT
var build_frame := 0
var stage := 0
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
		panel.draw_string_outline(display.font,outside,part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,part[1],part[2])
	panel.draw_string(display.font,outside,part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,part[1])

func skate_profile_id() -> int:
	return 1

func value(_key: String,_fallback: Dictionary) -> Dictionary:
	return saved

func submit(_session: Node,_key: String,data: Dictionary) -> bool:
	garage_save.emit(data)
	return true

func _ready() -> void:
	# Hold this scene inert until the exit path is ready.
	reuse_practice_preview = true
	_old_scale = get_viewport().scaling_3d_scale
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
	# Effects owns several unattached child nodes until its first _ready.
	# Adopt them immediately so a U-turn halfway through the build frees them.
	add_child(fx)
	camera = Camera3D.new()
	camera.far = 1500
	add_child(camera)
	camera.current = false

func _exit_tree() -> void:
	if is_instance_valid(music) and not music.get_parent(): music.free()
	super._exit_tree()

func advance() -> void:
	match stage:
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
		5: add_child(music)
		6:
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
			_apply_player_avatar(visitor_avatar)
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

func _mode(next: String) -> void:
	# The original race cameras expect an unrotated course. Switch coordinates only
	# while the activity owns the screen, then restore the same village and pet.
	if next!="walk" and display.mode=="walk":
		anchor = transform
		top_level = true
		global_transform = Transform3D.IDENTITY
		camera.environment = rally_environment
		player.hide()
		outdoor_pets.hide()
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

func _join() -> void:
	if session:
		super._join()
		return
	display.message = "Friends races are available in the full game."

func _input(event: InputEvent) -> void:
	if visiting and display.mode!="walk": super._input(event)

func _process(_dt: float) -> void:
	pass

func _unhandled_input(_event: InputEvent) -> void:
	pass

func _unhandled_key_input(_event: InputEvent) -> void:
	pass

func _physics_process(dt: float) -> void:
	if not prepared: return
	if display.mode!="walk":
		super._physics_process(dt)
		return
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
