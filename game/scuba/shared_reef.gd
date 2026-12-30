extends "res://game/scuba/reef_lanes.gd"
## First shared Reef slice. This node is a child of the chart frame, in
## Reef metres. Town owns the camera, sky, sunlight, water and player.
const Sector := preload("res://game/scuba/reef_sector.gd")
const ROCK_MASK := 1 << 19
const FLOOR := preload("res://game/scuba/shared_floor.gdshader")
var coral := ShaderMaterial.new()
var sand := ShaderMaterial.new()
var sweep := PhysicsShapeQueryParameters3D.new()
var layout: PackedScene
var tide := 0.
var moon := -1.

func _init(source: PackedScene) -> void:
	layout = source

func _ready() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = .36
	sweep.shape = sphere
	sweep.collision_mask = ROCK_MASK
	sand.shader = FLOOR
	sand.set_shader_parameter("surface_kind",1)
	coral.shader = FLOOR
	coral.set_shader_parameter("surface_kind",2)
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .9
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow := palette.duplicate() as StandardMaterial3D
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Read the authored placements off-tree. Only the original sand and
	# sector anchors go live. Never activate a second world or launch boat.
	var terrain := layout.instantiate() as Node3D
	layout = null
	_register_lanes(terrain)
	_register_shelf_school()
	_outer_school()
	for part in terrain.get_children():
		if part is Sector or part.name in [&"Seabed", &"OuterReef"]: continue
		part.free()
	add_child(terrain)
	var bed := terrain.get_node("Seabed") as Node3D
	for part: MeshInstance3D in bed.find_children("*","MeshInstance3D",true,false):
		part.material_override = sand
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for anchor in terrain.find_children("*","Node3D",true,false):
		if not anchor is Sector: continue
		anchor.rock_layer = ROCK_MASK
		var plants := anchor.name in [&"ReefGardensArt", &"Shoals", &"KingdomGardens", &"SanctuaryGardens"]
		anchor.register(stream,self,coral if plants else (glow if anchor.glow else palette))

# A single small school on the open side of the Sanctuary rocks.
# Keep it separate from the authored photo and activity roster.
func _outer_school() -> void:
	var center := Vector3(-6.6,-3.05,84.8)
	var lane: Array[Dictionary] = []
	for i in 4:
		lane.append({"node":null,"species":"Clownfish","origin":center,
			"radius":1.65,"rate":.54,"size":.78+.045*i,"visitor":false,"phase":TAU*i/4.})
	var area := Rect2(Vector2(center.x,center.z),Vector2.ZERO).grow(1.65)
	stream.add("Fish/OuterSanctuary",area,_enter_lane.bind(lane),
		FISH+"Clownfish.glb",Vector3(28,34,42),_exit_lane.bind(lane))

func follow(at: Vector3, night: float, dt: float) -> void:
	stream.update(to_local(at))
	_advance_lanes(dt)
	tide += dt
	coral.set_shader_parameter("diver",at)
	coral.set_shader_parameter("tide",tide)
	if moon != night:
		moon = night
		sand.set_shader_parameter("night",night)
		coral.set_shader_parameter("moonlight",night)

# The shared player is not the standalone diver capsule. Sweep at the
# authoritative swim point so turning or changing clips cannot move a wall.
func limit(at: Vector3, goal: Vector3) -> Vector3:
	var motion := goal-at
	if motion.is_zero_approx(): return at
	sweep.transform = Transform3D(Basis.IDENTITY,at)
	sweep.motion = motion
	var space := get_world_3d().direct_space_state
	var fraction := space.cast_motion(sweep)[0]
	if fraction >= 1.: return goal
	var contact := at+motion*fraction
	var hit := space.get_rest_info(sweep)
	if hit.is_empty(): return contact
	var slide := (goal-contact).slide(hit.normal)
	if slide.is_zero_approx(): return contact
	sweep.transform = Transform3D(Basis.IDENTITY,contact)
	sweep.motion = slide
	return contact+slide*space.cast_motion(sweep)[0]

func _exit_tree() -> void:
	stream.close()
