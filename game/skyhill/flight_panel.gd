extends VBoxContainer
## The labels wrap at the edge of the same box we paint. Keep the altitude
## clear of the title and the panel steady as the instructions change.

var _plate := StyleBoxFlat.new()
var _altitude := -1
var _climbing := false
var _danger := false
@onready var _reading: Label = $Header/Altitude

func _ready() -> void:
	_plate.bg_color = Color("#10343df2")
	_plate.set_corner_radius_all(14)
	_plate.border_width_bottom = 3
	_plate.border_color = Color("#347573")
	get_viewport().size_changed.connect(_fit_width)
	_fit_width()

func _fit_width() -> void:
	# The canvas scales down on small screens. Give the pilot a larger
	# type size and enough room for a full line of flight controls.
	var small := get_window().size.x < 850
	var width := 432.0 if small else 368.0
	offset_right = minf(offset_left + width, get_viewport_rect().size.x - offset_left)
	$Header/Title.add_theme_font_size_override("font_size", 23 if small else 21)
	_reading.add_theme_font_size_override("font_size", 18 if small else 16)
	$Instructions.add_theme_font_size_override("font_size", 20 if small else 16)
	$GoalStatus.add_theme_font_size_override("font_size", 19 if small else 15)

func set_reading(height: float, climb: float, unsafe: bool) -> void:
	var altitude := maxi(0, roundi(height))
	if _altitude == altitude and _climbing == (climb > .5) and _danger == unsafe:
		return
	_altitude = altitude
	_climbing = climb > .5
	_danger = unsafe
	_reading.text = "%d m" % altitude
	_reading.add_theme_color_override("font_color", _tint())
	queue_redraw()

func set_phase(heading: String, airborne: bool) -> void:
	$Header/Title.text = heading
	_reading.visible = airborne
	_altitude = -1
	_reading.text = ""
	queue_redraw()

func _tint() -> Color:
	return Color("#ffb177") if _danger else (Color("#82ffcf") if _climbing else Color("#cceeff"))

func _draw() -> void:
	draw_style_box(_plate, Rect2(-12, -8, size.x + 24, size.y + 20))
	# Sun and two snowy summits.
	draw_circle(Vector2(20, 9), 5, Color("#ffc05b"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,21), Vector2(10,5), Vector2(21,21)]), Color("#71dcca"))
	draw_colored_polygon(PackedVector2Array([Vector2(6,12), Vector2(10,5), Vector2(15,12), Vector2(10,10)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(13,21), Vector2(20,12), Vector2(27,21)]), Color("#ffc05b"))
	if _altitude >= 0:
		var x := size.x - 57.0
		var dy := 4.0 if _climbing else -4.0
		draw_polyline(PackedVector2Array([Vector2(x-5,13+dy), Vector2(x,13-dy), Vector2(x+5,13+dy)]), _tint(), 2.5, true)
