extends Node
## Same Town walker, camera and look controls throughout the outer shelf.
## The island voyage, inland streams and unbaked mainland keep their own rules.
const Swim := preload("res://game/scuba/animation/swim_animation.gd")
const SEA := -.16
const MASK := 1<<26
const ENTER := 1.13
const EXIT := .87
const LAST := 5.88
var town
var body: CharacterBody3D
var active := false
var equipped := false
var depth := 0.
var heading := 0.
var stroke := false
var bank := Vector3.INF
var old_env: Environment
var fog: Environment
var water: ShaderMaterial
var inner := ShaderMaterial.new()
var moonlight := 0.
var rising := false
var diving := false
var panel := HBoxContainer.new()
var up: Button
var down: Button
var message := Label.new()
var _pets := false

func setup(host,mat: ShaderMaterial) -> void:
	town = host
	body = town.player
	water = mat
	var bay = town.get_node("TownLayout/TownScenery/Waterfront/TownBayWater")
	# The old quay's two invisible end walls span 288 m. Retain only
	# the apron next to the actual jetty, never the open coves.
	for row in [["StaticBody3D7",-10.6,-7.8],["StaticBody3D8",2.29,4.]]:
		var wall: StaticBody3D = bay.get_parent().get_node(row[0])
		var shape: CollisionShape3D = wall.get_node("CollisionShape3D1")
		shape.shape = shape.shape.duplicate()
		shape.shape.size.x = row[2]-row[1]
		wall.position.x = (row[1]+row[2])*.5
	inner.shader = mat.shader
	inner.set_shader_parameter("bay",true)
	bay.material_override = inner
	town.get_node("WorldHUD").add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position.y = 20
	panel.add_theme_constant_override("separation",8)
	panel.add_child(message)
	message.add_theme_constant_override("outline_size",4)
	up = _control("Rise")
	down = _control("Dive")
	up.button_down.connect(func(): rising = true)
	up.button_up.connect(func(): rising = false)
	down.button_down.connect(func(): diving = true)
	down.button_up.connect(func(): diving = false)
	_control("Back to shore").pressed.connect(rescue)
	panel.hide()

func _process(_delta: float) -> void:
	var weather = town.outdoor_weather
	var night: float = weather._light.weights.x if weather and weather.shared_sky() else 0.
	if night != moonlight:
		moonlight = night
		water.set_shader_parameter("night",night)
		inner.set_shader_parameter("night",night)

func _control(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(80,45)
	b.focus_mode = Control.FOCUS_NONE
	panel.add_child(b)
	return b

# Query only the cooked saltwater surface. Never mistake a pond, river,
# household floor, bridge or charter for the mainland seabed.
func bottom(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x,2,p.z),Vector3(p.x,-12,p.z),MASK)
	var h := body.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if h.is_empty() else h.position.y

func jetty(p: Vector3) -> bool:
	return p.z<67. and p.z>54. and p.x> -10.6 and p.x<4.

func step(last: Vector3, next: Vector3, _bounds: Vector2) -> Vector3:
	if next.y>=-.175 and next.y<.4 and body.is_on_floor() and not jetty(next):
		bank = next
	if next.y>=-.18: return next
	var bed := bottom(next)
	if not is_finite(bed): return get_parent().dry_step(last,next,body.world_bounds)
	if jetty(next): return last
	if SEA-bed<ENTER or next.y>SEA-.95: return next
	if town._world_input_blocked() or (town.town_skating and town.town_skating.riding): return last
	if town.vehicles and (town.vehicles.is_driving() or town.vehicles.vehicle_sitting()): return last
	if town.flight_gear and town.flight_gear.flying: return next
	if active: return next
	if not bank.is_finite() or bank.distance_to(next)>24.: return last
	equipped = not String(town.arena_avatar.get_meta("dive_look","")).is_empty()
	if not town.arena_animation.has_animation(Swim.STROKE): Swim.bind(town.arena_avatar)
	old_env = town.camera.environment
	fog = (old_env if old_env else town.get_viewport().world_3d.environment).duplicate()
	fog.fog_enabled = true
	fog.background_mode = Environment.BG_COLOR
	fog.fog_sky_affect = 1.
	fog.fog_light_energy = 1.
	fog.fog_light_color = Color(.09,.49,.61).lerp(Color(.035,.18,.36),moonlight)
	fog.background_color = fog.fog_light_color
	active = true
	depth = 0.
	stroke = false
	heading = town.look_yaw+PI
	body.shore_step = advance
	body.velocity = Vector3.ZERO
	up.visible = equipped
	down.visible = equipped
	panel.show()
	if is_instance_valid(town.outdoor_pets):
		_pets = town.outdoor_pets.visible
		town.outdoor_pets.hide()
	return next

func advance(dt: float, motion: Vector2) -> void:
	var blocked: bool = town._world_input_blocked()
	var dir := Vector3(motion.x,0,motion.y).rotated(Vector3.UP,town.look_yaw) if not blocked else Vector3.ZERO
	var vertical := 0.
	if equipped and not blocked:
		vertical = float(diving or Input.is_physical_key_pressed(KEY_SHIFT) or town._gamepad.primary_held)
		vertical -= float(rising or Input.is_physical_key_pressed(KEY_SPACE) or town._gamepad.jump_held())
	var before := body.global_position
	var velocity := (dir+Vector3.DOWN*vertical*.72).limit_length(1.)*(5.6 if equipped else 2.6)
	var at := before+Vector3(velocity.x,0,velocity.z)*dt
	var bed := bottom(at)
	if not is_finite(bed) or SEA-bed>LAST or jetty(at):
		# Slide along the shelf edge or the pier, preserving tangential input.
		var step := at-before
		at = before
		for offset in [Vector3(step.x,0,0),Vector3(0,0,step.z)]:
			var candidate: Vector3 = before+offset
			var h := bottom(candidate)
			if is_finite(h) and SEA-h<=LAST and not jetty(candidate) and offset.length_squared()>0:
				at = candidate
				break
		bed = bottom(at)
	if not is_finite(bed):
		rescue()
		return
	var water_depth := SEA-bed
	if water_depth<=EXIT:
		at.y = bed+.018
		_leave(at)
		return
	var old_depth := depth
	depth = clampf(depth-velocity.y*dt,0.,maxf(0.,water_depth-.95))
	var horizontal := (at-before)*Vector3(1,0,1)
	stroke = horizontal.length_squared()>.000001 or absf(old_depth-depth)>.001
	if horizontal.length_squared()>.000001: heading = atan2(horizontal.x,horizontal.z)
	var draft := lerpf(EXIT,.46 if stroke else .82,smoothstep(EXIT,1.44,water_depth))
	at.y = maxf(bed+.02,move_toward(before.y,SEA-depth-draft,dt*4.))
	body.global_position = at
	body.velocity = (at-before)/dt
	body.active = stroke
	body.shore_motion = dir
	message.text = "Head toward land" if water_depth>LAST-.42 else ("%.1f m"%depth if equipped else "Swimming")
	_present(dt)

func _present(dt: float) -> void:
	var anim: AnimationPlayer = town.arena_animation
	var clip := Swim.STROKE if stroke else Swim.AQUATIC_IDLE
	if anim.current_animation!=clip: anim.play(clip,.16)
	anim.speed_scale = 1.
	anim.advance(dt)
	var avatar: Node3D = town.arena_avatar
	avatar.rotation.y = lerp_angle(avatar.rotation.y,heading-body.rotation.y,1.-exp(-14.*dt))
	var lens: Camera3D = town.camera
	var basis := Basis(Vector3.UP,town.look_yaw)*Basis(Vector3.RIGHT,clampf(town.look_pitch,-.68,.58))
	var pivot := body.global_position + Vector3.UP*.9
	var arm: Vector3 = basis*town.camera_arm
	var distance: float = town._camera_clear_distance(pivot,arm)
	var eye := pivot if town.first_person else pivot+arm.normalized()*distance
	if not town.first_person and depth>1.:
		eye.y = minf(eye.y,SEA-.4)
		var floor_y := bottom(eye)
		if is_finite(floor_y): eye.y=maxf(eye.y,floor_y+.26)
	avatar.visible = not town.first_person and eye.distance_to(pivot)>1.
	lens.global_transform = Transform3D(basis,eye)
	fog.fog_density = .08+.13*smoothstep(.1,3.,SEA-eye.y)
	lens.environment = fog if eye.y<SEA else old_env

func rescue() -> void:
	if active and bank.is_finite(): _leave(bank+Vector3.UP*.06)

func _leave(at: Vector3) -> void:
	active = false
	panel.hide()
	rising = false
	diving = false
	body.shore_step = Callable()
	body.global_position = at
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()
	town.camera.environment = old_env
	town.arena_avatar.visible = not town.first_person
	town.arena_animation.play("idle",.16)
	if is_instance_valid(town.outdoor_pets): town.outdoor_pets.visible = _pets
	town.restore_walking_camera(town.look_yaw)
	depth = 0.
	stroke = false
