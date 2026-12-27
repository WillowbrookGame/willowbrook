extends Control
## Keep an unobstructed view of both rings, even from behind the carving.
const UI:=preload("res://game/scuba/dive_style.gd")
const LOG:=preload("res://game/scuba/city_log.gd")
const CLUES:=["Each moves alone","Outer turns both","Outer reverses inner"]
var scale_ui:=1.0
var site:=-1
var record:=-1
var _box:=UI.box(Color("#081936ed"),17,Color("#7adbd8"),1)

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func layout(s: float,area: Vector2) -> void:
	scale_ui=s
	position=Vector2(area.x-268,62)*s
	if area.x<575:
		scale_ui*=.74
		position=Vector2(10,239)*s
	elif area.y<600 or area.x<800:
		scale_ui*=.79
		position=Vector2(area.x-321,48)*s
	size=Vector2(256,203)*scale_ui
	queue_redraw()

func track(index: int,value: int) -> void:
	if site==index and record==value: return
	site=index
	record=value
	queue_redraw()

func _line(message: String,y: float,tint: Color,px:=16) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(4,y),message,HORIZONTAL_ALIGNMENT_CENTER,248,px,tint)

func _draw() -> void:
	if site<0 or site>2: return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	draw_style_box(_box,Rect2(0,0,256,203))
	_line(LOG.RULES.data.sites[site].name,23,LOG.COLORS[site],18)
	_line("Bring both gems to the top",44,Color.WHITE,15)
	var angles:=LOG.rings(record,site)
	var center:=Vector2(128,112)
	draw_line(center,center+Vector2.UP*59,Color("#79ecbc"),2)
	for i in 2:
		var radius:=48.0-19*i
		var tint:=UI.GOLD if i==0 else Color("#49ebdf")
		draw_arc(center,radius,0,TAU,48,tint,2,true)
		for k in 8:
			var p:=center+Vector2.UP.rotated(k*PI/4)*radius
			draw_circle(p,3,tint)
			if not k: draw_circle(p,9,Color.WHITE,false,2,true)
			if k==angles[i]:
				draw_colored_polygon([p+Vector2.UP*8,p+Vector2.RIGHT*7,p+Vector2.DOWN*8,p+Vector2.LEFT*7],Color.WHITE)
				draw_circle(p,4,tint)
	_line(CLUES[site],181 if site==2 else 188,UI.FOAM)
	if site==2: _line("Inner turns outer twice",197,UI.FOAM,14)
