extends Node3D
## Short, local surface impact cue. No collider, lighting cost, or network packets.
const SOUND := preload("res://game/beach_audio/splash_12.ogg")
const DURATION := .66
var age := 0.0
var rings: Array[MeshInstance3D] = []
var drops: Array[MeshInstance3D] = []
var velocity: Array[Vector3] = []

func play() -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = SOUND
	sound.volume_db = -7.0
	add_child(sound)
	if DisplayServer.get_name() != "headless": sound.play()
	var torus := TorusMesh.new()
	torus.inner_radius = .81
	torus.outer_radius = 1.0
	torus.rings = 20
	torus.ring_segments = 5
	for i in 2:
		var ring := _mesh(torus)
		ring.position.y = .018+.008*i
		rings.append(ring)
	var pearl := SphereMesh.new()
	pearl.radial_segments = 5
	pearl.rings = 3
	pearl.radius = .055
	pearl.height = .11
	for i in 12:
		var angle := float(i)*TAU/12.0
		var radial := .95+.19*(i%4)
		drops.append(_mesh(pearl))
		velocity.append(Vector3(cos(angle)*radial,1.65+.21*(i%5),sin(angle)*radial))
	_process(0.0)

func _mesh(shape: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(.85,.98,1.0,.92)
	node.material_override = material
	add_child(node)
	return node

func _process(delta: float) -> void:
	age += delta
	if age >= DURATION:
		queue_free()
		return
	for i in rings.size():
		var fraction := clampf((age-i*.095)/.53,0.0,1.0)
		var width := lerpf(.12,1.24,fraction)
		var ring := rings[i]
		ring.visible = fraction>0.0
		ring.scale = Vector3(width,.11,width)
		ring.material_override.albedo_color.a = (1.0-fraction)*.67
	for i in drops.size():
		var p := velocity[i]*age+Vector3.DOWN*5.4*age*age
		drops[i].position = p
		drops[i].visible = p.y > 0.0
