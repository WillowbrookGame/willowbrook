extends Control
## Two optional, camera-relative bearings. No timers or saved progress.
const UI = preload("res://game/scuba/dive_style.gd")
var reef: Node3D
var factor := 1.0
var enabled := false:
	set(value):
		enabled = value
		visible = value
		set_process(value)
var _tick := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	enabled = false

func _process(delta: float) -> void:
	visible = enabled and not reef._network_modal and not reef.is_book_open()
	if not visible: return
	_tick -= delta
	if _tick <= 0.0:
		_tick = .05
		queue_redraw()

func _draw() -> void:
	var area := size / factor
	var from: Vector3 = reef.diver.position
	var nearest: Node3D
	var best := INF
	for item: Dictionary in reef.treasures.items:
		if not item.found:
			var dist := from.distance_squared_to(item.node.position)
			if dist < best:
				best = dist
				nearest = item.node
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE*factor)
	var ring_tag := Rect2()
	if reef.rings.lead != null:
		ring_tag = _mark(reef.rings.lead, "Ring", UI.GOLD, area, Rect2())
	if nearest != null:
		_mark(nearest, "Treasure", Color("#a0fff1"), area, ring_tag)

func _mark(node: Node3D, title: String, tint: Color, area: Vector2, avoid: Rect2) -> Rect2:
	var cam: Camera3D = reef.camera
	var here: Vector3 = reef.diver.position
	var at := node.global_position
	var view := cam.to_local(at)
	var target := cam.unproject_position(at) / factor if view.z < -.1 else Vector2(-area.x if view.x < 0 else area.x*2,area.y*.5)
	var edge := area.x < 600
	var low := Vector2(68 if edge else 165, 202 if edge else 150)
	var high := Vector2(area.x - low.x, maxf(low.y + 40, area.y - (165 if edge else 94)))
	var point := (target - Vector2(0,48)).clamp(low,high)
	var tag := Rect2(point - Vector2(59,14),Vector2(118,28))
	if tag.grow(3).intersects(avoid):
		point.y = avoid.position.y - 20 if avoid.position.y > low.y + 20 else avoid.end.y + 20
		tag.position.y = point.y - 14
	var dir := point.direction_to(target)
	var arrow := point + dir * (19.0 / maxf(absf(dir.y),absf(dir.x)*.29))
	draw_line(point,arrow,UI.INK,3.0,true)
	var normal := dir.orthogonal()*5.5
	draw_colored_polygon(PackedVector2Array([arrow-normal,arrow+normal,arrow+dir*9]),tint)
	draw_style_box(UI.box(UI.INK,13,tint,1),tag)
	var meters := roundi(here.distance_to(at))
	draw_string(ThemeDB.fallback_font, tag.position+Vector2(0,19), "%s  %d m" % [title,meters], HORIZONTAL_ALIGNMENT_CENTER,118,14,tint)
	return tag
