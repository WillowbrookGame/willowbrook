extends MeshInstance3D
## Use the same finite ledges and roof as touchdown. No extra raycasts,
## shadow maps or floating ground cues over the open canyon.
const COURSE := preload("res://game/jetpack/course.gd")
const ROOF := preload("res://game/jetpack/hangar_roof.gd")
const SHADE := preload("res://game/skyhill/ground_shadow.gdshader")

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*1.55
	mesh = plane
	var shade := ShaderMaterial.new()
	shade.shader = SHADE
	shade.set_shader_parameter("opacity",.64)
	material_override = shade
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func follow(at: Vector3) -> void:
	if not COURSE.platform(at):
		hide()
		return
	var height := ROOF.height_at(at)
	if height > 0 and at.y > height-.12:
		var slope := ROOF.height_at(at+Vector3.RIGHT*.02)-ROOF.height_at(at-Vector3.RIGHT*.02)
		rotation.z = atan(slope/.04) if is_finite(slope) else 0.0
		height += .12
	else:
		rotation.z = 0
		height = .024
		for center: Vector3 in [COURSE.HOME,COURSE.PAD_A,COURSE.PAD_B,COURSE.DISTANT]:
			if COURSE.flat(at-center).length_squared() < 10.24:
				height = .109
	global_position = Vector3(at.x,height,at.z)
	show()
