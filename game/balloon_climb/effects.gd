extends Node3D
## A small, bounded pool for landings, pins, spring launches and arrivals.
const Paint := preload("res://game/snowbell/shapes.gd")
var emitter := MultiMeshInstance3D.new()
var audio := AudioStreamPlayer.new()
var sounds := {}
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
	audio.max_polyphony = 3
	add_child(audio)
	# Short one-shot effects. No background music.
	for key: String in ["step","spring","pin","arrival","reset"]:
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 22050
		var duration: float = {"step":.09,"spring":.32,"pin":.24,"arrival":1.5,"reset":.19}[key]
		var bytes := PackedByteArray()
		bytes.resize(int(duration*wave.mix_rate)*2)
		for i in bytes.size()/2:
			var t := float(i)/wave.mix_rate
			var v := 0.0
			match key:
				"step": v = .25*sin(TAU*(148-560*t)*t)
				"spring": v = sin(TAU*(180*t+620*t*t)+.9*sin(94*t))
				"pin": v = .8*sin(6360*t)+.2*sin(12680*t)
				"arrival":
					var air := sin(6851*t+32*sin(9377*t)+12*sin(4129*t))
					v = .54*sin(TAU*(88*t+329*t*t))+.34*air*minf(1,7*t)
				"reset": v = .58*sin(TAU*(370-820*t)*t)
			var amp := minf(1,t*450)*exp(-4.8*t/duration)
			bytes.encode_s16(i*2,int(8200*v*amp))
		wave.data = bytes
		sounds[key] = wave
	set_process(false)

func play(key: String, p: Vector3, color: Color) -> void:
	if DisplayServer.get_name()!="headless":
		audio.stream = sounds[key]
		audio.play()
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
