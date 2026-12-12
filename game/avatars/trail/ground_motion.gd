extends RefCounted
## Match the player's shoe travel to the distance actually covered by the body.
## Values are in unscaled model space, from animate_gait in build_walker.py.
const WALK_SPEED := .018 * 30.0
const RUN_SPEED := .032 * 60.0
const RUN_CONTACT := 6.0 / 60.0
const RUN_STEP := 15.0 / 60.0

static func from_snapshot(model: Node3D, player: AnimationPlayer, clip: String, step: Vector3,
		delta: float, face_motion := false) -> String:
	if not (model.has_meta("player_look") or model.has_meta("npc_role")):
		return clip
	# Network poses are interpolated directly, bypassing get_real_velocity().
	# Smooth the bursts between packets and discard jumps to a new position.
	var velocity: Vector3 = model.get_meta("ground_velocity", Vector3.ZERO)
	if clip == "walk" and step.length_squared() < 3.5 * 3.5 and delta > 0.0:
		velocity = velocity.lerp(step / delta, 1.0 - exp(-10.0 * delta))
	else:
		velocity = Vector3.ZERO
	model.set_meta("ground_velocity", velocity)
	return prepare(model, player, clip, velocity, delta, face_motion)

static func prepare(model: Node3D, player: AnimationPlayer, clip: String, velocity: Vector3,
		delta: float, face_motion := false, scripted := false) -> String:
	if not (model.has_meta("player_look") or model.has_meta("npc_role")):
		return clip
	var rig := model.get_node("TrailWalker") as Node3D
	# Turn the visual only. Leave the controller, camera and interaction direction alone.
	var yaw := 0.0
	if face_motion and clip == "walk" and not scripted:
		var local := model.global_basis.inverse() * velocity
		yaw = atan2(local.x, local.z)
	rig.rotation.y = rotate_toward(rig.rotation.y, yaw, delta * 18.0) if clip in ["idle","walk"] else 0.0
	player.speed_scale = 1.0
	if clip != "walk" or scripted:
		return clip
	var speed := Vector2(velocity.x, velocity.z).length() / model.global_basis.x.length()
	if speed < .08:
		return "idle"
	# Use separate thresholds so small thumbstick fluctuations don't restart both clips.
	var running := player.current_animation == "sprint"
	if speed < (.75 if running else .90):
		player.speed_scale = speed / WALK_SPEED
		return "walk"
	var time := player.current_animation_position if running else 0.0
	player.speed_scale = stride_rate(time, speed / RUN_SPEED, delta, RUN_CONTACT, RUN_STEP)
	return "sprint"

static func stride_rate(time: float, contact_rate: float, delta: float, contact: float, step: float) -> float:
	# Match speed during contact. Keep flight near its authored duration so fast
	# travel gives longer bounds without making the whole pose cycle frantic.
	if delta <= 0.0:
		return contact_rate
	var contact_time := contact / contact_rate
	var step_time := contact_time + step - contact
	# Convert to wall time and back so a frame crossing toe-off or landing
	# spends precisely the right fraction of the frame on each side.
	var phase := fposmod(time, step)
	var elapsed := minf(phase, contact) / contact_rate + maxf(0.0, phase - contact) + delta
	var steps := floorf(elapsed / step_time)
	var remainder := elapsed - steps * step_time
	var next := minf(remainder, contact_time) * contact_rate + maxf(0.0, remainder - contact_time)
	return (steps * step + next - phase) / delta
