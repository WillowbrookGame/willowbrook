extends RefCounted
const ART := preload("res://game/jetpack/academy_art.gd")
const SECONDS := 2.75
const DOCK_PAUSE := .32
const FADE_SECONDS := .36
const CABLE_HEIGHT := 2.83
const RIDER_HEIGHT := .13
var cabin: Node3D
var departure: Node3D
var destination: Node3D
var path: Curve3D
var elapsed := 0.0
var active := false
var docked := false
var _fade: ColorRect
var _look_offset := Vector3.ZERO

func setup(host: Node3D, at: Vector3, drift: Vector3, caption: String, origin_caption: String) -> void:
	var flat := drift.slide(Vector3.UP).normalized()
	var yaw := atan2(flat.x,flat.z)
	var end := at + drift
	departure = ART.station(host,at,yaw,caption)
	# A copy of the other ridge's dock gives the moving cabin a real landing
	# on this side of the scene boundary, rather than a rail ending in midair.
	var ridge := ART.model(host,ART.CRAG,end - Vector3.UP*8.8 + flat*1.5)
	ridge.scale = Vector3(1.0,.84,1.0)
	destination = ART.station(host,end,yaw+PI,origin_caption)
	cabin = ART.cabin(host,at)
	cabin.rotation.y = yaw
	_look_offset = flat.cross(Vector3.UP)*6.0 - flat*3.4 + Vector3.UP*3.5
	path = Curve3D.new()
	for point: Vector3 in [at,at+flat*7.0,end-flat*4.0,end]:
		path.add_point(point)
	# The cable mirrors the rider path, including the level station approaches.
	var cable := Vector3.UP*CABLE_HEIGHT
	ART.span(host,at-flat*.9+cable,path.get_point_position(1)+cable,.034,ART.INK)
	ART.span(host,path.get_point_position(1)+cable,path.get_point_position(2)+cable,.034,ART.INK)
	ART.span(host,path.get_point_position(2)+cable,end+flat*.9+cable,.034,ART.INK)

func begin() -> void:
	active = true
	docked = false
	elapsed = 0.0
	cabin.position = departure.position
	_fade = _curtain(cabin.get_parent(),0.0)

func tick(delta: float, camera: Camera3D) -> bool:
	elapsed += delta
	docked = elapsed >= SECONDS
	cabin.position = destination.position if docked else path.sample_baked(path.get_baked_length()*smoothstep(0.0,1.0,elapsed/SECONDS))
	camera.global_position = cabin.global_position + _look_offset
	camera.look_at(cabin.global_position + Vector3.UP*1.1)
	_fade.color.a = smoothstep(0.0,1.0,(elapsed-SECONDS-DOCK_PAUSE)/FADE_SECONDS)
	return elapsed >= SECONDS + DOCK_PAUSE + FADE_SECONDS

func cancel() -> void:
	active = false
	docked = false
	cabin.position = departure.position
	if is_instance_valid(_fade):
		_fade.get_parent().queue_free()
	_fade = null

static func reveal(host: Node) -> ColorRect:
	var fade := _curtain(host,1.0)
	var tween := fade.create_tween()
	tween.tween_property(fade,"color:a",0.0,FADE_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(fade.get_parent().queue_free)
	return fade

static func _curtain(host: Node, alpha: float) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = 120
	host.add_child(layer)
	var fade := ColorRect.new()
	fade.name = "CableCarFade"
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.color = Color(.018,.038,.045,alpha)
	layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fade
