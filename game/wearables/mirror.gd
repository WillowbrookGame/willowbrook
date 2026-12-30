extends Control
## Small isolated dressing mirror. The landscape is a flat painting, not a second map.
const AV := preload("res://game/avatars/catalog.gd")
var stage := SubViewport.new()
var model: Node3D

func _ready() -> void:
	custom_minimum_size = Vector2(205,240)
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_DRAG
	stage.size = Vector2i(360,456)
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(stage)
	var image := TextureRect.new()
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.texture = stage.get_texture()
	add_child(image)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .94
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("fff1df")
	camera.environment.ambient_light_energy = .71
	stage.add_child(camera)
	camera.position = Vector3(0,.60,2)
	camera.look_at(Vector3(0,.34,0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-28,0)
	light.light_energy = .88
	stage.add_child(light)
	_disc(.304,.048,-.028,"af7243")
	_disc(.31,.015,-.015,"ffd480")
	_disc(.29,.012,-.005,"f3c495")

func _disc(radius: float, height: float, y: float, color: String) -> void:
	var disc := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 24
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(color)
	disc.mesh = shape
	disc.material_override = wood
	disc.position.y = y
	stage.add_child(disc)

func show_style(character: String, style: String, back: bool) -> void:
	if is_instance_valid(model):
		model.hide()
		model.queue_free()
	model = AV.instantiate_player(character,AV.Activity.LAND,style)
	stage.add_child(model)
	AV.animator(model).play("idle")
	model.rotation.y = PI-.32 if back else -.26

func turn() -> void:
	if model:
		model.create_tween().set_trans(Tween.TRANS_SINE).tween_property(model,"rotation:y",PI,.32).as_relative()

func _gui_input(event: InputEvent) -> void:
	if model and (event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		model.rotate_y(event.relative.x*.017)
		accept_event()

func _draw() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("96d5c4")
	frame.set_corner_radius_all(14)
	draw_style_box(frame,Rect2(Vector2.ZERO,size))
	draw_circle(size*Vector2(.77,.21),size.x*.107,Color("ffdf92"))
	for star: Vector2 in [Vector2(.13,.18),Vector2(.87,.40),Vector2(.25,.08),Vector2(.19,.35)]:
		var p := star*size
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-7),p+Vector2(4,0),p+Vector2(0,7),p+Vector2(-4,0)]),Color("fff4cf"))
	for peak: Vector2 in [Vector2(.06,.68),Vector2(.21,.81),Vector2(.85,.74),Vector2(.96,.57)]:
		var x := size.x*peak.x
		var bottom := size.y-3
		for layer in 3:
			var y := (peak.y+layer*.08)*size.y
			var w := (layer+1)*.04*size.x
			draw_colored_polygon(PackedVector2Array([Vector2(x,y-85),Vector2(maxf(1,x-w),minf(y,bottom)),Vector2(minf(x+w,size.x-1),minf(y,bottom))]),Color("64b29f"))
	frame.bg_color = Color("438b7c")
	draw_style_box(frame,Rect2(0,size.y*.78,size.x,size.y*.22))
	frame.draw_center = false
	frame.set_border_width_all(3)
	frame.border_color = Color("f1d195")
	draw_style_box(frame,Rect2(Vector2.ZERO,size))
