extends Control
var night:=false
const UI = preload("res://game/scuba/dive_style.gd")
var progress := 0.0
var download := -1
var failed := false
var homeward := false
var factor := 1.0
var _title := FontVariation.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_title.base_font = ThemeDB.fallback_font
	_title.variation_embolden = .85

func _draw() -> void:
	var s := factor
	var area := size / s
	var compact := area.y < 450
	var narrow := area.x < 560
	var margin := 20.0 if compact or narrow else 42.0
	var end := area.x - margin
	var left := margin
	var y := area.y - margin - 22
	var font := ThemeDB.fallback_font
	var ink := Color("#052443f5")
	var shade := 190 if compact else 245
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*s)
	draw_polygon(PackedVector2Array([Vector2(0,area.y-shade),Vector2(area.x,area.y-shade),area,Vector2(0,area.y)]),
		PackedColorArray([Color(ink,0),Color(ink,0),ink,ink]))
	var heading := "Trip interrupted" if failed else "Sunbeam Reef"
	var tip := "The reef couldn't load. Try again." if failed else "Swim through gold rings to play a melody."
	if night and not failed:
		heading="Night dive"
		tip="Circle the moon jellies to light up the reef."
	if homeward:
		heading = "Back to the island"
		tip = "Next stop  ·  Dive Shop"
	if download>=0:
		tip="Downloading Scuba · %d%%" % download
	var title_y := y - (46 if compact else 58)
	var flag := Vector2(left,title_y - (51 if compact or narrow else 74))
	draw_rect(Rect2(flag,Vector2(27,18)),Color("#ff5851"))
	draw_line(flag+Vector2(3,1),flag+Vector2(24,17),Color.WHITE,3.8,true)
	draw_string(_title,flag+Vector2(37,15),"ISLAND DIVE CO.",HORIZONTAL_ALIGNMENT_LEFT,-1,14,UI.GOLD)
	draw_string(_title,Vector2(left,title_y),heading,HORIZONTAL_ALIGNMENT_LEFT,-1,32 if compact or narrow else 49,Color.WHITE)
	draw_string(font,Vector2(left,title_y+(23 if compact else 28)),tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14 if narrow else 17,UI.FOAM)
	# Route line ends at the dive button. It tracks the boat ride, not bytes.
	end -= 154 if not narrow else 130
	var p := lerpf(left,end,progress)
	draw_dashed_line(Vector2(left,y),Vector2(end,y),Color("#9ae9e5b8"),3,7)
	draw_line(Vector2(left,y),Vector2(p,y),UI.GOLD,4,true)
	draw_circle(Vector2(left,y),5,UI.GOLD)
	draw_circle(Vector2(end,y),6,UI.GOLD,false,2.5,true)
	draw_circle(Vector2(p,y),10,UI.INK)
	draw_circle(Vector2(p,y),7,Color.WHITE)
	draw_circle(Vector2(p,y),4,UI.GOLD)
