extends Control
## Horizontal range in camera space, so the next pad is findable even
## underneath or behind the pilot. A centred dot means we're above it.

const CREAM := Color("#fff1c2")
const GOLD := Color("#ffbe43")
const MINT := Color("#79ffcf")
var _direction := Vector2.ZERO
var _caption := ""
var _inside := false
var _plate := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_right = -14
	offset_left = -154
	offset_top = 14
	offset_bottom = 122
	_plate.bg_color = Color("#10343df2")
	_plate.set_corner_radius_all(14)
	_plate.border_color = Color("#347573")
	_plate.border_width_bottom = 3

func point_to(label: String, offset: Vector3, yaw: float, radius: float) -> void:
	var local := offset.rotated(Vector3.UP, -yaw-PI)
	var flat := Vector2(local.x,local.z)
	_inside = flat.length() <= radius
	_direction = flat.normalized()
	_caption = label + "  " + str(roundi(flat.length())) + " m"
	show()
	queue_redraw()

func _draw() -> void:
	draw_style_box(_plate,Rect2(Vector2.ZERO,size))
	var c := Vector2(size.x*.5,40)
	var color := MINT if _inside else GOLD
	draw_arc(c,29,0,TAU,40,Color("#6db6b1"),2,true)
	for i in 4:
		var tick := Vector2.UP.rotated(PI*.5*i)
		draw_line(c+tick*25,c+tick*31,CREAM,2,true)
	if _inside:
		draw_arc(c,16,0,TAU,32,MINT,3,true)
		draw_circle(c,6,MINT)
	else:
		var side := _direction.orthogonal()
		draw_colored_polygon(PackedVector2Array([c+_direction*23, c-_direction*14+side*13,
				c-_direction*7, c-_direction*14-side*13]),color)
	draw_string(get_theme_default_font(),Vector2(0,91),_caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,16,color)
