extends Control
## Compact instruction and progress meter. The button remains a separate hit target.
const UI := preload("res://game/scuba/dive_style.gd")
var title := ""
var detail := ""
var progress := 0.0
var alert := false
var scale_ui := 1.0
var panel := UI.box(UI.GLASS,14,Color("#68e0d3"),1)
var track := UI.box(Color("#194e63"),3)
var fill := UI.box(Color("#82efb3"),3)
var warning := UI.box(Color("#ff9170"),3)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func layout(s: float, area: Vector2) -> void:
	scale_ui = s
	var width := minf(326,area.x-20)
	if area.x>=600 and area.y<440: width = minf(width,area.x-292)
	var y := 16.0 if area.x>=940 else (114.0 if area.x>=700 else 188.0)
	if area.y<440: y = 53.0 if area.x>=600 else 181.0
	var x := (area.x-width)*.5
	if area.x>=600 and area.x<940: x = area.x-width-12
	position = Vector2(x,y)*s
	size = Vector2(width,64)*s

func display(heading: String, message: String, amount: float, danger: bool) -> void:
	show()
	title = heading
	detail = message
	progress = clampf(amount,0,1)
	alert = danger
	queue_redraw()

func _draw() -> void:
	var w := size.x/scale_ui
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	draw_style_box(panel,Rect2(0,0,w,64))
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(6,20),title,HORIZONTAL_ALIGNMENT_CENTER,w-12,14,Color("#ffac89") if alert else UI.GOLD)
	var text_size := 16 if font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<w-18 else 14
	draw_string(font,Vector2(6,42),detail,HORIZONTAL_ALIGNMENT_CENTER,w-12,text_size,Color.WHITE)
	draw_style_box(track,Rect2(14,51,w-28,5))
	if progress>.01: draw_style_box(warning if alert else fill,Rect2(14,51,maxf(5,(w-28)*progress),5))
