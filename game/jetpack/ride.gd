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
var cable: MeshInstance3D
var elapsed := 0.0
var active := false
var docked := false
var seamless := false
var _reverse := false
var _fade: ColorRect
var _look_offset := Vector3.ZERO

func setup(host: Node3D, at: Vector3, drift: Vector3, caption: String, origin_caption: String, existing_deck := false) -> void:
	var flat := drift.slide(Vector3.UP).normalized()
	var yaw := atan2(flat.x,flat.z)
	var end := at + drift
	departure = ART.station(host,at,yaw,caption,not existing_deck,drift.y < 0.0,not existing_deck)
	# The far station is the destination exterior shown before the scene handoff.
	destination = ART.station(host,end,yaw+PI,"TO SKYHILL PARK" if seamless else origin_caption,true,drift.y > 0.0,existing_deck and drift.y > 0.0)
	cabin = ART.cabin(host,at)
	cabin.rotation.y = yaw
	_look_offset = flat.cross(Vector3.UP)*6.0 - flat*3.4 + Vector3.UP*3.5
	# The pulley and both terminal anchors share one taut line. The cabin
	# stays upright as its hanger travels along that same span.
	var height := Vector3.UP*CABLE_HEIGHT
	cable = ART.span(host,at+height,end+height,.034,ART.INK)

func begin(reverse := false) -> void:
	_reverse = reverse
	active = true
	docked = false
	elapsed = 0.0
	cabin.position = destination.position if reverse else departure.position
	if not seamless: _fade = _curtain(cabin.get_parent(),0.0)

func tick(delta: float, camera: Camera3D) -> bool:
	elapsed += delta
	docked = elapsed >= SECONDS
	var t := smoothstep(0.0,1.0,elapsed/SECONDS)
	cabin.position = departure.position.lerp(destination.position,1.-t if _reverse else t)
	camera.global_position = cabin.global_position + _look_offset
	camera.look_at(cabin.global_position + Vector3.UP*1.1)
	if seamless: return elapsed >= SECONDS + DOCK_PAUSE
	_fade.color.a = smoothstep(0.0,1.0,(elapsed-SECONDS-DOCK_PAUSE)/FADE_SECONDS)
	return elapsed >= SECONDS + DOCK_PAUSE + FADE_SECONDS

func dock(upper: bool) -> void:
	active = false
	docked = true
	cabin.position = destination.position if upper else departure.position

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
