extends Node3D
signal actor_tag(victim: Node3D)
## Avatar presentation, local solo paint and network event effects.

const MARKER = preload("res://game/toy-paintball-marker.glb")
const SFX = preload("res://game/paintball_audio.gd")
const SCALE := 0.34
const PAINT := Color("#4ce9fc")
const SHOT_INTERVAL := 0.16
const MAX_SPLATS := 40
const SIGHT := preload("res://game/paintball_sight.gd")
const YARD_MARKINGS := preload("res://game/yard_markings.gd")
const PALM := Vector3(-0.004, 0.017, 0.002)
const HANDLE := Vector3(0, 0.26, -0.23)
var wrist := -1
var elbow := -1
var arm_rest: Dictionary = {}
var aim: Dictionary = {}
var skeleton: Skeleton3D
var player: CharacterBody3D
var right_arm: int
var marker: Node3D
var cooldown := 0.0
var recoil := 0.0
var pending_shot := false
var holding_fire := false
var splats: Array[Node3D] = []
var shot_count := 0
var flights: Dictionary = {}
var _sfx_rng := RandomNumberGenerator.new()
# Shared read-only resources; the active flight/splat nodes still own transforms.
static var paint_shapes: Dictionary = {}
static var paint_materials: Dictionary = {}

func setup(avatar: Node3D, animation: AnimationPlayer, owner_body: CharacterBody3D) -> void:
	player = owner_body
	_sfx_rng.randomize()
	skeleton = avatar.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	right_arm = skeleton.find_bone("arm-right")
	elbow = skeleton.find_bone("elbow-right")
	wrist = skeleton.find_bone("wrist-right")
	animation.play("holding-right")
	animation.advance(0)
	for bone: int in [right_arm, elbow, wrist]:
		if bone >= 0:
			arm_rest[bone] = skeleton.get_bone_pose_rotation(bone)
	animation.play("idle")
	animation.advance(0)
	marker = MARKER.instantiate() as Node3D
	marker.name = "HeldPaintballMarker"
	var samples := marker.find_child("Paintballs", true, false) as Node3D
	if samples != null:
		samples.hide()
	add_child(marker)
	update_hand(0.0, true)

func update_hand(pitch: float, show_marker: bool) -> void:
	# Trail models have a separate elbow and wrist. Restore the whole chain
	# after locomotion so the running animation cannot swing the palm away.
	var tilt := pitch * 0.73 + recoil * 0.08
	for bone: int in [elbow, wrist]:
		if bone >= 0: skeleton.set_bone_pose_rotation(bone, arm_rest[bone])
	var pose: Quaternion = arm_rest[right_arm]
	var bend := 0.91 if elbow >= 0 else 0.0
	skeleton.set_bone_pose_rotation(right_arm, pose * Quaternion(Vector3.BACK, bend*0.5 - 0.16 - tilt))
	if elbow >= 0:
		var forearm: Quaternion = arm_rest[elbow]
		skeleton.set_bone_pose_rotation(elbow, forearm * Quaternion(Vector3.RIGHT, bend))
	var hand := palm_position()
	var facing := Basis(Vector3.UP, player.rotation.y) * Basis(Vector3.RIGHT, pitch + recoil * 0.11) * Basis(Vector3.UP, PI)
	var scaled := facing.scaled(Vector3.ONE * SCALE)
	marker.global_transform = Transform3D(scaled, hand - scaled * HANDLE)
	marker.visible = show_marker

func palm_position() -> Vector3:
	if wrist >= 0:
		return skeleton.to_global(skeleton.get_bone_global_pose(wrist) * PALM)
	return skeleton.to_global(skeleton.get_bone_global_pose(right_arm) * Vector3(-0.218, 0, 0))

func paint_start() -> Vector3:
	return marker.to_global(Vector3(0, 0.65, 1.66))

func trigger() -> void:
	pending_shot = true

func set_holding_fire(held: bool) -> void:
	holding_fire = held

func read_sight(camera: Camera3D, anchor: Vector3) -> void:
	aim = SIGHT.resolve(player, anchor, -camera.global_basis.z)

func tick(delta: float, _camera: Camera3D) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	recoil = maxf(0.0, recoil - delta * 7.5)
	if not pending_shot and not holding_fire:
		return
	if cooldown > 0.0:
		pending_shot = false
		return
	pending_shot = false
	cooldown = SHOT_INTERVAL
	recoil = 1.0
	shot_count += 1
	SFX.play(self, "pop", -7.0, _sfx_rng.randf_range(0.93, 1.09))
	var destination: Vector3 = aim.end
	var start := paint_start()
	if aim.blocked or not _ray(aim.start, start).is_empty():
		start = aim.start
	var victim := SIGHT.actor(aim.hit)
	if victim != null:
		_animate_paint(start, destination, {}, PAINT, _emit_actor_tag.bind(victim, destination, PAINT))
	else:
		_animate_paint(start, destination, aim.hit)

func _emit_actor_tag(victim: Node3D, at: Vector3, tint: Color) -> void:
	burst_at(at, tint)
	if is_instance_valid(victim):
		actor_tag.emit(victim)

func _ray(start: Vector3, end: Vector3) -> Dictionary:
	return SIGHT.ray(player, start, end)

func _paint_mesh(radius: float, tint := PAINT) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if not paint_shapes.has(radius):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 10
		mesh.rings = 4
		paint_shapes[radius] = mesh
	if not paint_materials.has(tint):
		# SphereMesh has no vertex tint, so only the albedo color varies.
		paint_materials[tint] = YARD_MARKINGS.paint_material(tint)
	part.mesh = paint_shapes[radius]
	part.material_override = paint_materials[tint]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

func _animate_paint(start: Vector3, goal: Vector3, hit: Dictionary, tint := PAINT, on_arrival := Callable()) -> void:
	var ball := _paint_mesh(0.055,tint)
	add_child(ball)
	ball.global_position = start
	var tween := create_tween()
	tween.tween_property(ball, "global_position", goal, clampf(start.distance_to(goal) * 0.018, 0.045, 0.25))
	flights[ball] = tween
	tween.tween_callback(_finish_flight.bind(ball,hit,tint,on_arrival))


func _finish_flight(ball: MeshInstance3D, hit: Dictionary, tint: Color, on_arrival: Callable) -> void:
	flights.erase(ball)
	ball.queue_free()
	if not hit.is_empty():
		_splat(hit.position,hit.normal,tint)
		SFX.play(self, "splat", -11.0, _sfx_rng.randf_range(0.88, 1.16))
	if on_arrival.is_valid():
		on_arrival.call()


func burst_at(at: Vector3, tint := PAINT) -> void:
	if not is_inside_tree():
		return
	var directions := [
		Vector3(0.45, 0.35, 0.25), Vector3(-0.42, 0.30, 0.28),
		Vector3(0.28, 0.42, -0.40), Vector3(-0.32, 0.25, -0.38),
		Vector3(0.05, 0.55, 0.12), Vector3(-0.18, -0.10, 0.45),
	]
	for dir: Vector3 in directions:
		var drop := _paint_mesh(0.045, tint)
		add_child(drop)
		drop.global_position = at
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(drop, "global_position", at + dir * 0.95, 0.24).set_ease(Tween.EASE_OUT)
		tween.tween_property(drop, "scale", Vector3.ONE * 0.05, 0.24).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(drop.queue_free)


func clear_round_paint() -> void:
	pending_shot = false
	holding_fire = false
	cooldown = 0.0
	recoil = 0.0
	for ball: MeshInstance3D in flights:
		flights[ball].kill()
		ball.hide()
		ball.queue_free()
	flights.clear()
	for splat: Node3D in splats:
		splat.hide()
		splat.queue_free()
	splats.clear()

func _splat(at: Vector3, normal: Vector3, tint := PAINT) -> void:
	if splats.size() >= MAX_SPLATS:
		splats.pop_front().queue_free()
	var group := Node3D.new()
	group.name = "PaintSplat"
	add_child(group)
	group.global_position = at + normal * 0.018
	var tangent := normal.cross(Vector3.UP)
	if tangent.length_squared() < 0.01:
		tangent = normal.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	group.global_basis = Basis(tangent, normal, tangent.cross(normal))
	for spec in [Vector4(0,0,0.19,0.8), Vector4(0.14,0.08,0.08,0.8), Vector4(-0.16,-0.06,0.07,0.8), Vector4(0.06,-0.18,0.045,1.0)]:
		var spot := _paint_mesh(spec.z,tint)
		group.add_child(spot)
		spot.position = Vector3(spec.x,0,spec.y)
		spot.scale = Vector3(1,0.035,spec.w)
	splats.append(group)
