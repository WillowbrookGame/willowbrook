extends Control
## Short rim of refracted spray across the lens as the camera crosses the sea.
var age:=0.

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	age+=dt
	if age>.56: queue_free()
	else: queue_redraw()

func _draw() -> void:
	var t:=age/.56
	var alpha:=1.-smoothstep(.05,1.,t)
	draw_rect(Rect2(Vector2.ZERO,size),Color(.31,.89,.97,.22*alpha))
	for i in 48:
		var u:=fmod(i*.618,1.)
		var p:=Vector2(u,1.-fmod(i*.39,1.)-t*(.31+.11*(i%6)))*size
		var r:=size.y*(.004+.003*(i%5))*(.6+t)
		draw_arc(p,r,0,TAU,15,Color(.68,.97,1.,alpha*.6),2.)
		draw_circle(p-Vector2(.32,.45)*r,r*.27,Color(.96,1.,1.,alpha*.72))
