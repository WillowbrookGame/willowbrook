extends Control
## Tiny compass. Points to the pier when loaded, or to the gate after the repair.
const INK := Color("14213cec")
const CREAM := Color("fff1cd")
const GOLD := Color("ffce66")
const MINT := Color("72f2da")
var destination := "":
	set(value):
		if destination!=value:
			destination=value
			queue_redraw()
var garden := ""
var fitted := 0
var carrying := false
var direction := Vector2.UP
var compact := false
var toast: Label
var _time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	toast = Label.new()
	toast.mouse_filter = MOUSE_FILTER_IGNORE
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size",17)
	toast.add_theme_color_override("font_color",CREAM)
	toast.add_theme_constant_override("outline_size",5)
	toast.add_theme_color_override("font_outline_color",Color("16203e"))
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(toast)


func fit(width: float, s: float) -> void:
	compact = width < 520
	scale = Vector2.ONE*s
	position = Vector2(13,13)*s
	toast.position = Vector2(maxf(0,width*.5-240)-position.x/s,66 if compact else 61)
	toast.size = Vector2(minf(width,480),58)
	queue_redraw()


func say(words: String, seconds := 3.3) -> void:
	toast.text = words
	_time = seconds
	toast.modulate.a = 1.


func _process(delta: float) -> void:
	if _time > 0:
		_time = maxf(0,_time-delta)
		toast.modulate.a = minf(1,_time*2.)


func point(count: int, held: bool, heading: Vector2) -> void:
	if fitted!=count or carrying!=held or direction.distance_squared_to(heading)>.002:
		fitted = count
		carrying = held
		direction = heading
		queue_redraw()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.set_corner_radius_all(19)
	box.border_color = Color("619aa4")
	box.set_border_width_all(1)
	draw_style_box(box,Rect2(0,0,152 if compact else 224,58))
	var center := Vector2(28,29)
	draw_arc(center,18,0,TAU,36,GOLD,1.4,true)
	if carrying or fitted==4 or destination!="":
		var side := direction.orthogonal()
		draw_colored_polygon([center+direction*14,center+side*9-direction*8,center-direction*4,center-side*9-direction*8],MINT)
	else:
		draw_circle(center,5,GOLD)
		for i in 8:
			var v := Vector2.from_angle(TAU*i/8)
			draw_line(center+v*5,center+v*17,GOLD,2,true)
	var font := ThemeDB.fallback_font
	if garden!="":
		draw_string(font,Vector2(56,24),"Moonwater" if fitted<0 else "Museum  "+str(fitted),HORIZONTAL_ALIGNMENT_LEFT,-1,13 if compact else 16,CREAM)
		draw_string(font,Vector2(56,44),garden,HORIZONTAL_ALIGNMENT_LEFT,-1,11 if compact else 14,MINT)
		return
	if destination!="":
		draw_string(font,Vector2(56,24),"Trail map",HORIZONTAL_ALIGNMENT_LEFT,-1,15,GOLD)
		draw_string(font,Vector2(56,44),destination,HORIZONTAL_ALIGNMENT_LEFT,-1,12 if compact else 15,MINT)
		return
	var title := "Woods" if compact else "Firefly Woods"
	var hint := "Your wheel"
	if carrying: hint = "To mill" if compact else "Back to the mill"
	if fitted==4: hint = "Town" if compact else "Trail to Town"
	if compact and not carrying and fitted!=4: hint = "Wheel"
	draw_string(font,Vector2(56,24),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,CREAM)
	draw_string(font,Vector2(56,44),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,13,MINT)
	if not carrying:
		draw_string(font,Vector2(109 if compact else 171,43),"%d / 4"%fitted,HORIZONTAL_ALIGNMENT_LEFT,-1,14,GOLD)
