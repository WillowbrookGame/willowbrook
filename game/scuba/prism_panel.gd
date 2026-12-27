extends Control
## A live view from above. Mirrors are lines, receivers are stars, the light is traced in world space.
const UI:=preload("res://game/scuba/dive_style.gd")
const PATH:=preload("res://game/scuba/prism_path.gd")
var hall: Node3D
var selected:=-1
var s:=1.0
var panel:=UI.box(Color("#071632ed"),17,Color("#74dfef"),1)
var scale_map:=7.3
var caption:=""
var point:=Vector2.ZERO
var yaw:=0.0

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func layout(factor: float,area: Vector2) -> void:
	s=factor
	if area.x<575:
		s*=.74
		position=Vector2(10,239)*factor
	elif area.y<600 or area.x<800:
		s*=.79
		position=Vector2(area.x-321,48)*factor
	else:
		position=Vector2(area.x-270,62)*factor
	size=Vector2(256,226)*s

func _text(value: String,y: float,px: int,color: Color) -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_string(ThemeDB.fallback_font,Vector2(6,y)*s,value,HORIZONTAL_ALIGNMENT_CENTER,244*s,roundi(px*s),color)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)

func _plot(p: Vector2) -> Vector2:
	return Vector2(128,110)+p*scale_map

func _star(p: Vector2,on: bool,tint: Color) -> void:
	var points:=PackedVector2Array()
	for i in 12:
		points.append(p+Vector2.UP.rotated(i*PI/6)*(10 if i%2==0 else 4))
	draw_colored_polygon(points,tint if on else UI.FOAM)
	draw_circle(p,3,Color.WHITE if on else UI.INK)

func _draw() -> void:
	if hall==null or hall.path.is_empty(): return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)
	draw_style_box(panel,Rect2(0,0,256,226))
	var data: Dictionary=hall.room
	var beam: Color=hall.tint
	_text("%d / 3    •    "%(hall.number+1)+data.title,23,16,beam)
	draw_rect(Rect2(10,34,236,153),Color("#102644"))
	for x in range(-14,15,2):
		for y in range(-8,9,2): draw_circle(_plot(Vector2(x,y)),1.1,Color("#305072"))
	for segment: Array in hall.path.segments:
		var color: Color=beam if segment[3]<0 else PATH.SPLIT[segment[3]]
		var a:=_plot(segment[0])
		var b:=_plot(segment[1])
		var diff:=b-a
		var ratio:=1.0
		for k in 2:
			if absf(diff[k])>.001:
				var border:=Vector2(239,181) if diff[k]>0 else Vector2(17,40)
				ratio=minf(ratio,(border[k]-a[k])/diff[k])
		var end:=a+diff*ratio
		draw_line(a,end,Color(color,.26),6,true)
		draw_line(a,end,color,2.4,true)
		var mid:=a.lerp(end,.5)
		var d:=diff.normalized()
		draw_colored_polygon([mid+d*5,mid-d*3+d.orthogonal()*4,mid-d*3-d.orthogonal()*4],Color.WHITE)
	var lamp:=_plot(PATH.flat(data.source))
	draw_circle(lamp,8,beam)
	draw_circle(lamp,4,Color.WHITE)
	if data.has("prism"):
		var p:=_plot(PATH.flat(data.prism))
		draw_colored_polygon([p+Vector2(0,9),p+Vector2(-10,-7),p+Vector2(10,-7)],Color("#f89ffe"))
	for i in data.mirrors.size():
		var center:=_plot(PATH.flat(data.mirrors[i]))
		var normal:=Vector2.RIGHT.rotated(PI*hall.angles[i]/8)
		draw_circle(center,11,UI.INK)
		if i==selected: draw_arc(center,14,0,TAU,32,UI.GOLD,2,true)
		draw_line(center-normal*9,center+normal*9,UI.GOLD if i==selected else Color.WHITE,4,true)
	for i in data.targets.size(): _star(_plot(PATH.flat(data.targets[i])),hall.path.hit.has(i),beam)
	if selected<0:
		var here:=_plot(point).clamp(Vector2(20,45),Vector2(236,174))
		var d:=Vector2.UP.rotated(-yaw)
		draw_colored_polygon([here+d*8,here-d*6+d.orthogonal()*5,here-d*4,here-d*6-d.orthogonal()*5],UI.GOLD)
	_text(caption,211,14,UI.FOAM)
