extends Control
## Live version of the browser's silent four-second shots.
const FLIGHT := preload("res://game/travel/flight.gd")
var _stage := FLIGHT.new()
var _title := Label.new()
var _clock := 0.0


func setup(key: String, title: String) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var viewport := SubViewport.new()
	viewport.size = FLIGHT.frame_size(key) if size.x<size.y*1.15 else Vector2i(1024,576)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.add_child(_stage)
	_stage.build(key)
	var film := TextureRect.new()
	film.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	film.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	film.texture = viewport.get_texture()
	add_child(film)
	film.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shadow := TextureRect.new()
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0,.72,1])
	wash.gradient.colors = PackedColorArray([Color.TRANSPARENT,Color("#10153700"),Color("#101537cf")])
	wash.fill_to = Vector2.DOWN
	shadow.texture = wash
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shadow)
	shadow.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_title.text = title
	_title.add_theme_color_override("font_color",Color("#fff5da"))
	_title.add_theme_color_override("font_shadow_color",Color("#101537"))
	_title.add_theme_constant_override("shadow_offset_y",2)
	add_child(_title)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var font := _title.get_theme_font("font")
	var width := font.get_string_size(_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x
	var pixels := int(minf(size.y*.061,89*size.x/width))
	_title.add_theme_font_size_override("font_size",pixels)
	_title.position = Vector2(size.x*.046,size.y*.94-_title.get_minimum_size().y)


func _process(delta: float) -> void:
	_clock += minf(delta,.1)
	_stage.pose(fmod(_clock/FLIGHT.SECONDS,1.0))
