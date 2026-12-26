extends Control
## Screen-space guidance works even if the diver has the camera pointed away.
const UI := preload("res://game/scuba/dive_style.gd")
var cargo: Node3D
var panel := UI.box(UI.INK,14,UI.GOLD,1)
var _tick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(dt: float) -> void:
	_tick -= dt
	if _tick <= 0:
		_tick = .04
		queue_redraw()

func _draw() -> void:
	var reef: Node3D = cargo.reef
	if reef.is_book_open() or reef._network_modal or reef._changing: return
	var cue: Dictionary = cargo.bearing()
	if cue.is_empty(): return
	var s: float = cargo._s
	var area := size/s
	var point := Vector2(area.x*.5, area.y*.36)
	var direction := Vector2.ZERO
	var label: String = cue.label
	var arrived := not cue.has("point")
	if not arrived:
		var camera: Camera3D = reef.camera
		var view := camera.to_local(cue.point)
		var projected := camera.unproject_position(cue.point)/s
		if view.z >= -.15:
			projected = area*.5 + Vector2(-area.x if view.x<0 else area.x,clampf(-view.y*25,-area.y,area.y))
		var left := 100.0
		var top := 213.0 if area.x < 760 else 119.0
		var bottom := area.y - (177.0 if cargo._touch else 102.0)
		if bottom < top:
			top = area.y*.55
			bottom = top
		var lift := 122.0 if not cargo.towing and reef.diver.position.distance_to(cue.point) < 7 else 64.0
		point = (projected - Vector2(0,lift)).clamp(Vector2(left,top), Vector2(area.x-left,bottom))
		if point.x < 325 and point.y < 194 and area.x>760: point.y = 194
		direction = point.direction_to(projected)
		var delta: Vector3 = cue.point - reef.diver.position
		var up_down := "↑" if delta.y>1.8 else ("↓" if delta.y < -1.8 else "·")
		label += "  %s  %d m" % [up_down,roundi(delta.length())]
	var half := Vector2(87,17)
	draw_set_transform(point*s,0,Vector2.ONE*s)
	if not arrived:
		var edge := direction/maxf(.001,maxf(absf(direction.x)/half.x,absf(direction.y)/half.y))
		var normal := direction.orthogonal()*6
		draw_colored_polygon([edge+normal,edge-normal,edge+direction*12],UI.GOLD)
	draw_style_box(panel,Rect2(-half,half*2))
	draw_string(ThemeDB.fallback_font,Vector2(-half.x,5.5),label,HORIZONTAL_ALIGNMENT_CENTER,half.x*2,15,UI.GOLD)
