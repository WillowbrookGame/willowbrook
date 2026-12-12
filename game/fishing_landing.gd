extends Node3D
## Only the confirmed species is loaded. The asset rises from its actual last
## water position and hangs in the same 3-D scene; it is not a HUD viewport.
const FLIGHT := 0.82
const DISPLAY := 3.65
const ART := "res://game/fish_art/"
var origin: Vector3
var length_m := 1.0
var elapsed := 0.0
var model: Node3D
var _hook_local := Vector3.ZERO
var _rest := Vector3.ZERO

func setup(item: Dictionary, from: Vector3) -> bool:
	name = "LandedFish"
	var path := ART + String(item.get("model","")).get_file()
	if not ResourceLoader.exists(path): return false
	var asset := load(path) as PackedScene
	if asset == null: return false
	model = asset.instantiate() as Node3D
	add_child(model)
	var bounds := AABB()
	var found := false
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var a := global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		bounds = bounds.merge(a) if found else a
		found = true
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not found or bounds.size.length() < .001: return false
	length_m = clampf(0.92 + sqrt(float(item.value))*.085,1.0,1.52)
	var factor := length_m / bounds.size[bounds.size.max_axis_index()]
	model.scale *= factor
	model.position = -bounds.get_center() * factor
	# In this pack every snout faces +Z. The short leader reaches the mouth.
	_hook_local = Vector3(0,0,bounds.size.z*.45*factor)
	var animation := model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animation != null:
		for clip in animation.get_animation_list():
			if clip == &"RESET": continue
			animation.play(clip)
			animation.speed_scale = 1.55
			break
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
	var rest := body.global_position + Vector3.UP*1.48 + forward*reach + right*1.18
	var desired_size := 1.0
	if first_person and is_instance_valid(camera):
		rest = camera.global_position + camera.global_basis * Vector3(.20,-.05,-1.65)
		desired_size = .58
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
	rotation = Vector3(-.35-.36*t-.13*sin(elapsed*10.0),body.rotation.y-PI*.5+.22*sin(elapsed*7.1),.09*sway)

func mouth() -> Vector3:
	return to_global(_hook_local)
