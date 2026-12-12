extends VBoxContainer
## One compact, unlit instrument for all three control schemes. Heights use the
## runway datum so landing on a hillside doesn't make the dial jump.
var _plate := StyleBoxFlat.new()
var _altitude := -1
var _climbing := false
var _danger := false
var _width := 0.0

func _ready() -> void:
	_plate.bg_color = Color("#10343deb")
	_plate.set_corner_radius_all(14)
	_plate.border_width_bottom = 3
	_plate.border_color = Color("#347573")
	sort_children.connect(_fit_text)
	for label: Label in get_children():
		label.minimum_size_changed.connect(_fit_text)
	_fit_text()

func _fit_text() -> void:
	_width = 0.0
	for label: Label in get_children():
		if not label.visible:
			continue
		var font := label.get_theme_font("font")
		var pixels := label.get_theme_font_size("font_size")
		var w := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, size.x, pixels).x
		if label == $Title:
			w += 86.0 if _altitude >= 0 else 0.0
		_width = maxf(_width, w)
	queue_redraw()

func set_reading(height: float, climb: float, unsafe: bool) -> void:
	var altitude := maxi(0, roundi(height))
	if _altitude == altitude and _climbing == (climb > .5) and _danger == unsafe:
		return
	_altitude = altitude
	_climbing = climb > .5
	_danger = unsafe
	queue_redraw()

func set_phase(heading: String, airborne: bool) -> void:
	$Title.text = "       " + heading
	_altitude = 0 if airborne else -1
	_danger = false
	_climbing = false
	_fit_text()

func _draw() -> void:
	var width := minf(size.x, ceilf(_width)+4.0)
	draw_style_box(_plate, Rect2(-12, -8, width+24, size.y+20))
	# Sun and two snowy summits.
	draw_circle(Vector2(20, 9), 5, Color("#ffc05b"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,21), Vector2(10,5), Vector2(21,21)]), Color("#71dcca"))
	draw_colored_polygon(PackedVector2Array([Vector2(6,12), Vector2(10,5), Vector2(15,12), Vector2(10,10)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(13,21), Vector2(20,12), Vector2(27,21)]), Color("#ffc05b"))
	if _altitude < 0:
		return
	var tint := Color("#ffb177") if _danger else (Color("#82ffcf") if _climbing else Color("#cceeff"))
	var text := "%d m" % _altitude
	var font: Font = $Title.get_theme_font("font")
	var x := width - font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	draw_string(font, Vector2(x,19), text, HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)
	var dy := 4.0 if _climbing else -4.0
	draw_polyline(PackedVector2Array([Vector2(x-19,13+dy), Vector2(x-14,13-dy), Vector2(x-9,13+dy)]),tint,2.5,true)
