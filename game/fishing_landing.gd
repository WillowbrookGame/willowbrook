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
	var reach := 1.27 if first_person else 1.02
	var forward := -body.global_basis.z
	var right := body.global_basis.x
	# Meet the rod near the player's outstretched hand. A smaller first-person
	# presentation remains in front of the camera instead of filling the view.
	var rest := body.global_position + Vector3.UP*1.48 + forward*reach + right*1.31
	var desired_size := 1.0
	if first_person and is_instance_valid(camera):
		rest = camera.global_position + camera.global_basis * Vector3(.20,-.05,-1.65)
		desired_size = .66
	if _rest == Vector3.ZERO or t < 1.0:
		_rest = rest
	else:
		_rest = _rest.lerp(rest,1.0 - exp(-9.5*delta))
	var sway := sin(elapsed*5.6)*exp(-maxf(0.0,elapsed-FLIGHT)*1.3)
	var airborne := origin.lerp(_rest,1.0-pow(1.0-t,1.45))
	airborne.y += sin(t*PI)*1.35 - .22*(1.0-t)
	airborne += right*sway*.14*t + Vector3.UP*.048*sin(9.0*elapsed)*t
	position = airborne
	var close := lerpf(1.0,desired_size,smoothstep(.55,1.0,t))
	var disappear := 1.0-smoothstep(DISPLAY-.28,DISPLAY,elapsed)
	scale = Vector3.ONE*maxf(.001,close*disappear)
	# Turn broadside in flight, nose lifted, with a last tail flick on the line.
	rotation = Vector3(-.42+.14*t-.11*sin(elapsed*8.0),body.rotation.y-PI*.5+.28+.15*sin(elapsed*4.1),.09*sway)

func mouth() -> Vector3:
	return _rig.to_global(_rig.get_bone_global_pose(_mouth_bone).origin)
