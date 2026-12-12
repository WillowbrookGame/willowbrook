extends RefCounted
## Adapted from Skyhill's license pose for the Town avatar and its two arm rigs.
const REWARD := preload("res://game/skatepark/board/board_claim_celebration.gd")
const DURATION := 2.8
# Kenney's one-bone arm is modeled sideways. This is the center of the fist
# in the right arm's bind space, in unscaled avatar units.
const PALM_GRIP := Vector3(-0.26, 0.0, 0.073)

var active := false
var elapsed := 0.0
var model: Node3D
var skeleton: Skeleton3D
var animation: AnimationPlayer
var base_rotation := 0.0
var base_fov := 0.0
var card: Node3D
var grip_bone := -1
var grip_offset := Vector3.ZERO
var jointed := false
var banner: Label


func start(avatar: Node3D, animator: AnimationPlayer, camera: Camera3D, hud: CanvasLayer) -> void:
	model = avatar
	animation = animator
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return
	skeleton = rigs.front() as Skeleton3D
	var arm := skeleton.find_bone("arm-right")
	if animation == null or arm < 0:
		return
	var wrist := skeleton.find_bone("wrist-right")
	var elbow := skeleton.find_bone("elbow-right")
	jointed = wrist >= 0 and elbow >= 0 and skeleton.find_bone("wrist-left") >= 0
	grip_bone = wrist if jointed else arm
	grip_offset = PALM_GRIP
	if jointed:
		var wrist_rest := skeleton.get_bone_global_rest(wrist)
		var forearm := (wrist_rest.origin - skeleton.get_bone_global_rest(elbow).origin).normalized()
		grip_offset = wrist_rest.basis.inverse() * forearm * 0.015
	active = true
	elapsed = 0.0
	base_rotation = model.global_rotation.y
	base_fov = camera.fov
	var facing := (camera.global_position - model.global_position).slide(Vector3.UP)
	model.global_rotation.y = atan2(facing.x, facing.z)
	animation.stop()
	var body := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.20, 0.13, 0.008)
	body.mesh = shape
	var foil := StandardMaterial3D.new()
	foil.albedo_color = Color("#ffd56b")
	foil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body.material_override = foil
	# The pivot is inside the hand. Only the card's facing can swivel around
	# it; the gripped edge doesn't move independently of the skinned model.
	card = Node3D.new()
	skeleton.add_child(card)
	card.add_child(body)
	body.position = Vector3(-0.066, 0.072, -0.012)
	var lettering := Label3D.new()
	lettering.text = "AIR MAIL\nPILOT LICENSE"
	lettering.position.z = 0.005
	lettering.font_size = 30
	lettering.pixel_size = 0.00080
	lettering.modulate = Color("#1c4445")
	lettering.outline_size = 0
	body.add_child(lettering)
	banner = Label.new()
	banner.text = "Pilot license earned!"
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("#153454")
	backing.set_corner_radius_all(18)
	backing.set_border_width_all(3)
	backing.border_color = Color("#ffcb3e")
	backing.set_content_margin_all(10)
	banner.add_theme_stylebox_override("normal",backing)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 24)
	banner.add_theme_color_override("font_color", Color("#fff1ae"))
	banner.add_theme_color_override("font_shadow_color", Color("#14272d"))
	banner.add_theme_constant_override("shadow_offset_y", 3)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.position.y = 14.0
	banner.modulate.a = 0.0
	if DisplayServer.get_name() != "headless":
		var audio := AudioStreamPlayer.new()
		hud.add_child(audio)
		audio.stream = REWARD.jingle()
		audio.finished.connect(audio.queue_free)
		audio.play()
	step(0.0, camera)

func step(delta: float, camera: Camera3D) -> void:
	elapsed += delta
	var lift := smoothstep(0.0, 0.40, elapsed) * (1.0 - smoothstep(2.35, DURATION, elapsed))
	if elapsed >= DURATION:
		active = false
		camera.fov = base_fov
		model.global_rotation.y = base_rotation
		card.queue_free()
		banner.queue_free()
		skeleton.reset_bone_poses()
		animation.play("idle")
		return
	skeleton.reset_bone_poses()
	if jointed:
		# Targets are in unscaled walker space (+Z forward, right hand at -X).
		_pose_arm("left", Vector3(0.16, 0.11, 0.02), 1.0)
		_pose_arm("right", Vector3(-0.20, 0.16, 0.10).lerp(Vector3(-0.20, 0.46, 0.06), lift), 1.0)
	else:
		var shoulder := skeleton.get_bone_global_pose(grip_bone)
		var rest_direction := (shoulder.basis * grip_offset).normalized()
		var desired := (skeleton.global_basis.inverse() * model.global_basis * Vector3(lerpf(-0.54, -0.72, lift), lerpf(-0.8, 1.55, lift), lerpf(0.54, 0.28, lift))).normalized()
		shoulder.basis = Basis(Quaternion(rest_direction, desired)) * shoulder.basis
		skeleton.set_bone_global_pose(grip_bone, shoulder)
	var grip := skeleton.get_bone_global_pose(grip_bone) * grip_offset
	var facing := skeleton.to_local(camera.global_position) - grip
	card.transform = Transform3D(Basis.looking_at(facing, Vector3.UP, true), grip)
	var size := camera.get_viewport().get_visible_rect().size
	camera.fov = base_fov - (10.0 if size.x >= size.y * 0.8 else 0.0) * lift
	banner.modulate.a = smoothstep(0.18, 0.44, elapsed) * (1.0 - smoothstep(2.45, DURATION, elapsed))

func _pose_arm(side: String, at: Vector3, weight: float) -> void:
	if weight <= 0.0:
		return
	var shoulder := skeleton.find_bone("arm-" + side)
	var elbow := skeleton.find_bone("elbow-" + side)
	var wrist := skeleton.find_bone("wrist-" + side)
	var upper := skeleton.get_bone_global_pose(shoulder)
	var lower := skeleton.get_bone_global_pose(elbow)
	var hand := skeleton.get_bone_global_pose(wrist)
	var a := lower.origin - upper.origin
	var b := hand.origin - lower.origin
	var palm_length := b.length() + 0.019
	var palm := lower.origin + b.normalized() * palm_length
	var reach := palm.lerp(skeleton.to_local(model.to_global(at)), weight) - upper.origin
	if reach.is_zero_approx():
		return
	var direction := reach.normalized()
	var length := clampf(reach.length(), absf(a.length() - palm_length) + 0.002, a.length() + palm_length - 0.004)
	var along := (a.length_squared() + length * length - palm_length * palm_length) / (2.0 * length)
	var sign_side := -1.0 if side == "right" else 1.0
	var flare := skeleton.to_local(model.to_global(Vector3(sign_side * 0.30, 0.25, -0.12)))
	var elbow_out := (lower.origin.lerp(flare, weight) - upper.origin).slide(direction)
	if elbow_out.length_squared() < 0.000001:
		elbow_out = direction.cross(Vector3.BACK)
	if elbow_out.length_squared() < 0.000001:
		elbow_out = direction.cross(Vector3.RIGHT)
	var bend := elbow_out.normalized()
	var joint := upper.origin + direction * along + bend * sqrt(maxf(0.0, a.length_squared() - along * along))
	var lower_dir := (upper.origin + direction * length - joint).normalized()
	upper.basis = Basis(Quaternion(a.normalized(), (joint - upper.origin).normalized())) * upper.basis
	lower.basis = Basis(Quaternion(b.normalized(), lower_dir)) * lower.basis
	lower.origin = joint
	skeleton.set_bone_global_pose(shoulder, upper)
	skeleton.set_bone_global_pose(elbow, lower)
