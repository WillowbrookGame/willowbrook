extends Node3D
## A small, bounded pool for landings, pins, spring launches and arrivals.
const Paint := preload("res://game/snowbell/shapes.gd")
var emitter := MultiMeshInstance3D.new()
var sound := preload("res://game/balloon_climb/sound.gd").new()
var born := -10.0
var life := 0.0
var amount := 0
var radius := 0.0
var tint := Color.WHITE

func _ready() -> void:
	var shape := Paint.new()
	shape.box(Vector3.ZERO,Vector3(.14,.14,.14),Color.WHITE)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape.mesh()
	batch.instance_count = 36
	batch.visible_instance_count = 0
	emitter.multimesh = batch
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)
	add_child(sound)
	set_process(false)

func play(key: String, p: Vector3, color: Color) -> void:
	sound.cue(key)
	burst(key,p,color)

func burst(key: String,p: Vector3,color: Color) -> void:
	born = 0
	life = 1.35 if key=="arrival" else (.22 if key=="step" else .52)
	amount = 36 if key=="arrival" else (6 if key=="step" else 14)
	tint = color
	radius = 4.0 if key=="arrival" else (1.2 if key=="step" else 1.65)
	emitter.position = p + Vector3.UP*.1
	emitter.multimesh.visible_instance_count = amount
	set_process(true)
	_process(0)

func _process(dt: float) -> void:
	born += dt
	var t := born/life
	if t>=1:
		emitter.multimesh.visible_instance_count=0
		set_process(false)
		return
	for i in amount:
		var b := Basis(Vector3.ONE.normalized(),i+t*8).scaled(Vector3.ONE*(1-t)*(.7 if amount==6 else 1.3))
		var v := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/amount)*radius*(.2+t*.8)
		v.y = 4*t*(1-t)*life*(1.4+(i%4)*.45)
		emitter.multimesh.set_instance_transform(i,Transform3D(b,v))
		emitter.multimesh.set_instance_color(i,tint if i%3 else Color.WHITE)
