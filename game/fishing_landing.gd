extends Node3D
## Only the confirmed species is loaded. The asset rises from its actual last
## water position and hangs in the same 3-D scene; it is not a HUD viewport.
const FLIGHT := 0.82
const DISPLAY := 3.65
var origin: Vector3
var length_m := 1.0
var elapsed := 0.0
var model: Node3D
var _rig: Skeleton3D
var _mouth_bone: int
var _rest := Vector3.ZERO

func setup(item: Dictionary, from: Vector3) -> bool:
	name = "LandedFish"
	var path := String(item.get("model",""))
	if not ResourceLoader.exists(path): return false
	var asset := load(path) as PackedScene
	if asset == null: return false
	model = asset.instantiate() as Node3D
	add_child(model)
	_rig = model.get_node_or_null("Skeleton3D") as Skeleton3D
	var animation := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _rig == null or animation == null or not animation.has_animation(&"Catch"):
		return false
	_mouth_bone = _rig.find_bone(&"Mouth")
	if _mouth_bone < 0:
		return false
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# All species are centered with a one-metre maximum extent in bind pose.
	length_m = clampf(1.09 + sqrt(float(item.value))*.074,1.0,1.62)
	model.scale = Vector3.ONE * length_m
	animation.play(&"Catch")
	origin = from
	position = origin - Vector3.UP*.22
	return true

func advance(delta: float, body: CharacterBody3D, camera: Camera3D, first_person: bool) -> void:
	elapsed += delta
	var t := clampf(elapsed / FLIGHT,0.0,1.0)
	var forward := -body.global_basis.z
	var right := body.global_basis.x
	var aspect := camera.get_viewport().get_visible_rect().size.aspect() if is_instance_valid(camera) else 1.0
	var side := 1.0
	var desired_size := 1.0
	var rest: Vector3
	if first_person and is_instance_valid(camera):
		# Center the catch above the touch controls on portrait screens.
		var wide := smoothstep(.56,.85,aspect)
		var offset := Vector3(.20*wide,lerpf(.05,-.05,wide),-1.65)
		rest = camera.global_position + camera.global_basis * offset
		desired_size = .66 * minf(1.0,aspect/.85)
	else:
		# On a narrow view, use the open side of the selected shoulder.
		if aspect < 1.0 and (camera.global_position - body.global_position).dot(right) < 0.0:
			side = -1.0
		rest = body.global_position + Vector3.UP*1.48 + forward*1.02 + right*1.31*side
		desired_size = minf(1.0,aspect/.69)
	if _rest == Vector3.ZERO or t < 1.0:
		_rest = rest
	else:
		_rest = _rest.lerp(rest,1.0 - exp(-9.5*delta))
	var sway := sin(elapsed*5.6)*exp(-maxf(0.0,elapsed-FLIGHT)*1.3)
	var sea := get_parent_node_3d()
	var airborne := (sea.to_global(origin) if sea else origin).lerp(_rest,1.0-pow(1.0-t,1.45))
	airborne.y += sin(t*PI)*1.35 - .22*(1.0-t)
	airborne += right*sway*.14*t + Vector3.UP*.048*sin(9.0*elapsed)*t
	global_position = airborne
	var close := lerpf(1.0,desired_size,smoothstep(.55,1.0,t))
	var disappear := 1.0-smoothstep(DISPLAY-.28,DISPLAY,elapsed)
	scale = Vector3.ONE*maxf(.001,close*disappear)
	# Turn broadside in flight, nose lifted, with a last tail flick on the line.
	global_rotation = Vector3(-.42+.14*t-.11*sin(elapsed*8.0),body.rotation.y+side*(-PI*.5+.28+.15*sin(elapsed*4.1)),.09*sway)

func mouth() -> Vector3:
	return _rig.to_global(_rig.get_bone_global_pose(_mouth_bone).origin)
