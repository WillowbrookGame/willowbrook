extends Node3D
## Edit camera and ray projection. No save or input authority lives here.
const PLACEMENT := preload("res://game/interiors/housing_placement.gd")
signal view_changed(index: int, angle: float)
var camera: Camera3D
var previous: Camera3D
var room := 0
var yaw := -.32
var zoom := 1.0
var canvas_size := Vector2.ZERO
var clear_rect := Rect2()


func start(view: Viewport) -> void:
	if is_instance_valid(camera): return
	previous = view.get_camera_3d()
	camera = Camera3D.new()
	camera.name = "FurnitureEditCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(camera)
	camera.make_current()


func stop() -> void:
	if not is_instance_valid(camera): return
	if camera.is_current() and is_instance_valid(previous): previous.make_current()
	camera.queue_free()
	camera = null
	previous = null


func frame_room(index: int, viewport_size: Vector2, visible_area: Rect2) -> void:
	room = index
	canvas_size = viewport_size
	clear_rect = visible_area
	_update()


func turn(radians: float) -> void:
	yaw = wrapf(yaw + radians, -PI, PI)
	_update()


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, .65, 1.45)
	_update()


func _update() -> void:
	if not is_instance_valid(camera) or clear_rect.size.x < 1.0 or clear_rect.size.y < 1.0: return
	var at := Vector3(room * PLACEMENT.ROOM_STRIDE, 1.85, 0.0)
	camera.position = at + Vector3(0, 13.0, 12.0).rotated(Vector3.UP, yaw)
	camera.look_at(to_global(at))
	var s := absf(sin(yaw))
	var c := absf(cos(yaw))
	var width := 12.25*c + 10.25*s + .45
	var height := (10.25*c + 12.25*s)*.735 + 3.4
	camera.size = maxf(width / clear_rect.size.x, height / clear_rect.size.y) * canvas_size.y * zoom
	view_changed.emit(room,yaw)
	var shift := (clear_rect.get_center() - canvas_size * .5) * camera.size / canvas_size.y
	camera.h_offset = -shift.x
	camera.v_offset = shift.y


func point_at(screen: Vector2, height: float) -> Vector3:
	if not is_instance_valid(camera): return Vector3.INF
	var origin := to_local(camera.project_ray_origin(screen))
	var ray := global_basis.inverse() * camera.project_ray_normal(screen)
	if absf(ray.y) < .001: return Vector3.INF
	var distance := (height - origin.y) / ray.y
	if distance < 0.0: return Vector3.INF
	var at := origin + ray * distance
	at.x -= room * PLACEMENT.ROOM_STRIDE
	return at


func hit_distance(screen: Vector2, item: Dictionary) -> float:
	var origin := to_local(camera.project_ray_origin(screen))
	origin.x -= room * PLACEMENT.ROOM_STRIDE
	var ray := global_basis.inverse() * camera.project_ray_normal(screen)
	var rect := PLACEMENT.footprint(item,item.get("supportId") != null).grow(.06)
	var start := Vector3(rect.position.x,float(item.get("y",0.0)),rect.position.y)
	var size := Vector3(rect.size.x,PLACEMENT.height(str(item.kind))+.03,rect.size.y)
	var hit: Variant = AABB(start,size).intersects_ray(origin,ray)
	return INF if hit == null else origin.distance_squared_to(hit)


func pick_item(screen: Vector2, pieces: Array, omit := "") -> String:
	var selected := ""
	var nearest := INF
	for item: Dictionary in pieces:
		if not item.has("id") or not item.has("x") or int(item.get("room", -1)) != room or item.id == omit: continue
		var distance := hit_distance(screen,item)
		if distance < nearest:
			selected = str(item.id)
			nearest = distance
	return selected
